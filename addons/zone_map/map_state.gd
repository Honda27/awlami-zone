extends Node
class_name MapState
## حالة الخريطة اللي بتفضل طول الماتش. العلامات بتعيش هنا مش في الشاشة،
## فلو الشاشة اتقفلت واتفتحت تاني أو المشهد اتعاد تحميله، العلامات لسه موجودة.

static var markers: Array[Vector2] = []


static func add_marker(p: Vector2) -> void:
	if not markers.has(p):
		markers.append(p)


static func remove_marker(p: Vector2) -> bool:
	var i := markers.find(p)
	if i == -1:
		return false
	markers.remove_at(i)
	return true


static func remove_last() -> Vector2:
	if markers.is_empty():
		return Vector2.INF
	return markers.pop_back()


static func clear() -> void:
	markers.clear()


static func count() -> int:
	return markers.size()
