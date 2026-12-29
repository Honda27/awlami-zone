class_name BuildKit
extends RefCounted
# كيت البناء المودولار — كل المقاسات بالمتر الحقيقي، والمصدر الوحيد للأرقام.
# الطابق 3.00 م · الباب 2.10 × 0.90 م · الشباك 1.20 × 1.20 م (قاعدته 0.90 م) · الجدار 0.24 م.

const FLOOR_H := 3.0
const WALL_T := 0.24
const MOD := 3.0
const DOOR_W := 0.90
const DOOR_H := 2.10
const WIN_W := 1.20
const WIN_H := 1.20
const WIN_SILL := 0.90


class Batch:
	var boxes := {}          # mat -> Array[[Transform3D, Vector3]]
	var colliders: Array = []
	var stats := {"walls": 0, "doors": 0, "windows": 0, "slabs": 0, "leaves": 0}

	func box(mat: String, center: Vector3, size: Vector3, basis := Basis.IDENTITY, collide := true) -> void:
		if not boxes.has(mat):
			boxes[mat] = []
		boxes[mat].append([Transform3D(basis, center), size])
		if collide:
			colliders.append([Transform3D(basis, center), size])


static func commit(b: Batch, parent: Node3D, mats: Dictionary) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "KitBody"
	for mat_name in b.boxes.keys():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for item in b.boxes[mat_name]:
			var bm := BoxMesh.new()
			bm.size = item[1]
			st.append_from(bm, 0, item[0])
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mats.get(mat_name, mats.get("wall"))
		parent.add_child(mi)
	# ٢٩-١٠ (main ١٠:٤٠): ٩٨٬٦٩٧ CollisionShape3D = ٩٨٬٦٩٧ نود وده اللي بيفجّر الرام.
	# الحل المقاس: تجميع صناديق كل خلية ٨ م في ConcavePolygonShape3D واحد (backface_collision).
	# جرّبت ٣٢ م الأول: ١٧٢/٢٠٠ شعاع بس (الشكل كان بيبلع ٣٩٩ ألف مثلث ومش بيرجّعها كلها).
	# بـ٨ م: **٢٠٠/٢٠٠ شعاع مطابق** — نفس التصادم بالحرف، والأشكال نزلت من ٣٢٬٤٤٦ لـ١٬٥٨٢.
	var _cells := {}
	for c in b.colliders:
		var _t: Transform3D = c[0]
		var _sz: Vector3 = c[1]
		var _key := Vector2i(int(floor(_t.origin.x / 8.0)), int(floor(_t.origin.z / 8.0)))
		if not _cells.has(_key):
			_cells[_key] = PackedVector3Array()
		var _arr: PackedVector3Array = _cells[_key]
		var _h := _sz * 0.5
		var _p := [
			_t * Vector3(-_h.x, -_h.y, -_h.z), _t * Vector3(_h.x, -_h.y, -_h.z),
			_t * Vector3(_h.x, -_h.y, _h.z), _t * Vector3(-_h.x, -_h.y, _h.z),
			_t * Vector3(-_h.x, _h.y, -_h.z), _t * Vector3(_h.x, _h.y, -_h.z),
			_t * Vector3(_h.x, _h.y, _h.z), _t * Vector3(-_h.x, _h.y, _h.z),
		]
		var _tri := [0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 1, 5, 0, 5, 4,
			1, 2, 6, 1, 6, 5, 2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7]
		for _k in _tri:
			_arr.append(_p[_k])
		_cells[_key] = _arr
	var _nshape := 0
	for _key2 in _cells.keys():
		var _fa: PackedVector3Array = _cells[_key2]
		if _fa.is_empty():
			continue
		var _shape := ConcavePolygonShape3D.new()
		_shape.set_faces(_fa)
		_shape.backface_collision = true
		var _cs := CollisionShape3D.new()
		_cs.shape = _shape
		body.add_child(_cs)
		_nshape += 1
	print("KIT_COLLIDE boxes=", b.colliders.size(), " shapes=", _nshape, " tris=", b.colliders.size() * 12)
	parent.add_child(body)
	return body


# جدار من خلايا 3 م. kinds: "s" صلب · "d" باب · "w" شباك
static func wall_row(b: Batch, start: Vector3, dir: Vector3, cells: int, kinds: Array, mat := "wall") -> void:
	var along_x := absf(dir.x) > 0.5
	for k in cells:
		var kind: String = kinds[k] if k < kinds.size() else "s"
		var c := start + dir * (MOD * (k + 0.5))
		var size_x := MOD if along_x else WALL_T
		var size_z := WALL_T if along_x else MOD
		var tall := Vector3(size_x, FLOOR_H, size_z)
		match kind:
			"d":
				var pier := (MOD - DOOR_W) * 0.5
				var off := Vector3(dir.x * (DOOR_W * 0.5 + pier * 0.5), 0.0, dir.z * (DOOR_W * 0.5 + pier * 0.5))
				var px := (pier if along_x else WALL_T)
				var pz := (WALL_T if along_x else pier)
				b.box(mat, c + off + Vector3(0, FLOOR_H * 0.5, 0), Vector3(px, FLOOR_H, pz))
				b.box(mat, c - off + Vector3(0, FLOOR_H * 0.5, 0), Vector3(px, FLOOR_H, pz))
				var lintel_h := FLOOR_H - DOOR_H
				b.box(mat, c + Vector3(0, DOOR_H + lintel_h * 0.5, 0), Vector3(size_x, lintel_h, size_z))
				# حلوق الباب — بارزة 2 سم عشان الحرف يبان
				var frame_t := 0.08
				var side := Vector3(dir.x * (DOOR_W * 0.5 + frame_t * 0.5), 0.0, dir.z * (DOOR_W * 0.5 + frame_t * 0.5))
				var fx := (frame_t if along_x else WALL_T + 0.04)
				var fz := (WALL_T + 0.04 if along_x else frame_t)
				b.box("trim", c + side + Vector3(0, DOOR_H * 0.5, 0), Vector3(fx, DOOR_H, fz), Basis.IDENTITY, false)
				b.box("trim", c - side + Vector3(0, DOOR_H * 0.5, 0), Vector3(fx, DOOR_H, fz), Basis.IDENTITY, false)
				b.box("trim", c + Vector3(0, DOOR_H + frame_t * 0.5, 0), Vector3(size_x, frame_t, WALL_T + 0.04), Basis.IDENTITY, false)
				b.stats["doors"] += 1
			"w":
				var head_h := FLOOR_H - WIN_SILL - WIN_H
				b.box(mat, c + Vector3(0, WIN_SILL * 0.5, 0), Vector3(size_x, WIN_SILL, size_z))
				b.box(mat, c + Vector3(0, WIN_SILL + WIN_H + head_h * 0.5, 0), Vector3(size_x, head_h, size_z))
				var wp := (MOD - WIN_W) * 0.5
				var woff := Vector3(dir.x * (WIN_W * 0.5 + wp * 0.5), 0.0, dir.z * (WIN_W * 0.5 + wp * 0.5))
				var wx := (wp if along_x else WALL_T)
				var wz := (WALL_T if along_x else wp)
				b.box(mat, c + woff + Vector3(0, WIN_SILL + WIN_H * 0.5, 0), Vector3(wx, WIN_H, wz))
				b.box(mat, c - woff + Vector3(0, WIN_SILL + WIN_H * 0.5, 0), Vector3(wx, WIN_H, wz))
				# حلق غاطس + عتبة بارزة
				var fr := 0.07
				var out_n := WALL_T * 0.5 + 0.045
				var side_off := Vector3(dir.x * (WIN_W * 0.5 + fr * 0.5), 0.0, dir.z * (WIN_W * 0.5 + fr * 0.5))
				var fx2 := (fr if along_x else WALL_T + 0.05)
				var fz2 := (WALL_T + 0.05 if along_x else fr)
				b.box("trim", c + side_off + Vector3(0, WIN_SILL + WIN_H * 0.5, 0), Vector3(fx2, WIN_H, fz2), Basis.IDENTITY, false)
				b.box("trim", c - side_off + Vector3(0, WIN_SILL + WIN_H * 0.5, 0), Vector3(fx2, WIN_H, fz2), Basis.IDENTITY, false)
				b.box("trim", c + Vector3(0, WIN_SILL + WIN_H + fr * 0.5, 0), Vector3(size_x, fr, WALL_T + 0.05), Basis.IDENTITY, false)
				var sill_o := Vector3(dir.x * 0.06, 0.0, dir.z * 0.06)
				b.box("trim", c + sill_o + Vector3(0, WIN_SILL - 0.04, 0), Vector3(size_x * 0.0 + (WIN_W + 0.26 if along_x else WALL_T + 0.16), 0.08, (WALL_T + 0.16 if along_x else WIN_W + 0.26)), Basis.IDENTITY, false)
				b.stats["windows"] += 1
			_:
				b.box(mat, c + Vector3(0, FLOOR_H * 0.5, 0), tall)
				b.stats["walls"] += 1


# ضلفة الباب مفتوحة — الباب نفسه 2.10 × 0.90
static func door_leaf(b: Batch, hinge: Vector3, dir: Vector3, open_deg := 78.0) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(open_deg)) * Basis(Vector3.UP, atan2(dir.x, dir.z))
	var local := Vector3(DOOR_W * 0.5, DOOR_H * 0.5, 0.0)
	var center := hinge + basis * local
	b.box("door", center, Vector3(DOOR_W - 0.02, DOOR_H - 0.02, 0.06), basis, false)
	b.stats["leaves"] += 1


# بيت كامل: w×d خلايا (3 م للخلية) × floors طوابق. door_side: 0 أمامي · 1 يمين · 2 خلفي · 3 شمال
static func house(b: Batch, origin: Vector3, w: int, d: int, floors: int, rng: RandomNumberGenerator, door_side := 0, wall_mat := "wall", roof_kind := "flat") -> Dictionary:
	var span_x := w * MOD
	var span_z := d * MOD
	# قاعدة خرسانة
	# القاعدة بتمتد تحت الأرض 4 م عشان مفيش فراغ على المنحدرات
	b.box("concrete", origin + Vector3(0, -1.9, 0), Vector3(span_x + 0.5, 4.4, span_z + 0.5), Basis.IDENTITY, false)
	for f in floors:
		var y0 := origin.y + f * FLOOR_H
		if f > 0:
			b.box("concrete", Vector3(origin.x, y0 - 0.15, origin.z), Vector3(span_x, 0.3, span_z))
			b.stats["slabs"] += 1
		var front := PackedStringArray()
		var back := PackedStringArray()
		var left := PackedStringArray()
		var right := PackedStringArray()
		for k in w:
			front.append("d" if (f == 0 and door_side == 0 and k == int(w / 2)) else ("w" if rng.randf() < 0.55 else "s"))
			back.append("w" if rng.randf() < 0.5 else "s")
		for k in d:
			left.append("d" if (f == 0 and door_side == 3 and k == int(d / 2)) else ("w" if rng.randf() < 0.5 else "s"))
			right.append("d" if (f == 0 and door_side == 1 and k == int(d / 2)) else ("w" if rng.randf() < 0.5 else "s"))
		if f == 0 and door_side == 2:
			back[int(d / 2) if d > 1 else 0] = "d"
		var base := Vector3(origin.x, y0, origin.z)
		wall_row(b, base + Vector3(-span_x * 0.5 + MOD * 0.5, 0, span_z * 0.5), Vector3(1, 0, 0), w, front, wall_mat)
		wall_row(b, base + Vector3(-span_x * 0.5 + MOD * 0.5, 0, -span_z * 0.5), Vector3(1, 0, 0), w, back, wall_mat)
		wall_row(b, base + Vector3(-span_x * 0.5, 0, -span_z * 0.5 + MOD * 0.5), Vector3(0, 0, 1), d, left, wall_mat)
		wall_row(b, base + Vector3(span_x * 0.5, 0, -span_z * 0.5 + MOD * 0.5), Vector3(0, 0, 1), d, right, wall_mat)
		# ضلفة باب الدور الأرضي
		if f == 0:
			match door_side:
				0:
					door_leaf(b, base + Vector3(-DOOR_W * 0.5 + (int(w / 2) - int(w / 2)) * MOD, 0, span_z * 0.5), Vector3(1, 0, 0))
				1:
					door_leaf(b, base + Vector3(span_x * 0.5, 0, span_z * 0.5 - MOD * (int(d / 2) + 0.5) + DOOR_W * 0.5), Vector3(0, 0, -1))
				2:
					door_leaf(b, base + Vector3(-span_x * 0.5 + MOD * (int(w / 2) + 0.5) - DOOR_W * 0.5, 0, -span_z * 0.5), Vector3(1, 0, 0))
				3:
					door_leaf(b, base + Vector3(-span_x * 0.5, 0, -span_z * 0.5 + MOD * (int(d / 2) + 0.5) - DOOR_W * 0.5), Vector3(0, 0, 1))
	# بلاكة قاعدة غامقة + كورنيش تحت السطح
	# 22-12: البلاكة كانت بتخلص عند منسوب البيت، فلما الأرض بتنزل تحتها كان بيبان فراغ تحتها.
	# بقت بتمتد ٠٫٨٥ م تحت المنسوب — نفس وشها العلوي بالظبط، بس مدفونة في الأرض على المنحدرات.
	var plinth_h := 0.55
	var plinth_sink := 0.85
	b.box("plinth", Vector3(origin.x, origin.y + plinth_h * 0.5 - plinth_sink * 0.5, origin.z + span_z * 0.5 + 0.05), Vector3(span_x + 0.7, plinth_h + plinth_sink, WALL_T + 0.10), Basis.IDENTITY, false)
	b.box("plinth", Vector3(origin.x, origin.y + plinth_h * 0.5 - plinth_sink * 0.5, origin.z - span_z * 0.5 - 0.05), Vector3(span_x + 0.7, plinth_h + plinth_sink, WALL_T + 0.10), Basis.IDENTITY, false)
	b.box("plinth", Vector3(origin.x + span_x * 0.5 + 0.05, origin.y + plinth_h * 0.5 - plinth_sink * 0.5, origin.z), Vector3(WALL_T + 0.10, plinth_h + plinth_sink, span_z + 0.7), Basis.IDENTITY, false)
	b.box("plinth", Vector3(origin.x - span_x * 0.5 - 0.05, origin.y + plinth_h * 0.5 - plinth_sink * 0.5, origin.z), Vector3(WALL_T + 0.10, plinth_h + plinth_sink, span_z + 0.7), Basis.IDENTITY, false)
	# السقف — نوعين: مستوي بحاجز (بلدي) أو جمالون قرميد
	var top := origin.y + floors * FLOOR_H
	var corn_h := 0.22
	b.box("trim", Vector3(origin.x, top - corn_h * 0.5, origin.z + span_z * 0.5 + 0.09), Vector3(span_x + 0.9, corn_h, WALL_T + 0.20), Basis.IDENTITY, false)
	b.box("trim", Vector3(origin.x, top - corn_h * 0.5, origin.z - span_z * 0.5 - 0.09), Vector3(span_x + 0.9, corn_h, WALL_T + 0.20), Basis.IDENTITY, false)
	b.box("trim", Vector3(origin.x + span_x * 0.5 + 0.09, top - corn_h * 0.5, origin.z), Vector3(WALL_T + 0.20, corn_h, span_z + 0.9), Basis.IDENTITY, false)
	b.box("trim", Vector3(origin.x - span_x * 0.5 - 0.09, top - corn_h * 0.5, origin.z), Vector3(WALL_T + 0.20, corn_h, span_z + 0.9), Basis.IDENTITY, false)
	b.box("roof", Vector3(origin.x, top + 0.15, origin.z), Vector3(span_x + 0.6, 0.3, span_z + 0.6))
	b.stats["slabs"] += 1
	if roof_kind == "tile":
		var rise := span_z * 0.24
		var half := span_z * 0.5 + 0.35
		var slope_len := sqrt(half * half + rise * rise)
		var ang := atan2(rise, half)
		for sg in [-1.0, 1.0]:
			var rb := Basis(Vector3.RIGHT, ang * float(sg))
			b.box("roof_tile", Vector3(origin.x, top + 0.3 + rise * 0.5, origin.z + sg * half * 0.5), Vector3(span_x + 0.7, 0.16, slope_len), rb, false)
		# نهايات الجملون: مثلث بدرجات
		var steps := 5
		var dz := span_z / float(steps)
		for j in steps:
			var zc: float = -span_z * 0.5 + dz * (float(j) + 0.5)
			var hh := rise * (1.0 - absf(zc) / (span_z * 0.5))
			if hh > 0.03:
				b.box(wall_mat, Vector3(origin.x - span_x * 0.5, top + 0.3 + hh * 0.5, origin.z + zc), Vector3(WALL_T, hh, dz), Basis.IDENTITY, false)
				b.box(wall_mat, Vector3(origin.x + span_x * 0.5, top + 0.3 + hh * 0.5, origin.z + zc), Vector3(WALL_T, hh, dz), Basis.IDENTITY, false)
		b.stats["slabs"] += 2
	else:
		var par := 0.8
		b.box(wall_mat, Vector3(origin.x, top + 0.3 + par * 0.5, origin.z + span_z * 0.5), Vector3(span_x + 0.6, par, 0.2))
		b.box(wall_mat, Vector3(origin.x, top + 0.3 + par * 0.5, origin.z - span_z * 0.5), Vector3(span_x + 0.6, par, 0.2))
		b.box(wall_mat, Vector3(origin.x + span_x * 0.5, top + 0.3 + par * 0.5, origin.z), Vector3(0.2, par, span_z + 0.6))
		b.box(wall_mat, Vector3(origin.x - span_x * 0.5, top + 0.3 + par * 0.5, origin.z), Vector3(0.2, par, span_z + 0.6))
		if roof_kind == "stair":
			# بيت السلم — علبة طالعة من السطح
			var sx: float = minf(2.4, span_x * 0.45)
			b.box(wall_mat, Vector3(origin.x + span_x * 0.25, top + 0.3 + 1.25, origin.z - span_z * 0.2), Vector3(sx, 2.5, 2.0))
			b.box("roof", Vector3(origin.x + span_x * 0.25, top + 0.3 + 2.55, origin.z - span_z * 0.2), Vector3(sx + 0.3, 0.16, 2.3), Basis.IDENTITY, false)
	return {
		"footprint_m": Vector2(span_x, span_z),
		"height_m": floors * FLOOR_H + 0.3,
		"floors": floors,
		"door_h": DOOR_H,
		"door_w": DOOR_W,
	}
