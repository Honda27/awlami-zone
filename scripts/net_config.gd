extends Node
# 22-12: عنوان السيرفر بيتغير تلقائيًا — بنقراه من ملف على النت، وبنحفظ آخر عنوان عند العميل
# ممنوع العنوان يكون مكتوب في الكود.

const ENDPOINT := "https://awlami-watch.elberens54.workers.dev/games/net.json"
# ٢-١-٢٧: الافتراضيات المحلية جوه الـAPK. السيرفر تحديث اختياري، مش شرط للعب.
const LOCAL := "res://data/net_defaults.json"
const CACHE := "user://net_last.json"
const RETRY_SECONDS := 8.0
# ٢-١-٢٧: كان ٨ محاولات × ٨ ثواني على مسار الفتح = ~دقيقة كاملة من طلبات فاشلة (٤٢٩).
const MAX_TRIES := 2
const GameClock = preload("res://scripts/game_clock.gd")

var url := ""
var updated_at := ""
var from := ""
var state := "idle"   # idle / loading / ready / cached / local / failed
var tries := 0
var _http: HTTPRequest
var _retry_t := 0.0
var _retry_until_ms := 0
var _active := false

signal resolved


func _ready() -> void:
	load_local()
	load_cache()
	_http = HTTPRequest.new()
	_http.timeout = 2.5
	add_child(_http)
	_http.request_completed.connect(_on_done)


func load_local() -> bool:
	# الافتراضيات اللي جوه الـAPK — بتتحمّل قبل أي شبكة، والكاش بيكسبها لو موجود.
	var f := FileAccess.open(LOCAL, FileAccess.READ)
	if f == null:
		print("NETCFG no_local path=", LOCAL)
		return false
	var txt := f.get_as_text()
	f.close()
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	var u := str((d as Dictionary).get("url", "")).strip_edges()
	if u != "" and url == "":
		url = u
		updated_at = str((d as Dictionary).get("updated_at", ""))
		from = "apk"
	state = "local"
	print("NETCFG local url=", url, " enet_port=", (d as Dictionary).get("enet_port", "-"))
	return true


func load_cache() -> bool:
	var f := FileAccess.open(CACHE, FileAccess.READ)
	if f == null:
		return false
	if f.get_length() <= 0:
		print("FILE_OPEN_FAIL path=", CACHE, " where=net_config.load_cache")
		f.close()
		return false
	var txt := f.get_as_text()
	f.close()
	var d = JSON.parse_string(txt)
	if typeof(d) == TYPE_DICTIONARY and str(d.get("url", "")) != "":
		url = str(d["url"])
		updated_at = str(d.get("updated_at", ""))
		from = str(d.get("from", ""))
		state = "cached"
		print("NETCFG cache url=", url, " updated_at=", updated_at)
		return true
	return false


func save_cache() -> void:
	var f := FileAccess.open(CACHE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"url": url, "updated_at": updated_at, "from": from}))
	f.close()
	print("NETCFG saved url=", url)


func refresh(endpoint: String = "") -> void:
	if _http == null:
		return
	_active = true
	state = "loading"
	var ep: String = endpoint if endpoint != "" else ENDPOINT
	var err := _http.request(ep)
	print("NETCFG request endpoint=", ep, " err=", err)
	if err != OK:
		_active = false
		_fail()


func _on_done(result: int, code: int, _headers, body: PackedByteArray) -> void:
	_active = false
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var d = JSON.parse_string(body.get_string_from_utf8())
		if typeof(d) == TYPE_DICTIONARY and str(d.get("url", "")).strip_edges() != "":
			var new_url := str(d["url"]).strip_edges()
			var changed := new_url != url
			url = new_url
			updated_at = str(d.get("updated_at", ""))
			from = str(d.get("from", ""))
			state = "ready"
			save_cache()
			print("NETCFG ok url=", url, " changed=", changed, " from=", from)
			resolved.emit()
			return
	print("NETCFG bad result=", result, " code=", code)
	_fail()


func _fail() -> void:
	tries += 1
	if url != "":
		state = "cached"
		print("NETCFG fallback cache url=", url, " tries=", tries)
	else:
		# ٢-١-٢٧: مفيش عنوان من الشبكة ≠ لعبة واقفة. الحالة «محلي» واللعب الفردي ماشي.
		state = "local"
		print("NETCFG no_url tries=", tries, " state=local")
	if tries < MAX_TRIES:
		_retry_t = RETRY_SECONDS
		# 27-12: إعادة المحاولة بعد ٨ ثواني حقيقية (كانت بزمن المحاكاة).
		_retry_until_ms = GameClock.until(RETRY_SECONDS)
		set_process(true)


func _process(_delta: float) -> void:
	if _retry_t <= 0.0 or _active:
		set_process(false)
		return
	_retry_t = GameClock.remaining_s(_retry_until_ms)
	if _retry_t <= 0.0:
		set_process(false)
		refresh()


func server_url() -> String:
	return url
