extends SceneTree
# ٢٩-١٢: كادر مقارنة خامات — نفس الزاوية، --oldtex بيفرق.

func _init() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var host := Node.new()
	host.set_script(null)
	var mats := {}
	host.set_meta("mats", mats)
	var M = load("res://scripts/world/materials.gd").new(host)
	# make_materials بيكتب في H.mats — لازمه كـproperty
	var holder := MaterialsHolder.new()
	root.add_child(holder)
	var M2 = load("res://scripts/world/materials.gd").new(holder)
	M2.make_materials()
	var m: Dictionary = holder.mats
	print("TEX_AB mats=", m.keys().size(), " keys=", m.keys())
	# أرضية
	var gp := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	gp.mesh = pm
	gp.material_override = m.get("ground", null)
	root.add_child(gp)
	# حيطة
	var w := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(12, 3.2, 0.4)
	w.mesh = bm
	w.position = Vector3(0, 1.6, -6)
	w.material_override = m.get("wall", m.get("concrete", null))
	root.add_child(w)
	# قاعدة
	var pl := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(12, 0.6, 1.2)
	pl.mesh = bm2
	pl.position = Vector3(0, 0.3, -5)
	pl.material_override = m.get("plinth", m.get("concrete", null))
	root.add_child(pl)
	# شمس
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.2
	root.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.55, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.ambient_light_energy = 0.6
	we.environment = env
	root.add_child(we)
	# كاميرا ثابتة
	var cam := Camera3D.new()
	cam.position = Vector3(3.2, 2.1, 3.4)
	cam.look_at(Vector3(0, 1.3, -5.6))
	cam.fov = 55.0
	root.add_child(cam)
	cam.current = true
	for i in 4:
		await process_frame
	var old := OS.get_cmdline_user_args().has("--oldtex")
	var img: Image = get_root().get_texture().get_image()
	var p := "/workspace/shots/tex_%s.png" % ("old" if old else "new")
	img.save_png(p)
	print("TEX_AB saved=", p, " oldtex=", old, " size=", img.get_size())
	quit(0)


class MaterialsHolder extends Node:
	var mats: Dictionary = {}
