extends Control
## شاشة تحميل. كل الأرقام والنصوص في data/loading.json.
## مفيش رقم في الكود، ومفيش وقت حقيقي جوه الموديول: الوقت بيتبعت من برّه عشان يتقاس.

const DATA_PATH := "res://data/loading.json"

var data: Dictionary = {}
var progress := 0.0
var stage := ""
var started_ms := 0
var finished := false
var tip_index := 0
var last_remaining_ms := 0

var _bar: ProgressBar
var _stage_label: Label
var _tip_label: Label
var _pct_label: Label
var _title: Label
var _bg: ColorRect

func load_data(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("LOADING data missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())

func stages() -> Array:
	return data.get("stages", [])

func min_display_ms() -> int:
	return int(data.get("min_display_ms", 0))

func fade_ms() -> int:
	return int(data.get("fade_ms", 0))

func _ui() -> Dictionary:
	return data.get("ui", {})

func _box(c: Array) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(c[0], c[1], c[2], c[3])
	return sb

func _build_ui() -> void:
	if _bg != null:
		return
	var u := _ui()
	# الجذر لازم ياخد مقاس الشاشة، وإلا كل عنصر متثبت عليه بيطلع بعرض صفر
	if get_parent() is Control:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		position = Vector2.ZERO
		size = get_viewport_rect().size
	var vw := size.x

	_bg = ColorRect.new()
	_bg.color = Color(u["bg_color"][0], u["bg_color"][1], u["bg_color"][2], u["bg_color"][3])
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_title = Label.new()
	_title.text = String(data.get("title", ""))
	_title.add_theme_font_size_override("font_size", int(u["font_title"]))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = float(u["title_y"])
	_title.offset_bottom = float(u["title_y"]) + float(u["title_h"])
	add_child(_title)

	var bar_w := float(u["bar_w"])
	var bar_h := float(u["bar_h"])
	var bar_y := float(u["bar_y"])
	var bx := (vw - bar_w) * 0.5

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.position = Vector2(bx, bar_y)
	_bar.size = Vector2(bar_w, bar_h)
	_bar.add_theme_stylebox_override("background", _box(u["bar_bg"]))
	_bar.add_theme_stylebox_override("fill", _box(u["bar_fill"]))
	add_child(_bar)

	var row_y := bar_y + bar_h + float(u["label_gap"])
	var row_h := float(u["font_label"]) * 2.0

	_stage_label = Label.new()
	_stage_label.add_theme_font_size_override("font_size", int(u["font_label"]))
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_label.position = Vector2(bx, row_y)
	_stage_label.size = Vector2(bar_w, row_h)
	add_child(_stage_label)

	_pct_label = Label.new()
	_pct_label.add_theme_font_size_override("font_size", int(u["font_label"]))
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_pct_label.position = Vector2(bx + bar_w + float(u["pct_gap"]), row_y)
	_pct_label.size = Vector2(float(u["pct_w"]), row_h)
	add_child(_pct_label)

	_tip_label = Label.new()
	_tip_label.add_theme_font_size_override("font_size", int(u["font_tip"]))
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.position = Vector2(0.0, float(u["tip_y"]))
	_tip_label.size = Vector2(vw, row_h)
	_tip_label.modulate = Color(1, 1, 1, float(u["tip_alpha"]))
	add_child(_tip_label)

func start(now_ms: int = 0) -> void:
	if data.is_empty():
		load_data()
	_build_ui()
	started_ms = now_ms
	finished = false
	progress = 0.0
	_bar.value = 0.0
	tip_index = 0
	var list := stages()
	stage = String(list[0]["id"]) if list.size() > 0 else ""
	_refresh()
	print("LOADING start stages=%d min_ms=%d" % [list.size(), min_display_ms()])

func _refresh() -> void:
	if _bar != null:
		_bar.value = progress
	if _pct_label != null:
		_pct_label.text = "%d%%" % int(round(progress * 100.0))
	if _stage_label != null:
		_stage_label.text = _stage_text(stage)
	if _tip_label != null:
		var tips: Array = data.get("tips", [])
		_tip_label.text = String(tips[tip_index % tips.size()]) if tips.size() > 0 else ""

func _stage_text(id: String) -> String:
	for s in stages():
		if String(s["id"]) == id:
			return String(s["label"])
	return id

func set_stage(id: String, now_ms: int = 0) -> bool:
	if _stage_text(id) == id:
		print("LOADING stage_unknown id=%s" % id)
		return false
	stage = id
	_refresh()
	print("LOADING stage=%s label=%s pct=%d" % [id, _stage_text(id), int(round(progress * 100.0))])
	return true

func set_progress(p: float, now_ms: int = 0) -> float:
	var target := clampf(p, 0.0, 1.0)
	if target > progress:
		var smoothing := float(data.get("smoothing", 0.0))
		progress = progress + (target - progress) * (1.0 - smoothing) if smoothing > 0.0 and smoothing < 1.0 else target
		if progress > target:
			progress = target
	_refresh()
	print("LOADING progress pct=%d" % int(round(progress * 100.0)))
	return progress

func next_tip() -> String:
	var tips: Array = data.get("tips", [])
	if tips.is_empty():
		return ""
	tip_index = (tip_index + 1) % tips.size()
	_refresh()
	print("LOADING tip index=%d text=%s" % [tip_index, String(tips[tip_index])])
	return String(tips[tip_index])

func can_finish(now_ms: int) -> bool:
	var elapsed := now_ms - started_ms
	last_remaining_ms = maxi(min_display_ms() - elapsed, 0)
	return last_remaining_ms == 0

func finish(now_ms: int) -> bool:
	if not can_finish(now_ms):
		print("LOADING wait remaining_ms=%d" % last_remaining_ms)
		return false
	progress = 1.0
	_refresh()
	finished = true
	print("LOADING done elapsed_ms=%d min_ms=%d" % [now_ms - started_ms, min_display_ms()])
	return true

func fade_out() -> void:
	if not finished:
		print("LOADING fade_refused reason=not_finished")
		return
	print("LOADING fade ms=%d" % fade_ms())
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, float(fade_ms()) / 1000.0)
	tw.finished.connect(func() -> void: print("LOADING faded"))
