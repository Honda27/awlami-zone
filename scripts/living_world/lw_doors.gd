extends RefCounted
# ٢٩-١٢: أبواب حيّة — أصغر لحظة «العالم حي» في اللعبة.
#
# الملكية: النظام ده بيشتغل على **أي نود اسمه فيه door** بغض النظر عن مين عمله.
#   - دلوقتي: الأبواب اللي بيضيفها هو بنفسه على مباني LW_KIT_STREET (ملك طبقة الحياة).
#   - بعدين: لما وكيل الخريطة يصدّر أبوابها كنودات منفصلة، نفس الكود هيشتغل عليها.
#
# مفيش مسح ومفيش لمس لملفات الخريطة.

const RANGE_M := 2.5
const OPEN_DEG := 90.0
const DOOR_W := 1.2
const DOOR_H := 2.2
const DOOR_T := 0.10

var root: Node3D = null
var doors: Array = []          # {node, closed_deg, open, pivot}
var _last_report_ms := 0


func _init(_host) -> void:
	pass


func build(host_node: Node3D, buildings_root: Node3D) -> void:
	root = Node3D.new()
	root.name = "LW_Doors"
	host_node.add_child(root)
	if buildings_root == null:
		print("LW_DOORS no_buildings")
		return
	var mi := 0
	for b in buildings_root.get_children():
		var bn := b as Node3D
		if bn == null:
			continue
		_add_door(bn)
		mi += 1
		if mi >= 12:
			break
	print("LW_DOORS built=", doors.size(), " buildings_scanned=", mi)


func _add_door(building: Node3D) -> void:
	var ab := _world_aabb(building)
	if ab.size.x <= 0.0 and ab.size.z <= 0.0:
		return
	# الباب على الوش الجنوبي (أقل z) في منتصف العرض، على الأرض.
	var px := ab.get_center().x
	var pz := ab.position.z + 0.06
	var py := ab.position.y
	var pivot := Node3D.new()
	pivot.name = "door_" + String(building.name)
	pivot.global_position = Vector3(px, py, pz)
	root.add_child(pivot)
	var dmi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(DOOR_W, DOOR_H, DOOR_T)
	dmi.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.42, 0.28, 0.16)
	mt.roughness = 0.9
	dmi.material_override = mt
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# الميش مزحوز لنص العرض عشان الدوران يبقى على المفصلة (الحرف).
	dmi.position = Vector3(DOOR_W * 0.5, DOOR_H * 0.5, 0.0)
	pivot.add_child(dmi)
	doors.append({"node": dmi, "pivot": pivot, "closed_deg": 0.0, "open": false,
		"path": String(pivot.get_path())})


func _world_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var m := c as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var a: AABB = m.global_transform * m.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


func tick(_delta: float, ref_pos: Vector3) -> void:
	if doors.is_empty():
		return
	var best := -1
	var best_d := 1e9
	for i in doors.size():
		var d: Dictionary = doors[i]
		var pv: Node3D = d["pivot"]
		if pv == null or not is_instance_valid(pv):
			continue
		var dist := ref_pos.distance_to(pv.global_position)
		if dist < best_d:
			best_d = dist
			best = i
	if best < 0:
		return
	var dd: Dictionary = doors[best]
	var pv2: Node3D = dd["pivot"]
	var before := rad_to_deg(pv2.rotation.y)
	if best_d <= RANGE_M and not bool(dd["open"]):
		pv2.rotation.y = deg_to_rad(OPEN_DEG)
		dd["open"] = true
		doors[best] = dd
		print("DOOR_ANGLE before=", snappedf(before, 0.1), " after=", snappedf(rad_to_deg(pv2.rotation.y), 0.1), " node=", dd["path"])
		print("INTERACT_DOOR open=ok range_m=", snappedf(best_d, 0.01), " door=", dd["path"])
	var now := Time.get_ticks_msec()
	if now - _last_report_ms >= 4000:
		_last_report_ms = now
		var opened := 0
		for d2 in doors:
			if bool(d2["open"]):
				opened += 1
		print("LW_DOORS total=", doors.size(), " opened=", opened, " nearest_m=", snappedf(best_d, 0.01), " range_m=", RANGE_M)


func status() -> Dictionary:
	var opened := 0
	for d in doors:
		if bool(d["open"]):
			opened += 1
	return {"total": doors.size(), "opened": opened}
