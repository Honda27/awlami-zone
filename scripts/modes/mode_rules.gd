extends RefCounted
class_name ModeRules
## قارئ أنماط اللعب — كل رقم من data/zone_modes.json، ومفيش رقم نمط مكتوب هنا.
## النسخة ٢٫٢ — ٢٩ ديسمبر ٢٠٢٦

const DEFAULT_PATH := "res://data/zone_modes.json"

var data: Dictionary = {}
var loaded_path := ""

var _formats: Dictionary = {}


func load_file(path: String = DEFAULT_PATH) -> bool:
	loaded_path = path
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	data = parsed
	_formats.clear()
	for f in data.get("formats", []):
		_formats[String(f.get("id", ""))] = f
	return true


func is_loaded() -> bool:
	return not data.is_empty()


func format_ids() -> Array:
	return _formats.keys()


func get_mode(id: String, family: String = "") -> Dictionary:
	if not _formats.has(id):
		return {}
	var f: Dictionary = _formats[id].duplicate(true)
	if family != "" and family != String(f.get("family", "")):
		var ov := _family_overrides(family)
		if ov.is_empty():
			return {}
		f = _apply_overrides(f, ov)
		f["family"] = family
	return f


func _family_overrides(family: String) -> Dictionary:
	for fam in data.get("families", []):
		if String(fam.get("id", "")) == family:
			return fam.get("overrides", {})
	return {}


func _apply_overrides(base: Dictionary, ov: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in ov.keys():
		if k == "circles":
			var cur: Dictionary = out.get("circles", {}).duplicate(true)
			var add: Dictionary = ov[k]
			for ck in add.keys():
				cur[ck] = add[ck]
			out["circles"] = cur
		else:
			out[k] = ov[k]
	return out


func list_families() -> Array:
	var out: Array = []
	for fam in data.get("families", []):
		var fm: Dictionary = fam.duplicate(true)
		fm["formats_detail"] = []
		for id in fam.get("formats", []):
			var m := get_mode(String(id), String(fam.get("id", "")))
			if not m.is_empty():
				fm["formats_detail"].append(m)
		out.append(fm)
	return out


## عدد اللاعبين اللي بيتعرض ويُحسب في الماتش. مش سقف الشبكة.
func players_to_show(mode: Dictionary) -> int:
	var field := String(mode.get("players_field", ""))
	if field == "fixed":
		return int(mode.get("fixed_players", 0))
	if field == "players_real":
		return int(data.get("population", {}).get("players_real", 0))
	return int(mode.get("max_players", 0))


func population() -> Dictionary:
	return data.get("population", {})


func is_unlocked(mode_id: String, family: String, stats: Dictionary) -> bool:
	var m := get_mode(mode_id, family)
	if m.is_empty():
		return false
	if not bool(m.get("ranked", false)):
		return true
	var need := int(data.get("ranked_entry_matches", 0))
	return int(stats.get("matches_completed", 0)) >= need


func rank_tier(rp: int) -> Dictionary:
	var tiers: Array = data.get("tiers", [])
	var cur: Dictionary = {}
	var nxt: Dictionary = {}
	for t in tiers:
		if rp >= int(t.get("rp", 0)):
			cur = t
		elif nxt.is_empty():
			nxt = t
	if cur.is_empty() and not tiers.is_empty():
		cur = tiers[0]
	var out: Dictionary = cur.duplicate(true)
	out["next_rp"] = int(nxt.get("rp", -1)) if not nxt.is_empty() else -1
	out["next_name"] = String(nxt.get("name", "")) if not nxt.is_empty() else ""
	return out


func match_points(placement: int, kills: int) -> int:
	var rp: Dictionary = data.get("rank_points", {})
	var cap := int(rp.get("kill_cap", 0))
	var counted := kills
	if cap > 0 and kills > cap:
		counted = cap
	var total := counted * int(rp.get("per_kill", 0))
	if placement == 1:
		total += int(rp.get("win", 0))
	elif placement <= int(rp.get("top_n", 0)):
		total += int(rp.get("top10", 0))
	return total


func circle_table(mode_id: String, family: String = "") -> Array:
	var m := get_mode(mode_id, family)
	return m.get("circles", {}).get("table", [])


func default_mode() -> Dictionary:
	return get_mode(String(data.get("default_format", "")), String(data.get("default_family", "")))


func season_week() -> int:
	var parsed = _season_data()
	if parsed.is_empty():
		return 1
	var w = parsed.get("week", null)
	if w == null:
		var season: Dictionary = parsed.get("season", {})
		w = season.get("week", null)
	if w == null or typeof(w) == TYPE_NIL:
		return 1
	return int(w)


## حدث الأسبوع كامل (اسم · نمط · عملة · سطر القاعدة) — من ملف الموسم.
func current_week_event() -> Dictionary:
	var parsed = _season_data()
	if parsed.is_empty():
		return {}
	var w := season_week()
	for e in parsed.get("weeks", []):
		if int(e.get("week", -1)) == w:
			return e
	return {}


## أي نمط حدث الأسبوع ده. الأولوية: weeks[].event_format → top-level event_format → الدوران.
func event_format_for_week() -> String:
	var ev := current_week_event()
	var fmt := String(ev.get("event_format", ""))
	if fmt == "":
		var parsed = _season_data()
		fmt = String(parsed.get("event_format", ""))
		if fmt == "":
			var season: Dictionary = parsed.get("season", {})
			fmt = String(season.get("event_format", ""))
	if fmt != "" and _formats.has(fmt):
		return fmt
	var rot := _rotation()
	var fallback: Array = rot.get("fallback_order", [])
	if fallback.is_empty():
		return ""
	var w := season_week()
	return String(fallback[(w - 1) % fallback.size()])


func _rotation() -> Dictionary:
	for fam in data.get("families", []):
		if fam.has("rotation"):
			return fam["rotation"]
	return {}


func _season_data() -> Dictionary:
	var sp := String(data.get("season", {}).get("season_file", ""))
	if sp == "":
		var rot := _rotation()
		sp = String(rot.get("source", ""))
	if sp == "" or not FileAccess.file_exists(sp):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(sp))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed
