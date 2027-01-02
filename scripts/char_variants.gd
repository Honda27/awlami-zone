extends RefCounted
# ٢٩-١٢: ١٢ هيئة/عمر من نفس ريج Rocketbox — صفر أصول جديدة.
# الهدف: «نساء ورجال بأعمار وهيئات مختلفة» اللي كانت نصّه في السجل.
# الطريقة: مقياس (طول/عرض) + تلوين بشرة/شيب. مش توليد ميش، فمفيش تكلفة أصول.
# القياس: tools/probe_variants.gd بيطبع الطول والعرض الناتج لكل هيئة.

const BUILDS := {
	"slim": {"w": 0.92, "label": "نحيف"},
	"regular": {"w": 1.00, "label": "متوسط"},
	"broad": {"w": 1.12, "label": "عريض"},
	"stocky": {"w": 1.22, "label": "ضخم"},
}
const AGES := {
	"young": {"h": 0.96, "tint": Color(1.02, 1.00, 0.98), "label": "شاب"},
	"adult": {"h": 1.00, "tint": Color(1.00, 1.00, 1.00), "label": "بالغ"},
	"old": {"h": 0.94, "tint": Color(0.92, 0.90, 0.88), "label": "كبير"},
}


static func presets() -> Array:
	var out: Array = []
	for age in AGES.keys():
		for build in BUILDS.keys():
			out.append({
				"id": "%s_%s" % [age, build],
				"age": age,
				"build": build,
				"label": "%s · %s" % [AGES[age]["label"], BUILDS[build]["label"]],
				"height_mul": float(AGES[age]["h"]),
				"width_mul": float(BUILDS[build]["w"]),
				"tint": AGES[age]["tint"],
			})
	return out


static func by_id(id: String) -> Dictionary:
	for p in presets():
		if p["id"] == id:
			return p
	return {}


static func apply(root: Node3D, preset: Dictionary) -> int:
	if root == null or preset.is_empty():
		return 0
	var hm := float(preset.get("height_mul", 1.0))
	var wm := float(preset.get("width_mul", 1.0))
	root.scale = Vector3(wm, hm, wm)
	var tint: Color = preset.get("tint", Color.WHITE)
	var touched := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mat := m.get_active_material(0)
		if mat is StandardMaterial3D:
			var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
			dup.albedo_color = dup.albedo_color * tint
			m.material_override = dup
			touched += 1
	return touched


static func measure(root: Node3D) -> Dictionary:
	var h := 0.0
	var w := 0.0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		var sc: Vector3 = (mi as Node3D).global_transform.basis.get_scale()
		h = maxf(h, a.size.y * sc.y)
		w = maxf(w, a.size.x * sc.x)
	return {"height": h, "width": w}
