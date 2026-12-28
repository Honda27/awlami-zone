extends Node2D
class_name MapCanvas
## رسم أرض الخريطة الكاملة: شبكة المناطق ملوّنة بالبيئة + حدود.
## ده المكان اللي الاستوديو يستبدله برسم التضاريس والطرق بتاعهم. الواجهة واحدة:
##   func setup(world_size: Vector2, cells: Array[Rect2], biomes: Array[String])

const COL_DESERT := Color(0.82, 0.72, 0.45)
const COL_FOREST := Color(0.35, 0.55, 0.32)
const COL_SNOW := Color(0.86, 0.90, 0.95)
const COL_OTHER := Color(0.45, 0.45, 0.50)
const COL_LINE := Color(0, 0, 0, 0.25)

var world_size := Vector2(400, 400)
var cells: Array[Rect2] = []
var biomes: Array[String] = []


func setup(w: Vector2, c: Array[Rect2], b: Array[String]) -> void:
	world_size = w
	cells = c
	biomes = b
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, world_size), COL_OTHER, true)
	for i in cells.size():
		var col := COL_OTHER
		var bio: String = biomes[i] if i < biomes.size() else ""
		if bio == "desert":
			col = COL_DESERT
		elif bio == "forest":
			col = COL_FOREST
		elif bio == "snow":
			col = COL_SNOW
		draw_rect(cells[i], col, true)
		draw_rect(cells[i], COL_LINE, false, 0.6)
	draw_rect(Rect2(Vector2.ZERO, world_size), Color(0, 0, 0, 0.8), false, 2.0)
