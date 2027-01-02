# 25-12: كادر إثبات الأرقام — نفس الخط، نفس الحجم، مسارين للرسم:
# (أ) النص كله TextParagraph واحد (مسار النص الثابت)  (ب) خانة خانة (مسار _is_num_run في hud.gd)
# لو الحبر في الصفين متطابق ⇒ الراسم مش بيبدّل جليفات، والجليفات هي أرقام الخط العربي.
extends Node2D
# ٣٠-١٢ (main): الـawait على إشارة الرندر القديمة كان بيعلّق للأبد لو مفيش رندر فعلي.
# عدّاد فريمات بسقف زمني، وبيرجع false بصوت عالي بدل تعليق صامت.
func _wait_frames(n: int, cap_ms: int = 4000) -> bool:
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - f0 < n:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > cap_ms:
			print("FRAME_WAIT_TIMEOUT want=", n, " got=", Engine.get_frames_drawn() - f0, " ms=", Time.get_ticks_msec() - t0)
			return false
	return true



const Hud = preload("res://scripts/hud.gd")
const FS := 48
const X := 40.0
const BANDS := [100.0, 190.0, 320.0, 410.0]
var _font: Font
var _rows: Array = ["٠١٢٣٤٥٦٧٨٩", "١٠ ١٧ ٢٣ ٨٧ ٩٩ ١٠٠"]

func _cs(ch: String, fs: int) -> Vector2:
	var tp := TextParagraph.new()
	tp.width = -1.0
	tp.direction = TextServer.DIRECTION_LTR
	tp.add_string(ch, _font, fs)
	return tp.get_size()

func _whole(y: float, text: String) -> void:
	var tp := TextParagraph.new()
	tp.width = -1.0
	tp.direction = TextServer.DIRECTION_LTR
	tp.add_string(text, _font, FS)
	tp.draw(get_canvas_item(), Vector2(X, y), Color.WHITE)

func _per_char(y: float, text: String) -> void:
	var gx := X
	for ch in text:
		var tp := TextParagraph.new()
		tp.width = -1.0
		tp.direction = TextServer.DIRECTION_LTR
		tp.add_string(ch, _font, FS)
		tp.draw(get_canvas_item(), Vector2(gx, y), Color.WHITE)
		gx += _cs(ch, FS).x + Hud.num_gap(FS)

func _draw() -> void:
	for i in _rows.size():
		_whole(BANDS[i * 2], String(_rows[i]))
		_per_char(BANDS[i * 2 + 1], String(_rows[i]))

func _ready() -> void:
	var h = Hud.new()
	_font = h._ar_font_get()
	print("DIGITS font=", Hud.AR_FONT_PATH, " fallback=", (_font == ThemeDB.fallback_font))
	get_window().size = Vector2i(760, 500)
	await get_tree().process_frame
	queue_redraw()
	await get_tree().process_frame
	await _wait_frames(1)
	var img := get_viewport().get_texture().get_image()
	img.save_png("/workspace/shots/digits.png")
	print("DIGITS_SHOT size=", img.get_size(), " bands=", BANDS)
	get_tree().quit()
