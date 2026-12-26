extends SceneTree
## تدقيق سجل الأصول — بيشتغل من غير محرر ومن غير واجهة:
##   godot --headless --path . --script tools/asset_audit.gd
## بيطبع سطر واحد بيقيس كل حاجة، وكود الخروج ١ لو فيه مسار ناقص:
##   ASSETS groups=.. files=.. exists=.. no_import=.. missing=.. ms=..
## no_import = الملف موجود لكن استيراده مش جاهز (ResourceLoader.exists = false).

const CAT := preload("res://scripts/asset_catalog.gd")

var total := 0
var exists := 0
var no_import := 0
var missing := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	for g in CAT.group_names():
		_scan(CAT.models(g), true)
		_scan(CAT.textures(g), true)
		_scan(CAT.data(g), false)
	var ms := Time.get_ticks_msec() - t0
	print("ASSETS groups=%d files=%d exists=%d no_import=%d missing=%d ms=%d" % [
		CAT.group_names().size(), total, exists, no_import, missing, ms])
	quit(0 if missing == 0 else 1)


func _scan(paths: Array, want_import: bool) -> void:
	for p in paths:
		total += 1
		var sp := String(p)
		if not FileAccess.file_exists(sp):
			missing += 1
			print("ASSETS missing ", sp)
			continue
		exists += 1
		if want_import and not ResourceLoader.exists(sp):
			no_import += 1
			print("ASSETS no_import ", sp)
