extends RefCounted
class_name AnimGate
# ٣٠-١٢ (main ١٠:٥٤): عدّاد واحد لكل كليب ناقص — مكان واحد بيتنادى منه الكل.
# الرسالة اللي المحرك بيطبعها (Animation not found) مش بتحمل اسم الملف، فبنجمعها هنا
# بالكليب والملف والسطر، وبنفشّل الرن لو فيه أي ناقص.
static var _clips := {}
static var _callers := {}
static var _total := 0


static func play(ap: AnimationPlayer, clip: String, caller: String) -> bool:
	if ap == null:
		return false
	if not ap.has_animation(clip):
		_total += 1
		_clips[clip] = int(_clips.get(clip, 0)) + 1
		_callers[caller] = int(_callers.get(caller, 0)) + 1
		if int(_clips[clip]) == 1:
			print("ANIM_MISSING clip=", clip, " from=", caller, " available=", ap.get_animation_list())
		return false
	ap.play(clip)
	return true


static func report() -> void:
	if _total == 0:
		print("ANIM_GATE missing_total=0")
		return
	var cs: Array = []
	for k in _clips.keys():
		cs.append(str(k) + "×" + str(_clips[k]))
	var ls: Array = []
	for k in _callers.keys():
		ls.append(str(k) + "×" + str(_callers[k]))
	print("ANIM_GATE missing_total=", _total, " clips=[", ", ".join(cs), "] callers=[", ", ".join(ls), "]")
	# الرن بيفشل: البوابة بتطبع missing_total>0 والـcaller بيقفل بـexit code 1
	if Engine.get_main_loop() != null:
		Engine.get_main_loop().quit(1)
