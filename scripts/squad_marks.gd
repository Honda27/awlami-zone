# ٢٤-١٢ (بند ١٣٦): طبقة السكواد — علامات الزملاء على الميني-ماب + مسافات + حالة.
# وحدة مستقلة: بتاخد مصفوفة المقاتلين وترسم. مفيش أي اعتماد على شكل الميني-ماب،
# فأي ميني-ماب (hud.gd أو zone_minimap.gd) بينادي سطر واحد وخلاص.
extends RefCounted

const MAX_MEMBERS := 4
const COLORS := [
	Color(0.98, 0.83, 0.20),   # ١ أصفر
	Color(0.36, 0.78, 1.00),   # ٢ أزرق
	Color(0.45, 1.00, 0.55),   # ٣ أخضر
	Color(1.00, 0.55, 0.90),   # ٤ وردي
]
const STATE_ALIVE := 0
const STATE_HURT := 1
const STATE_DEAD := 2

var members: Array = []          # [{num, name, color, node}]
var self_node: Node3D = null

# بناء السكواد من مصفوفة المقاتلين. اللاعب نفسه بيتسجل كعضو ١ ومابيتحطلوش علامة.
func build(fighters: Array, me: Node3D, names: Array = []) -> void:
	members.clear()
	self_node = me
	var idx := 0
	if me != null:
		idx = 1
		members.append({"num": 1, "name": _nm(names, 0, "إنت"), "color": COLORS[0], "node": me})
	for f in fighters:
		if members.size() >= MAX_MEMBERS:
			break
		if f == null or not is_instance_valid(f) or f == me:
			continue
		if not (f is Node3D):
			continue
		idx += 1
		members.append({"num": idx, "name": _nm(names, idx - 1, "زميل %d" % idx), "color": COLORS[(idx - 1) % COLORS.size()], "node": f})

func _nm(names: Array, i: int, fallback: String) -> String:
	if i < names.size():
		return str(names[i])
	return fallback

# أسماء من مصدر خارجي (حساب Nakama أو الشبكة)
func set_names(names: Array) -> void:
	for i in members.size():
		if i < names.size() and str(names[i]) != "":
			members[i]["name"] = str(names[i])

func count() -> int:
	return members.size()

# ٠ حي · ١ مصاب · ٢ ميت
func state_of(m: Dictionary) -> int:
	var n = m.get("node")
	if n == null or not is_instance_valid(n):
		return STATE_DEAD
	if bool(n.get("dead")):
		return STATE_DEAD
	if float(n.get("hp")) < 50.0:
		return STATE_HURT
	return STATE_ALIVE

func state_text(m: Dictionary) -> String:
	# ٢٤-١٢ (main ٨:٤٥): اللوحة كانت بتقول «مصاب» من غير رقم — اللاعب مش عارف صحة زمايله.
	# الرقم بيتقرّب لأقرب ١٠ عشان ما يعيدش الرسم كل فريم لما نربط الـqueue_redraw بالتغيير.
	var _hp: float = 0.0
	var _n = m.get("node")
	if _n != null and is_instance_valid(_n):
		_hp = float(_n.get("hp"))
	var _hp10: int = int(round(_hp / 10.0)) * 10
	match state_of(m):
		STATE_DEAD:
			return "ميت"
		STATE_HURT:
			return "مصاب %d" % _hp10
		_:
			return "حي %d" % _hp10

# المسافة بالمتر من اللاعب لزميل. -١ لو الزميل مش موجود.
func distance_to(m: Dictionary) -> float:
	var n = m.get("node")
	if n == null or not is_instance_valid(n) or self_node == null:
		return -1.0
	return self_node.global_position.distance_to(n.global_position)

# علامات الزملاء على الميني-ماب: دايرة بلون + رقم. الميت رمادي والمسافة بتتشال.
func draw_marks(ci: CanvasItem, map_rect: Rect2, mid: Vector2, k: float, font: Font, fs: int = 20, digits: Callable = Callable(), text_fn: Callable = Callable()) -> void:
	for m in members:
		if m["node"] == self_node:
			continue
		var n = m["node"]
		if n == null or not is_instance_valid(n):
			continue
		var dead := state_of(m) == STATE_DEAD
		var p: Vector3 = n.global_position
		var q: Vector2 = mid + Vector2(p.x, p.z) * k
		q = q.clamp(map_rect.position + Vector2(11, 11), map_rect.position + map_rect.size - Vector2(11, 11))
		var c: Color = m["color"]
		if dead:
			c = Color(0.55, 0.55, 0.58, 0.9)
		ci.draw_circle(q, 11.0, Color(0, 0, 0, 0.60))
		ci.draw_circle(q, 9.0, c)
		var t := str(m["num"])
		if font != null:
			var tw: float = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(font, q + Vector2(-tw * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.04, 0.05, 0.07))
		if dead:
			continue
		var d := distance_to(m)
		if d < 0.0 or font == null:
			continue
		var ds := "%d م" % int(round(d))
		if digits.is_valid():
			ds = str(digits.call(ds))
		if text_fn.is_valid():
			# النص العربي لازم يتشكّل عبر TextParagraph — ممنوع draw_string على عربي
			# ٢٤-١٢ (main): مفيش بوكس معتم فوق الميني-ماب — النص لوحده
			# ٢٤-١٢ (main): اللافتة كانت بتخرج بره إطار الميني-ماب — بقت محصورة جواه
			var lx: float = clampf(q.x, map_rect.position.x + 26.0, map_rect.end.x - 26.0)
			var ly: float = minf(q.y + 28.0, map_rect.end.y - 12.0)
			text_fn.call(lx, ly, ds, fs + 2, Color(1, 1, 1, 0.98))
		else:
			var dw: float = font.get_string_size(ds, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2).x
			var dp: Vector2 = q + Vector2(-dw * 0.5, 30.0)
			ci.draw_rect(Rect2(dp + Vector2(-4, -(fs - 2) - 2), Vector2(dw + 8, (fs - 2) + 6)), Color(0, 0, 0, 0.62))
			ci.draw_string(font, dp, ds, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color(1, 1, 1, 0.96))

# لوحة السكواد: رقم + اسم + مسافة + حالة، للـ٤ أعضاء.
func draw_panel(ci: CanvasItem, rect: Rect2, font: Font, fs: int = 22, digits: Callable = Callable(), text_fn: Callable = Callable(), left_fn: Callable = Callable()) -> void:
	ci.draw_rect(rect, Color(0.03, 0.04, 0.06, 0.92))
	ci.draw_rect(rect, Color(0.85, 0.90, 1.0, 0.35), false, 1.5)
	var rowh: float = rect.size.y / float(maxi(1, members.size()))
	for i in members.size():
		var m: Dictionary = members[i]
		var y: float = rect.position.y + rowh * (float(i) + 0.5)
		var c: Color = m["color"]
		if state_of(m) == STATE_DEAD:
			c = Color(0.55, 0.55, 0.58, 0.9)
		var bx: float = rect.position.x + rect.size.x - 22.0
		# 23-12 (main ١٢:١٨): بادج الرقم اتشال من صف اللاعب — الصفوف التانية اسمها فيه
		# رقمها («زميل ٢»)، فبادج «١» جنب «إنت» كان رقم زايد بيلفت النظر لغير سبب.
		var _is_self: bool = m["node"] == self_node
		if not _is_self:
			ci.draw_circle(Vector2(bx, y), 11.0, Color(0, 0, 0, 0.6))
			ci.draw_circle(Vector2(bx, y), 9.0, c)
		if font == null:
			continue
		if not _is_self:
			var nt := str(m["num"])
			var nw: float = font.get_string_size(nt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2).x
			ci.draw_string(font, Vector2(bx - nw * 0.5, y + (fs - 2) * 0.36), nt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 2, Color(0.04, 0.05, 0.07))
		var nm: String = str(m["name"])
		if text_fn.is_valid():
			text_fn.call(bx - 34.0, y, nm, fs + 2, Color(0.99, 0.99, 1.0))
		else:
			ci.draw_string(font, Vector2(bx - 26.0, y + fs * 0.36), nm, HORIZONTAL_ALIGNMENT_RIGHT, 120.0, fs, Color(0.96, 0.97, 1.0))
		var d := distance_to(m)
		# ٢٤-١٢ (main ٨:٣٩): خانة الحالة في صف اللاعب كانت بتعرض «إنت» تاني — يعني اسم
		# مكرر بدل حالة. اللاعب أهم واحد في اللوحة ولازم يعرف هو حي ولا مصاب ولا ميت.
		var right := ""
		if m["node"] == self_node:
			right = state_text(m)
		elif d >= 0.0 and state_of(m) != STATE_DEAD:
			right = "%d م · %s" % [int(round(d)), state_text(m)]
		else:
			right = state_text(m)
		if digits.is_valid():
			right = str(digits.call(right))
		var rw: float = font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 8).x
		var col := Color(0.93, 0.96, 1.0)
		if state_of(m) == STATE_DEAD:
			col = Color(0.86, 0.86, 0.90)
		elif state_of(m) == STATE_HURT:
			col = Color(1.0, 0.86, 0.52)
		if text_fn.is_valid():
			if left_fn.is_valid():
				left_fn.call(rect.position.x + 12.0, y, right, fs - 2, col)
			else:
				text_fn.call(rect.position.x + 10.0 + rw, y, right, fs - 2, col)
		else:
			ci.draw_string(font, Vector2(rect.position.x + 8.0 + rw, y + (fs - 2) * 0.36), right, HORIZONTAL_ALIGNMENT_RIGHT, 200.0, fs - 2, col)
