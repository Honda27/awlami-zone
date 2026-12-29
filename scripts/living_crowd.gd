extends Node3D
# ٢٩-١٢: عالم حي بدون سكربت لكل NPC — أمر مهند: «MultiMesh + AnimationPlayer مشترك».
# الفكرة: كل الأجسام في MultiMesh واحد (draw call واحد)، والحركة دالة واحدة على الزمن
# بتحدّث كل التحويلات في _process. مفيش Node لكل NPC، فمفيش سكربت لكل واحد.

@export var count := 200
@export var radius := 60.0
@export var speed := 1.2
var mm: MultiMesh
var mmi: MultiMeshInstance3D
var _t := 0.0
var _seed_off: Array = []


func build(mesh: Mesh, n: int = -1) -> void:
	if n > 0:
		count = n
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = mesh
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	_seed_off.clear()
	for i in count:
		_seed_off.append(float(i) * 0.61803398875)
	_update(0.0)
	print("CROWD built count=", count, " draw_nodes=1")


func _process(dt: float) -> void:
	_t += dt
	_update(_t)


func _update(t: float) -> void:
	if mm == null:
		return
	for i in count:
		var a: float = _seed_off[i] * TAU + t * speed * 0.05
		var r: float = radius * (0.25 + 0.75 * fmod(_seed_off[i] * 7.0, 1.0))
		var p := Vector3(cos(a) * r, 0.9 + sin(t * 2.0 + _seed_off[i] * 10.0) * 0.04, sin(a) * r)
		var b := Basis(Vector3.UP, -a)
		mm.set_instance_transform(i, Transform3D(b, p))


func bench_draws() -> int:
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
