extends SceneTree
# ============================================================================
# loot_gate.gd — بوابة الغنائم (المرحلة ١: الجدول نفسه).
#
# بتقرأ data/loot/loot_table.json من الشجرة الحقيقية، وتتحقق منه، وتلف مئات
# الآلاف من المرات وتطبع النسب المقاسة جنب المستهدفة. أي انحراف أو خطأ تحقق
# = خروج بكود ١.
#
# المرحلة ٢ (ماتش كامل + اللاعب بيلاقي غنائم) في tools/loot_gate.sh عبر
#   Godot --headless --path . -- --lootgate
# ============================================================================
const LootTable = preload("res://scripts/loot/loot_table.gd")
const N_GROUND := 100000
const N_CHEST := 20000
const N_SUPPLY := 10000
const TOLERANCE := 1.5  # نقطة مئوية مسموحة بين المقاس والمستهدف


func _initialize() -> void:
	var fail := 0
	var tbl = LootTable.new()
	var ok: bool = tbl.load_path()
	var bytes := 0
	if FileAccess.file_exists(LootTable.PATH):
		bytes = FileAccess.get_file_as_bytes(LootTable.PATH).size()
	var st: Dictionary = tbl.stats()
	print("LOOTGATE_TABLE load=%s path=%s bytes=%d items=%d containers=%d pools=%s schema=%s" % [
		str(ok), String(st["path"]), bytes, int(st["items"]), int(st["containers"]),
		str(st["pools"]), String(st["schema"])])
	print("LOOTGATE_TABLE_CATEGORIES ", JSON.stringify(st["categories"]))
	print("LOOTGATE_TABLE_RARITIES ", JSON.stringify(st["rarities"]))
	if not ok:
		print("LOOTGATE_FAIL load")
		quit(1)
		return

	# أنواع الأسلحة اللي الكود بيعرفها: من character.gd نفسه، ولو مش مقدرناش
	# نحمّله (سكربت الرانر مش بيبني المشهد) بنقرا القايمة من نص الملف.
	var kinds: Array = []
	var src := "none"
	var ch = load("res://scripts/character.gd")
	if ch != null and ch.get("WEAPONS") != null:
		kinds = (ch.WEAPONS as Dictionary).keys()
		src = "script"
	else:
		kinds = _kinds_from_text("res://scripts/character.gd")
		src = "text"
	var errs: Array = tbl.validate(kinds)
	print("LOOTGATE_VALIDATE errors=%d kinds=%d source=%s" % [errs.size(), kinds.size(), src])
	for e in errs:
		print("LOOTGATE_ERR ", e)
	fail += errs.size()

	# ---- توزيع البرك: المقاس ضد المستهدف ----
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	fail += _check_pool(tbl, rng, "ground", N_GROUND)
	fail += _check_pool(tbl, rng, "chest", N_CHEST)
	fail += _check_pool(tbl, rng, "supply", N_SUPPLY)

	# ---- نسب النُدرة (معلومة، مش شرط) ----
	for pool in ["ground", "chest", "supply"]:
		var n := 20000
		var rc := {}
		for _i in n:
			var it: Dictionary = tbl.roll(pool, rng)
			if it.is_empty():
				continue
			var r := String(it["rarity"])
			rc[r] = int(rc.get(r, 0)) + 1
		var parts: Array = []
		for r in ["common", "uncommon", "rare", "epic", "legendary"]:
			parts.append("%s=%.2f%%" % [r, 100.0 * float(rc.get(r, 0)) / float(n)])
		print("LOOTGATE_RARITY pool=%s n=%d %s" % [pool, n, " ".join(parts)])

	# ---- الصناديق: عدد اللفات والمحتوى ----
	for id in ["chest", "ammo_box", "supply_drop"]:
		var n2 := 5000
		var total := 0
		var mn := 99
		var mx := 0
		var cat := {}
		for _i in n2:
			var c: Array = tbl.roll_container(id, rng)
			total += c.size()
			mn = mini(mn, c.size())
			mx = maxi(mx, c.size())
			for it in c:
				var k := String(it.get("category", "?"))
				cat[k] = int(cat.get(k, 0)) + 1
		print("LOOTGATE_CONTAINER id=%s n=%d avg_items=%.2f min=%d max=%d categories=%s" % [
			id, n2, float(total) / float(n2), mn, mx, JSON.stringify(cat)])

	# ---- نماذج مقروءة: ٣ صناديق بالحرف ----
	for s in 3:
		var c2: Array = tbl.roll_container("chest", rng)
		var parts2: Array = []
		for it in c2:
			var t := String(it.get("title", it.get("key", "?")))
			var lvl := ""
			if it.has("level"):
				lvl = " L%d" % int(it["level"])
			var amt := ""
			if it.has("amount"):
				amt = " x%d" % int(it["amount"])
			parts2.append("%s(%s)%s%s" % [t, String(it.get("rarity", "?")), lvl, amt])
		print("LOOTGATE_SAMPLE chest%d=%s" % [s + 1, " + ".join(parts2)])

	# ---- نقاط الظهور: خطة على شبكة ٧٠ مبنى (زي الخريطة) ----
	var pts: Array = []
	for i in 70:
		pts.append(Vector3(float(i % 10) * 12.0, 0.0, float(i / 10) * 12.0))
	var plan: Dictionary = tbl.plan(pts, Callable(), rng)
	print("LOOTGATE_PLAN ", JSON.stringify(plan["stats"]))

	print("LOOTGATE_RESULT fail=%d" % fail)
	print("LOOTGATE_OK 1" if fail == 0 else "LOOTGATE_OK 0")
	quit(0 if fail == 0 else 1)


func _check_pool(tbl, rng: RandomNumberGenerator, pool: String, n: int) -> int:
	var cats: Dictionary = (tbl.pools.get(pool, {}) as Dictionary)
	var counts := {}
	for _i in n:
		var it: Dictionary = tbl.roll(pool, rng)
		if it.is_empty():
			continue
		var c := String(it.get("category", "?"))
		counts[c] = int(counts.get(c, 0)) + 1
	var parts: Array = []
	var worst := 0.0
	var bad := 0
	for cat in cats.keys():
		var pct := 100.0 * float(counts.get(String(cat), 0)) / float(n)
		var tgt := float(cats[cat])
		var dev := absf(pct - tgt)
		worst = maxf(worst, dev)
		if dev > TOLERANCE:
			bad += 1
		parts.append("%s=%.2f%%(t=%.0f)" % [String(cat), pct, tgt])
	print("LOOTGATE_POOL pool=%s n=%d %s worst_dev=%.2f bad=%d" % [
		pool, n, " ".join(parts), worst, bad])
	return bad


# قايمة أنواع WEAPONS من نص character.gd — مسار احتياطي لو السكربت مش متحمّل
# (سكربت الرانر بيشتغل قبل أي استيراد لمشهد). نفس الشرط: أي نوع في الجدول
# لازم يكون موجود هنا، وإلا الالتقاط بيرمي.
func _kinds_from_text(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var txt := FileAccess.get_file_as_string(path)
	var start := txt.find("const WEAPONS")
	if start < 0:
		return out
	var body := txt.substr(start)
	var end := body.find("\n}\n")
	if end > 0:
		body = body.substr(0, end)
	var re := RegEx.new()
	re.compile("\"([a-z0-9_]+)\"\\s*:\\s*\\{")
	for m in re.search_all(body):
		var k := m.get_string(1)
		if not out.has(k):
			out.append(k)
	return out
