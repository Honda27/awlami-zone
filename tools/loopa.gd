extends SceneTree
# 28-12: هارنس قياس — بيفتح كل موديل، بيلف كل مقاطعه، وبيقيس إن المقطع بيتحرك فعلًا.
# ملف أدوات: مستثنى من الحزمة (tools/*) فمش بيتشحن.

const NAMES := ["Male_Adult_01", "Male_Adult_02", "Male_Adult_03", "Male_Adult_04", "Male_Adult_05", "Male_Adult_06",
	"Female_Adult_01", "Female_Adult_02", "Female_Adult_03", "Female_Adult_04", "Female_Adult_05", "Female_Adult_06"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var Rig = load("res://scripts/rig.gd")
	var paths: Array = []
	for n in NAMES:
		paths.append([n, "res://models/char/rocketbox/%s.glb" % n])
	paths.append(["الفرعون", "res://models/char/new/rb-pharaoh-rifle.glb"])
	for nn in ["rb-arab-man-keffiyeh-rifle", "rb-arab-woman-abaya-rifle", "rb-egyptian-man-galabeya-rifle",
			"rb-egyptian-woman-galabeya-rifle", "rb-egyptian-male-01-rifle"]:
		paths.append([nn, "res://models/char/new/%s.glb" % nn])
	for e in paths:
		var nm: String = e[0]
		var p: String = e[1]
		if not ResourceLoader.exists(p):
			print("LOOPA name=", nm, " MISSING ", p)
			continue
		var scn = load(p)
		if scn == null:
			print("LOOPA name=", nm, " LOAD_FAIL")
			continue
		var inst = scn.instantiate()
		root.add_child(inst)
		Rig.force_loop_all(inst, nm)
		var ap = null
		for x in inst.find_children("*", "AnimationPlayer", true, false):
			ap = x
			break
		if ap == null:
			print("LOOPA name=", nm, " NO_AP")
			inst.queue_free()
			continue
		var clips: PackedStringArray = ap.get_animation_list()
		var pick := ""
		for c in clips:
			if String(c).to_lower().contains("idle"):
				pick = String(c)
				break
		if pick == "" and clips.size() > 0:
			pick = String(clips[0])
		if pick == "":
			print("LOOPA name=", nm, " NO_CLIPS")
			inst.queue_free()
			continue
		ap.play(pick)
		var p0: float = ap.current_animation_position
		await create_timer(0.35).timeout
		var p1: float = ap.current_animation_position
		var lm: int = ap.get_animation(pick).loop_mode
		print("LOOPA name=", nm, " clip=", pick, " clips=", clips.size(), " pos0=", snappedf(p0, 0.001),
			" pos1=", snappedf(p1, 0.001), " moving=", p1 > p0 + 0.0001, " loop_mode=", lm)
		inst.queue_free()
	quit()
