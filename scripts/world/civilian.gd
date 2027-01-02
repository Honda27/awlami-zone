extends Node3D
# ٢٨-١٢ (main ١٨:٣٣): مدني حي — نفس ريج البوتات (Female_Adult_05) بأنيميشن المشي،
# بيمشي على شريط طريق، صفر كوليدر، وأبطأ من اللاعب.

var speed := 1.15          # م/ث — مشي بشري هادي (اللاعب ٤٫٥+)
var origin := Vector3.ZERO
var dir := Vector3.RIGHT
var span := 40.0           # نصف طول المسار اللي بيروح وييجي فيه
var ap: AnimationPlayer = null
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	_phase = randf() * 6.2831


static var _anim_warned := {}
var _walk_clip := ""


func _process(delta: float) -> void:
	_t += delta
	var w: float = speed / maxf(span, 1.0)
	var d: float = sin(_t * w * 6.2831 + _phase) * span * 0.5
	position = origin + dir * d
	# بيلفّ في اتجاه مشيه (ماشي رايح ولا راجع)
	var fwd: float = cos(_t * w * 6.2831 + _phase)
	if absf(fwd) > 0.05:
		var yaw: float = atan2(dir.x * signf(fwd), dir.z * signf(fwd))
		rotation.y = lerp_angle(rotation.y, yaw, 0.12)
	# ٢٩-١٢: "walk" مش اسم كليب في الموديلات (الأسماء من glTF) — كان بيطبع
	# Animation not found أكتر من ١٠٠٠ مرة في الرن. بنختار أقرب كليب موجود مرة واحدة.
	if ap != null and not ap.is_playing():
		if _walk_clip == "":
			_walk_clip = _pick_walk()
		if _walk_clip != "none":
			# ٣٠-١٢: عبر البوابة — أي كليب ناقص بيتسجل بالملف والسطر ويفشّل الرن.
			# ملاحظة ملكية: الملف ده مش من قايمة ملفاتي؛ الباتش للباني وهو يقرر.
			AnimGate.play(ap, _walk_clip, "civilian.gd:38")


func _pick_walk() -> String:
	var names: Array = ap.get_animation_list() if ap != null else []
	for n in names:
		if str(n).to_lower().contains("walk"):
			return str(n)
	if not _anim_warned.has("walk"):
		_anim_warned["walk"] = true
		print("ANIM_MISSING n=1 names=[\"walk\"] src=civilian.gd available=", names)
	return "none"
