extends RefCounted
# 26-12 (main ٦:٤٨): «مفيش تكستشر خالص» — `load()` بيرجع null لأي ملف استيراده
# مش جوه الحزمة ("No loader found"), فكل الخامات بتطلع رمادي.
# المسؤولية هنا واحدة: ترجّع Texture2D من المسار. لو الاستيراد ناقص، تقرا الملف
# نفسه (png/jpg/webp) وتبني ImageTexture. الكاش مرة واحدة لكل مسار.

static var _cache: Dictionary = {}
# ٣٠-١٢ (main): مين اتظبط بأي طريقة — import / file / ctex / fallback.
# الفرق بينهم هو الفرق بين «الاستيراد شغال» و«اللعبة بتنجّي نفسها».
static var _via: Dictionary = {}
static var _order: Array = []
static var _ctex_index: Dictionary = {}
static var _ctex_scanned := false


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var imported := ResourceLoader.exists(path)
	var t: Texture2D = null
	if imported:
		t = load(path) as Texture2D
	var via := "import"
	if t == null:
		t = _from_file(path)
		via = "file"
	if t == null:
		t = _from_ctex(path)
		via = "ctex"
	_cache[path] = t
	if t == null:
		# آخر شبكة أمان: مادة بملمس null بتقتل خيط الريندر على أندرويد
		# ("Parameter material is null"). بدل ما الـActivity يتقفل، بندّي ١×١
		# رمادي والغياب بيفضل مكتوب في اللوج.
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.5, 0.5, 0.5))
		t = ImageTexture.create_from_image(img)
		_cache[path] = t
		_via[path] = "fallback"
		_order.append(path)
		print("TEX_FALLBACK path=", path, " via=fallback (١×١ رمادي — الأصل مش في الحزمة)")
		return t
	if t == null:
		print("TEX_MISSING path=", path)
	else:
		print("TEX_OK path=", path, " via=", via, " px=", t.get_width(), "x", t.get_height())
	_via[path] = via
	_order.append(path)
	return t


static func dump_last(n: int) -> void:
	# ٣٠-١٢ (main): آخر n تكستشر اتحمّلوا — بالمسار والطريقة والمقاس، سطر لكل واحد.
	var start: int = maxi(_order.size() - n, 0)
	for i in range(start, _order.size()):
		var p2: String = String(_order[i])
		var t2 = _cache.get(p2)
		var px := -1
		var py := -1
		if t2 != null and t2 is Texture2D:
			px = (t2 as Texture2D).get_width()
			py = (t2 as Texture2D).get_height()
		print("TEX_PARAM ", p2.get_file(), " path=", p2, " via=", String(_via.get(p2, "?")), " px=", px, "x", py)


static func _from_file(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	var ext := path.get_extension().to_lower()
	if ext == "png":
		err = img.load_png_from_buffer(bytes)
	elif ext == "jpg" or ext == "jpeg":
		err = img.load_jpg_from_buffer(bytes)
	elif ext == "webp":
		err = img.load_webp_from_buffer(bytes)
	if err != OK:
		return null
	return ImageTexture.create_from_image(img)


# الحزمة المصدَّرة فيها `.ctex` بس (مفيش ملف خام ولا remap) — بنلاقي المستورد
# بنفس اسم الملف في .godot/imported ونحمّله.
static func _from_ctex(path: String) -> Texture2D:
	if not _ctex_scanned:
		_ctex_scanned = true
		var dir := "res://.godot/imported"
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				if not f.ends_with(".ctex"):
					continue
				# ٢٦-١٢ (main ٩:١٠): `split("-")[0]` كان بيقصّ أي اسم فيه شرطة
				# ("road-crossroad_0.png-<hash>.ctex" ⇒ "road") فبلاطات المدينة كلها
				# كانت بتطلع null. الهاش هو آخر ٣٢ حرف بعد آخر شرطة.
				var stem := f.get_basename()
				var base := stem.substr(0, stem.rfind("-"))
				if not _ctex_index.has(base):
					_ctex_index[base] = dir + "/" + f
	var hit: String = _ctex_index.get(path.get_file(), "")
	if hit == "":
		return null
	return load(hit) as Texture2D
