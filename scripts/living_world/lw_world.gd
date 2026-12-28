extends Node3D
# AWLAMY LIVING WORLD — WORLD_CORE
# منسّق طبقة الحياة: بيبني الأنظمة بالترتيب وبيحرّكها كل فريم.
# مش بيملك تضاريس ولا مياه ولا مباني — دي ملك وكيل الخريطة والاستوديو.
# التركيب: build.gd بينده build(host) في خطوة واحدة، وtick.gd بينده tick(delta).
# القفل: كل حاجة تحت العلم --lw. من غيره اللعبة زي ما هي بالحرف.

const DayNight = preload("res://scripts/living_world/lw_daynight.gd")
const Weather = preload("res://scripts/living_world/lw_weather.gd")
const Life = preload("res://scripts/living_world/lw_npc_life.gd")
const WorldAudio = preload("res://scripts/living_world/lw_audio.gd")

var H = null            # host = scripts/world.gd
var dn = null           # DAY_NIGHT_SYSTEM
var wx = null           # WEATHER_SYSTEM
var life = null         # NPC_LIFE + ANIMALS(طيور) + VEHICLE(مرور)
var au = null           # WORLD_AUDIO
var t := 0.0
var built := false
var frames := 0
var build_ms := 0


func build(host) -> void:
	var t0 := Time.get_ticks_msec()
	H = host
	name = "LivingWorld"
	# مهم: مفيش add_child هنا — العقدة نفسها بتتحط في الشجرة من build.gd،
	# وSky3D بيتضاف كابن للـhost عشان TimeOfDay يشتغل.
	dn = DayNight.new(self)
	dn.build()
	wx = Weather.new(self)
	wx.build(dn.env)
	var hf := Callable()
	if H != null and H.game != null and H.game.has_method("height_at"):
		hf = Callable(H.game, "height_at")
	var rf := Callable()
	if H != null and H._roads != null and H._roads.has_method("on_road"):
		rf = Callable(H._roads, "on_road")
	life = Life.new(self)
	if H != null and H.game != null and H.game.player != null:
		life.center = H.game.player.global_position
	var _lc := 48
	var _lcar := 10
	var _lb := 18
	if OS.get_cmdline_user_args().has("--lwlight"):
		_lc = 12
		_lcar = 4
		_lb = 6
	life.build(self, hf, rf, _lc, _lcar, _lb)
	_place_street_life()
	au = WorldAudio.new(self)
	au.build(self)
	built = true
	build_ms = Time.get_ticks_msec() - t0
	print("LW_CORE built=", built, " build_ms=", build_ms, " systems=daynight,weather,life,audio")


# كادر من داخل الماتش — تحت العلم --lwshot. بيصوّر من كاميرا مؤقتة جنب أقرب شخصية
# حقيقية، لأن كاميرا اللاعب ساعتها بتكون في السما (براشوت) ومش بتبان الناس.
var _shot_at := 1.2
var _shot_stage := 0
var _shot_cam: Camera3D = null
var _prev_cam: Camera3D = null
var _hud_hidden: Array = []
var _shot_vp: SubViewport = null


func _maybe_shot() -> void:
	if _shot_stage >= 3 or not OS.get_cmdline_user_args().has("--lwshot"):
		return
	if _shot_stage == 0:
		if t < _shot_at:
			return
		if life == null or life.hero_nodes.size() == 0:
			print("LWSHOT FAIL no_heroes")
			_shot_stage = 3
			return
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		# ندوّر على ميدان/شارع واسع حوالين البلدة: نأخذ عينة نقاط ونقيس أقل مسافة حرة
		# في ٨ اتجاهات — المكان اللي مساحته أكبر هو اللي نصوّر فيه.
		var centre := Vector3(STREET_X, 0.0, -70.0)
		if H != null and H.game != null and H.game.player != null:
			centre = H.game.player.global_position
		elif life != null and life.center != Vector3.ZERO:
			centre = life.center
		var close_mode: bool = OS.get_cmdline_user_args().has("--lwclose")
		var spot := street_origin + street_dir * 9.0
		spot.y = _ground_y(spot.x, spot.z)
		var best_dir := street_dir
		if OS.get_cmdline_user_args().has("--lwtown"):
			spot = street_origin + street_dir * 9.0
			spot.y = _ground_y(spot.x, spot.z)
			best_dir = street_dir
			print("LW_TOWN_ANCHOR x=", spot.x, " z=", spot.z, " y=", spot.y, " dir=", best_dir)
		elif close_mode:
			var rd := _road_anchor("شارع الشهداء")
			if rd.size() >= 5:
				spot = Vector3(rd[0], rd[1], rd[2])
				best_dir = Vector3(rd[3], 0.0, rd[4]).normalized()
				print("LW_ROAD_ANCHOR name=شارع الشهداء x=", spot.x, " z=", spot.z, " y=", spot.y, " dir=", best_dir)
		var best_free := -1.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 777
		for k in 0:
			var a := rng.randf() * TAU
			var r := rng.randf_range(6.0, 55.0)
			var cand := centre + Vector3(cos(a) * r, 0.0, sin(a) * r)
			if H != null and H.game != null and H.game.has_method("height_at"):
				cand.y = float(H.game.height_at(cand.x, cand.z))
			var worst := 99.0
			var wdir := Vector3.FORWARD
			for i in 8:
				var ang := TAU * float(i) / 8.0
				var d := Vector3(cos(ang), 0.0, sin(ang))
				var q := PhysicsRayQueryParameters3D.create(cand + Vector3(0.0, 1.2, 0.0), cand + d * 9.0 + Vector3(0.0, 1.2, 0.0))
				var hit: Dictionary = space.intersect_ray(q)
				var free := 9.0 if hit.is_empty() else (cand + Vector3(0.0, 1.2, 0.0)).distance_to(hit["position"])
				if free < worst:
					worst = free
					wdir = d
			if worst > best_free:
				best_free = worst
				spot = cand
				best_dir = -wdir
		print("LWSHOT_INFO open_spot=", spot.snapped(Vector3(0.1, 0.1, 0.1)), " free_m=", snappedf(best_free, 0.1))
		var target_node: Node3D = null
		if life != null and life.animals.size() > 0:
			for a2 in life.animals:
				var n2: Node3D = a2["node"]
				if n2 != null and is_instance_valid(n2):
					target_node = n2
					break
		if target_node == null and life != null and life.hero_nodes.size() > 0:
			target_node = life.hero_nodes[0]["node"]
		if target_node == null:
			print("LWSHOT FAIL no_target")
			_shot_stage = 3
			return
		# الكادر: الكاميرا بين المباني على ٨ م، والحيوانات والآدميين قدامها
		var side := Vector3(-best_dir.z, 0.0, best_dir.x)
		var cam_pos: Vector3 = spot if close_mode else spot - best_dir * 6.5
		cam_pos.y = _ground_y_near(cam_pos.x, cam_pos.z, spot.y) + 1.75
		var look_pos: Vector3 = spot + best_dir * 5.0 if close_mode else spot
		look_pos.y = (spot.y + 0.95) if close_mode else _ground_y(look_pos.x, look_pos.z) + 0.95
		if life != null:
			var offs := [[0.0, 0.0], [1.9, 1.0], [-1.9, 0.4], [0.0, 2.4], [2.4, 2.2]]
			if close_mode:
				offs = [[0.0, 4.0], [0.9, 3.2], [-0.9, 3.4], [1.6, 5.0], [2.4, 5.6]]
			for k in mini(offs.size(), life.animals.size()):
				var an3: Node3D = life.animals[k]["node"]
				if an3 == null or not is_instance_valid(an3):
					continue
				var p3: Vector3 = spot + side * float(offs[k][0]) + best_dir * float(offs[k][1])
				p3.y = spot.y if close_mode else _ground_y(p3.x, p3.z)
				an3.global_position = p3
				an3.rotation.y = atan2(best_dir.x, best_dir.z)
				life.animals[k]["target"] = p3
				print("LW_SHOT_AN idx=", k, " name=", life.animals[k].get("name", "?"), " pos=", p3)
			var hoffs := [[2.0, -1.6], [-2.2, 1.4], [1.5, 3.2]]
			if close_mode:
				hoffs = [[-1.4, 4.2], [1.5, 4.6], [2.2, 6.0]]
			for k2 in mini(hoffs.size(), life.hero_nodes.size()):
				var hn3: Node3D = life.hero_nodes[k2]["node"]
				if hn3 == null or not is_instance_valid(hn3):
					continue
				var q3: Vector3 = spot + side * float(hoffs[k2][0]) + best_dir * float(hoffs[k2][1])
				q3.y = spot.y if close_mode else _ground_y(q3.x, q3.z)
				hn3.global_position = q3
				hn3.rotation.y = atan2(-best_dir.x, -best_dir.z)
				life.hero_nodes[k2]["target"] = q3
				print("LW_SHOT_HERO idx=", k2, " pos=", q3)
		_shot_vp = SubViewport.new()
		_shot_vp.size = Vector2i(800, 450)
		_shot_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_shot_vp.world_3d = get_viewport().world_3d
		add_child(_shot_vp)
		_shot_cam = Camera3D.new()
		_shot_cam.name = "LW_ShotCam"
		_shot_vp.add_child(_shot_cam)
		if OS.get_cmdline_user_args().has("--lwface") and life != null and life.hero_nodes.size() > 0:
			var hf: Node3D = life.hero_nodes[0]["node"]
			if hf != null and is_instance_valid(hf):
				var hp := hf.global_position
				var fdir := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, hf.rotation.y)
				cam_pos = hp + fdir * 1.4 + Vector3(0.0, 1.55, 0.0)
				look_pos = hp + Vector3(0.0, 1.55, 0.0)
				print("LW_FACE_CAM cam=", cam_pos, " hero=", hp)
		_shot_cam.global_position = cam_pos
		if OS.get_cmdline_user_args().has("--lwsky"):
			_shot_cam.look_at(cam_pos + Vector3(0.0, 26.0, 0.0) + best_dir * 6.0)
			print("LW_SKY shot=up")
		else:
			_shot_cam.look_at(look_pos)
		_shot_cam.fov = 55.0
		_shot_cam.current = true
		print("LW_SHOT_CAM cam=", cam_pos, " look=", look_pos, " spot=", spot, " dir=", best_dir)
		var wnode := get_node_or_null("/root/Main/World")
		if wnode != null:
			for ch in wnode.get_children():
				var line := "LW_TREE name=" + str(ch.name) + " cls=" + ch.get_class()
				if ch is Node3D:
					line += " pos=" + str((ch as Node3D).global_position.snapped(Vector3(0.1, 0.1, 0.1)))
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
					var ab := (ch as MeshInstance3D).get_aabb()
					line += " aabb=" + str(ab.size.snapped(Vector3(0.1, 0.1, 0.1)))
				print(line)
		var tb := get_node_or_null("/root/Main/World/TerrainBody")
		if tb != null:
			for mi2 in (tb as Node).find_children("*", "MeshInstance3D", true, false):
				var m4 := mi2 as MeshInstance3D
				if m4.mesh == null or m4.mesh.get_surface_count() == 0:
					continue
				var mat4 := m4.mesh.surface_get_material(0)
				if mat4 is ShaderMaterial:
					var sh := mat4 as ShaderMaterial
					print("LW_TERRAIN_MAT mi=", m4.name, " shader=", (sh.shader.resource_path if sh.shader != null else "null"),
						" tint_sand=", sh.get_shader_parameter("tint_sand"), " tint_dirt=", sh.get_shader_parameter("tint_dirt"),
						" sand_tex=", sh.get_shader_parameter("sand_tex"))
				elif mat4 is StandardMaterial3D:
					print("LW_TERRAIN_MAT mi=", m4.name, " albedo=", (mat4 as StandardMaterial3D).albedo_color,
						" tex=", ((mat4 as StandardMaterial3D).albedo_texture.resource_path if (mat4 as StandardMaterial3D).albedo_texture != null else "none"))
				else:
					print("LW_TERRAIN_MAT mi=", m4.name, " mat=", mat4)
				break
		var sp3 := get_viewport().world_3d.direct_space_state
		var gh := sp3.intersect_ray(PhysicsRayQueryParameters3D.create(cam_pos + Vector3(0, -0.2, 0), cam_pos + Vector3(0, -5.0, 0)))
		if gh.size() > 0:
			var col = gh["collider"]
			print("LW_GROUND_HIT node=", (col.name if col != null else "?"), " path=", (col.get_path() if col != null else "?"), " y=", snappedf((gh["position"] as Vector3).y, 0.01))
			if col != null:
				print("LW_GROUND_PARENT chain=", (col.get_parent().name if col.get_parent() != null else "?"), "/", col.get_parent().get_parent().name if col.get_parent() != null and col.get_parent().get_parent() != null else "?")
			if col != null and col is Node3D:
				for mi in (col as Node3D).find_children("*", "MeshInstance3D", true, false):
					var m3 := mi as MeshInstance3D
					if m3.mesh == null or m3.mesh.get_surface_count() == 0:
						continue
					var mat := m3.mesh.surface_get_material(0)
					if mat is StandardMaterial3D:
						print("LW_GROUND_MAT mi=", m3.name, " albedo=", (mat as StandardMaterial3D).albedo_color, " tex=", ((mat as StandardMaterial3D).albedo_texture.resource_path if (mat as StandardMaterial3D).albedo_texture != null else "none"))
					elif mat is ShaderMaterial:
						print("LW_GROUND_MAT mi=", m3.name, " shader=", (mat as ShaderMaterial).shader.resource_path if (mat as ShaderMaterial).shader != null else "null")
					break
		_hud_hidden = []
		for nd in get_tree().root.find_children("*", "CanvasLayer", true, false):
			var cl := nd as CanvasLayer
			if cl != null and cl.visible:
				cl.visible = false
				_hud_hidden.append(cl)
		# المدنيين الإجرائيين (MultiMesh) مش مستوى للكادر القريب — بنخفيهم وقت اللقط بس.
		if close_mode and life != null and life.civ_mm != null:
			life.civ_mm.visible = false
			print("LW_HIDE_CIV shot_only=true")
		_shot_stage = 1
		return
	if _shot_stage == 1:
		_shot_stage = 2
		return
	# المرحلة ٢: الفريم اللي الكاميرا فيه اترسم — نلقط ونرجّع كاميرا اللاعب
	var img: Image = null
	if _shot_vp != null:
		img = _shot_vp.get_texture().get_image()
	else:
		img = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/workspace/shots")
	var path := "/workspace/shots/lw_face.png" if OS.get_cmdline_user_args().has("--lwface") else ("/workspace/shots/lw_close.png" if OS.get_cmdline_user_args().has("--lwclose") else ("/workspace/shots/lw_sky.png" if OS.get_cmdline_user_args().has("--lwsky") else "/workspace/shots/lw_heroes.png"))
	var err := img.save_png(path)
	var hour := -1.0
	if dn != null and dn.sky3d != null and dn.sky3d.tod != null:
		hour = dn.sky3d.tod.current_time
	if dn != null and dn.sky3d != null and dn.sky3d.sky != null and dn.sky3d.sky.sky_material != null:
		var sm5 := dn.sky3d.sky.sky_material as ShaderMaterial
		print("LW_STARS starfield=", sm5.get_shader_parameter("starfield_enabled"),
			" starmap=", sm5.get_shader_parameter("starmap_enabled"),
			" star_color=", sm5.get_shader_parameter("star_field_color"),
			" scint=", sm5.get_shader_parameter("star_scintillation"),
			" moon_en=", sm5.get_shader_parameter("moon_enabled"),
			" moon_size=", sm5.get_shader_parameter("moon_size"))
	if OS.get_cmdline_user_args().has("--lwnight"):
		var w2 := img.get_width()
		var h2 := img.get_height()
		var bright2 := 0
		var mx2 := 0
		for yy in range(0, int(h2 * 0.45), 2):
			for xx in range(0, w2, 2):
				var c2 := img.get_pixel(xx, yy)
				var lum2 := int(c2.r * 255.0 * 0.299 + c2.g * 255.0 * 0.587 + c2.b * 255.0 * 0.114)
				if lum2 > mx2:
					mx2 = lum2
				if lum2 > 120:
					bright2 += 1
		var gb := 0.0
		var gn := 0
		for yy2 in range(int(h2 * 0.75), h2, 2):
			for xx2 in range(0, w2, 2):
				var c3 := img.get_pixel(xx2, yy2)
				gb += c3.r * 255.0 * 0.299 + c3.g * 255.0 * 0.587 + c3.b * 255.0 * 0.114
				gn += 1
		print("LW_GROUND_LUM mean=", snappedf(gb / float(maxi(gn, 1)), 0.1))
		print("LW_NIGHT_SKY scene=game pixels=", int(w2 / 2) * int(h2 * 0.45 / 2), " bright=", bright2, " max_lum=", mx2,
			" bg_mode=", (dn.env.background_mode if dn != null and dn.env != null else -1))
	if dn != null and dn.env != null and dn.env.sky != null and dn.env.sky.sky_material is ShaderMaterial:
		var am := dn.env.sky.sky_material as ShaderMaterial
		print("LW_ACTIVE_SHADER env=", (am.shader.resource_path if am.shader != null else "null"))
	if dn != null and dn.env != null and dn.env.sky != null and dn.env.sky.sky_material is ShaderMaterial:
		var m9 := dn.env.sky.sky_material as ShaderMaterial
		var t9 = m9.get_shader_parameter("star_field_texture")
		print("LW_STAR_TEX set=", t9 != null, " path=", (t9.resource_path if t9 != null else "none"),
			" starfield=", m9.get_shader_parameter("starfield_enabled"), " starmap=", m9.get_shader_parameter("starmap_enabled"))
	if dn != null and dn.star_dome != null:
		print("LW_STARDOME_STATE vis=", dn.star_dome.is_visible_in_tree(), " pos=", dn.star_dome.global_position, " alpha=", dn.star_mat.albedo_color.a if dn.star_mat != null else -1.0)
	if life != null and life.hero_nodes.size() > 0:
		var hn9: Node3D = life.hero_nodes[0]["node"]
		if hn9 != null and is_instance_valid(hn9):
			var k9 := 0
			for mi9 in hn9.find_children("*", "MeshInstance3D", true, false):
				var m9b := mi9 as MeshInstance3D
				if m9b.mesh == null:
					continue
				for si in m9b.mesh.get_surface_count():
					var mat9 = m9b.mesh.surface_get_material(si)
					var has_tex := false
					var mat_name := "none"
					if mat9 is StandardMaterial3D:
						has_tex = (mat9 as StandardMaterial3D).albedo_texture != null
						mat_name = (mat9 as StandardMaterial3D).resource_name
					elif mat9 is ShaderMaterial:
						mat_name = "shader"
					print("LW_HERO_MAT mi=", m9b.name, " surf=", si, " mat=", mat_name, " tex=", has_tex)
					k9 += 1
					if k9 > 8:
						break
				if k9 > 8:
					break
			print("LW_HERO_MAT checked=", k9)
	print("LWSHOT path=", path, " err=", err, " px=", img.get_width(), "x", img.get_height(),
		" hour=", snappedf(hour, 0.01), " weather=", (wx.state if wx != null else "clear"),
		" heroes=", (life.hero_count if life != null else 0),
		" civ=", (life.civ_count if life != null else 0))
	for cl2 in _hud_hidden:
		if is_instance_valid(cl2):
			(cl2 as CanvasLayer).visible = true
	_hud_hidden.clear()
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if _shot_vp != null:
		_shot_vp.queue_free()
		_shot_vp = null
	_shot_cam = null
	_shot_stage = 3


const STREET_X := 0.0
const STREET_Z0 := -20.0
const STREET_Z1 := 30.0


func _street_y(x: float, z: float) -> float:
	if H != null and H.game != null and H.game.has_method("height_at"):
		return float(H.game.height_at(x, z))
	return 0.0


var street_origin := Vector3.ZERO
var street_dir := Vector3(0, 0, -1)


func _scan_street() -> void:
	var space := get_viewport().world_3d.direct_space_state
	var best_d := -1.0
	var cands: Array = []
	for z in [0.0, 26.5, 53.0, -26.5, -53.0, 79.5]:
		cands.append([Vector3(0.0, 0.0, z), Vector3(0.0, 0.0, -1.0)])
		cands.append([Vector3(0.0, 0.0, z), Vector3(0.0, 0.0, 1.0)])
	for x in [0.0, 26.5, 53.0, -26.5]:
		cands.append([Vector3(x, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)])
		cands.append([Vector3(x, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)])
	for c in cands:
		var p: Vector3 = (c[0] as Vector3) + Vector3(0.0, 1.5, 0.0)
		var dir: Vector3 = c[1]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + dir * 70.0))
		var d := 70.0
		if hit.size() > 0:
			d = p.distance_to(hit["position"])
		if d > best_d:
			best_d = d
			street_origin = c[0]
			street_dir = dir
	print("LW_STREET_SCAN origin=", street_origin, " dir=", street_dir, " clear=", best_d)


func _ground_y_near(x: float, z: float, near_y: float) -> float:
	var space := get_viewport().world_3d.direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, near_y + 2.5, z), Vector3(x, near_y - 6.0, z)))
	if hit.size() > 0:
		return (hit["position"] as Vector3).y
	return near_y


func _ground_y(x: float, z: float) -> float:
	var space := get_viewport().world_3d.direct_space_state
	var from := Vector3(x, 80.0, z)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(x, -40.0, z)))
	if hit.size() > 0:
		return (hit["position"] as Vector3).y
	return _street_y(x, z)


func _street_at(d: float, side: float) -> Vector3:
	var p: Vector3 = street_origin + street_dir * d
	var right := Vector3(-street_dir.z, 0.0, street_dir.x)
	p += right * side
	p.y = _ground_y(p.x, p.z)
	return p


func _place_street_life() -> void:
	if life == null:
		return
	_scan_street()
	var plan := [
		[0, 10.0, -1.4], [6, 13.0, 1.3], [4, 17.0, -1.5], [1, 21.0, 1.2], [2, 25.0, -1.2],
	]
	for pr in plan:
		var idx: int = pr[0]
		var d: float = pr[1]
		var side: float = pr[2]
		if idx >= life.animals.size():
			continue
		var node: Node3D = life.animals[idx]["node"]
		if node == null or not is_instance_valid(node):
			continue
		var sp := _street_at(d, side)
		node.global_position = sp
		life.animals[idx]["target"] = _street_at(d + 3.0, side)
	var spots := [[7.5, 1.7], [15.0, -1.8], [23.0, 1.9]]
	for i in mini(spots.size(), life.hero_nodes.size()):
		var hn: Node3D = life.hero_nodes[i]["node"]
		if hn == null or not is_instance_valid(hn):
			continue
		var sp2 := _street_at(spots[i][0], spots[i][1])
		hn.global_position = sp2
		life.hero_nodes[i]["target"] = _street_at(float(spots[i][0]) + 3.0, float(spots[i][1]))
	for ai in mini(plan.size(), life.animals.size()):
		var an: Node3D = life.animals[ai]["node"]
		if an != null and is_instance_valid(an):
			print("LW_AN_POS idx=", ai, " pos=", an.global_position, " vis=", an.visible, " scale=", an.scale)
	print("LW_STREET animals=", mini(plan.size(), life.animals.size()), " civilians=", mini(spots.size(), life.hero_nodes.size()), " origin=", street_origin)


func tick(delta: float) -> void:
	if not built:
		return
	frames += 1
	if dn != null:
		dn.tick(delta)
	if wx != null:
		wx.tick(delta)
	t += delta
	_maybe_shot()
	if life != null:
		life.tick(delta, t)
	if au != null:
		var _ws: String = (wx.state if wx != null else "clear")
		var _day := true
		if dn != null and dn.sky3d != null:
			_day = dn.sky3d.is_day()
		au.tick(delta, _ws, _day)


func status() -> Dictionary:
	return {
		"built": built,
		"frames": frames,
		"build_ms": build_ms,
		"hour": (dn.sky3d.tod.current_time if dn != null and dn.sky3d != null and dn.sky3d.tod != null else -1.0),
	}


# نقطة على طريق حقيقي من ملف الخريطة (data/map_masaken_el_salam.json) — مش تخمين.
# بترجع [x, y, z, dx, dz] لنص الطريق، والارتفاع من height_at.
func _road_anchor(road_name: String) -> Array:
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("LW_ROAD_ANCHOR fail no_file")
		return []
	var txt := f.get_as_text()
	f.close()
	var data = JSON.parse_string(txt)
	if data == null or not (data is Dictionary):
		print("LW_ROAD_ANCHOR fail parse")
		return []
	var roads: Array = data.get("roads", [])
	for r in roads:
		if String(r.get("name", "")) != road_name:
			continue
		var pts: Array = r.get("pts", [])
		if pts.size() < 3:
			return []
		var i := int(pts.size() / 2)
		var a: Array = pts[i - 1]
		var b: Array = pts[i + 1]
		var px := float(pts[i][0])
		var pz := float(pts[i][1])
		var dx := float(b[0]) - float(a[0])
		var dz := float(b[1]) - float(a[1])
		var y := 0.0
		if H != null and H.game != null and H.game.has_method("height_at"):
			y = float(H.game.height_at(px, pz))
		print("LW_ROAD_ANCHOR found pts=", pts.size(), " width_m=", r.get("width_m", 0), " len_m=", r.get("len_m", 0))
		return [px, y, pz, dx, dz]
	print("LW_ROAD_ANCHOR not_found ", road_name)
	return []
