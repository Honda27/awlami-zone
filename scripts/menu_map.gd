extends Control
# ============================================================================
# ٢٨-١٢ (main ٢٢:٣٦): خريطة صغيرة بشكل الأرض الحقيقي — كنترول مقصوص،
# بياناته من `data/map_masaken_el_salam.json` (نفس اللي البلدة اتبنت منه).
# عرض محلي ٤٠٠ م حوالين المركز (٦٠٠ في وضع الاختبار الكبير).
# ============================================================================
var polys: Array = []
var lines: Array = []
var center := Vector2.ZERO
var view_m := 400.0
var loaded := false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color8(20, 18, 26), true)
	if not loaded:
		return
	var inner := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	var k: float = minf(inner.size.x, inner.size.y) / view_m
	var off: Vector2 = inner.position + inner.size * 0.5 - center * k
	for e in lines:
		var lv: PackedVector2Array = e[0]
		var pv := PackedVector2Array()
		for v in lv:
			pv.append(off + v * k)
		draw_polyline(pv, Color8(58, 52, 40), 2.0)
	for poly in polys:
		var pv2 := PackedVector2Array()
		for v in poly:
			pv2.append(off + v * k)
		draw_colored_polygon(pv2, Color8(107, 90, 62))
	for e2 in lines:
		var lv2: PackedVector2Array = e2[0]
		if float(e2[1]) < 10.0:
			continue
		var pv3 := PackedVector2Array()
		for v in lv2:
			pv3.append(off + v * k)
		draw_polyline(pv3, Color8(96, 88, 70), 3.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color8(74, 63, 44), false, 1.0)
