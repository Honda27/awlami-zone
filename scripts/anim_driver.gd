# anim_driver.gd — كان بينده عليه lobby_design.gd ومش موجود، فكان بيرمي خطأ وقت البناء.
# بيدير مشغّل الأنيميشن: بيختار أول كليب Idle وبيشغّله ويثبّت المرجع للسكلتون.
extends Node

var ap: AnimationPlayer = null
var sk: Skeleton3D = null
var clip := ""

func _ready() -> void:
	call_deferred("_start")

func _start() -> void:
	if ap == null or not is_instance_valid(ap):
		print("ANIMDRV no_player")
		return
	var list: PackedStringArray = ap.get_animation_list()
	if list.is_empty():
		print("ANIMDRV no_clips")
		return
	# ١-١: كليب اللوبي بالاسم الأول — «Idle» قبلها في ترتيب الملف وكان بياخدها
	# (قِيس: Idle بيحرّك الـHips وبس، الذراع ثابتة ٠٫٠٠°؛ Idle_Lobby بيحرّكها ٣٫٩–٨٫٨°).
	for n in list:
		if String(n) == "Idle_Lobby":
			clip = String(n)
			break
	if clip == "":
		for n2 in list:
			if String(n2) == "Idle" or String(n2).contains("Idle"):
				clip = String(n2)
				break
	if clip == "":
		clip = String(list[0])
	# ٣١-١٢: الكليبات المستوردة بتيجي LOOP_NONE — بتقف بعد طولها (Idle = ٣ ث) والسكلتون بيرجع T-pose.
	var _an: Animation = ap.get_animation(clip)
	if _an != null:
		_an.loop_mode = Animation.LOOP_LINEAR
	ap.play(clip)
	print("ANIMDRV clip=", clip, " clips=", list.size(), " skel=", int(sk != null), " playing=", int(ap.is_playing()))
