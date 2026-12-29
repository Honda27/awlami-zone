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


static func commit(b: Batch, parent: Node3D, mats: Dictionary, opts := {}) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "KitBody"
	var _kit_meshes := 0
	var _kit_verts := 0
	var _kit_bytes := 0
	# ٢٩-١٢: العدّادين الاتنين بيتحسبوا في نفس العملية — ممنوع مقارنة بين عمليتين.
	var _ab_merged := 0
	var _ab_mm := 0
	var _ab_boxes := 0
	# ٢٩-١٢ (main ٦:٠٨): مسار MultiMesh — نفس الصناديق بالحرف، بس التحويل لكل نسخة (٦٤ بايت)
	# بدل دمج الرؤوس (٤٣٢ بايت للصندوق). صفر تغيير في الشكل. ورا فلاج لحد ما يتقاس.
	# ٢٩-١٢: مسار MultiMesh بقى الافتراضي (٧٥ ميجا أقل لنفس الصناديق).
	# `--kitmerged` بترجّع الدمج القديم للمقارنة بس.
	var _use_mm: bool = not OS.get_cmdline_user_args().has("--kitmerged")
	for mat_name in b.boxes.keys():
		if _use_mm:
			var _bm := BoxMesh.new()
			_bm.size = Vector3.ONE
			var _mm := MultiMesh.new()
			_mm.transform_format = MultiMesh.TRANSFORM_3D
			_mm.mesh = _bm
			var _items: Array = b.boxes[mat_name]
			_mm.instance_count = _items.size()
			for _i in _items.size():
				var _it = _items[_i]
				var _t: Transform3D = _it[0]
				var _sz: Vector3 = _it[1]
				_mm.set_instance_transform(_i, Transform3D(_t.basis * Basis.from_scale(_sz), _t.origin))
			var _mmi := MultiMeshInstance3D.new()
			_mmi.multimesh = _mm
			_mmi.material_override = mats.get(mat_name, mats.get("wall"))
			parent.add_child(_mmi)
			_kit_meshes += 1
			_kit_verts += 24 * _items.size()
			_kit_bytes += _items.size() * 64
			_ab_boxes += _items.size()
			_ab_merged += _items.size() * (24 * 12 + 36 * 4)
			_ab_mm += _items.size() * 64
			continue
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
		_kit_meshes += 1
		var _a = mi.mesh.surface_get_arrays(0)
		var _v: PackedVector3Array = _a[Mesh.ARRAY_VERTEX]
		var _ix: PackedInt32Array = _a[Mesh.ARRAY_INDEX]
		_kit_verts += _v.size()
		_kit_bytes += _v.size() * 12 + _ix.size() * 4
		_ab_boxes += b.boxes[mat_name].size()
		_ab_merged += _v.size() * 12 + _ix.size() * 4
		_ab_mm += b.boxes[mat_name].size() * 64
	# ٢٩-١٠ (main ١٠:٥٥): كل صندوق كان بيعمل BoxShape3D جديد — ٩٨٬٦٩٧ مورد بدل ٢١.
	# بنتقاسم المورد بالمقاس: نفس النودز، نفس الأشكال، نفس التصادم بالحرف.
	# (كل مقارنة هنا ببذرة ثابتة --seed=12345 — من غيرها الأرقام باطلة.)
	var _shape_by_size := {}
	var _stream: bool = bool(opts.get("stream", false))
	if _stream:
		# ٢٩-١٢: نفس البيانات، بس الأشكال بتتولد حول اللاعب بدل مرة واحدة.
		var st := Streamer.new()
		st.name = "KitColliders"
		body.add_child(st)
		st.setup(b.colliders, float(opts.get("radius", STREAM_RADIUS)), int(opts.get("budget", STREAM_BUDGET)), opts.get("game", null), body)
		_shape_by_size = st.shapes
	else:
		for c in b.colliders:
			var _sz: Vector3 = c[1]
			var _key := Vector3(snappedf(_sz.x, 0.001), snappedf(_sz.y, 0.001), snappedf(_sz.z, 0.001))
			var _shape: BoxShape3D
			if _shape_by_size.has(_key):
				_shape = _shape_by_size[_key]
			else:
				_shape = BoxShape3D.new()
				_shape.size = _key
				_shape_by_size[_key] = _shape
			var cs := CollisionShape3D.new()
			cs.shape = _shape
			cs.transform = c[0]
			body.add_child(cs)
	print("KIT_SHARE boxes=", b.colliders.size(), " unique_shapes=", _shape_by_size.size(),
		" unique_meshes=", _kit_meshes, " unique_materials=", b.boxes.size(), " verts=", _kit_verts,
		" mesh_bytes=", _kit_bytes, " ab_boxes=", _ab_boxes, " ab_merged_mb=", snappedf(_ab_merged / 1048576.0, 0.1),
		" ab_mm_mb=", snappedf(_ab_mm / 1048576.0, 0.1), " mode=", ("stream" if _stream else "all"))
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


# ═══════════════════════════════════════════════════════════════════════════
# ٢٩-١٢ (main ١١:٣٧): الكولایدر كان بيتولد كله مرة واحدة ⇒ OOM في scene=full.
# الميش بيفضل زي ما هو (العرض رخيص)، والكولایدر بيتولد حول اللاعب جوه ٨٠ م بس،
# بميزانية ٥٠ شكل/فريم. البيانات (Transform + المقاس) بتتبني مرة واحدة.
# ═══════════════════════════════════════════════════════════════════════════
const STREAM_RADIUS := 80.0
const STREAM_DROP := 100.0
const STREAM_BUDGET := 50
const STREAM_CELL := 20.0


class Streamer extends Node3D:
	var boxes: Array = []          # [[Transform3D, Vector3], ...]
	var shapes := {}               # Vector3(مقاس مقرّب) -> BoxShape3D
	var keys: Array = []           # مقاس مقرّب لكل صندوق (نفس ترتيب boxes)
	var grid := {}                 # Vector2i -> Array[int]
	var active := {}               # int -> CollisionShape3D
	var radius := 80.0
	var drop_radius := 100.0
	var budget := 50
	var game: Node = null
	var player: Node3D = null
	# ٢٩-١٢: الأشكال لازم تكون أبناء CollisionObject3D مباشرة — Streamer نفسه Node3D،
	# فلو الأشكال اتضافت عليه الفيزياء بتتجاهلها (المرجع بيضرب صندوق والمتدفق بيعدّيه).
	var owner_body: Node3D = null
	var max_frame_added := 0
	var total_added := 0
	var total_removed := 0
	var _add_q: Array = []
	var _rem_q: Array = []
	var _last_pos := Vector3(1e9, 1e9, 1e9)
	var _reports := 0

	func setup(list: Array, r: float, bud: int, g: Node, ob: Node3D = null) -> void:
		boxes = list
		radius = r
		budget = bud
		game = g
		owner_body = ob
		for i in boxes.size():
			var sz: Vector3 = boxes[i][1]
			var key := Vector3(snappedf(sz.x, 0.001), snappedf(sz.y, 0.001), snappedf(sz.z, 0.001))
			if not shapes.has(key):
				var s := BoxShape3D.new()
				s.size = key
				shapes[key] = s
			keys.append(key)
			var xf: Transform3D = boxes[i][0]
			var cell := Vector2i(floori(xf.origin.x / STREAM_CELL), floori(xf.origin.z / STREAM_CELL))
			if not grid.has(cell):
				grid[cell] = []
			(grid[cell] as Array).append(i)
		print("KIT_STREAM_SETUP boxes=", boxes.size(), " cells=", grid.size(),
			" unique_shapes=", shapes.size(), " radius_m=", radius, " drop_m=", drop_radius,
			" budget_per_frame=", budget, " cell_m=", STREAM_CELL)

	var _diag := {}                # int -> نص قطر الصندوق أفقيًا (مع الدوران)

	func _half_diag(i: int) -> float:
		if _diag.has(i):
			return _diag[i]
		var xf: Transform3D = boxes[i][0]
		var sz: Vector3 = boxes[i][1]
		var bx: Vector3 = xf.basis.x * sz.x
		var bz: Vector3 = xf.basis.z * sz.z
		var h := 0.5 * Vector2(bx.x + bz.x, bx.z + bz.z).length() + 0.5 * absf(xf.basis.y.y) * sz.y
		_diag[i] = h
		return h

	func _plan(pp: Vector3) -> void:
		var want := {}
		var r2 := radius * radius
		var x0 := floori((pp.x - radius) / STREAM_CELL)
		var x1 := floori((pp.x + radius) / STREAM_CELL)
		var z0 := floori((pp.z - radius) / STREAM_CELL)
		var z1 := floori((pp.z + radius) / STREAM_CELL)
		for cx in range(x0, x1 + 1):
			for cz in range(z0, z1 + 1):
				var cell := Vector2i(cx, cz)
				if not grid.has(cell):
					continue
				for i in (grid[cell] as Array):
					var o: Vector3 = (boxes[i][0] as Transform3D).origin
					var _d := Vector2(o.x - pp.x, o.z - pp.z).length()
					# ٢٩-١٢: الفلتر لازم يحسب نص قطر الصندوق مش مركزه بس — صندوق مركزه
					# بره ٨٠ م وحرفه جوه كان بيتشال والشعاع بيضرب اللي وراه.
					if _d - _half_diag(i) <= radius:
						want[i] = true
		_add_q.clear()
		_rem_q.clear()
		for i in want.keys():
			if not active.has(i):
				_add_q.append(i)
		var d2 := drop_radius * drop_radius
		for j in active.keys():
			if want.has(j):
				continue
			var oj: Vector3 = (boxes[j][0] as Transform3D).origin
			if Vector2(oj.x - pp.x, oj.z - pp.z).length() - _half_diag(j) > drop_radius:
				_rem_q.append(j)

	func _add_one(i: int) -> void:
		var cs := CollisionShape3D.new()
		cs.shape = shapes[keys[i]]
		cs.transform = boxes[i][0]
		if owner_body != null:
			owner_body.add_child(cs)
		else:
			add_child(cs)
		active[i] = cs

	func settle(pp: Vector3) -> int:
		# بيستقر فورًا من غير ميزانية — للقياس بس.
		_plan(pp)
		for i in _add_q:
			if not active.has(i):
				_add_one(i)
		_add_q.clear()
		for j in _rem_q:
			if active.has(j):
				(active[j] as CollisionShape3D).queue_free()
				active.erase(j)
		_rem_q.clear()
		return active.size()

	func _process(_dt: float) -> void:
		if player == null or not is_instance_valid(player):
			if game != null and game.get("player") != null:
				player = game.get("player")
			if player == null:
				return
		var pp := player.global_position
		if _add_q.is_empty() and _rem_q.is_empty():
			if Vector2(pp.x - _last_pos.x, pp.z - _last_pos.z).length() < 8.0:
				return
			_plan(pp)
			_last_pos = pp
		var added := 0
		while added < budget and not _add_q.is_empty():
			var i: int = _add_q.pop_back()
			if active.has(i):
				continue
			_add_one(i)
			added += 1
			total_added += 1
		var removed := 0
		while removed < budget and not _rem_q.is_empty():
			var j: int = _rem_q.pop_back()
			if active.has(j):
				(active[j] as CollisionShape3D).queue_free()
				active.erase(j)
				removed += 1
				total_removed += 1
		if added > max_frame_added:
			max_frame_added = added
		if _add_q.is_empty() and _rem_q.is_empty() and _reports < 40:
			_reports += 1
			print("KIT_STREAM settled active=", active.size(), " total_added=", total_added,
				" total_removed=", total_removed, " max_frame_added=", max_frame_added,
				" budget=", budget, " nodes=", get_child_count())


# ٢٩-١٢: مقارنة شعاع-بشعاع بين الكولایدر الكامل والمتدفق — جوه نفس العملية، بذرة 12345.
# شرط التشغيل: --kitstream بس (من city.gd).
static func stream_ray_check(tree: SceneTree, parent: Node3D, boxes: Array, from: Vector3) -> void:
	var rays: Array = []
	for i in 100:
		var gx := from.x + (float(i % 10) - 4.5) * 12.0
		var gz := from.z + (float(int(i / 10)) - 4.5) * 12.0
		rays.append([Vector3(gx, from.y + 40.0, gz), Vector3(gx, from.y - 60.0, gz)])
	for i in 100:
		var a := TAU * float(i) / 100.0
		var o := Vector3(from.x, from.y + 1.5, from.z)
		rays.append([o, o + Vector3(cos(a) * 80.0, 0.0, sin(a) * 80.0)])
	var ref := StaticBody3D.new()
	ref.name = "KitRef"
	var sh := {}
	for c in boxes:
		var sz: Vector3 = c[1]
		var key := Vector3(snappedf(sz.x, 0.001), snappedf(sz.y, 0.001), snappedf(sz.z, 0.001))
		var s2: BoxShape3D
		if sh.has(key):
			s2 = sh[key]
		else:
			s2 = BoxShape3D.new()
			s2.size = key
			sh[key] = s2
		var cs := CollisionShape3D.new()
		cs.shape = s2
		cs.transform = c[0]
		ref.add_child(cs)
	parent.add_child(ref)
	await tree.physics_frame
	await tree.physics_frame
	var a_hits := _cast_all(parent, rays)
	ref.queue_free()
	await tree.physics_frame
	var sb := StaticBody3D.new()
	sb.name = "KitStreamTest"
	parent.add_child(sb)
	var st := Streamer.new()
	st.setup(boxes, STREAM_RADIUS, 100000, null, sb)
	parent.add_child(st)
	var n_active := st.settle(from)
	await tree.physics_frame
	await tree.physics_frame
	var b_hits := _cast_all(parent, rays)
	var matched := 0
	var mismatch := 0
	var beyond := 0
	var first_bad := ""
	for i in rays.size():
		var ha: bool = a_hits[i][0]
		var hb: bool = b_hits[i][0]
		var da: float = a_hits[i][1]
		var db: float = b_hits[i][1]
		if ha and da > STREAM_RADIUS:
			beyond += 1
			continue
		if ha == hb and (not ha or absf(da - db) <= 0.05):
			matched += 1
		else:
			mismatch += 1
			if first_bad == "":
				var _rp: Vector3 = a_hits[i][2]
				var _sp: Vector3 = b_hits[i][2]
				first_bad = "ray=%d ref_hit=%s ref_d=%.2f ref_hdist=%.1f stream_hit=%s stream_d=%.2f stream_hdist=%.1f" % [i, str(ha), da, Vector2(_rp.x - from.x, _rp.z - from.z).length(), str(hb), db, Vector2(_sp.x - from.x, _sp.z - from.z).length()]
	print("KIT_STREAM_RAYS n=", rays.size(), " matched=", matched, " mismatch=", mismatch,
		" beyond80=", beyond, " active=", n_active, " radius_m=", STREAM_RADIUS,
		" seed=12345 ok=", (mismatch == 0))
	if mismatch > 0:
		print("KIT_STREAM_RAYS first_mismatch ", first_bad)
		# ٢٩-١٢: مين الصندوق اللي المرجع ضربه؟ وهل هو في active ولا لأ؟
		for i in rays.size():
			if a_hits[i][0] and b_hits[i][0] and absf(float(a_hits[i][1]) - float(b_hits[i][1])) <= 0.05:
				continue
			if not a_hits[i][0]:
				continue
			var hp: Vector3 = a_hits[i][2]
			var found := -1
			for k in boxes.size():
				var xf: Transform3D = boxes[k][0]
				var sz: Vector3 = boxes[k][1]
				var box_aabb := xf * AABB(-sz * 0.5, sz)
				if box_aabb.grow(0.02).has_point(hp):
					found = k
					break
			var _szf: Vector3 = boxes[found][1] if found >= 0 else Vector3.ZERO
			var _ctr: Vector3 = (boxes[found][0] as Transform3D).origin if found >= 0 else Vector3.ZERO
			var _probe_a := Vector3(_ctr.x, _ctr.y + 5.0, _ctr.z)
			var _probe_b := Vector3(_ctr.x, _ctr.y - 5.0, _ctr.z)
			var _pq := PhysicsRayQueryParameters3D.create(_probe_a, _probe_b)
			var _ph := (parent.get_world_3d().direct_space_state).intersect_ray(_pq)
			print("KIT_STREAM_RAYS culprit_probe hit=", not _ph.is_empty(),
				" at=", (str(_ph.get("position")) if not _ph.is_empty() else "none"),
				" body_shapes=", sb.get_child_count(), " active=", st.active.size())
			print("KIT_STREAM_RAYS culprit ray=", i, " box_idx=", found, " size=", _szf,
				" center=", _ctr, " center_hdist=", snappedf(Vector2(_ctr.x - from.x, _ctr.z - from.z).length(), 0.1),
				" in_active=", (found >= 0 and st.active.has(found)),
				" in_radius=", (found >= 0 and Vector2(_ctr.x - from.x, _ctr.z - from.z).length() <= STREAM_RADIUS))
			break
	st.queue_free()


static func _cast_all(parent: Node3D, rays: Array) -> Array:
	var ss := parent.get_world_3d().direct_space_state
	var out: Array = []
	for r in rays:
		var q := PhysicsRayQueryParameters3D.create(r[0], r[1])
		var hit := ss.intersect_ray(q)
		if hit.is_empty():
			out.append([false, 0.0, Vector3.ZERO])
		else:
			out.append([true, (hit["position"] as Vector3).distance_to(r[0]), hit["position"]])
	return out
