extends SceneTree
## قياس الصوت المكاني والحجب من غير محرر:
##   godot --headless --path . --script tools/spatial_audio_check.gd
## غرفة فيها جدار، ونفس المصدر في ٣ حالات: قريب · بعيد · ورا الجدار.

const SA := preload("res://scripts/spatial_audio.gd")

var world: Node3D
var src
var cam: Camera3D
var wall: StaticBody3D
var frame := 0
var out: Array = []


func _initialize() -> void:
	world = Node3D.new()
	get_root().add_child(world)
	cam = Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	world.add_child(cam)
	cam.current = true
	wall = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 4, 0.3)
	cs.shape = box
	wall.add_child(cs)
	wall.position = Vector3(0, 2.0, -5.0)
	world.add_child(wall)
	src = SA.new()
	src.max_distance = 100.0
	world.add_child(src)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		4:
			src.global_position = Vector3(0, 1.6, -2.0)
		7:
			out.append("CASE near " + _line())
			src.global_position = Vector3(0, 1.6, -20.0)
		10:
			out.append("CASE far " + _line())
			src.global_position = Vector3(0, 1.6, -8.0)
		13:
			out.append("CASE behind_wall " + _line())
			for l in out:
				print(l)
			return true
	return false


func _line() -> String:
	return "AUDIO3D dist=%.1f att_db=%.1f occluded=%s cutoff_hz=%.0f" % [
		src.last_distance, src.atten_db, str(src.occluded), src.cutoff_hz]
