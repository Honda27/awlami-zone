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
	for n in list:
		if String(n) == "Idle" or String(n).contains("Idle"):
			clip = String(n)
			break
	if clip == "":
		clip = String(list[0])
	# ٣١-١٢: الكليبات المستوردة بتيجي LOOP_NONE — بتقف بعد طولها (Idle = ٣ ث) والسكلتون بيرجع T-pose.
	var _an: Animation = ap.get_animation(clip)
	if _an != null:
		_an.loop_mode = Animation.LOOP_LINEAR
	ap.play(clip)
	print("ANIMDRV clip=", clip, " clips=", list.size(), " skel=", int(sk != null), " playing=", int(ap.is_playing()))
