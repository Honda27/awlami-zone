extends Node
# ٢٩-١٢: LOD للغنائم — ٨٤١٨ عنصر لوت = ٧٤٣ ميجا RSS وقت التوليد.
# التصميم (قرار مهند): العنصر البعيد مش في الشجرة خالص — بيانات بس. القريب هو اللي ليه
# MeshInstance3D. لما اللاعب يبعد، النود بيتشال والبيانات بتفضل (مفيش عنصر بيضيع).
# التركيب: عقدة واحدة، وبعد ما main.gd يعمل اللوت: loot_lod.adopt(node) لكل عنصر.

@export var player_path: NodePath
@export var live_radius_m := 60.0
@export var check_hz := 4.0
@export var max_live := 300

var _recs: Array = []          # [{pos:Vector3, mesh:Mesh, mat:Material, node:Node3D}]
var _acc := 0.0
var _player: Node3D
var _parent: Node
var stats_live := 0
var stats_virtual := 0


func adopt(node: Node3D) -> void:
	if node == null:
		return
	var mi := node as MeshInstance3D
	var mesh: Mesh = mi.mesh if mi != null else null
	var mat: Material = mi.material_override if mi != null else null
	_recs.append({"pos": node.global_position, "mesh": mesh, "mat": mat, "node": node})
	if _parent == null:
		_parent = node.get_parent()


func total() -> int:
	return _recs.size()


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	print("LOOT_LOD on radius=", live_radius_m, " hz=", check_hz, " max_live=", max_live)


func _process(dt: float) -> void:
	_acc += dt
	if _acc < 1.0 / maxf(check_hz, 0.5):
		return
	_acc = 0.0
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	# ١) رتّب حسب المسافة — الأقرب بس اللي بيتعملّه نود
	var idx: Array = []
	idx.resize(_recs.size())
	for i in _recs.size():
		idx[i] = i
	var dists := {}
	for i in _recs.size():
		dists[i] = (_recs[i]["pos"] as Vector3).distance_squared_to(p)
	idx.sort_custom(func(a, b): return dists[a] < dists[b])
	var live := 0
	for k in idx.size():
		var r: Dictionary = _recs[idx[k]]
		var near: bool = float(dists[idx[k]]) <= live_radius_m * live_radius_m and live < max_live
		var n = r["node"]
		if near:
			if n == null or not is_instance_valid(n):
				r["node"] = _materialize(r)
			elif not (n as Node3D).is_inside_tree():
				(n as Node3D).visible = true
			live += 1
		else:
			if n != null and is_instance_valid(n):
				(n as Node3D).queue_free()
				r["node"] = null
	stats_live = live
	stats_virtual = _recs.size() - live


func _materialize(r: Dictionary) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = r["mesh"]
	if r["mat"] != null:
		mi.material_override = r["mat"]
	var host: Node = _parent if (_parent != null and is_instance_valid(_parent)) else self
	host.add_child(mi)
	mi.global_position = r["pos"]
	return mi


func report() -> String:
	return "LOOT_LOD total=%d live=%d virtual=%d rss_mb=%.0f" % [
		_recs.size(), stats_live, stats_virtual,
		float(OS.get_static_memory_usage()) / 1048576.0]
