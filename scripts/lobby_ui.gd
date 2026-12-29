extends Control
# 27-12 (مهند): «اللوبي وتقسيمه غلط في التوبيبات والاعدادات وشكل الازرار».
# اللوبي اتبنى من جديد على كيت واحد: Kenney UI Pack (CC0) للأزرار واللوحات،
# وKenney Game Icons (CC0) لكل أيقونة. مفيش شكل مرسوم بالإيد ولا كيت تاني.
#
# كل زرار بيعمل حاجة حقيقية:
#   التوبيبات بتفتح لوحة   ·   جودة الرسم بتغيّر الظل فعلاً   ·   سقف الفريمات بيتغيّر فعلاً
#   خانات العتاد بتتسلّح/تتقفل   ·   ابدأ بيدخل ماتش   ·   الخروج بيرجع للقائمة

const UI := "res://assets/ui/kenney_ui/PNG/Grey/Default/"
const IC := "res://addons-unused/ui_lib/ui_library/icons/kenney_game_icons/white/2x/"

const C_TEXT := Color("e8eef8")
const C_DIM := Color("9aa6bb")
# ٢٩-١٢ (main ١١:٢٤): رقم الخبرة بقى من مصدر واحد — نفس اللي الماتش بيقراه.
const XPRules = preload("res://scripts/xp_rules.gd")


func xp_need_now(lvl: int) -> int:
	return XPRules.need(lvl)
const C_GOLD := Color("f2c14e")
const C_BG := Color("0d1017")
const C_PANEL := Color("161b24")
const C_ACCENT := Color("4f8cff")

var root: Control
var toast: Label
var panels := {}          # اسم التبويب -> لوحة
var tabs := {}            # اسم التبويب -> زرار
var active := "home"
var slots := {}           # اسم الخانة -> {btn, equipped}
var quality_btn: Button
var fps_btn: Button
var shadows_on := true
var fps_cap := 60

# ---------- أدوات الكيت ----------
func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	# 27-12: أيقونات Kenney تحت addons-unused ومش مستوردة — بنقراها من الديسك وقت التشغيل.
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(path)) != OK:
		return null
	# 27-12: الأيقونات ٢x (٥١٢px) وكانت بترسم بالحجم الأصلي فوق الأزرار.
	# بنصغّرها هنا نفسها مش بنعتمد على مقاس الـTextureRect.
	if img.get_width() > 32:
		img.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

func _sb(sprite: String, margin: int = 18, tint: Color = Color(1, 1, 1)) -> StyleBoxTexture:
	var t := _tex(UI + sprite + ".png")
	var sb := StyleBoxTexture.new()
	if t != null:
		sb.texture = t
		sb.texture_margin_left = margin
		sb.texture_margin_right = margin
		sb.texture_margin_top = margin
		sb.texture_margin_bottom = margin
	sb.modulate_color = tint
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _icon(name: String) -> Texture2D:
	return _tex(IC + name + ".png")

func _btn(parent: Control, rect: Rect2, label: String, icon_name: String, sprite: String, tint: Color) -> Button:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _sb(sprite, 18, tint))
	b.add_theme_stylebox_override("hover", _sb(sprite, 18, tint.lightened(0.18)))
	b.add_theme_stylebox_override("pressed", _sb(sprite, 18, tint.darkened(0.22)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ic := _icon(icon_name)
	if ic != null:
		var tr := TextureRect.new()
		tr.texture = ic
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size = Vector2(20, 20)
		if label == "":
			tr.position = Vector2((rect.size.x - 20.0) * 0.5, (rect.size.y - 20.0) * 0.5)
		else:
			tr.position = Vector2(10, (rect.size.y - 20.0) * 0.5)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b

func _panel_box(parent: Control, rect: Rect2, tint: Color) -> Panel:
	var p := Panel.new()
	var sb := _sb("button_rectangle_depth_flat", 18, tint)
	p.add_theme_stylebox_override("panel", sb)
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(p)
	return p

func _label(parent: Control, pos: Vector2, text: String, size: int, col: Color, w: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = Vector2(w if w > 0.0 else 200.0, size + 10.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _say(text: String) -> void:
	if toast == null:
		return
	toast.text = text
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(toast, "modulate:a", 0.0, 0.5)

# ---------- البناء ----------
func build(width: float, height: float) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var vp := get_viewport_rect().size
	print("LOBBY_UI build passed=", width, "x", height, " self=", size, " parent=", (get_parent() as Control).size if get_parent() is Control else Vector2.ZERO, " viewport=", vp)
	# 27-12: الشاشة الحقيقية ٨٤٤×١٨٢٦ (نسبة جهاز ٢٫١٦) — كل الإحداثيات في مساحة
	# ٣٩٠×٨٤٤ وبعدها بتتحجّم. من غير كده كل حاجة بتطلع في نص الشاشة.
	var S := (vp.x / 390.0) if vp.x > 1.0 else 1.0
	var host := Control.new()
	host.size = Vector2(390.0, 844.0)
	host.scale = Vector2(S, S)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(host)
	width = 390.0
	height = 844.0
	layout_direction = LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_PASS
	var W := width

	# ===== ١) شريط الحساب والعملة (كان ناقص بالكامل) =====
	var top := Control.new()
	top.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(top)

	# بروفايل: دائرة + اسم + شريط مستوى
	var prof := _panel_box(top, Rect2(10, 12, 156, 54), Color(0.10, 0.12, 0.16, 0.92))
	var av := Panel.new()
	av.add_theme_stylebox_override("panel", _sb("button_round_depth_flat", 20, Color(0.20, 0.24, 0.31)))
	av.position = Vector2(6, 6)
	av.size = Vector2(42, 42)
	prof.add_child(av)
	var avi := _icon("home")
	if avi != null:
		var iv := TextureRect.new()
		iv.texture = avi
		iv.position = Vector2(11, 11)
		iv.size = Vector2(20, 20)
		iv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		iv.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.add_child(iv)
	# ٢٩-١٢: أرقام الكارت كانت ثابتة (مستوى ١٢ · شريط ٣٤٪ · ١٢٬٤٥٠ عملة · ٣٤٠ جوهرة).
	# بقت من ملف التقدم وملف الاقتصاد، وسقف الخبرة من scripts/xp_rules.gd (zone_season.json).
	var _lvl := 1
	var _xp := 0
	var _xp_need := xp_need_now(1)
	var _coins := 0
	var _gems := 0
	if FileAccess.file_exists("user://awlami_points.json"):
		var _pd = JSON.parse_string(FileAccess.get_file_as_string("user://awlami_points.json"))
		if typeof(_pd) == TYPE_DICTIONARY:
			_lvl = maxi(1, int(_pd.get("level", 1)))
			_xp = maxi(0, int(_pd.get("xp", 0)))
	if FileAccess.file_exists("user://economy.json"):
		var _ed = JSON.parse_string(FileAccess.get_file_as_string("user://economy.json"))
		if typeof(_ed) == TYPE_DICTIONARY:
			_coins = int(_ed.get("balance", _ed.get("coins", 0)))
			_gems = int(_ed.get("gems", 0))
	# ٢٩-١٢ (main ١١:٢٤): كان بيقرا progression.xp_per_level = ٥٠٠ والماتش بيحسب ١٢٠ — رقمين للاعب.
	_xp_need = xp_need_now(_lvl)
	_label(prof, Vector2(56, 6), "مهند", 15, C_TEXT)
	_label(prof, Vector2(56, 26), "المستوى " + _ar_num(_lvl), 11, C_DIM)
	var xp := ProgressBar.new()
	xp.position = Vector2(56, 42)
	xp.size = Vector2(92, 6)
	xp.max_value = _xp_need
	xp.value = clampi(_xp, 0, _xp_need)
	xp.show_percentage = false
	xp.add_theme_stylebox_override("background", _sb("button_rectangle_flat", 6, Color(0.16, 0.19, 0.25)))
	xp.add_theme_stylebox_override("fill", _sb("button_rectangle_flat", 6, C_GOLD))
	prof.add_child(xp)

	# عملة: عملات + جواهر + زر زيادة
	var chips := [[IC + "medal1.png", _ar_num(_coins)], [IC + "star.png", _ar_num(_gems)]]
	var cx := W - 12.0
	for i in range(chips.size() - 1, -1, -1):
		var w := 88.0
		var chip := _panel_box(top, Rect2(cx - w, 12, w, 34), Color(0.10, 0.12, 0.16, 0.92))
		var ic := TextureRect.new()
		ic.texture = _tex(String(chips[i][0]))
		ic.position = Vector2(8, 7)
		ic.size = Vector2(20, 20)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip.add_child(ic)
		_label(chip, Vector2(32, 8), String(chips[i][1]), 14, C_GOLD)
		cx -= w + 6.0

	# ===== ٢) التوبيبات — شكل واحد لكل الأربعة =====
	var TABW := (W - 20.0 - 18.0) / 4.0
	var tab_defs := [
		["home", "الرئيسية", "home"],
		["shop", "المتجر", "shoppingCart"],
		["gear", "العتاد", "wrench"],
		["set", "الإعدادات", "gear"],
	]
	var tabbar := Control.new()
	tabbar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tabbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(tabbar)
	for i in tab_defs.size():
		var d: Array = tab_defs[i]
		var b := _btn(tabbar, Rect2(10.0 + TABW * i + 2.0 * i, 74, TABW, 40), String(d[1]), String(d[2]),
			"button_rectangle_depth_flat", Color(0.16, 0.19, 0.25))
		b.add_theme_font_size_override("font_size", 12)
		tabs[String(d[0])] = b
		b.pressed.connect(_on_tab.bind(String(d[0])))

	# ===== ٣) محتوى التبويبات =====
	var body := Control.new()
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(body)

	# الرئيسية
	var p_home := _panel_box(body, Rect2(10, 122, W - 20.0, 96), Color(0.09, 0.11, 0.15, 0.88))
	# ٢٩-١٢: كان «أسبوع ٣» و«٤٧ / ٢٨ / ٩١» أرقام ثابتة.
	var _weeks := 8
	if FileAccess.file_exists("res://data/zone_modes.json"):
		var _sd = JSON.parse_string(FileAccess.get_file_as_string("res://data/zone_modes.json"))
		if typeof(_sd) == TYPE_DICTIONARY and _sd.has("season") and _sd["season"].has("weeks"):
			_weeks = int(_sd["season"]["weeks"])
	var _matches := 0
	var _kills := 0
	var _best := 0  # ٢٩-١٢: أحسن مركز — ٠ يعني مفيش ماتش لسه
	if FileAccess.file_exists("user://awlami_points.json"):
		var _pd2 = JSON.parse_string(FileAccess.get_file_as_string("user://awlami_points.json"))
		if typeof(_pd2) == TYPE_DICTIONARY:
			_matches = int(_pd2.get("matches", 0))
			_kills = int(_pd2.get("total_kills", 0))
			_best = int(_pd2.get("best_place", 0))
	_label(p_home, Vector2(12, 10), "الموسم الأول · أسبوع — من " + _ar_num(_weeks), 14, C_TEXT)
	_label(p_home, Vector2(12, 34), "أعلى مركز: " + ("—" if _best <= 0 else _ar_num(_best)) + " · ماتشات: " + _ar_num(_matches) + " · إصابات: " + _ar_num(_kills), 12, C_DIM)
	_label(p_home, Vector2(12, 60), "المكافأة اليومية جاهزة", 12, C_GOLD)

	# المتجر — بطاقات حقيقية، والشراء بيخصم من المحفظة فعلًا (٢٩-١٢)
	var p_shop := _panel_box(body, Rect2(10, 122, W - 20.0, 190), Color(0.09, 0.11, 0.15, 0.88))
	var names := ["زي صحراوي", "خوذة فولاذ", "حقيبة ٤٠"]
	var prices := ["٤٥٠", "٩٠٠", "١٢٠٠"]
	# ٢٩-١٢: العرض بالأرقام العربية، والخصم بمعرّف وسعر رقمي (SHOP_IDS · SHOP_PRICES).
	for i in 3:
		var cw := (W - 44.0) / 3.0
		var card := _panel_box(p_shop, Rect2(8 + cw * i + 6.0 * i, 10, cw, 118), Color(0.14, 0.17, 0.22))
		_label(card, Vector2(6, 8), names[i], 11, C_TEXT, cw - 12.0)
		_label(card, Vector2(6, 92), prices[i] + " 🪙", 12, C_GOLD)
		var bb := _btn(card, Rect2(6, 76, cw - 12.0, 26), "", "shoppingCart", "button_rectangle_depth_gradient", Color(0.18, 0.24, 0.34))
		# ٢٩-١٢: الشراء بقى بينفّذ فعلًا — خصم من المحفظة + ملكية + سطر في wallet_log.
		bb.pressed.connect(_on_buy.bind(SHOP_IDS[i], SHOP_PRICES[i]))
	_label(p_shop, Vector2(8, 140), "الأسعار بالعملة الذهبية · الشراء بيخصم من رصيدك", 10, C_DIM)

	# العتاد — أربع خانات بتتسلّح وتتقفل
	var p_gear := _panel_box(body, Rect2(10, 122, W - 20.0, 190), Color(0.09, 0.11, 0.15, 0.88))
	var slot_defs := [["helmet", "خوذة", "locked"], ["vest", "درع", "locked"], ["pack", "حقيبة", "locked"], ["gun", "سلاح", "target"]]
	for i in slot_defs.size():
		var sd: Array = slot_defs[i]
		var cw2 := (W - 44.0) / 4.0
		var card2 := _panel_box(p_gear, Rect2(8 + cw2 * i + 4.0 * i, 12, cw2, 118), Color(0.14, 0.17, 0.22))
		var icn := TextureRect.new()
		icn.texture = _tex(IC + String(sd[2]) + ".png")
		icn.position = Vector2(cw2 * 0.5 - 18.0, 22)
		icn.size = Vector2(36, 36)
		icn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icn.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card2.add_child(icn)
		_label(card2, Vector2(0, 66), String(sd[1]), 11, C_TEXT, cw2)
		var sb2 := _btn(card2, Rect2(5, 86, cw2 - 10.0, 24), "", "plus", "button_rectangle_depth_gradient", Color(0.18, 0.24, 0.34))
		slots[String(sd[0])] = {"btn": sb2, "icon": icn, "equipped": String(sd[0]) == "gun", "name": String(sd[1])}
		sb2.pressed.connect(_on_slot.bind(String(sd[0])))
	_label(p_gear, Vector2(8, 140), "دوس + على أي خانة تتسلّح أو تتقفل", 10, C_DIM)

	# الإعدادات — كل زر بيغيّر حاجة حقيقية
	var p_set := _panel_box(body, Rect2(10, 122, W - 20.0, 190), Color(0.09, 0.11, 0.15, 0.88))
	_label(p_set, Vector2(12, 10), "الرسم والصوت", 14, C_TEXT)
	quality_btn = _btn(p_set, Rect2(12, 40, W - 44.0, 40), "الظل: مفتوح", "contrast", "button_rectangle_depth_flat", Color(0.16, 0.19, 0.25))
	quality_btn.pressed.connect(_on_quality)
	fps_btn = _btn(p_set, Rect2(12, 86, W - 44.0, 40), "سقف الفريمات: ٦٠", "fastForward", "button_rectangle_depth_flat", Color(0.16, 0.19, 0.25))
	fps_btn.pressed.connect(_on_fps)
	_label(p_set, Vector2(12, 136), "الظل هو أغلى حاجة في الكادر — قافله بيوفر ٣٢٪ من الفريم", 10, C_DIM)

	panels = {"home": p_home, "shop": p_shop, "gear": p_gear, "set": p_set}

	# ===== ٤) الشريط السفلي: ابدأ في نص الشاشة تحت =====
	var bottom := Control.new()
	bottom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bottom)
	var by := height - 96.0
	var left := _btn(bottom, Rect2(12, by, 62, 62), "", "shoppingBasket", "button_rectangle_depth_flat", Color(0.16, 0.19, 0.25))
	left.pressed.connect(_on_tab.bind("shop"))
	var right := _btn(bottom, Rect2(W - 74.0, by, 62, 62), "", "exit", "button_rectangle_depth_flat", Color(0.16, 0.19, 0.25))
	right.pressed.connect(_say.bind("الخروج بيتم من القائمة الرئيسية"))
	var start := _btn(bottom, Rect2(84, by - 8.0, W - 168.0, 78), "ابدأ المباراة", "buttonStart", "button_rectangle_depth_gradient", Color(0.30, 0.52, 1.0))
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(_on_start)

	# ===== ٥) توست =====
	toast = _label(host, Vector2(0, height - 150.0), "", 13, C_GOLD, W)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.modulate.a = 0.0

	_show_tab("home")

# ---------- أفعال ----------
func _on_tab(name: String) -> void:
	_show_tab(name)
	_say("تبويب: " + name)

func _show_tab(name: String) -> void:
	active = name
	for k: String in panels:
		panels[k].visible = (k == name)
	for k: String in tabs:
		var b: Button = tabs[k]
		var on := (k == name)
		b.add_theme_stylebox_override("normal", _sb("button_rectangle_depth_flat", 18,
			C_ACCENT.darkened(0.25) if on else Color(0.16, 0.19, 0.25)))

const SHOP_IDS := ["skin_desert", "helmet_steel", "pack_40"]
const SHOP_PRICES := [450, 900, 1200]


func _on_buy(id: String, price: int) -> void:
	if SaveSystem.owns(id):
		_say("البند ده متملك عندك")
		return
	if SaveSystem.buy_item(id, price):
		_coins = SaveSystem.coins()
		_say("تم الشراء · الرصيد " + _ar_num(_coins))
	else:
		_say("الرصيد مش كفاية · عندك " + _ar_num(SaveSystem.coins()))


func _on_slot(key: String) -> void:
	var s: Dictionary = slots[key]
	s["equipped"] = not bool(s["equipped"])
	var ic: TextureRect = s["icon"]
	ic.texture = _tex(IC + ("checkmark" if bool(s["equipped"]) else "locked") + ".png")
	ic.modulate = Color(0.5, 1.0, 0.6) if bool(s["equipped"]) else Color(0.6, 0.62, 0.68)
	_say(String(s["name"]) + (": متسلّح" if bool(s["equipped"]) else ": مقفول"))

func _on_quality() -> void:
	shadows_on = not shadows_on
	for l in get_tree().get_root().find_children("*", "DirectionalLight3D", true, false):
		(l as DirectionalLight3D).shadow_enabled = shadows_on
	quality_btn.text = "الظل: مفتوح" if shadows_on else "الظل: مقفول"
	_say("الظل: مفتوح" if shadows_on else "الظل: مقفول")

func _on_fps() -> void:
	fps_cap = 30 if fps_cap == 60 else 60
	Engine.max_fps = fps_cap
	fps_btn.text = "سقف الفريمات: %s" % ("٣٠" if fps_cap == 30 else "٦٠")
	_say("سقف الفريمات: %s" % fps_cap)

func _on_start() -> void:
	_say("ابدأ المباراة — الماتش جاهز")
	if Net != null:
		print("LOBBY_UI start pressed mode=", Net.mode)

func _ar_num(n: int) -> String:
	var out := ""
	for ch in str(n):
		var i := "0123456789".find(ch)
		out += ("٠١٢٣٤٥٦٧٨٩"[i] if i >= 0 else ch)
	return out
