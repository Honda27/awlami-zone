extends RefCounted
# 26-12 (main ٦:٤٨): «مفيش تكستشر خالص» — `load()` بيرجع null لأي ملف استيراده
# مش جوه الحزمة ("No loader found"), فكل الخامات بتطلع رمادي.
# المسؤولية هنا واحدة: ترجّع Texture2D من المسار. لو الاستيراد ناقص، تقرا الملف
# نفسه (png/jpg/webp) وتبني ImageTexture. الكاش مرة واحدة لكل مسار.

static var _cache: Dictionary = {}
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
		print("TEX_MISSING path=", path)
	else:
		print("TEX_OK path=", path, " via=", via, " px=", t.get_width(), "x", t.get_height())
	return t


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
				var base := f.split("-")[0]
				if not _ctex_index.has(base):
					_ctex_index[base] = dir + "/" + f
	var hit: String = _ctex_index.get(path.get_file(), "")
	if hit == "":
		return null
	return load(hit) as Texture2D
