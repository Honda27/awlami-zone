extends Node
## حفظ التقدم. المخطط والحقول والترحيل في data/save_schema.json.
## الكتابة ذرّية (tmp ثم rename) والمجموع على صيغة قانونية مستقلة عن الترتيب ونوع الرقم.

const DATA_PATH := "res://data/save_schema.json"
# ٢٩-١٢: قاعدة معكوسة — كل user:// يتمسح إلا اللي هنا. النسيان بيودّي للحذف مش للتسريب.
const DELETE_KEEP := ["settings.cfg", "packs"]

var data: Dictionary = {}
var base_dir := "user://saves"
var last_save_ms := -1
var last_hash_write := ""
var last_hash_read := ""
var last_bytes_write := 0
var last_bytes_read := 0

func load_schema(path: String = DATA_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("SAVE schema missing: " + path)
		return
	data = JSON.parse_string(f.get_as_text())

func version() -> int:
	return int(data["schema_version"])

func autosave_interval_ms() -> int:
	return int(data["autosave_interval_ms"])

func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [base_dir, slot]

func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(base_dir):
		DirAccess.make_dir_recursive_absolute(base_dir)

func default_state() -> Dictionary:
	var out: Dictionary = {}
	var fields: Dictionary = data.get("fields", {})
	for k in fields.keys():
		out[k] = fields[k]["default"]
	return out

## صيغة قانونية: مفاتيح مرتّبة · أرقام صحيحة تتكتب من غير كسر · نصوص بتهريب JSON.
## المجموع على الصيغة دي — مش على JSON.stringify — عشان مايفرقش بين الكتابة والقراءة.
func canonical(v) -> String:
	var t := typeof(v)
	if v == null:
		return "null"
	if t == TYPE_BOOL:
		return "true" if bool(v) else "false"
	if t == TYPE_INT:
		return str(int(v))
	if t == TYPE_FLOAT:
		var f := float(v)
		if is_equal_approx(f, roundf(f)):
			return str(int(roundf(f)))
		return String.num(f, 6)
	if t == TYPE_STRING or t == TYPE_STRING_NAME:
		return JSON.stringify(String(v))
	if t == TYPE_ARRAY:
		var s := ""
		for i in (v as Array).size():
			if i > 0:
				s += ","
			s += canonical(v[i])
		return "[" + s + "]"
	if t == TYPE_DICTIONARY:
		var keys: Array = (v as Dictionary).keys()
		keys.sort()
		var s2 := ""
		for i in keys.size():
			if i > 0:
				s2 += ","
			s2 += JSON.stringify(String(keys[i])) + ":" + canonical((v as Dictionary)[keys[i]])
		return "{" + s2 + "}"
	return JSON.stringify(v)

func _sum(payload: Dictionary) -> String:
	return canonical(payload).sha256_text()

func save(slot: int, state: Dictionary, now_ms: int = 0) -> bool:
	if slot < 0 or slot >= int(data["slot_count"]):
		print("SAVE reject reason=bad_slot slot=%d" % slot)
		return false
	_ensure_dir()
	var payload: Dictionary = {}
	for k in data["fields"].keys():
		payload[k] = state.get(k, data["fields"][k]["default"])
	var sum := _sum(payload)
	var rec := {"ver": version(), "ts": now_ms, "data": payload, "sum": sum}
	var body := JSON.stringify(rec)
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		print("SAVE reject reason=write_failed slot=%d" % slot)
		return false
	f.store_string(body)
	f.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		print("SAVE reject reason=rename_failed slot=%d" % slot)
		return false
	last_save_ms = now_ms
	last_hash_write = sum
	last_bytes_write = body.length()
	print("SAVE write slot=%d bytes=%d ver=%d" % [slot, body.length(), version()])
	return true

func _backup(slot: int) -> void:
	var path := slot_path(slot)
	var b := path + ".bak"
	if FileAccess.file_exists(b):
		DirAccess.remove_absolute(b)
	DirAccess.rename_absolute(path, b)
	print("SAVE backup slot=%d" % slot)

func load_slot(slot: int) -> Dictionary:
	if slot < 0 or slot >= int(data["slot_count"]):
		print("SAVE reject reason=bad_slot slot=%d" % slot)
		return {}
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		print("SAVE reject reason=no_file slot=%d" % slot)
		return {}
	var raw := FileAccess.get_file_as_string(path)
	last_bytes_read = raw.length()
	var rec = JSON.parse_string(raw)
	if rec == null or not rec.has("data") or not rec.has("sum"):
		_backup(slot)
		print("SAVE reject reason=corrupt slot=%d" % slot)
		return {}
	var read_sum := _sum(rec["data"])
	last_hash_read = read_sum
	print("SAVE_HASH write=%s read=%s match=%s bytes_written=%d bytes_read=%d algo=sha256 over=canonical-json order=sorted" % [
		rec["sum"], read_sum, "yes" if String(rec["sum"]) == read_sum else "no", last_bytes_write, last_bytes_read])
	if String(rec["sum"]) != read_sum:
		_backup(slot)
		print("SAVE reject reason=checksum slot=%d" % slot)
		return {}
	var payload: Dictionary = rec["data"]
	var ver := int(rec.get("ver", 1))
	if ver < version():
		payload = migrate(payload, ver)
	elif ver > version():
		print("SAVE reject reason=future_version slot=%d ver=%d" % [slot, ver])
		return {}
	print("SAVE read slot=%d ver=%d keys=%d" % [slot, version(), payload.keys().size()])
	return payload

func migrate(payload: Dictionary, from_ver: int) -> Dictionary:
	var v := from_ver
	for m in data.get("migrations", []):
		if int(m["from"]) == v:
			for k in m["add"].keys():
				if not payload.has(k):
					payload[k] = m["add"][k]["default"]
			v = int(m["to"])
			print("SAVE migrate from=%d to=%d" % [m["from"], m["to"]])
	return payload

func should_autosave(now_ms: int) -> bool:
	if last_save_ms < 0:
		return true
	return (now_ms - last_save_ms) >= autosave_interval_ms()


# ===== ٢٩-١٢: المحفظة الواحدة — العملة الداخلية في slot 0 =====
# coins = العملة الداخلية (تُصرف في المتجر) · rank_points = نقاط الرتبة (تتحدد بيها الرتبة).
# القاعدة: الشراء بيخصم من coins بس، ومابيلمسش rank_points أبدًا.

const WALLET_SLOT := 0
var _wallet_cache: Dictionary = {}
var _wallet_loaded := false


func _wallet() -> Dictionary:
	if not _wallet_loaded:
		_wallet_cache = load_slot(WALLET_SLOT)
		if _wallet_cache.is_empty():
			_wallet_cache = default_state()
		_wallet_loaded = true
	return _wallet_cache


func _wallet_flush() -> void:
	save(WALLET_SLOT, _wallet_cache, Time.get_ticks_msec())


func coins() -> int:
	return int((_wallet() as Dictionary).get("coins", 0))


func rank_points() -> int:
	return int((_wallet() as Dictionary).get("rank_points", 0))


func add_coins(n: int, why: String = "") -> int:
	if n == 0:
		return coins()
	var w := _wallet()
	w["coins"] = int(w.get("coins", 0)) + n
	_wallet_cache = w
	_wallet_flush()
	print("WALLET_ADD src=", why, " coins_after=", coins(), " delta=", n)
	return coins()


func spend_coins(n: int, why: String = "") -> bool:
	var w := _wallet()
	var have := int(w.get("coins", 0))
	if n < 0 or have < n:
		print("WALLET_SPEND src=", why, " price=", n, " coins_after=", have, " ok=false")
		return false
	w["coins"] = have - n
	_wallet_cache = w
	_wallet_flush()
	print("WALLET_SPEND src=", why, " price=", n, " coins_after=", coins(), " ok=true")
	return true


# ٢٩-١٠ (main ١١:١٥): XP والمستوى بقوا في المحفظة — كانوا في user://awlami_points.json
# فمسح الملف كان بيضيّع مستوى اللاعب. الحقل xp موجود في save_schema.json من الأصل.
func xp() -> int:
	return int((_wallet() as Dictionary).get("xp", 0))


func level_saved() -> int:
	return int((_wallet() as Dictionary).get("level", 0))


func set_progress(xp_v: int, level_v: int, why: String = "") -> void:
	var w := _wallet()
	w["xp"] = xp_v
	w["level"] = level_v
	_wallet_cache = w
	_wallet_flush()
	print("WALLET_PROGRESS src=", why, " xp=", xp_v, " level=", level_v)


func add_rank_points(n: int, why: String = "") -> int:
	var w := _wallet()
	w["rank_points"] = int(w.get("rank_points", 0)) + n
	_wallet_cache = w
	_wallet_flush()
	# ٢٩-١٢: نقاط الرتبة منفصلة تمامًا عن المحفظة — الطبع بيثبت إنها مابتتلمسش من الشراء.
	print("WALLET_RP src=", why, " rank_points_after=", int(w["rank_points"]), " delta=", n)
	return int(w["rank_points"])


# ===== ٢٩-١٢: التقدم على الحساب — لقطة + دمج + شراء =====
# المشكلة اللي ده بيحلها: التقدم كان محلي بس (user://saves)، فمسح التطبيق = صفر تقدم.
# القاعدة: الأحدث يفوز (updated_at)، والملكيات بتتجمع (اتحاد) عشان الشراء مايضيعش.
const TX_LOG := "user://wallet_log.jsonl"


func progress_snapshot() -> Dictionary:
	var w := _wallet()
	return {
		"xp": int(w.get("xp", 0)),
		"level": int(w.get("level", 1)),
		"coins": int(w.get("coins", 0)),
		"rank_points": int(w.get("rank_points", 0)),
		"matches": int(w.get("matches", 0)),
		"kills": int(w.get("kills", 0)),
		"deaths": int(w.get("deaths", 0)),
		"unlocked_skins": w.get("unlocked_skins", []),
		"updated_at": int(Time.get_unix_time_from_system()),
	}


func apply_cloud(state: Dictionary) -> bool:
	if state.is_empty():
		return false
	var w := _wallet()
	var local_at := int(w.get("updated_at", 0))
	var cloud_at := int(state.get("updated_at", 0))
	if cloud_at <= local_at:
		print("WALLET_CLOUD keep=local local_at=", local_at, " cloud_at=", cloud_at)
		return false
	var merged := w.duplicate(true)
	for k in ["xp", "level", "coins", "rank_points", "matches", "kills", "deaths"]:
		merged[k] = int(state.get(k, int(merged.get(k, 0))))
	var owned: Array = merged.get("unlocked_skins", [])
	for s in state.get("unlocked_skins", []):
		if not (s in owned):
			owned.append(s)
	merged["unlocked_skins"] = owned
	merged["updated_at"] = cloud_at
	_wallet_cache = merged
	_wallet_flush()
	print("WALLET_CLOUD keep=cloud xp=", merged["xp"], " level=", merged["level"], " coins=", merged["coins"], " rp=", merged["rank_points"], " owned=", owned.size())
	return true


# ٣٠-١٢: قايمة الأصحاب في نفس المحفظة (ملف واحد، مفيش تخزين موازي).
func friends_list() -> Array:
	var w := _wallet()
	var a: Array = w.get("friends", [])
	return a.duplicate(true)


func friends_save(arr: Array) -> void:
	var w := _wallet()
	w["friends"] = arr.duplicate(true)
	w["updated_at"] = int(Time.get_unix_time_from_system())
	_wallet_cache = w
	_wallet_flush()


func owns(id: String) -> bool:
	var owned: Array = _wallet().get("unlocked_skins", [])
	return id in owned


func buy_item(id: String, price: int) -> bool:
	if id == "" or price < 0:
		print("WALLET_BUY id=", id, " reject=bad_args")
		return false
	if owns(id):
		print("WALLET_BUY id=", id, " reject=already_owned")
		return false
	var before := coins()
	if not spend_coins(price, "buy:" + id):
		return false
	var w := _wallet()
	var owned: Array = w.get("unlocked_skins", [])
	owned.append(id)
	w["unlocked_skins"] = owned
	w["updated_at"] = int(Time.get_unix_time_from_system())
	_wallet_cache = w
	_wallet_flush()
	_tx({"item": id, "price": price, "coins_before": before, "coins_after": coins(), "at": int(Time.get_unix_time_from_system())})
	print("WALLET_BUY id=", id, " price=", price, " coins_before=", before, " coins_after=", coins(), " owned=", owned.size())
	return true


func _tx(rec: Dictionary) -> void:
	var f := FileAccess.open(TX_LOG, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(TX_LOG, FileAccess.WRITE)
	if f == null:
		print("WALLET_TX reject=open_failed")
		return
	f.seek_end()
	f.store_line(JSON.stringify(rec))
	f.close()


func migrate_from_legacy() -> bool:
	# ٢٩-١٢: رصيد قديم في user://awlami_points.json (نقاط) — بنجمعه وندخله المحفظة مرة واحدة.
	# بعدها points تفضل نقاط رتبة بس، والشراء بيخصم من coins.
	var w := _wallet()
	if bool(w.get("legacy_migrated", false)):
		return false
	# ٢٩-١٢: مصدرين مختلفين — نقاط الرتبة من awlami_points، والرصيد من economy.
	# (قبل كده كان نفس الرقم في الاتنين، وده بيلغي فصل «الرتبة درجة مش عملة».)
	var rp_add := 0
	var coins_add := 0
	var _legacy_xp := 0
	var _legacy_level := 0
	var f1 := FileAccess.open("user://awlami_points.json", FileAccess.READ)
	if f1 != null:
		var d1 = JSON.parse_string(f1.get_as_text())
		f1.close()
		if d1 is Dictionary:
			rp_add = int((d1 as Dictionary).get("points", 0))
			_legacy_xp = int((d1 as Dictionary).get("xp", 0))
			_legacy_level = int((d1 as Dictionary).get("level", 0))
	var f2 := FileAccess.open("user://economy.json", FileAccess.READ)
	if f2 != null:
		var d2 = JSON.parse_string(f2.get_as_text())
		f2.close()
		if d2 is Dictionary:
			coins_add = int((d2 as Dictionary).get("coins", (d2 as Dictionary).get("balance", 0)))
	var sum := rp_add + coins_add
	w["coins"] = int(w.get("coins", 0)) + coins_add
	w["rank_points"] = int(w.get("rank_points", 0)) + rp_add
	# ٢٩-١٠: XP والمستوى من نفس الملف القديم — بيتُرحّلوا مرة واحدة للمحفظة.
	if _legacy_xp > 0 or _legacy_level > 0:
		w["xp"] = int(w.get("xp", 0)) + _legacy_xp
		w["level"] = maxi(int(w.get("level", 0)), _legacy_level)
	w["legacy_migrated"] = true
	w["legacy_migrated_at"] = Time.get_datetime_string_from_system()
	w["legacy_source_sum"] = sum
	_wallet_cache = w
	_wallet_flush()
	print("WALLET_MIGRATE legacy_sum=", sum, " coins_after=", coins(), " rank_points_after=", rank_points())
	return true


func _ready() -> void:
	# ٢٩-١٢: تحميل المخطط + ترحيل الرصيد القديم مرة واحدة عند الإقلاع.
	load_schema()
	migrate_from_legacy()


func delete_account() -> bool:
	# ٢٩-١٢: قاعدة معكوسة — كل user:// يتمسح إلا قايمة الحفظ.
	# السبب: القايمة السوداء بتنسى أي ملف جديد، والهوية نفسها كانت بتفضل.
	var removed := 0
	var kept := 0
	var root := DirAccess.open("user://")
	if root == null:
		print("ACCOUNT_DELETE ok=false reason=no_user_dir")
		return false
	root.list_dir_begin()
	var name := root.get_next()
	while name != "":
		var full := "user://" + name
		if DELETE_KEEP.has(name):
			kept += 1
		elif root.current_is_dir():
			removed += _rm_tree(full)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(full))
		else:
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(full)) == OK:
				removed += 1
		name = root.get_next()
	root.list_dir_end()
	_wallet_cache = {}
	_wallet_loaded = false
	# الحكم من الحالة اللي بعد الحذف، مش من عدّاد.
	var identity_gone := not FileAccess.file_exists("user://nakama.json")
	var settings_kept := FileAccess.file_exists("user://settings.cfg")
	var ok := identity_gone and settings_kept
	print("ACCOUNT_DELETE ok=", ok, " files_removed=", removed, " kept=", kept,
		" kept_settings=", settings_kept, " identity_removed=", identity_gone, " server_deleted=no")
	return ok


func _rm_tree(path: String) -> int:
	var n := 0
	var d := DirAccess.open(path)
	if d == null:
		return 0
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		var full := path.path_join(name)
		if d.current_is_dir():
			n += _rm_tree(full)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(full))
		else:
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(full)) == OK:
				n += 1
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return n
