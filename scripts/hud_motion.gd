extends Node
# أولامي زون — وحدة حركة الـHUD (٩ بنود: حركة ٧ + أزرار ٢)
# ملف مستقل عشان يتحط في hud.gd بسطرين ومش يلمس رسم موجود.
# مفيش أي نسخ من واجهة لعبة تانية: كل قيمة مقاسة من hud.gd على commit 0b21dab.
#
# التوصيل في hud.gd (٣ أسطر):
#   var _mo := preload("res://scripts/hud_motion.gd").new()   # في _ready
#   add_child(_mo) ; _mo.hud = self                            # في _ready
#   _mo.tick(delta)                                            # أول سطر في _process
#   var r := _mo.hit_radius(b)                                 # بدل btn_r(b) في _button_at
#   _mo.on_press(id) / _mo.on_release(id)                      # في _input عند اللمس
#   _mo.draw_extras(self, p)                                   # آخر سطر في _draw

const CFG_PATH := "user://settings.cfg"
const SECTION := "hud_buttons"

const LONG_PRESS := 0.8          # ٢٦-١٢: ضغط مطوّل = ٨٠٠ مللي
const HIT_FACTOR := 1.2          # هالة اللمس +٢٠٪ على الأقل (المطلوب ٢٠٪)
const HAPTIC_MS := 15            # هزة كل ضغطة
const PRESS_SCALE := 0.91        # الزرار بيصغر ٩٪ تحت الصباع
const FLASH_BEFORE := 0.15       # وميض أحمر ١٥٠ مللي قبل ما الشريط ينقص
const DELTA_LIFE := 1.0          # بادج الدلتا يفضل ثانية
const COUNTUP_SPEED := 22.0      # رقم/ثانية — العدّاد بيلف رقم رقم مش بيقفز
const MIN_SIZE := 64.0           # أصغر مقاس مسموح (٤٨dp على ٨٤٤×٣٩٠)
const MAX_SIZE := 132.0

var hud = null

# حالة محفوظة في settings.cfg
var off := {}          # id -> Vector2 إزاحة بالكانفس
var size_mul := {}     # id -> معامل الحجم

# حالة لحظية
var press := {}        # id -> 0..1
var _held_id := ""
var _held_t := 0.0
var _held_pos := Vector2.ZERO
var edit := false
var _drag_id := ""
var _drag_start := Vector2.ZERO

# صحة: وميض ثم نقص
var _hp_shown := 100.0
var _hp_target := 100.0
var _flash_t := 0.0
var _pending_hp := -1.0
var _delta := 0.0
var _delta_t := 0.0

# ذخيرة: عدّاد بيلف
var _ammo_shown := 0.0
var _ammo_last := 0

# تذخير
var _reload_total := 0.0


func _ready() -> void:
	_load()


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(CFG_PATH) != OK:
		return
	for k in c.get_section_keys(SECTION):
		var v = c.get_value(SECTION, k, null)
		if v is Dictionary and v.has("x"):
			off[k] = Vector2(float(v["x"]), float(v["y"]))
		elif v is float or v is int:
			size_mul[k] = float(v)
		elif v is Vector2:
			off[k] = v


func save() -> void:
	var c := ConfigFile.new()
	c.load(CFG_PATH)  # نحافظ على باقي الأقسام (جرافيكس/صوت/تحكم)
	for k in off.keys():
		var v: Vector2 = off[k]
		c.set_value(SECTION, k, {"x": v.x, "y": v.y})
	for k in size_mul.keys():
		c.set_value(SECTION, str(k) + "_size", size_mul[k])
	c.save(CFG_PATH)


func btn_offset(id: String) -> Vector2:
	return off.get(id, Vector2.ZERO)


func btn_mul(id: String) -> float:
	return float(size_mul.get(id, 1.0))


# نصف قطر الرسم (بعد الحجم المحفوظ)
func drawn_r(id: String, base_r: float) -> float:
	return base_r * btn_mul(id)


# نصف قطر اللمس = الرسم × ١٫٢
func _player():
	# ٢٨-١٢: hud_flat مالوش خاصية game — بنقراها بأمان.
	if hud == null:
		return null
	var g = hud.get("game")
	if g == null:
		return null
	return g.get("player")


func hit_radius_of(id: String, base_r: float) -> float:
	return drawn_r(id, base_r) * HIT_FACTOR


func press_amt(id: String) -> float:
	return float(press.get(id, 0.0))


func drawn_scale(id: String) -> float:
	return 1.0 - (1.0 - PRESS_SCALE) * press_amt(id)


# ---------- اللمس ----------

func on_press(id: String, at: Vector2) -> void:
	if id == "":
		return
	_held_id = id
	_held_t = 0.0
	_held_pos = at
	Input.vibrate_handheld(HAPTIC_MS)


func on_release(at: Vector2) -> void:
	if edit and _drag_id != "":
		_drag_id = ""
	elif edit:
		pass
	else:
		var id := _held_id
		_held_id = ""
		_held_t = 0.0
		if id != "":
			pass
	pass


func tick(delta: float) -> void:
	# ضغط مطوّل → وضع التحرير
	if _held_id != "" and not edit:
		_held_t += delta
		if _held_t >= LONG_PRESS:
			edit = true
			_held_t = 0.0
			_drag_id = _held_id
			_drag_start = _held_pos
			Input.vibrate_handheld(30)

	# أنيميشن الضغط
	for id in press.keys():
		var target: float = 1.0 if (id == _held_id and not edit) else 0.0
		press[id] = move_toward(float(press[id]), target, delta * 9.0)

	# الصحة: وميض ١٥٠ مللي ثم النقص
	var p = _player()
	if p != null:
		var real: float = float(p.hp)
		if _pending_hp < 0.0 and real < _hp_shown - 0.01:
			_pending_hp = real
			_flash_t = FLASH_BEFORE
			_delta = real - _hp_shown
			_delta_t = DELTA_LIFE
		if _pending_hp >= 0.0:
			_flash_t -= delta
			if _flash_t <= 0.0:
				_hp_shown = _pending_hp
				_pending_hp = -1.0
		elif real > _hp_shown:
			_hp_shown = real  # علاج بيرجع فورًا
		_delta_t = maxf(0.0, _delta_t - delta)

		# الذخيرة: عدّاد بيلف
		var clips: int = int(p.clips[p.weapon])
		if clips != _ammo_last:
			_ammo_last = clips
		_ammo_shown = move_toward(_ammo_shown, float(clips), delta * COUNTUP_SPEED)
		if absf(_ammo_shown - float(clips)) < 0.5:
			_ammo_shown = float(clips)

		# التذخير: المدة الكلية = أقصى reload_left شفناه
		var rl: float = float(p.get("reload_left"))
		_reload_total = maxf(_reload_total, rl)
		if rl <= 0.0:
			_reload_total = 0.0


func health_shown() -> float:
	return _hp_shown


func health_flashing() -> bool:
	return _flash_t > 0.0


func health_delta() -> float:
	return _delta if _delta_t > 0.0 else 0.0


func ammo_shown() -> int:
	return int(round(_ammo_shown))


func reload_progress() -> float:
	var p = _player()
	if p == null:
		return 0.0
	var rl: float = float(p.get("reload_left"))
	if rl <= 0.0 or _reload_total <= 0.0:
		return 0.0
	return clampf(1.0 - rl / _reload_total, 0.0, 1.0)


# لف الخريطة: زاوية اللاعب بالسالب عشان الشمال يفضل فوق
func map_rotation(p) -> float:
	if p == null:
		return 0.0
	return -float(p.get("yaw"))


# ---------- وضع التحرير ----------

func edit_drag(at: Vector2) -> void:
	if not edit or _drag_id == "":
		return
	var d := at - _drag_start
	var base: Vector2 = off.get(_drag_id, Vector2.ZERO)
	off[_drag_id] = base + d
	_drag_start = at


func edit_resize(id: String, step: float) -> void:
	var m: float = float(size_mul.get(id, 1.0)) + step
	size_mul[id] = clampf(m, MIN_SIZE / 110.0, MAX_SIZE / 110.0)


func edit_close() -> void:
	edit = false
	_drag_id = ""
	_held_id = ""
	save()


func reset_all() -> void:
	off.clear()
	size_mul.clear()
	save()


# ---------- الرسم ----------

func draw_extras(ci: CanvasItem, p) -> void:
	if p == null:
		return
	# ١) حلقة التذخير على زرار النار — تنتهي بالظبط لما التذخير يخلص
	var pr := reload_progress()
	if pr > 0.0:
		var fb = _btn(ci, "fire")
		if fb != null:
			var c: Vector2 = ci.btn_pos(fb)
			var r: float = drawn_r("fire", ci.btn_r(fb)) + 6.0
			var col := Color("#E2703A")
			ci.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * pr, 64, col, 5.0, true)

	# ٢) بادج الدلتا فوق شريط الصحة
	var dv := health_delta()
	if absf(dv) > 0.5:
		var bar: Rect2 = Rect2(ci._ammo_rect().position.x + 22, ci._hp_bar_y(), minf(250.0, ci.size.x * 0.52), 18.0)
		var a: float = clampf(_delta_t / 0.35, 0.0, 1.0)
		var txt: String = ("-%d" % int(absf(dv)))
		var fs := 26
		var ts: Vector2 = ci._text_size(txt, fs)
		var pos := Vector2(bar.position.x + bar.size.x - ts.x - 8.0, bar.position.y - 12.0 - (1.0 - a) * 10.0)
		ci.draw_string(ci._ar_font_get(), pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(0.96, 0.42, 0.30, a))

	# ٣) وضع التحرير: هالات + مقابض + سايزر
	if edit:
		for b in ci.BUTTONS:
			if not ci._btn_live(b[0], p):
				continue
			var c: Vector2 = ci.btn_pos(b)
			var r: float = drawn_r(b[0], ci.btn_r(b))
			ci.draw_arc(c, r * HIT_FACTOR, 0, TAU, 48, Color(0.89, 0.44, 0.23, 0.55), 1.5, true)
			ci.draw_arc(c, r, 0, TAU, 48, Color(0.95, 0.91, 0.84, 0.85), 2.0, true)
			for k in range(4):
				var ang := PI / 4.0 + float(k) * PI / 2.0
				ci.draw_circle(c + Vector2(cos(ang), sin(ang)) * r, 4.0, Color("#F2E8D5"))
			if b[0] == _drag_id:
				ci.draw_arc(c, r + 10.0, 0, TAU, 48, Color("#E2703A"), 3.0, true)


func _btn(ci: CanvasItem, id: String):
	for b in ci.BUTTONS:
		if b[0] == id:
			return b
	return null
