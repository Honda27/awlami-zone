extends RefCounted
# ============================================================================
# loot_table.gd — الجدول الواحد لكل غنائم زون.
#
# المصدر الوحيد: res://data/loot/loot_table.json
# مفيش رقم غنائم في الكود: الأوزان، عدد اللفات في الصندوق، درجات الدروع،
# كميات الذخيرة، ونقاط الظهور — كلها من الملف ده.
#
# الاستخدام من main.gd:
#   const LootTable = preload("res://scripts/loot/loot_table.gd")
#   var tbl = LootTable.new(); tbl.load_path()
#   var errs = tbl.validate(Player.WEAPONS.keys())
#   var plan = tbl.plan(house_spots, Callable(self, "random_ground_point"), rng)
#
# كل دالة بترجع Dictionary/Array عادي — مفيش كلاس خارجي، عشان السكربت
# يتقرأ من أدوات الرانر (tools/loot_gate.gd) من غير ما يشيل المشهد.
# ============================================================================
const PATH := "res://data/loot/loot_table.json"
const SCHEMA := "awlamy.loot/1"

var path_used := PATH
var data: Dictionary = {}
var items: Array = []          # صفوف الجدول زي ما هي
var by_key: Dictionary = {}    # key -> row
var containers: Dictionary = {}  # id -> row
var pools: Dictionary = {}     # pool id -> {category: target%}
var errors: Array = []         # أخطاء التحقق (فاضية = الجدول سليم)


func load_path(path: String = PATH) -> bool:
	path_used = path
	errors.clear()
	if not FileAccess.file_exists(path):
		errors.append("missing table: " + path)
		return false
	var raw := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(raw)
	if parsed == null or not (parsed is Dictionary):
		errors.append("table is not a JSON object: " + path)
		return false
	data = parsed
	items = data.get("items", [])
	pools = data.get("targets", {})
	by_key.clear()
	for row in items:
		if row is Dictionary and row.has("key"):
			by_key[String(row["key"])] = row
	containers.clear()
	for c in data.get("containers", []):
		if c is Dictionary and c.has("id"):
			containers[String(c["id"])] = c
	return true


func stats() -> Dictionary:
	var by_cat := {}
	var by_rarity := {}
	for row in items:
		var c := String(row.get("category", "?"))
		var r := String(row.get("rarity", "?"))
		by_cat[c] = int(by_cat.get(c, 0)) + 1
		by_rarity[r] = int(by_rarity.get(r, 0)) + 1
	return {
		"path": path_used,
		"schema": String(data.get("schema", "")),
		"version": int(data.get("version", 0)),
		"items": items.size(),
		"categories": by_cat,
		"rarities": by_rarity,
		"containers": containers.size(),
		"pools": pools.keys(),
	}


# ---------------------------------------------------------------------------
# التحقق — كل شرط بيرجع نص واضح، والبوابة بتفشل لو في أي خطأ.
# known_kinds: أنواع الأسلحة/الذخيرة اللي character.gd بيعرفها (Player.WEAPONS).
# ---------------------------------------------------------------------------
func validate(known_kinds: Array = []) -> Array:
	errors.clear()
	if String(data.get("schema", "")) != SCHEMA:
		errors.append("schema=%s expected=%s" % [String(data.get("schema", "")), SCHEMA])
	if items.is_empty():
		errors.append("no items")
	if pools.is_empty():
		errors.append("no pools (targets)")
	# ١) حصص الفئات لازم تكون ١٠٠٪ في كل بركة
	for pool in pools.keys():
		var cats: Dictionary = pools[pool]
		var sum := 0.0
		for cat in cats.keys():
			sum += float(cats[cat])
			var n := 0
			for row in items:
				if String(row.get("category", "")) == String(cat) and float((row.get("w", {}) as Dictionary).get(pool, 0.0)) > 0.0:
					n += 1
			if n == 0:
				errors.append("pool %s: category %s has no items" % [String(pool), String(cat)])
		if absf(sum - 100.0) > 0.01:
			errors.append("pool %s: category targets sum=%.2f expected=100" % [String(pool), sum])
	# ٢) رموز الأصناف
	var seen := {}
	var rarity_ids := {}
	for r in data.get("rarities", []):
		rarity_ids[String(r.get("id", ""))] = true
	for row in items:
		var key := String(row.get("key", ""))
		if key == "":
			errors.append("item without key")
			continue
		if seen.has(key):
			errors.append("duplicate key: " + key)
		seen[key] = true
		if String(row.get("kind", "")) == "":
			errors.append("%s: no kind" % key)
		if not rarity_ids.has(String(row.get("rarity", ""))):
			errors.append("%s: unknown rarity %s" % [key, String(row.get("rarity", ""))])
		var w: Dictionary = row.get("w", {})
		if w.is_empty():
			errors.append("%s: no pool weights" % key)
		var total_w := 0.0
		for p in w.keys():
			if not pools.has(String(p)):
				errors.append("%s: unknown pool %s" % [key, String(p)])
			total_w += float(w[p])
		if total_w <= 0.0:
			errors.append("%s: every weight is zero" % key)
		if row.has("amount"):
			var a: Array = row["amount"]
			if a.size() != 2 or int(a[0]) < 0 or int(a[1]) < int(a[0]):
				errors.append("%s: bad amount %s" % [key, str(a)])
		if row.has("levels"):
			var lv: Dictionary = row["levels"]
			if lv.is_empty():
				errors.append("%s: empty levels" % key)
			for l in lv.keys():
				var li := int(l)
				if li < 1 or li > 3:
					errors.append("%s: level %s out of 1..3" % [key, str(l)])
		# ٣) أي سلاح أو ذخيرة لازم يكون نوع معروف لكود اللاعب — وإلا الالتقاط بيرمي.
		# (الدروع/الشنط/العلاج أنواع مستقلة مش أسلحة، مش لازم تكون في WEAPONS)
		if not known_kinds.is_empty():
			var kind := String(row.get("kind", ""))
			var cat3 := String(row.get("category", ""))
			if (cat3 == "weapon" or cat3 == "ammo") and not known_kinds.has(kind):
				errors.append("%s: kind %s is not in Player.WEAPONS" % [key, kind])
	# ٤) الصناديق
	for id in containers.keys():
		var c: Dictionary = containers[id]
		if not pools.has(String(c.get("pool", ""))):
			errors.append("container %s: unknown pool %s" % [String(id), String(c.get("pool", ""))])
		var rolls: Array = c.get("rolls", [])
		if rolls.size() != 2 or int(rolls[0]) < 1 or int(rolls[1]) < int(rolls[0]):
			errors.append("container %s: bad rolls %s" % [String(id), str(rolls)])
		if String(c.get("kind", "")) == "":
			errors.append("container %s: no kind" % String(id))
	# ٥) قواعد الظهور
	var sp: Dictionary = data.get("spawn", {})
	if sp.is_empty():
		errors.append("no spawn block")
	else:
		var gi: Array = sp.get("per_building", {}).get("ground_items", [])
		if gi.size() != 2 or int(gi[0]) < 0 or int(gi[1]) < int(gi[0]):
			errors.append("spawn.per_building.ground_items bad: %s" % str(gi))
		var cw: Dictionary = sp.get("per_building", {}).get("containers", {})
		var csum := 0.0
		for k in cw.keys():
			if not containers.has(String(k)):
				errors.append("spawn container chance for unknown container: " + String(k))
			csum += float(cw[k])
		if csum > 1.0001:
			errors.append("spawn container chances sum=%.2f > 1" % csum)
		if not sp.has("seed"):
			errors.append("spawn.seed missing (match must be reproducible)")
	return errors


# ---------------------------------------------------------------------------
# اللف
# ---------------------------------------------------------------------------
func roll(pool: String, rng: RandomNumberGenerator) -> Dictionary:
	var weights := {}
	for row in items:
		var pw := float((row.get("w", {}) as Dictionary).get(pool, 0.0))
		if pw > 0.0:
			weights[String(row["key"])] = pw
	if weights.is_empty():
		errors.append("roll: pool %s has no items" % pool)
		return {}
	var key := _pick(weights, rng)
	var row: Dictionary = by_key.get(key, {})
	if row.is_empty():
		return {}
	return _instance(row, rng)


func roll_container(id: String, rng: RandomNumberGenerator) -> Array:
	var c: Dictionary = containers.get(id, {})
	if c.is_empty():
		errors.append("roll_container: unknown container " + id)
		return []
	var rolls: Array = c.get("rolls", [1, 1])
	var n := rng.randi_range(int(rolls[0]), int(rolls[1]))
	var out: Array = []
	for _i in n:
		var it := roll(String(c.get("pool", "")), rng)
		if not it.is_empty():
			out.append(it)
	return out


func _instance(row: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var inst := {
		"key": String(row["key"]),
		"kind": String(row.get("kind", row["key"])),
		"title": String(row.get("title", "")),
		"category": String(row["category"]),
		"rarity": String(row["rarity"]),
	}
	if row.has("amount"):
		var a: Array = row["amount"]
		inst["amount"] = rng.randi_range(int(a[0]), int(a[1]))
	if row.has("levels"):
		inst["level"] = int(_pick(row["levels"], rng))
	return inst


func _pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights.keys():
		total += float(weights[k])
	if total <= 0.0:
		return ""
	var r := rng.randf() * total
	for k in weights.keys():
		r -= float(weights[k])
		if r <= 0.0:
			return String(k)
	var keys := weights.keys()
	return String(keys[keys.size() - 1])


# ---------------------------------------------------------------------------
# نقاط الظهور: مباني الخريطة + فرش أرضي + صناديق.
# ground_fn: دالة main اللي بترجع نقطة أرضية (random_ground_point(center, radius)).
# ---------------------------------------------------------------------------
func plan(building_points: Array, ground_fn: Callable, rng: RandomNumberGenerator) -> Dictionary:
	var sp: Dictionary = data.get("spawn", {})
	var per: Dictionary = sp.get("per_building", {})
	var gi: Array = per.get("ground_items", [1, 1])
	var chances: Dictionary = per.get("containers", {})
	var hot_every := int(sp.get("hot_container_every", 0))
	var min_sep := float(sp.get("min_separation_m", 0.0))
	# ٣٠-١٢: سقوف الكثافة — الخريطة فيها ٢٧٩١ مبنى، فقاعدة «لكل مبنى» لوحدها
	# طلعت ٩٠٠٠+ غنيمة و٦١٤٥ عقدة لوت في الماتش. السقف من الملف، والعدّاد هنا.
	var max_ground := int(sp.get("max_ground_items", 0))
	var max_cont := int(sp.get("max_containers", 0))
	var cap_g := 0
	var cap_c := 0
	var spawns: Array = []
	var grid := {}  # خلية ٢ م -> عدد النقاط، لفحص التقارب
	var dropped := 0

	var idx := 0
	for b in building_points:
		idx += 1
		var base: Vector3 = b
		# فرش أرضي حوالين المبنى
		var gcount := rng.randi_range(int(gi[0]), int(gi[1]))
		for k in gcount:
			if max_ground > 0 and cap_g >= max_ground:
				break
			var off := Vector3(-2.2 + float(k) * 2.2, 0.0, 1.2)
			var p: Vector3 = base + off
			if min_sep > 0.0 and _too_close(grid, p, min_sep):
				dropped += 1
				continue
			_mark(grid, p)
			spawns.append({"pos": p, "container": "", "item": roll("ground", rng)})
			cap_g += 1
		# صندوق: الاحتمالات من الجدول، وكل مبنى عاشر بياخد صندوق زيادة (نقطة ساخنة)
		var cid := _pick(chances, rng)
		if hot_every > 0 and idx % hot_every == 0:
			cid = "chest"
		if max_cont > 0 and cap_c >= max_cont:
			cid = ""
		if cid != "":
			var p2: Vector3 = base + Vector3(0.0, 0.0, -2.0)
			if min_sep <= 0.0 or not _too_close(grid, p2, min_sep):
				_mark(grid, p2)
				spawns.append({"pos": p2, "container": cid, "contents": roll_container(cid, rng)})
				cap_c += 1
			else:
				dropped += 1

	# فرش أرضي في الخلاء
	var gs: Dictionary = sp.get("ground_scatter", {})
	if int(gs.get("count", 0)) > 0 and ground_fn.is_valid():
		for _i in int(gs.get("count", 0)):
			if max_ground > 0 and cap_g >= max_ground:
				break
			var p3: Vector3 = ground_fn.call(Vector2.ZERO, float(gs.get("radius_m", 1200.0)))
			if min_sep > 0.0 and _too_close(grid, p3, min_sep):
				dropped += 1
				continue
			_mark(grid, p3)
			spawns.append({"pos": p3, "container": "", "item": roll("ground", rng)})
			cap_g += 1

	var n_items := 0
	var n_cont := 0
	var cont_kind := {}
	var n_contents := 0
	for s in spawns:
		if String(s["container"]) == "":
			n_items += 1
		else:
			n_cont += 1
			var k := String(s["container"])
			cont_kind[k] = int(cont_kind.get(k, 0)) + 1
			n_contents += (s["contents"] as Array).size()
	return {
		"spawns": spawns,
		"stats": {
			"buildings": building_points.size(),
			"ground_items": n_items,
			"containers": n_cont,
			"containers_by_kind": cont_kind,
			"container_contents": n_contents,
			"total_spawns": spawns.size(),
			"dropped_by_separation": dropped,
			"seed": int(sp.get("seed", 0)),
		},
	}


func _too_close(grid: Dictionary, p: Vector3, min_sep: float) -> bool:
	var cx := int(floor(p.x / min_sep))
	var cz := int(floor(p.z / min_sep))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell: Array = grid.get(Vector2i(cx + dx, cz + dz), [])
			for q in cell:
				var q3: Vector3 = q
				if Vector2(q3.x - p.x, q3.z - p.z).length() < min_sep:
					return true
	return false


func _mark(grid: Dictionary, p: Vector3) -> void:
	# الخلية بمقاس أصغر مسافة — كفاية إننا نمنع التطابق
	var cell := Vector2i(int(floor(p.x / 0.9)), int(floor(p.z / 0.9)))
	if not grid.has(cell):
		grid[cell] = []
	(grid[cell] as Array).append(p)
