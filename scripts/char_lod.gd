# char_lod.gd — بديل الحاجة الناقصة: rig.gd كان بيحمّل الملف ده ولو مش موجود بيرجع صامت،
# فالشخصية كانت بتفضل دايمًا على أعلى تفصيل. النسخ الجاهزة موجودة (_LOD1/_LOD2 لكل شخصية).
extends Node3D

var rig: Node3D = null
var base := ""
var _lo: Node3D = null
var _lo_path := ""
var _far := 35.0
var _t := 0.0
var _swaps := 0
# ٣٠-١٢: تجاهل صريح بسطر واحد — الشخصيات اللي مالهاش LOD بـ.import بتتجمّع وتتطبع مرة واحدة.
static var _missing: Array = []

func setup(r: Node3D, base_path: String) -> bool:
	rig = r
	base = base_path
	var stem: String = base_path.get_basename()
	for c in [stem + "_LOD2.glb", stem + "_LOD1.glb"]:
		if ResourceLoader.exists(c):
			_lo_path = c
			break
	if _lo_path == "":
		var nm := base_path.get_file().get_basename()
		if not _missing.has(nm):
			_missing.append(nm)
			print("CHARLOD missing n=", _missing.size(), " chars=", _missing, " why=no_LOD_with_import (مفيش .import ⇒ مش بيتصدّر)")
		return false
	var ps: PackedScene = load(_lo_path)
	if ps == null:
		print("CHARLOD load_fail path=", _lo_path)
		return false
	_lo = ps.instantiate()
	_lo.name = "CharLODMesh"
	_lo.visible = false
	add_child(_lo)
	print("CHARLOD ready base=", base_path.get_file(), " lod=", _lo_path.get_file())
	return true

func _process(delta: float) -> void:
	if rig == null or not is_instance_valid(rig) or _lo == null:
		return
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var d: float = cam.global_position.distance_to(rig.global_position)
	var far: bool = d > _far
	if far == _lo.visible:
		return
	_lo.visible = far
	_swaps += 1
	if rig.get("model_node") != null and rig.model_node is Node3D:
		(rig.model_node as Node3D).visible = not far
	print("CHARLOD swap far=", int(far), " dist=", snappedf(d, 0.1), " swaps=", _swaps)
