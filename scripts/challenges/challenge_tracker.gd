extends Node
class_name ChallengeTracker
## عدّاد التحديات. بيسمع أحداث اللعب الموجودة أصلًا (قتل · بقاء · مسافة · إنعاش · مركز)
## ومفيش عدّاد جديد جوه player.gd. الأرقام كلها من data/zone_challenges.json.

const DATA_PATH := "res://data/zone_challenges.json"
const SAVE_PATH := "user://challenges.json"

var data: Dictionary = {}
var save_path := SAVE_PATH
var state: Dictionary = {}


func setup(p_save_path: String = SAVE_PATH) -> bool:
	save_path = p_save_path
	if not FileAccess.file_exists(DATA_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	data = parsed
	_load()
	_roll_periods()
	# ٢٩-١٢: الحالة الفعلية بعد الاختيار — عشان نتأكد إن في تحديات نشطة مش بس ملف بيتقرا.
	var _d: Dictionary = state.get("daily", {})
	var _w: Dictionary = state.get("weekly", {})
	print("CHAL_ROLL daily=", _d.size(), " weekly=", _w.size(), " date=", state.get("date", ""),
		" ids=", _d.keys(), " week=", _w.keys())
	return true


func _load() -> void:
	if FileAccess.file_exists(save_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			state = parsed
	if state.is_empty():
		state = {"date": "", "week": "", "daily": {}, "weekly": {}, "season": {"points": 0}}


func _save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(state))
	f.close()


func _today() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]


func _week_key() -> String:
	return "%04d-W%02d" % [int(Time.get_datetime_dict_from_system().year), int(Time.get_unix_time_from_system() / 604800)]


## ٣ تحديات يومية، اختيارها ثابت في نفس اليوم ومتغيّر بين الأيام، وبأفعال مختلفة.
func _roll_periods() -> void:
	var today := _today()
	if String(state.get("date", "")) != today:
		var pool: Array = data.get("daily", {}).get("pool", [])
		var picked: Array = []
		if not pool.is_empty():
			var seed_i: int = absi(hash(today))
			var used_verbs := {}
			var guard := 0
			while picked.size() < int(data.get("daily", {}).get("count", 3)) and guard < pool.size() * 3:
				var item: Dictionary = pool[(seed_i + guard) % pool.size()]
				var verb := String(item.get("verb", ""))
				if not used_verbs.has(verb):
					used_verbs[verb] = true
					picked.append(item)
				guard += 1
		state["date"] = today
		state["daily"] = {"ids": [], "progress": {}, "claimed": []}
		for item in picked:
			var id := String(item.get("id", ""))
			state["daily"]["ids"].append(id)
			state["daily"]["progress"][id] = 0
	var wk := _week_key()
	if String(state.get("week", "")) != wk:
		state["week"] = wk
		state["weekly"] = {"progress": {}, "claimed": []}
		for item in data.get("weekly", {}).get("pool", []):
			state["weekly"]["progress"][String(item.get("id", ""))] = 0
		var mission: Dictionary = data.get("weekly", {}).get("mission", {})
		if not mission.is_empty():
			state["weekly"]["progress"][String(mission.get("id", ""))] = 0
	_save()


func _find(pool: Array, id: String) -> Dictionary:
	for item in pool:
		if String(item.get("id", "")) == id:
			return item
	return {}


## بيتنادى من أحداث اللعب. بيرجّع قائمة التحديات اللي خلصت في النداء ده.
func on_event(metric: String, amount: int = 1) -> Array:
	var done: Array = []
	done.append_array(_bump(state["daily"], data.get("daily", {}).get("pool", []), metric, amount))
	var weekly_pool: Array = data.get("weekly", {}).get("pool", []).duplicate()
	var mission: Dictionary = data.get("weekly", {}).get("mission", {})
	if not mission.is_empty():
		weekly_pool.append(mission)
	done.append_array(_bump(state["weekly"], weekly_pool, metric, amount))
	if not done.is_empty():
		_save()
	return done


func _bump(period: Dictionary, pool: Array, metric: String, amount: int) -> Array:
	var done: Array = []
	for id in period.get("progress", {}).keys():
		var item := _find(pool, String(id))
		if item.is_empty() or String(item.get("metric", "")) != metric:
			continue
		if period.get("claimed", []).has(id):
			continue
		var target := int(item.get("target", 0))
		var cur := int(period["progress"][id])
		# المركز أصغر = أحسن
		if String(item.get("compare", "gte")) == "lte":
			if cur == 0 or amount < cur:
				period["progress"][id] = amount
		else:
			period["progress"][id] = cur + amount
		var now := int(period["progress"][id])
		var ok := false
		if String(item.get("compare", "gte")) == "lte":
			ok = now <= target
		else:
			ok = now >= target
		if ok:
			done.append(String(id))
	return done


## 29-12: كل اللي خلص (يومي + أسبوعي + مهمة الأسبوع) — للتقارير.
func active_count() -> int:
	# ٢٩-١٢: عدد التحديات النشطة فعلًا (يومي + أسبوعي) — الشاشة كانت بتكتب "of: 0" بالإيد.
	var n := 0
	var d: Dictionary = state.get("daily", {})
	n += (d.get("ids", []) as Array).size()
	var w: Dictionary = state.get("weekly", {})
	n += (w.get("progress", {}) as Dictionary).size()
	return n


func completed_ids() -> Array:
	var out: Array = []
	for item in data.get("daily", {}).get("pool", []):
		var cid := String(item.get("id", ""))
		if cid != "" and is_complete("daily", cid):
			out.append(cid)
	var wp: Array = data.get("weekly", {}).get("pool", []).duplicate()
	var mission: Dictionary = data.get("weekly", {}).get("mission", {})
	if not mission.is_empty():
		wp.append(mission)
	for item in wp:
		var wid := String(item.get("id", ""))
		if wid != "" and is_complete("weekly", wid):
			out.append(wid)
	return out


func is_complete(period: String, id: String) -> bool:
	var p: Dictionary = state.get(period, {})
	if not p.get("progress", {}).has(id):
		return false
	var pool: Array = data.get("daily", {}).get("pool", []) if period == "daily" else data.get("weekly", {}).get("pool", [])
	var item := _find(pool, id)
	if item.is_empty():
		item = data.get("weekly", {}).get("mission", {})
	var target := int(item.get("target", 0))
	var now := int(p["progress"][id])
	if String(item.get("compare", "gte")) == "lte":
		return now <= target
	return now >= target


func mark_claimed(period: String, id: String) -> void:
	var p: Dictionary = state.get(period, {})
	var claimed: Array = p.get("claimed", [])
	if not claimed.has(id):
		claimed.append(id)
	p["claimed"] = claimed
	state[period] = p
	_save()


func add_season_points(points: int) -> int:
	var s: Dictionary = state.get("season", {"points": 0})
	s["points"] = int(s.get("points", 0)) + points
	state["season"] = s
	_save()
	return int(s["points"])


func season_level() -> int:
	var per := int(data.get("season", {}).get("coins_per_level", 0))
	if per <= 0:
		return 1
	var pts := int(state.get("season", {}).get("points", 0))
	return 1 + int(pts / per)
