extends Node
# ===== بند ١ (قايمة هوندا): Nakama — حساب ودخول وترتيب =====
# قواعد ثابتة:
#  • مفيش أي حاجة توقف اللعبة لو السيرفر مش رادّ — كل نداء ليه timeout وحالة offline.
#  • معرّف الجهاز يتولّد مرة ويتحفظ في user://nakama.json (مع التوكن وrefresh_token).
#  • التوكن المنتهي بيتجدد من /v2/account/session/refresh.

# ١-١-٢٧ (main): السيرفر بيخدم HTTP عادي على 30957 (TLS عليه = WRONG_VERSION_NUMBER)،
# و443 شهادة Cloudflare Origin مش موثوقة و/nakama بيرجّع 404. فالعنوان المباشر
# بـhttps كان بيموّت كل نداء في الـhandshake.
# الحل: Worker اسمه awlami-nakama على workers.dev بيدي TLS بشهادة Let's Encrypt
# ويوصّل لنفس السيرفر (HTTP للـorigin من جوه Cloudflare).
# الأصل المباشر (بدون TLS) محفوظ هنا للمرجع فقط: http://nl-ams04.altare.global:30957/nakama
const BASE := "https://awlami-nakama.elberens54.workers.dev/nakama"
const SAVE := "user://nakama.json"
const TIMEOUT_S := 6.0
# 23-12 (مقاس): السيرفر بيرفض أي نداء من غير مفتاح الخادم — `401 Server key required`.
# مفتاح Nakama الافتراضي `defaultkey` بيرجّع ٢٠٠ وتوكن حقيقي.
const SERVER_KEY := "defaultkey"

var device_id := ""
var token := ""
var refresh := ""
var user_id := ""
var username := ""
var level := 1
var online := false
var last_status := 0
var _http: HTTPRequest = null
var _queue: Array = []


func _ready() -> void:
	_load()
	if device_id == "":
		device_id = _gen_id()
		_save()
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_S
	add_child(_http)
	_http.request_completed.connect(_on_done)
	# ٢٩-١٢: اللي راجع من السيرفر بيتدمج في المحفظة المحلية (الأحدث يفوز، والملكيات بتتجمع).
	if not progress_loaded.is_connected(_on_progress_loaded):
		progress_loaded.connect(_on_progress_loaded)


func _on_progress_loaded(state: Dictionary) -> void:
	SaveSystem.apply_cloud(state)


func _uid_from_jwt(tok: String) -> String:
	var parts := tok.split(".")
	if parts.size() < 2:
		return ""
	var b := parts[1].replace("-", "+").replace("_", "/")
	while b.length() % 4 != 0:
		b += "="
	var raw := Marshalls.base64_to_utf8(b)
	var d = JSON.parse_string(raw)
	if d is Dictionary:
		return str(d.get("uid", ""))
	return ""


func _gen_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := ""
	for i in 24:
		s += "0123456789abcdef"[rng.randi_range(0, 15)]
	return s


func _load() -> void:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary:
		device_id = str(d.get("device_id", ""))
		token = str(d.get("token", ""))
		refresh = str(d.get("refresh", ""))
		user_id = str(d.get("user_id", ""))
		username = str(d.get("username", ""))


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"device_id": device_id, "token": token, "refresh": refresh,
		"user_id": user_id, "username": username}))
	f.close()


# ١) دخول بمعرّف جهاز ثابت
# 28-12 (main): على الويب الصفحة https والـBASE على http ⇒ المتصفح بيرفض الطلب
# (mixed content) وكان بيطلع REQFAIL في الكونسول. بنسكت المحاولة وبنلعب أوفلاين.
static func usable() -> bool:
	if OS.has_feature("web") and BASE.begins_with("http://"):
		return false
	return true


func login() -> void:
	if not usable():
		print("NAKAMA_SKIP reason=mixed_content base=", BASE)
		online = false
		return
	var body := JSON.stringify({"id": device_id, "create": true})
	_request("POST", "/v2/account/authenticate/device?create=true", body, "login")


# ٢) تجديد الجلسة
func refresh_session() -> void:
	if refresh == "":
		print("NAKAMA offline — مفيش refresh_token")
		return
	var body := JSON.stringify({"token": refresh})
	_request("POST", "/v2/account/session/refresh", body, "refresh")


# ٣) بيانات الحساب والاسم
func fetch_account() -> void:
	# 23-12 (مقاس): `/v2/users/me` بيرجّع ٤٠٤ على السيرفر ده — الحساب كله في `/v2/account`.
	_request("GET", "/v2/account", "", "account")


# ٤) الترتيب — إرسال نتيجة نهاية الماتش
func submit_score(leaderboard: String, score: int, sub: String = "") -> void:
	var body := JSON.stringify({"score": score, "subscore": 0, "metadata": sub})
	# 23-12 (main ٦:٣٤، مقاس بالسيرفر): المسار الصح `/v2/leaderboard/{id}` بجسم {"score":N}.
	# `/v2/leaderboard/{id}/score` بيرجّع ٤٠٤.
	_request("POST", "/v2/leaderboard/%s" % leaderboard, body, "score")


# ٥) التقدم على الحساب — Nakama storage (collection=progress · key=wallet)
# ٢٩-١٢: قبل كده التقدم كان محلي بس. دلوقتي بيتشحن للسيرفر وبيتسحب عند الدخول.
const PROGRESS_COLLECTION := "progress"
const PROGRESS_KEY := "wallet"

signal progress_loaded(state)


func push_progress(state: Dictionary) -> void:
	if token == "":
		print("NAKAMA push skipped reason=no_session")
		return
	var obj := {
		"collection": PROGRESS_COLLECTION,
		"key": PROGRESS_KEY,
		"value": JSON.stringify(state),
		"permission_read": 1,
		"permission_write": 1,
	}
	_request("PUT", "/v2/storage", JSON.stringify({"objects": [obj]}), "progress_push")


func pull_progress() -> void:
	if token == "":
		print("NAKAMA pull skipped reason=no_session")
		return
	_request("GET", "/v2/storage/%s/%s?user_id=%s" % [PROGRESS_COLLECTION, PROGRESS_KEY, user_id], "", "progress_pull")


# ٢٩-١٢: طابور نداءات — HTTPRequest بيتعامل مع طلب واحد في المرة.
# قبل كده login كان بينادي fetch_account + pull_progress في نفس اللحظة،
# فالطلب التاني كان بيرجع ERR_BUSY (44) والتقدم ماكانش بيتسحب أبدًا.
var _jobs: Array = []
var _busy := false
var _current_tag := ""


func _request(method: String, path: String, body: String, tag: String) -> void:
	if _http == null:
		return
	_jobs.append({"method": method, "path": path, "body": body, "tag": tag})
	if not _busy:
		_pump()


func _pump() -> void:
	if _busy:
		return
	if _jobs.is_empty():
		return
	var j: Dictionary = _jobs.pop_front()
	var tag := str(j["tag"])
	# 23-12 (مقاس): ناكاما بتفرّق بين نوعين من النداءات:
	#   الدخول/التجديد ⇒ `Authorization: Basic base64(serverkey:)`
	#   باقي النداءات ⇒ `Authorization: Bearer <session_token>`
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if tag == "login" or tag == "refresh":
		headers.append("Authorization: Basic " + Marshalls.utf8_to_base64(SERVER_KEY + ":"))
	elif token != "":
		headers.append("Authorization: Bearer " + token)
	var url := BASE + str(j["path"])
	var method := str(j["method"])
	var body := str(j["body"])
	var err := 0
	if method == "GET":
		err = _http.request(url, headers, HTTPClient.METHOD_GET)
	elif method == "PUT":
		err = _http.request(url, headers, HTTPClient.METHOD_PUT, body)
	else:
		err = _http.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		print("NAKAMA offline — request err=", err, " tag=", tag)
		_pump()
		return
	_busy = true
	_current_tag = tag


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var tag: String = _current_tag
	_current_tag = ""
	_busy = false
	last_status = code
	if result != HTTPRequest.RESULT_SUCCESS:
		# ١-١-٢٧ (main): السيرفر على 30957 بيخدم HTTP عادي، والعنوان في BASE بـhttps
		# ⇒ كل نداء بيموت في الـhandshake من غير ما حد يفهم ليه. بنقول السبب بالاسم
		# (المقيس: TLS على 30957 = WRONG_VERSION_NUMBER، وعلى 443 شهادة Cloudflare
		# Origin لـ*.altare.global و/نكاما/ بيرجّع 404 — يعني مفيش TLS عام للـAPI).
		if result == HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			print("NAKAMA_TLS_MISMATCH base=", BASE, " tag=", tag,
				" — المنفذ بيخدم HTTP مش HTTPS؛ اللعب محلي لحد ما يبقى فيه endpoint TLS")
		else:
			print("NAKAMA offline — result=", result, " tag=", tag)
		online = false
		_pump()
		return
	var txt := body.get_string_from_utf8()
	if code >= 200 and code < 300:
		online = true
		var d = JSON.parse_string(txt)
		if d is Dictionary:
			if tag == "login" or tag == "refresh":
				token = str(d.get("token", token))
				refresh = str(d.get("refresh_token", refresh))
				# 23-12 (main ٦:٢٩): الـid من التوكن نفسه (JWT → payload → uid)
				# بدل نداء زيادة أو مسار مش موجود.
				user_id = _uid_from_jwt(token)
				_save()
				print("NAKAMA login ok code=", code, " user=", user_id, " token_len=", token.length())
				fetch_account()
				pull_progress()
			elif tag == "account":
				var u = d.get("user", d)
				if u is Dictionary:
					username = str(u.get("username", username))
					print("NAKAMA me user=", username, " id=", user_id)
			elif tag == "score":
				print("NAKAMA score ok code=", code)
			elif tag == "progress_push":
				print("NAKAMA progress_push ok code=", code)
			elif tag == "progress_pull":
				var objs = d.get("objects", [])
				if typeof(objs) == TYPE_ARRAY and (objs as Array).size() > 0:
					var v = (objs[0] as Dictionary).get("value", "")
					var st = JSON.parse_string(str(v))
					if typeof(st) == TYPE_DICTIONARY:
						print("NAKAMA progress_pull ok keys=", (st as Dictionary).size())
						progress_loaded.emit(st)
					else:
						print("NAKAMA progress_pull bad_value")
				else:
					print("NAKAMA progress_pull empty")
		else:
			print("NAKAMA ", tag, " ok code=", code)
	elif code == 404 and tag == "progress_pull":
		print("NAKAMA progress_pull empty (404) — أول مرة للاعب")
	elif code == 404 and tag == "score":
		# 23-12 (مقاس): الـleaderboard مش متعرّف على السيرفر — مش عيب في اللعبة.
		print("NAKAMA leaderboard missing on server (404) — الترتيب بيتأجل")
	else:
		print("NAKAMA offline — code=", code, " tag=", tag, " body=", txt.substr(0, 120))
	_pump()


# 23-12 (main ٦:٣٤): اختبار إرسال سكور حقيقي من اللعبة نفسها — `--nakamascore`
func self_test() -> void:
	login()
	await get_tree().create_timer(4.0).timeout
	if token == "":
		print("NAKAMA selftest: no session")
		return
	print("NAKAMA selftest user=", user_id)
	submit_score("kills", 3)
	await get_tree().create_timer(3.0).timeout
	submit_score("wins", 1)
