extends Node
# zone_packs.gd — تحميل حزم الأصول عند الطلب (base APK + packs).
#
# الفكرة: الـAPK الأساسي فيه المحرك + القائمة + الخريطة. الشخصيات والأسلحة والمركبات
# والمباني والمدينة بتنزل حزم .pck من السيرفر أول مرة يحتاجها اللاعب، وبتتخزن في
# user://packs/. أي حزمة ناقصة أو فاشلة = اللعبة تفتح عادي وتقول للاعب إيه الناقص.
# ممنوع كراش، وممنوع شاشة سودة.
#
# API:
#   await packs.load_manifest()                 # يقرا manifest.json من PACKS_BASE_URL
#   if await packs.ensure("characters"): ...    # ينزّل ويتحقق ويركّب، ويرجع true/false
#   packs.missing()                             # أسماء الحزم اللي مش موجودة
#
# الإشارات:
#   pack_progress(pack: String, pct: float)     # 0..100
#   pack_ready(pack: String)
#   pack_failed(pack: String, reason: String)
#   all_settled()                               # خلص كل اللي اتطلب

signal pack_progress(pack: String, pct: float)
signal pack_ready(pack: String)
signal pack_failed(pack: String, reason: String)
signal all_settled()

const PACKS_BASE_URL := "https://github.com/Honda27/awlami-zone/releases/download/packs/"
const PACKS_DIR := "user://packs/"
const MANIFEST_FILE := "manifest.json"
const MAX_RETRIES := 3
const CHUNK_TIMEOUT := 30.0

var manifest: Dictionary = {}          # name -> {file, size, sha256}
var _manifest_loaded := false
var _installed: Dictionary = {}        # name -> true بعد التحقق
var _queue: Array[String] = []
var _busy := false
var _http: HTTPRequest
var _current := ""
var _current_size := 0
var _retries := 0
var _resume_from := 0
var _progress_ui: CanvasLayer
var _bar: ProgressBar
var _label: Label


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(PACKS_DIR)
	_http = HTTPRequest.new()
	_http.timeout = CHUNK_TIMEOUT
	_http.use_threads = true
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	# ٢-١-٢٠٢٧ (main): اللودر بقى autoload (ZonePacks) — بيقرا المانيفست بدري عشان أي مشهد
	# يلاقي الحزم. السطر ده هو اللي بيثبت في اللوج إن الـautoload اشتغل.
	print("PACKS autoload ready base=", PACKS_BASE_URL)
	load_manifest()


# ---------------------------------------------------------------- manifest

func load_manifest(url: String = "") -> bool:
	var target := (url if url != "" else PACKS_BASE_URL + MANIFEST_FILE)
	if target.begins_with("res://") or target.begins_with("user://"):
		return _read_manifest_file(target)
	var err := _http.request(target)
	if err != OK:
		push_warning("ZONE_PACKS manifest request failed: %d" % err)
		return _read_cached_manifest()
	_settling = "manifest"
	var res: Array = await _http.request_completed
	var code: int = res[1]
	if code != 200:
		push_warning("ZONE_PACKS manifest http=%d" % code)
		return _read_cached_manifest()
	var body: PackedByteArray = res[3]
	var text := body.get_string_from_utf8()
	# 2026-12-30: العنوان الغلط كان بيرجع 200 بجسم HTML (صفحة اللعبة) فالفحص القديم
	# كان بيفشل في صمت ويرجع لملف مخزّن مش موجود = مفيش موديلات خالص. الفحص بقى صريح.
	var head := text.strip_edges().substr(0, 1)
	if head == "<":
		push_warning("ZONE_PACKS manifest: العنوان رجّع HTML مش JSON — PACKS_BASE_URL غلط (%s)" % target)
		return _read_cached_manifest()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("ZONE_PACKS manifest is not valid json")
		return _read_cached_manifest()
	manifest = parsed.get("packs", parsed)
	_manifest_loaded = true
	# نخزّن نسخة محلية عشان الفتح الجاي يشتغل بدون نت
	var f := FileAccess.open(PACKS_DIR + MANIFEST_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"packs": manifest}))
		f.close()
	print("ZONE_PACKS manifest packs=%d" % manifest.size())
	return true


func _read_cached_manifest() -> bool:
	return _read_manifest_file(PACKS_DIR + MANIFEST_FILE)


func _read_manifest_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	manifest = parsed.get("packs", parsed)
	_manifest_loaded = true
	print("ZONE_PACKS manifest(cached) packs=%d" % manifest.size())
	return true


# ---------------------------------------------------------------- state

func is_installed(pack: String) -> bool:
	if _installed.get(pack, false):
		return true
	var info: Dictionary = manifest.get(pack, {})
	var file := _pack_path(pack, info)
	if not FileAccess.file_exists(file):
		return false
	if info.has("sha256") and not _sha_ok(file, String(info["sha256"])):
		return false
	_installed[pack] = true
	return true


func missing() -> Array[String]:
	var out: Array[String] = []
	for pack in manifest.keys():
		if not is_installed(String(pack)):
			out.append(String(pack))
	return out


func _pack_path(pack: String, info: Dictionary) -> String:
	var fname := String(info.get("file", pack + ".pck"))
	return PACKS_DIR + fname


# ---------------------------------------------------------------- download

## يضمن وجود الحزمة: يتحقق، ينزّل لو ناقصة، يركّبها. يرجع true لو جاهزة.
func ensure(pack: String) -> bool:
	if is_installed(pack):
		_mount(pack)
		return true
	if not manifest.has(pack):
		pack_failed.emit(pack, "not_in_manifest")
		return false
	_queue.append(pack)
	_drain()
	while _busy or not _queue.is_empty():
		await get_tree().process_frame
	return is_installed(pack)


func ensure_all(packs: Array) -> void:
	for p in packs:
		var name := String(p)
		if not is_installed(name):
			_queue.append(name)
	_drain()


func _drain() -> void:
	if _busy or _queue.is_empty():
		if not _busy and _queue.is_empty():
			all_settled.emit()
		return
	_busy = true
	_current = _queue.pop_front()
	_retries = 0
	_start_download()


func _start_download() -> void:
	var info: Dictionary = manifest.get(_current, {})
	var file := _pack_path(_current, info)
	_resume_from = 0
	if FileAccess.file_exists(file):
		_resume_from = (FileAccess.open(file, FileAccess.READ)).get_length()
	_show_progress_ui(_current)
	_progress(0.0)
	var url := String(info.get("url", PACKS_BASE_URL + String(info.get("file", _current + ".pck"))))
	print("ZONE_PACKS get %s resume=%d" % [_current, _resume_from])
	# 27-12: نتيجة request() مكانتش بتتقري. لو النداء ما اشتغلش (ERR_BUSY/ERR_UNCONFIGURED)
	# مفيش request_completed بييجي، فـ_busy بيفضل true وensure() بتلف على process_frame للأبد.
	var err := OK
	if _resume_from > 0:
		err = _http.request(url, PackedStringArray(["Range: bytes=%d-" % _resume_from]))
	else:
		err = _http.request(url)
	if err != OK:
		_retry_or_fail("request err=%d" % err)
		return


var _settling := ""


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _settling == "manifest":
		_settling = ""
		return
	if _current == "":
		return
	var info: Dictionary = manifest.get(_current, {})
	var file := _pack_path(_current, info)
	var total := int(info.get("size", 0))
	# 206 = استكمال من مكانه، 200 = من الأول
	if result != HTTPRequest.RESULT_SUCCESS or (code != 200 and code != 206):
		_retry_or_fail("http=%d result=%d" % [code, result])
		return
	var f: FileAccess
	if code == 206 and _resume_from > 0:
		f = FileAccess.open(file, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(file, FileAccess.WRITE)
		_resume_from = 0
	if f == null:
		_retry_or_fail("cannot open %s" % file)
		return
	f.store_buffer(body)
	var got := f.get_length()
	f.close()
	if total > 0:
		_progress(clampf(float(got) / float(total) * 100.0, 0.0, 100.0))
	if total > 0 and got < total:
		# ناقص — نكمل من الآخر
		_resume_from = got
		_http.request(String(info.get("url", PACKS_BASE_URL + String(info.get("file", _current + ".pck")))), PackedStringArray(["Range: bytes=%d-" % got]))
		return
	if info.has("sha256") and not _sha_ok(file, String(info["sha256"])):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		_retry_or_fail("sha256 mismatch")
		return
	_installed[_current] = true
	_mount(_current)
	_progress(100.0)
	pack_ready.emit(_current)
	_hide_progress_ui()
	_current = ""
	_busy = false
	_drain()


func _retry_or_fail(reason: String) -> void:
	_retries += 1
	if _retries <= MAX_RETRIES:
		print("ZONE_PACKS retry %d/%d %s (%s)" % [_retries, MAX_RETRIES, _current, reason])
		await get_tree().create_timer(1.5 * _retries).timeout
		_start_download()
		return
	print("ZONE_PACKS failed %s: %s" % [_current, reason])
	pack_failed.emit(_current, reason)
	_hide_progress_ui()
	_current = ""
	_busy = false
	_drain()


func _mount(pack: String) -> void:
	var info: Dictionary = manifest.get(pack, {})
	var file := _pack_path(pack, info)
	if not FileAccess.file_exists(file):
		return
	var ok := ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(file), true)
	print("ZONE_PACKS mounted %s ok=%s" % [pack, ok])


# ---------------------------------------------------------------- hashing

func _sha_ok(path: String, expected: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		ctx.update(f.get_buffer(1 << 16))
	f.close()
	var got := ctx.finish().hex_encode()
	if got != expected.to_lower():
		print("ZONE_PACKS sha mismatch %s got=%s want=%s" % [path, got, expected])
		return false
	return true


# ---------------------------------------------------------------- progress UI

func _show_progress_ui(pack: String) -> void:
	if _progress_ui != null and is_instance_valid(_progress_ui):
		_progress_ui.visible = true
		_label.text = "بيتحمّل %s" % pack
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(0, -120)
	box.custom_minimum_size = Vector2(420, 64)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(box)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.text = "بيتحمّل %s" % pack
	box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.min_value = 0
	_bar.max_value = 100
	_bar.value = 0
	_bar.show_percentage = true
	_bar.custom_minimum_size = Vector2(420, 18)
	box.add_child(_bar)
	_progress_ui = layer


func _hide_progress_ui() -> void:
	if _progress_ui != null and is_instance_valid(_progress_ui):
		_progress_ui.visible = false


func _progress(pct: float) -> void:
	if _bar != null and is_instance_valid(_bar):
		_bar.value = pct
	pack_progress.emit(_current, pct)


# ---------------------------------------------------------------- boot helper

## تُنادى من main.gd عند الإقلاع: تحمّل المانيفست وتضمن الحزم الأساسية بس.
## أي فشل بيتحوّل لرسالة على الشاشة، واللعبة تكمل.
# ٢-١-٢٠٢٧ (main): حزمة `characters` الواحدة (١,٠٩٨,٦٤٥,٨٧٢ بايت) كانت أكبر من الـAPK،
# فاتقسمت تلات حزم متساوية بالقيس الخام: char-a · char-b · char-c (gate/pack_cover.py وpack_files.py
# بيقروا الأسماء من export_presets.cfg، والمانيفست بيطلع من /tmp/packs/*.pck).
func boot(required: Array = ["char-a", "char-b", "char-c"]) -> void:
	if not _manifest_loaded:
		await load_manifest()
	if manifest.is_empty():
		print("ZONE_PACKS no manifest — running with base only")
		all_settled.emit()
		return
	for p in required:
		await ensure(String(p))
	var miss := missing()
	if not miss.is_empty():
		print("ZONE_PACKS missing after boot: ", miss)
	all_settled.emit()


func status_line() -> String:
	if manifest.is_empty():
		return ""
	var miss := missing()
	if miss.is_empty():
		return ""
	return "حزم ناقصة: " + ", ".join(miss)
