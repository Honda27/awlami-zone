extends CharacterBody3D
# 27-12 (أمر مهند): مود الوحوش. القدرة **مدخل بيانات**، مش سكربت لكل وحش.
# نفس المتحكم بيشغّل الجندي والوحش — الفرق في جدول القدرة بس.

const ABILITIES := {
	"crawler": {"ar": "الزاحف", "hp": 80, "speed": 3.4, "climb_speed": 2.6, "wall_min_dot": 0.5},
	"flyer":   {"ar": "الطاير", "hp": 60, "speed": 4.2, "fly_height": 6.0, "dive_speed": 15.0, "dive_sec": 0.8},
	"heavy":   {"ar": "الضخم", "hp": 190, "speed": 2.1, "break_force": 900.0, "break_range": 2.2},
	"wraith":  {"ar": "الشبح", "hp": 70, "speed": 3.8, "invis_sec": 4.0, "invis_alpha": 0.12, "backstab_mul": 2.5},
	"soldier": {"ar": "الجندي", "hp": 100, "speed": 4.6},
	"zombie":  {"ar": "الزومبي", "hp": 120, "speed": 3.0},
}

# ٢٩-١٢: موديل لكل نوع — الملفات كانت في الشجرة ومش موصولة (صفر مرجع قبل كده).
# كل نوع بياخد ميشه من مكتبة الكائنات، والقياس بيطبع الطول والعدد.
const MODELS := {
	"crawler": "res://assets/library/characters-soldiers-monsters/07_insectoid_rig_tex1024.glb",
	"heavy": "res://assets/library/characters-soldiers-monsters/03_monster.glb",
	"zombie": "res://assets/library/characters-soldiers-monsters/06_zombie_slasher_tex1024.glb",
	"flyer": "res://assets/library/characters-soldiers-monsters/07_insectoid_rig_tex1024.glb",
	"wraith": "res://assets/library/characters-soldiers-monsters/06_zombie_slasher_tex1024.glb",
	"soldier": "res://assets/library/characters-soldiers-monsters/02_army_soldier_character.glb",
}
var model_root: Node3D = null
# ٢٩-١٢: الموديلات بوحدات مختلفة (insectoid ١٠٫٤٥ م · monster ٢٩٦٫٤ م · zombie ١٫٧٨ م).
# القاعدة: كل نوع بيتطبّع لطول هدف بالمتر، والقياس بيطبع قبل/بعد.
const TARGET_H := {"crawler": 1.20, "flyer": 1.20, "heavy": 2.40, "wraith": 1.80, "zombie": 1.80, "soldier": 1.80}


func _attach_model() -> void:
	var path: String = MODELS.get(kind, "")
	if path == "" or not ResourceLoader.exists(path):
		print("MONSTER model_missing kind=", kind, " path=", path)
		return
	var scn: PackedScene = load(path)
	if scn == null:
		return
	model_root = scn.instantiate()
	add_child(model_root)
	var h := 0.0
	var n := 0
	for mi in model_root.find_children("*", "MeshInstance3D", true, false):
		n += 1
		h = maxf(h, (mi as MeshInstance3D).get_aabb().size.y)
	var want: float = float(TARGET_H.get(kind, 1.80))
	var before := h
	if h > 0.001:
		var k := want / h
		model_root.scale = Vector3(k, k, k)
		h = want
	print("MONSTER model kind=", kind, " file=", path.get_file(), " meshes=", n, " h_before=%.2f" % before, " scale=%.4f" % (want / maxf(before, 0.001)), " h_after=%.2f" % h)


@export var kind := "crawler"
@export var walk_speed_scale := 1.0

var ability: Dictionary = {}
var hp := 100
var max_hp := 100
var climbing := false
var flying := false
var invisible := false
var invis_left := 0.0
var dive_left := 0.0
var gravity := 9.8
var ground_y := 0.0
var breakables: Array = []

# قياسات (أرقام مش كلام)
var stat := {"climb_m": 0.0, "fly_max_y": 0.0, "dive_dist": 0.0, "breaks": 0, "invis_sec": 0.0}

func _ready() -> void:
	ability = ABILITIES.get(kind, ABILITIES["soldier"])
	max_hp = int(ability.get("hp", 100))
	hp = max_hp
	_attach_model()
	print("MONSTER ready kind=", kind, " ar=", ability.get("ar", "?"), " hp=", max_hp, " speed=", ability.get("speed", 4.0))

func has_ability(a: String) -> bool:
	return ability.has(a)

func move(dir: Vector3, delta: float) -> void:
	var spd: float = float(ability.get("speed", 4.0)) * walk_speed_scale
	if invisible:
		spd *= 1.25
	var horiz := Vector3(dir.x, 0, dir.z).normalized() * spd
	velocity.x = horiz.x
	velocity.z = horiz.z
	# ١) الزاحف: يتسلق الحيطان
	if has_ability("climb_speed") and is_on_wall():
		var n := get_wall_normal()
		if absf(n.y) < float(ability.get("wall_min_dot", 0.5)):
			climbing = true
			velocity.y = float(ability["climb_speed"])
			stat["climb_m"] = float(stat["climb_m"]) + velocity.y * delta
		else:
			climbing = false
	elif climbing:
		climbing = false
	# ٢) الطاير: طيران + هجوم انقضاض
	if has_ability("fly_height"):
		if dive_left > 0.0:
			dive_left -= delta
			var fwd := -global_transform.basis.z
			velocity = fwd * float(ability["dive_speed"])
			stat["dive_dist"] = float(stat["dive_dist"]) + velocity.length() * delta
		elif flying:
			velocity.y = clampf((ground_y + float(ability["fly_height"])) - global_position.y, -3.0, 3.0)
		else:
			velocity.y -= gravity * delta
	elif not climbing:
		velocity.y -= gravity * delta
	if invisible:
		invis_left -= delta
		stat["invis_sec"] = float(stat["invis_sec"]) + delta
		if invis_left <= 0.0:
			_invis(false)
	move_and_slide()
	stat["fly_max_y"] = maxf(float(stat["fly_max_y"]), global_position.y)

func use_ability() -> void:
	if has_ability("fly_height"):
		if flying:
			dive_left = float(ability.get("dive_sec", 0.8))
			flying = false
		else:
			flying = true
	elif has_ability("break_force"):
		_break()
	elif has_ability("invis_sec"):
		_invis(true)
	elif has_ability("climb_speed"):
		pass  # التسلق تلقائي وقت لمس الحيط

func _invis(on: bool) -> void:
	invisible = on
	if on:
		invis_left = float(ability.get("invis_sec", 4.0))
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := mi.get_active_material(0)
		if mat is StandardMaterial3D:
			var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color.a = float(ability.get("invis_alpha", 0.12)) if on else 1.0
			mi.set_surface_override_material(0, sm)

func _break() -> void:
	var r := float(ability.get("break_range", 2.2))
	for b in breakables:
		if b == null or not is_instance_valid(b):
			continue
		if global_position.distance_to((b as Node3D).global_position) <= r:
			stat["breaks"] = int(stat["breaks"]) + 1
			if b.has_method("break_down"):
				b.call("break_down", float(ability.get("break_force", 900.0)))
			print("MONSTER break hit=", (b as Node3D).name, " force=", ability.get("break_force", 900.0))
			return
	print("MONSTER break none_in_range=", breakables.size(), " range=", r)

func stats_line() -> String:
	return "MONSTER_STAT kind=%s climb_m=%.2f fly_max_y=%.2f dive_dist=%.2f breaks=%d invis_sec=%.2f hp=%d" % [
		kind, float(stat["climb_m"]), float(stat["fly_max_y"]), float(stat["dive_dist"]),
		int(stat["breaks"]), float(stat["invis_sec"]), hp]
