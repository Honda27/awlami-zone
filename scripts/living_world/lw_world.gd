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
const Doors = preload("res://scripts/living_world/lw_doors.gd")

var H = null            # host = scripts/world.gd
var dn = null           # DAY_NIGHT_SYSTEM
var wx = null           # WEATHER_SYSTEM
var life = null         # NPC_LIFE + ANIMALS(طيور) + VEHICLE(مرور)
var au = null           # WORLD_AUDIO
var dr = null           # DOORS (أبواب حيّة)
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
	# ٢٩-١٢ (main): نقطة التركيز كانت ثابتة على (0,0,110) واللاعب بينزل عند (-522,-30)
	# ⇒ الكادر الأرضي فاضي. بقيت نقطة التركيز = مكان اللاعب (x,z بس، هو في الهوا وقت البناء).
	var _focal := Vector3(0.0, 0.0, 110.0)
	var _fsrc := "street_focal"
	if H != null and H.game != null and H.game.player != null:
		var _pp: Vector3 = (H.game.player as Node3D).global_position
		_focal = Vector3(_pp.x, 0.0, _pp.z)
		_fsrc = "player_spawn"
	print("LW_LIFE_FOCAL ref=", _focal.snapped(Vector3(0.1, 0.1, 0.1)), " source=", _fsrc)
	# ٢٩-١٢ (main): شبكة شوارع من الخريطة — كل ~١٢ متر نقطة باتجاهها.
	life.set_road_points(_build_road_points(12.0))
	# ٢٩-١٢ (main): الكثافة بالطول مش بالعدد. ٤ مدني لكل ١٠٠ متر شارع في نطاق ٤٠٠ متر
	# من نقطة اللعب، و٠٫٦ عربية لكل ١٠٠ متر. العدد بيطلع من طول الشبكة نفسه.
	var _play_len: float = life.road_len_within(_focal, 400.0, 12.0)
	# ٦ مدني و١٫٢ عربية لكل ١٠٠ متر — الرقم اللي بيخلي LIFE_IN_FRAME (٣ مدنيين + عربية
	# في ٣٠ متر) يعدّي من أي نقطة على الشارع. قابل للتغيير بـ--lwcivdensity/--lwcardensity.
	var _civ_per_100 := _argf("--lwcivdensity", 6.0)
	var _car_per_100 := _argf("--lwcardensity", 2.5)
	var _need_civ := int(ceil(_play_len / 100.0 * _civ_per_100))
	var _need_car := int(ceil(_play_len / 100.0 * _car_per_100))
	if _need_civ > _lc:
		_lc = _need_civ
	if _need_car > _lcar:
		_lcar = _need_car
	print("CIV_DENSITY play_road_km=", snappedf(_play_len / 1000.0, 0.01),
		" target_civ_per_100m=", _civ_per_100, " civilians=", _lc, " actual_per_100m=",
		snappedf(float(_lc) / maxf(0.01, _play_len / 100.0), 0.01),
		" cars=", _lcar, " cars_per_100m=", snappedf(float(_lcar) / maxf(0.01, _play_len / 100.0), 0.01))
	life._spawn_civilians(_lc, _focal)
	life._spawn_cars(_lcar, _focal)
	# ٢٩-١٢ (main): ٩ سكان حقيقيين على ٩ شوارع مقاسة — التفاصيل في lw_npc_life.gd
	life.place_residents()
	# ٢٩-١٢ (main): اتجاه كل شارع من الخريطة — مسار الساكن على الشارع نفسه.
	var dirs_ok := 0
	for r in life.residents:
		var dv := _road_dir(str(r.get("street", "")), r["anchor"])
		if dv.length() > 0.01:
			r["dir"] = dv
			dirs_ok += 1
	print("RESIDENT_PATHS with_dir=", life.residents_moving(), " of=", life.residents.size(),
		" source=map_json_plan runtime_lookup=", dirs_ok)
	_place_street_life()
	# ٢٩-١٢ (main): --lwweather=<clear|dust|rain|storm> عشان كل حالة تتقاس لوحدها.
	for wa in OS.get_cmdline_user_args():
		if wa.begins_with("--lwweather="):
			var ws := wa.substr(12)
			wx.set_state(ws)
			print("LW_WEATHER_FORCED state=", ws, " of=", 4)
	au = WorldAudio.new(self)
	au.build(self)
	built = true
	build_ms = Time.get_ticks_msec() - t0
	print("LW_CORE built=", built, " build_ms=", build_ms, " systems=daynight,weather,life,audio")


# كادر من داخل الماتش — تحت العلم --lwshot. بيصوّر من كاميرا مؤقتة جنب أقرب شخصية
# حقيقية، لأن كاميرا اللاعب ساعتها بتكون في السما (براشوت) ومش بتبان الناس.
var _shot_at := 1.2
var _shot_stage := 0
var _cam_override := false
var _shot_cam: Camera3D = null
var _prev_cam: Camera3D = null
var _hud_hidden: Array = []
var _shot_vp: SubViewport = null


func _wchild_list() -> Array:
	var rt := get_node_or_null("/root/Main/World")
	var out: Array = []
	if rt == null:
		return out
	for n in rt.get_children():
		if n is Node3D:
			out.append(n)
	out.sort_custom(func(x, y): return String((x as Node).name) < String((y as Node).name))
	return out


func _cand_list() -> Array:
	var out: Array = []
	if _shot_cam == null:
		return out
	var cp := _shot_cam.global_position
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi == null:
			continue
		var ab: AABB = gi.global_transform * gi.get_aabb()
		var big := maxf(maxf(ab.size.x, ab.size.y), ab.size.z)
		if ab.has_point(cp) or ab.get_center().distance_to(cp) < 150.0 or big > 500.0:
			out.append(gi)
	out.sort_custom(func(x, y): return String((x as Node).get_path()) < String((y as Node).get_path()))
	return out


var _pc_moved := false
var _ln_done := false
var _ln_next := 5
var _ln_ref := Vector3(0.0, 0.0, 110.0)
var _ln_src := "focal"
var _recenter_done := false
var _spawn_ref := Vector3(0.0, 0.0, 110.0)
var _carsavg_printed := false
var _cars50_sum := 0.0
var _cars50_n := 0
var _gr_done := false


func _find_player() -> Node3D:
	var mn := get_node_or_null("/root/Main")
	if mn == null:
		return null
	for c in mn.get_children():
		if c is Node3D and c.get("cam") is Camera3D:
			return c as Node3D
	for c2 in mn.find_children("*", "Node3D", true, false):
		if c2.get("cam") is Camera3D:
			return c2 as Node3D
	return null


func _bisect_list() -> Array:
	var rt := get_node_or_null("/root/Main/World")
	var out: Array = []
	if rt == null:
		return out
	for n in rt.find_children("*", "Node3D", true, false):
		out.append(n)
	out.sort_custom(func(x, y): return String((x as Node).get_path()) < String((y as Node).get_path()))
	return out


func _ovr_desc(mi: MeshInstance3D) -> String:
	var ov := mi.material_override
	if ov is BaseMaterial3D:
		var b := ov as BaseMaterial3D
		var t := "none"
		if b.albedo_texture != null:
			t = b.albedo_texture.resource_path
		return "%s albedo=%s tex=%s" % [b.resource_name, str(b.albedo_color), t]
	if ov is ShaderMaterial:
		return "shader:" + ((ov as ShaderMaterial).shader.resource_path if (ov as ShaderMaterial).shader != null else "null")
	if ov == null:
		return "NULL"
	return ov.get_class()


func _maybe_shot() -> void:
	# هوك الإخفاء العام — لازم يكون قبل اللقطة، مش بعدها.
	for hg in OS.get_cmdline_user_args():
		if hg.begins_with("--lwhide="):
			var subs := hg.substr(9).split(",")
			var nh := 0
			for hn in get_tree().root.find_children("*", "Node3D", true, false):
				var hp := String(hn.get_path()).to_lower()
				for one in subs:
					if one.strip_edges() != "" and hp.contains(one.strip_edges().to_lower()):
						(hn as Node3D).visible = false
						nh += 1
						break
			print("LW_HIDE subs=", hg.substr(9), " hidden=", nh)
	for st7 in OS.get_cmdline_user_args():
		if st7.begins_with("--lwshadowtest="):
			var with_cube := st7.substr(15) == "1"
			var gys: float = _ground_y(-40.0, 60.0, 3.0)
			if with_cube:
				var cb2 := MeshInstance3D.new()
				cb2.name = "LW_ShadowTestCube"
				var bm3 := BoxMesh.new()
				bm3.size = Vector3(5.0, 5.0, 5.0)
				cb2.mesh = bm3
				var cm3 := StandardMaterial3D.new()
				cm3.albedo_color = Color(0.75, 0.70, 0.62)
				cm3.roughness = 1.0
				cb2.material_override = cm3
				cb2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				cb2.global_position = Vector3(-40.0, gys + 2.5, 60.0)
				get_tree().root.add_child(cb2)
			print("SHADOWTEST cube=", with_cube, " at=(-40,", snappedf(gys, 0.01), ",60) cam=(-40,", snappedf(gys + 1.7, 0.01), ",45)")
	if OS.get_cmdline_user_args().has("--lwshadowcube") and _shot_stage == 0:
		var cb := MeshInstance3D.new()
		cb.name = "LW_ShadowCube"
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(5.0, 5.0, 5.0)
		cb.mesh = bm2
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.85, 0.10, 0.10)
		cmat.roughness = 1.0
		cb.material_override = cmat
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var cgy: float = _ground_y(12.0, 112.0, 3.0)
		cb.global_position = Vector3(12.0, cgy + 2.5, 112.0)
		get_tree().root.add_child(cb)
		var sunrot := Vector3.ZERO
		for sl2 in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			var dl2 := sl2 as DirectionalLight3D
			if dl2 != null and dl2.light_energy > 0.01 and dl2.visible:
				sunrot = dl2.global_transform.basis.get_euler() * (180.0 / PI)
				print("SHADOW_CUBE sun=", String(dl2.name), " rot_deg=", sunrot.snapped(Vector3(0.1, 0.1, 0.1)), " dir=", (-dl2.global_transform.basis.z).snapped(Vector3(0.01, 0.01, 0.01)))
		print("SHADOW_CUBE object=", cb.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " size=5x5x5 ground_y=", snappedf(cgy, 0.01))
	if OS.get_cmdline_user_args().has("--lwgroundtex") and _shot_stage == 1:
		var seen := {}
		for gm2 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var gmi2 := gm2 as MeshInstance3D
			if gmi2 == null or gmi2.material_override == null:
				continue
			if not String(gmi2.get_path()).contains("/World/"):
				continue
			var bm := gmi2.material_override as BaseMaterial3D
			if bm == null:
				continue
			var key := bm.resource_name + "|" + str(bm.albedo_texture.resource_path if bm.albedo_texture != null else "none")
			if seen.has(key):
				continue
			seen[key] = true
			print("GROUND_TEX mat=", bm.resource_name, " tex=", (bm.albedo_texture.resource_path if bm.albedo_texture != null else "none"),
				" uv_scale=", bm.uv1_scale, " triplanar=", bm.uv1_triplanar, " uv_world_triplanar=", bm.uv1_world_triplanar,
				" albedo=", bm.albedo_color, " sample_node=", String(gmi2.get_path()))
		var wroot2 := get_node_or_null("/root/Main/World")
		if wroot2 != null:
			var off_t := 0
			var on_t := 0
			for tn2 in wroot2.get_children():
				if tn2 is MeshInstance3D and String(tn2.name).begins_with("World_"):
					if (tn2 as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						off_t += 1
					else:
						on_t += 1
			print("GROUND_CAST tiles_on=", on_t, " tiles_off=", off_t)
		var kit2 := get_node_or_null("/root/Main/World/LivingWorld/LW_KIT_STREET")
		if kit2 != null:
			var off_k := 0
			var on_k := 0
			for km2 in kit2.find_children("*", "MeshInstance3D", true, false):
				if (km2 as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					off_k += 1
				else:
					on_k += 1
			print("GROUND_CAST kit_on=", on_k, " kit_off=", off_k)
		print("GROUND_STEP near=", 7.5, " far=", 15.0, " repeats_per_100m_at_uvscale_1=", snappedf(100.0 / 7.5, 0.01))
	if OS.get_cmdline_user_args().has("--lwshadow") and _shot_stage == 0:
		for sl in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			var sd := sl as DirectionalLight3D
			print("SUN path=", String(sd.get_path()), " group_sun=", sd.is_in_group("sun"))
			print("SHADOW name=", String(sd.name), " enabled=", sd.shadow_enabled, " max_distance=", snappedf(sd.directional_shadow_max_distance, 1.0),
				" mode=", sd.directional_shadow_mode, " split1=", snappedf(sd.directional_shadow_split_1, 0.01), " split2=", snappedf(sd.directional_shadow_split_2, 0.01), " split3=", snappedf(sd.directional_shadow_split_3, 0.01),
				" bias=", snappedf(sd.shadow_bias, 0.001), " normal_bias=", snappedf(sd.shadow_normal_bias, 0.1), " blur=", snappedf(sd.shadow_blur, 0.01),
				" energy=", snappedf(sd.light_energy, 0.01), " rot_deg=", sd.global_transform.basis.get_euler().snapped(Vector3(0.01, 0.01, 0.01)) * (180.0 / PI), " visible=", sd.is_visible_in_tree())
		var kit := get_node_or_null("/root/Main/World/LivingWorld/LW_KIT_STREET")
		if kit != null:
			var ncs := 0
			var ntot := 0
			for km in kit.find_children("*", "GeometryInstance3D", true, false):
				ntot += 1
				if (km as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					ncs += 1
			print("SHADOW kit_total=", ntot, " cast_on=", ncs)
		var gnd := get_node_or_null("/root/Main/World/TerrainBody")
		if gnd != null:
			var ng := 0
			var ngc := 0
			for gm in gnd.get_children():
				if gm is MeshInstance3D:
					ng += 1
					var gmi := gm as MeshInstance3D
					var dm := gmi.material_override as BaseMaterial3D
					if gmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (dm == null or not dm.disable_receive_shadows):
						ngc += 1
			print("SHADOW ground_meshes=", ng, " can_receive=", ngc)
		print("SHADOW renderer=", ProjectSettings.get_setting("rendering/renderer/rendering_method"), " shadow_filter=", ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	if OS.get_cmdline_user_args().has("--lwzt") and _shot_stage == 0:
		for zt in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
			var ztm := zt as MultiMeshInstance3D
			if ztm == null or not String(ztm.name).contains("Zone_Trees"):
				continue
			var zab: AABB = ztm.global_transform * ztm.get_aabb()
			var zmi := "NULL"
			var zmm := ztm.material_override
			if zmm is BaseMaterial3D:
				var b := zmm as BaseMaterial3D
				zmi = "%s albedo=%s tex=%s" % [b.resource_name, str(b.albedo_color), str(b.albedo_texture.resource_path if b.albedo_texture != null else "none")]
			elif zmm is ShaderMaterial:
				zmi = "shader:" + (zmm as ShaderMaterial).shader.resource_path
			elif zmm == null:
				zmi = "NULL"
			var zcnt := ztm.multimesh.instance_count if ztm.multimesh != null else -1
			var zmn := ""
			if ztm.multimesh != null and zcnt > 0:
				var t0 := ztm.multimesh.get_instance_transform(0)
				zmn = " inst0_pos=" + str(t0.origin.snapped(Vector3(0.1, 0.1, 0.1))) + " inst0_scale=" + str(t0.basis.get_scale().snapped(Vector3(0.01, 0.01, 0.01)))
			print("LW_ZT name=", String(ztm.name), " inst=", zcnt, " aabb=", zab.size.snapped(Vector3(0.1, 0.1, 0.1)), " c=", zab.get_center().snapped(Vector3(0.1, 0.1, 0.1)), " mat=", zmi, zmn)
	if OS.get_cmdline_user_args().has("--lwdoorscan") and _shot_stage == 1:
		var dn2 := 0
		for nd in get_tree().root.find_children("*", "Node3D", true, false):
			if String(nd.name).to_lower().contains("door"):
				dn2 += 1
				if dn2 <= 12:
					var ab2 := "n/a"
					var gi2 := nd as GeometryInstance3D
					if gi2 != null:
						var b2: AABB = gi2.global_transform * gi2.get_aabb()
						ab2 = str(b2.size.snapped(Vector3(0.1, 0.1, 0.1))) + " c=" + str(b2.get_center().snapped(Vector3(0.1, 0.1, 0.1)))
					print("DOORSCAN path=", String(nd.get_path()), " class=", nd.get_class(), " aabb=", ab2)
		print("DOORSCAN total=", dn2)
	if OS.get_cmdline_user_args().has("--lwaudit") and _shot_stage >= 1:
		if life != null:
			var mv := 0
			for c in life.civ:
				if float(c.get("speed", 0.0)) > 0.0:
					mv += 1
			print("CIV count=", life.civ.size(), " moving=", mv)
			var psum := 0.0
			for cr in life.cars:
				psum += float(cr.get("speed", 0.0))
			print("CARS count=", life.cars.size(), " path_speed_sum=", snappedf(psum, 0.01))
			var alt_min := 1e9
			var alt_max := -1e9
			for b in life.birds:
				var ba := float(b.get("alt", 0.0))
				alt_min = minf(alt_min, ba)
				alt_max = maxf(alt_max, ba)
			print("LW_NEARBIRDS n=", life.birds.size(), " alt=", snappedf(alt_min, 0.1), "..", snappedf(alt_max, 0.1), " owner=living_world")
			var far_n := 0
			var bnode := get_node_or_null("/root/Main/World/Birds")
			if bnode is MultiMeshInstance3D and (bnode as MultiMeshInstance3D).multimesh != null:
				far_n = (bnode as MultiMeshInstance3D).multimesh.instance_count
			print("BIRDS_TOTAL near=", life.birds.size(), " far=", far_n, " sum=", life.birds.size() + far_n)
			var sp := {}
			for an in life.animals:
				var nd2 = an.get("node")
				var nm2 := "?"
				if nd2 != null and is_instance_valid(nd2):
					nm2 = String((nd2 as Node).name)
				sp[nm2] = true
			print("ANIMALS count=", life.animals.size(), " species=", sp.size())
			print("HEROES count=", life.hero_nodes.size(), " animated=", life.hero_count)
		if wx != null:
			print("WEATHER states=", 4, " current=", wx.state if "state" in wx else "?")
			_probe_water()
		if au != null:
			# ٢٩-١٢ (main): كان بيعدّ أبناء au.root وهو مش موجود ⇒ -1 دايمًا.
			# الرقم المهم هو playing مش وجود النود.
			var wp = au.get("wind")
			var rp = au.get("rain")
			print("AUDIO wind_playing=", (wp != null and (wp as AudioStreamPlayer).playing),
				" wind_db=", snappedf((wp as AudioStreamPlayer).volume_db if wp != null else -999.0, 0.1),
				" rain_playing=", (rp != null and (rp as AudioStreamPlayer).playing),
				" rain_db=", snappedf((rp as AudioStreamPlayer).volume_db if rp != null else -999.0, 0.1),
				" wind_stream=", (wp != null and (wp as AudioStreamPlayer).stream != null),
				" rain_stream=", (rp != null and (rp as AudioStreamPlayer).stream != null))
		if dn != null:
			# ٢٩-١٢ (main): في وضع البانوراما sky3d=null ⇒ القراءة من sky3d كانت -1.
			# الساعة ملك lw_daynight (get_hour/is_day — موجودتين في lw_daynight.gd:891/897)،
			# والشمس هي _main_sun. والقراءة الغلط بتتكتب unread مش -1.0.
			var _h := -1.0
			var _d := false
			var _sun := -1.0
			var _read := "unread"
			if dn.has_method("get_hour"):
				_h = float(dn.get_hour())
				_d = bool(dn.is_day())
				_read = "ok"
			var _sx := _main_sun()
			if _sx != null:
				_sun = _sx.light_energy
				_read = "ok" if _read == "ok" else "sun_only"
			print("DAYNIGHT hour=", ("%.2f" % _h) if _read == "ok" else "unread",
				" is_day=", _d if _read == "ok" else "unread",
				" sun=", ("%.2f" % _sun) if _sun >= 0.0 else "none",
				" panorama=", (dn.panorama_mode if "panorama_mode" in dn else "?"),
				" hdri=", (dn.hdri_file if "hdri_file" in dn else "?"),
				" read=", _read)
	if OS.get_cmdline_user_args().has("--lwenvs") and _shot_stage == 0:
		for ev in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var we3 := ev as WorldEnvironment
			if we3 == null or we3.environment == null:
				print("ENVS path=", String(we3.get_path()), " env=null")
				continue
			var e3 := we3.environment
			print("ENVS path=", String(we3.get_path()), " active=", e3 != null,
				" bg=", e3.background_mode, " sky=", (e3.sky != null),
				" amb_src=", e3.ambient_light_source, " amb_e=", snappedf(e3.ambient_light_energy, 0.01),
				" sky_contrib=", snappedf(e3.ambient_light_sky_contribution, 0.01),
				" tonemap=", e3.tonemap_mode, " exp=", snappedf(e3.tonemap_exposure, 0.01),
				" fog=", e3.fog_enabled, " fog_begin=", snappedf(e3.fog_depth_begin, 1.0), " fog_end=", snappedf(e3.fog_depth_end, 1.0))
		var sky_nodes := 0
		for sn2 in get_tree().root.find_children("*", "Node", true, false):
			if String(sn2.name) == "LW_Sky3D":
				sky_nodes += 1
		print("ENVS sky3d_nodes=", sky_nodes)
	if OS.get_cmdline_user_args().has("--lwlights") and _shot_stage == 0:
		for lt in get_tree().root.find_children("*", "Light3D", true, false):
			var l3 := lt as Light3D
			if l3 == null:
				continue
			print("LIGHTS path=", String(l3.get_path()), " class=", l3.get_class(), " energy=", snappedf(l3.light_energy, 0.01),
				" visible=", l3.is_visible_in_tree(), " shadow=", l3.shadow_enabled, " color=", l3.light_color,
				" cull=", l3.light_cull_mask, " rot=", l3.global_transform.basis.get_euler().snapped(Vector3(0.01, 0.01, 0.01)) * (180.0 / PI))
	if OS.get_cmdline_user_args().has("--lwcamprobe") and _shot_stage == 0:
		var vc := get_viewport().get_camera_3d()
		print("CAMPROBE viewport_cam=", (String(vc.get_path()) if vc != null else "NONE"))
		var mn3 := get_node_or_null("/root/Main")
		if mn3 != null:
			for c3 in mn3.get_children():
				var hascam := false
				var cp3 = c3.get("cam")
				if cp3 != null:
					hascam = true
				print("CAMPROBE child=", String(c3.name), " class=", c3.get_class(), " has_cam=", hascam)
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
		if OS.get_cmdline_user_args().has("--lwstreet") and life != null:
			var kit := ["res://models/buildings/egyptian/egy-house-04.glb",
				"res://models/buildings/egyptian/egy-house-06.glb",
				"res://models/buildings/egyptian/egy-mosque-01.glb",
				"res://models/buildings/egyptian/windcatcher.glb",
				"res://models/buildings/egyptian/egy-bazaar-01.glb",
				"res://models/buildings/egyptian/egy-wall-01.glb"]
			var holder := Node3D.new()
			holder.name = "LW_KIT_STREET"
			add_child(holder)
			var ki := 0
			for kp in kit:
				var kn: Node3D = life._load_gltf_fixed(kp)
				if kn == null:
					print("LW_KIT missing=", kp.get_file())
					continue
				holder.add_child(kn)
				var ab := AABB()
				var first := true
				for m2 in kn.find_children("*", "MeshInstance3D", true, false):
					var mi2b := m2 as MeshInstance3D
					if mi2b == null or mi2b.mesh == null:
						continue
					var a2b: AABB = mi2b.global_transform * mi2b.get_aabb()
					ab = a2b if first else ab.merge(a2b)
					first = false
				var th := 7.0
				if kp.get_file().contains("wall"):
					th = 2.6
				elif kp.get_file().contains("windcatcher"):
					th = 5.0
				elif kp.get_file().contains("bazaar"):
					th = 5.5
				var sc2 := 1.0
				if ab.size.y > 0.1:
					sc2 = th / ab.size.y
				kn.scale = Vector3(sc2, sc2, sc2)
				var sd := -1.0 if ki % 2 == 0 else 1.0
				var zz := 104.0 + 13.0 * float(ki / 2)
				var pos := Vector3(sd * 9.0, 0.0, zz)
				pos.y = _ground_y(0.0, 114.0, 3.0)
				kn.global_position = pos
				kn.rotation.y = PI * 0.5 if sd < 0.0 else -PI * 0.5
				print("LW_KIT name=", kp.get_file(), " native_h=", snappedf(ab.size.y, 0.01),
					" native_w=", snappedf(maxf(ab.size.x, ab.size.z), 0.01), " scale=", snappedf(sc2, 0.001), " pos=", pos)
				ki += 1
			print("LW_KIT placed=", ki)
			if OS.get_cmdline_user_args().has("--lwhidestreet"):
				for sn in ["Streets", "Sidewalks", "Curbs", "StreetBase", "FarMountains", "WorldMerged0"]:
					var snode := get_node_or_null("/root/Main/World/" + sn)
					if snode != null:
						(snode as Node3D).visible = false
						print("LW_HIDESTREET hidden=", sn)
			if OS.get_cmdline_user_args().has("--lwhidelw"):
				var lw3 := get_node_or_null("/root/Main/World/LivingWorld")
				if lw3 != null:
					(lw3 as Node3D).visible = false
					print("LW_HIDELW livingworld_hidden=true")
			if OS.get_cmdline_user_args().has("--lwhidetile"):
				for tn in ["World_91", "World_92", "World_89", "World_90"]:
					var tnode := get_node_or_null("/root/Main/World/" + tn)
					if tnode != null:
						(tnode as Node3D).visible = false
						print("LW_HIDETILE hidden=", tn)
			if OS.get_cmdline_user_args().has("--lwworldkids"):
				var wn3 := get_node_or_null("/root/Main/World")
				if wn3 != null:
					for ch3 in wn3.get_children():
						var info3 := ""
						if ch3 is MeshInstance3D:
							var mi3c := ch3 as MeshInstance3D
							if mi3c.mesh != null:
								var a3c: AABB = mi3c.global_transform * mi3c.get_aabb()
								var mt3 = mi3c.material_override
								if mt3 == null and mi3c.get_surface_override_material(0) != null:
									mt3 = mi3c.get_surface_override_material(0)
								if mt3 == null and mi3c.mesh.get_surface_count() > 0:
									mt3 = mi3c.mesh.surface_get_material(0)
								var mp3 := "NULL"
								if mt3 is BaseMaterial3D:
									mp3 = (mt3 as BaseMaterial3D).resource_name
								elif mt3 is ShaderMaterial:
									mp3 = "shader:" + ((mt3 as ShaderMaterial).shader.resource_path if (mt3 as ShaderMaterial).shader != null else "null")
								info3 = " aabb=" + str(a3c.position.snapped(Vector3(1,1,1))) + ".." + str(a3c.end.snapped(Vector3(1,1,1))) + " mat=" + mp3
						print("LW_WORLDKID ", ch3.name, " class=", ch3.get_class(), info3)
			if OS.get_cmdline_user_args().has("--lwhideworld"):
				var wnode2 := get_node_or_null("/root/Main/World")
				if wnode2 != null:
					(wnode2 as Node3D).visible = false
					print("LW_HIDEWORLD world_hidden=true")
			for hn2 in ["Volcano_Cone", "LakeWater"]:
				var nn3 := get_node_or_null("/root/Main/World/" + hn2)
				if nn3 != null:
					(nn3 as Node3D).visible = false
					print("LW_HIDEVOLC hidden=", hn2)
			var gy3 := _ground_y(0.0, 114.0, 3.0)
			print("LW_GROUNDPRINT probe=0,114 from_y=3.0 -> y=", snappedf(gy3, 0.01), " (المجسّ بيبدأ تحت مستوى الأسطح فمايضربش مبانٍ)")
			var props := ["res://models/street/street-barrel.glb",
				"res://models/street/street-crate.glb",
				"res://models/street/street-cart2.glb",
				"res://models/street/street-bench.glb",
				"res://models/street/street-jar.glb",
				"res://models/street/street-sack.glb",
				"res://models/street/street-rug.glb",
				"res://models/street/street-hay.glb"]
			var pj := 0
			for pp in props:
				var pn: Node3D = life._load_gltf_fixed(pp)
				if pn == null:
					print("LW_PROPS missing=", pp.get_file())
					continue
				holder.add_child(pn)
				var pab := AABB()
				var pf := true
				for m3 in pn.find_children("*", "MeshInstance3D", true, false):
					var mi3b := m3 as MeshInstance3D
					if mi3b == null or mi3b.mesh == null:
						continue
					var a3: AABB = mi3b.global_transform * mi3b.get_aabb()
					pab = a3 if pf else pab.merge(a3)
					pf = false
				var pside := -1.0 if pj % 2 == 0 else 1.0
				var pzz := 96.0 + 6.5 * float(pj)
				var ppos := Vector3(pside * 4.6, 0.0, pzz)
				ppos.y = _ground_y(0.0, 114.0, 3.0)
				pn.global_position = ppos
				pn.rotation.y = float(pj) * 0.7
				print("LW_PROPS name=", pp.get_file(), " h=", snappedf(pab.size.y, 0.01), " pos=", ppos)
				pj += 1
			print("LW_PROPS placed=", pj)
			dr = Doors.new(self)
			dr.build(self, holder)
			if OS.get_cmdline_user_args().has("--lwpave"):
				# أرض مؤقتة للمعاينة فقط — التضاريس الحقيقية بتطلع سودة في الظل (مادة TerrainBody،
				# بتاع وكيل الخريطة). دي بلاطة معاينة ملهاش علاقة بالبلد المسلَّم.
				var pm2 := PlaneMesh.new()
				pm2.size = Vector2(26.0, 64.0)
				var pmi := MeshInstance3D.new()
				pmi.name = "LW_TEMP_PAVING"
				pmi.mesh = pm2
				var pmat := StandardMaterial3D.new()
				pmat.resource_name = "lw_temp_paving"
				var tex2: Texture2D = load("res://models/buildings/egyptian/egy-house-01_tex.png")
				if tex2 != null:
					pmat.albedo_texture = tex2
				pmat.albedo_color = Color(0.86, 0.80, 0.68)
				pmat.uv1_scale = Vector3(10.0, 24.0, 1.0)
				pmat.roughness = 0.95
				pmi.material_override = pmat
				pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(pmi)
				var py: float = _ground_y(0.0, 114.0, 3.0) + 0.06
				pmi.global_position = Vector3(0.0, py, 114.0)
				print("LW_PAVE temporary=true y=", snappedf(py, 0.01), " tex=", (tex2 != null))
			spot = Vector3(0.0, _ground_y(0.0, 114.0, 3.0), 114.0)
			best_dir = Vector3(0.0, 0.0, 1.0)
			_cam_override = true
		# الكادر: الكاميرا بين المباني على ٨ م، والحيوانات والآدميين قدامها
		var side := Vector3(-best_dir.z, 0.0, best_dir.x)
		var cam_pos: Vector3 = spot - best_dir * 8.0 if close_mode else spot - best_dir * 6.5
		cam_pos.y = _ground_y_near(cam_pos.x, cam_pos.z, spot.y) + (_argf("--lwup", 2.6) if close_mode else 1.75)
		var look_pos: Vector3 = spot + best_dir * 5.0 if close_mode else spot
		look_pos.y = (spot.y + _argf("--lwlooky", 0.95)) if close_mode else _ground_y(look_pos.x, look_pos.z) + 0.95
		if _cam_override:
			cam_pos = Vector3(0.0, _ground_y(0.0, 114.0, 3.0) + _argf("--lwup", 2.6), 97.0)
			look_pos = Vector3(0.0, _ground_y(0.0, 114.0, 3.0) + 2.2, 126.0)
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
		if _argf("--lwportrait", -1.0) >= 0.0 and life != null and life.hero_nodes.size() > 0:
			var pi := int(_argf("--lwportrait", 0))
			if pi >= 0 and pi < life.hero_nodes.size():
				var hp2: Node3D = life.hero_nodes[pi]["node"]
				if hp2 != null and is_instance_valid(hp2):
					var base := Vector3(spot.x, spot.y, spot.z) + best_dir * 2.0
					base.y = _ground_y(base.x, base.z)
					hp2.global_position = base
					hp2.rotation.y = PI
					var moved := 0
					for a5 in life.animals:
						var an5: Node3D = a5["node"]
						if an5 != null and is_instance_valid(an5):
							an5.global_position = base + Vector3(40.0 + 6.0 * moved, 0.0, 40.0)
							a5["target"] = an5.global_position
							moved += 1
					print("LW_PORTRAIT_CLEAR animals_moved=", moved)
					cam_pos = base + best_dir * 2.2 + Vector3(0.0, 1.55, 0.0)
					look_pos = base + Vector3(0.0, 1.50, 0.0)
					print("LW_PORTRAIT idx=", pi, " hero_pos=", base, " cam=", cam_pos)
		if OS.get_cmdline_user_args().has("--lwface") and life != null and life.hero_nodes.size() > 0:
			var hf: Node3D = life.hero_nodes[int(_argf("--lwfaceidx", 0))]["node"]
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
		for sc7 in OS.get_cmdline_user_args():
			if sc7.begins_with("--lwshadowtest="):
				var gysc: float = _ground_y(-40.0, 60.0, 3.0)
				_shot_cam.global_position = Vector3(-40.0, gysc + 1.7, 45.0)
				_shot_cam.look_at(Vector3(-40.0, gysc + 2.5, 60.0), Vector3.UP)
				_shot_cam.fov = 55.0
				print("SHADOWTEST cam_set pos=(-40,", snappedf(gysc + 1.7, 0.01), ",45) look=(-40,", snappedf(gysc + 2.5, 0.01), ",60)")
		if OS.get_cmdline_user_args().has("--lwdoortest") and dr != null and not dr.doors.is_empty():
			var dpv: Node3D = (dr.doors[0] as Dictionary)["pivot"]
			if dpv != null and is_instance_valid(dpv):
				var tp: Vector3 = dpv.global_position
				_shot_cam.global_position = tp + Vector3(0.0, 1.6, 2.4)
				_shot_cam.look_at(tp + Vector3(0.0, 1.1, 0.0), Vector3.UP)
				print("LW_DOORTEST cam=", _shot_cam.global_position.snapped(Vector3(0.01, 0.01, 0.01)), " door=", tp.snapped(Vector3(0.01, 0.01, 0.01)), " dist_m=", snappedf(_shot_cam.global_position.distance_to(tp), 0.01))
		if OS.get_cmdline_user_args().has("--lwaerial"):
			var gya: float = _ground_y(0.0, 120.0, 3.0)
			_shot_cam.global_position = Vector3(0.0, gya + 90.0, 30.0)
			_shot_cam.look_at(Vector3(0.0, gya, 120.0), Vector3.UP)
			print("LW_AERIAL cam=", _shot_cam.global_position.snapped(Vector3(0.1, 0.1, 0.1)), " look=(0,", snappedf(gya, 0.1), ",120) angle_deg=45")
		if OS.get_cmdline_user_args().has("--lwplayercam"):
			var pl2 := _find_player()
			if pl2 != null:
				if not _pc_moved:
					_pc_moved = true
					pl2.global_position = Vector3(0.0, _ground_y(0.0, 104.0, 3.0) + 0.2, 104.0)
					print("LW_PLAYERCAM moved player to=", pl2.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
				var pcam = pl2.get("cam")
				if pcam is Camera3D:
					(pcam as Camera3D).current = true
					print("LW_PLAYERCAM cam=", String((pcam as Camera3D).get_path()), " pos=", (pcam as Camera3D).global_position.snapped(Vector3(0.1, 0.1, 0.1)), " current=", (pcam as Camera3D).current)
			else:
				print("LW_PLAYERCAM player_not_found")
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
	# إطفاء السما قبل اللقطة (النسخة اللي بعد اللقطة كانت بلا أثر).
	if OS.get_cmdline_user_args().has("--lwskyoff2"):
		for we8 in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var we8b := we8 as WorldEnvironment
			if we8b != null and we8b.environment != null:
				we8b.environment.background_mode = Environment.BG_COLOR
				we8b.environment.background_color = Color(0.10, 0.10, 0.12)
				we8b.environment.sky = null
				we8b.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				we8b.environment.ambient_light_color = Color(0.62, 0.68, 0.78)
				we8b.environment.ambient_light_energy = 0.26
				print("LW_SKYOFF2 path=", String(we8b.get_path()))
	# المرحلة ٢: الفريم اللي الكاميرا فيه اترسم — نلقط ونرجّع كاميرا اللاعب
	var img: Image = null
	if _shot_vp != null:
		img = _shot_vp.get_texture().get_image()
	else:
		# ٢٩-١٢ (main): get_image() بيبلوك الـmain thread على السوفتوير. بنقرا الخام مباشرة.
		var vp_rid := get_viewport().get_viewport_rid()
		img = RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(vp_rid))
	DirAccess.make_dir_recursive_absolute("/workspace/shots")
	var path := "/workspace/shots/lw_portrait.png" if _argf("--lwportrait", -1.0) >= 0.0 else ("/workspace/shots/lw_face.png" if OS.get_cmdline_user_args().has("--lwface") else ("/workspace/shots/lw_close.png" if OS.get_cmdline_user_args().has("--lwclose") else ("/workspace/shots/lw_sky.png" if OS.get_cmdline_user_args().has("--lwsky") else "/workspace/shots/lw_heroes.png")))
	var err := img.save_png(path)
	var hour := -1.0
	if dn != null:
		hour = dn.get_hour()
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
	if OS.get_cmdline_user_args().has("--lwtestmat"):
		# TEST ONLY: runtime override to prove the NULL-material diagnosis. Not a fix, not committed.
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.76, 0.68, 0.52)
		tm.roughness = 0.95
		tm.metallic = 0.0
		tm.albedo_color = Color(1.0, 0.0, 0.0)
		for tn in ["egy_far_ground"]:
			var tnode := get_node_or_null("/root/Main/World/" + tn)
			if tnode == null:
				print("LW_TESTMAT missing=", tn)
				continue
			var tself := tnode as MeshInstance3D
			if tself != null:
				tself.material_override = tm
				print("LW_TESTMAT override_red node=", tn, " self=1")
			for tmi in tnode.find_children("*", "MeshInstance3D", true, false):
				var tmm := tmi as MeshInstance3D
				if tmm == null or tmm.mesh == null:
					continue
				tmm.material_override = tm
				print("LW_TESTMAT override_red node=", tn, " mi=", tmm.name)
		print("LW_TESTMAT done")
	for wc in OS.get_cmdline_user_args():
		if wc.begins_with("--lwhidewc"):
			var wl := _wchild_list()
			print("WCHILD total=", wl.size())
			if wc == "--lwhidewclist":
				for iw in wl.size():
					var nw := wl[iw] as Node3D
					var abw := "n/a"
					var giw := nw as GeometryInstance3D
					if giw != null:
						var bw: AABB = giw.global_transform * giw.get_aabb()
						abw = str(bw.size.snapped(Vector3(0.1, 0.1, 0.1))) + " c=" + str(bw.get_center().snapped(Vector3(0.1, 0.1, 0.1)))
					print("WCHILD i=", iw, " name=", String(nw.name), " class=", nw.get_class(), " visible=", nw.visible, " aabb=", abw)
			else:
				var pc := wc.substr(10).split(",")
				var lo := int(pc[0])
				var hi := int(pc[1])
				var hc := 0
				for iw2 in range(lo, mini(hi, wl.size())):
					(wl[iw2] as Node3D).visible = false
					hc += 1
				print("WCHILD hide=", lo, "..", hi, " hidden=", hc)
	if OS.get_cmdline_user_args().has("--lwhidewt"):
		var wt := 0
		var wroot := get_node_or_null("/root/Main/World")
		if wroot != null:
			for wn in wroot.get_children():
				if String(wn.name).begins_with("World_") and wn is MeshInstance3D:
					(wn as MeshInstance3D).visible = false
					wt += 1
		print("LW_HIDEWT hidden_tiles=", wt)
	if OS.get_cmdline_user_args().has("--lwplanes"):
		var pn9 := 0
		for mm9 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi9 := mm9 as MeshInstance3D
			if mi9 == null or mi9.mesh == null:
				continue
			var ab9b: AABB = mi9.global_transform * mi9.get_aabb()
			var isplane := mi9.mesh is PlaneMesh
			var flatbig := ab9b.size.y < 1.0 and maxf(ab9b.size.x, ab9b.size.z) > 400.0
			if not (isplane or flatbig):
				continue
			pn9 += 1
			var msz := "n/a"
			if isplane:
				msz = str((mi9.mesh as PlaneMesh).size)
			print("LW_PLANE path=", String(mi9.get_path()), " mesh=", mi9.mesh.get_class(), " mesh_size=", msz, " world_aabb=", ab9b.size.snapped(Vector3(0.1, 0.1, 0.1)), " center=", ab9b.get_center().snapped(Vector3(0.1, 0.1, 0.1)), " visible=", mi9.is_visible_in_tree(), " scale=", mi9.global_transform.basis.get_scale().snapped(Vector3(0.01, 0.01, 0.01)))
		print("LW_PLANE total=", pn9)
	if OS.get_cmdline_user_args().has("--lwhidelake"):
		var lk := 0
		for ln in get_tree().root.find_children("*", "Node3D", true, false):
			var lname := String(ln.name)
			if not lname.to_lower().contains("lakewater"):
				continue
			lk += 1
			var gi9 := ln as GeometryInstance3D
			var ab9 := "n/a"
			if gi9 != null:
				var b9: AABB = gi9.global_transform * gi9.get_aabb()
				ab9 = str(b9.size.snapped(Vector3(0.1, 0.1, 0.1))) + " c=" + str(b9.get_center().snapped(Vector3(0.1, 0.1, 0.1)))
			print("LW_LAKE path=", String(ln.get_path()), " class=", ln.get_class(), " aabb=", ab9, " visible=", ln.visible)
			(ln as Node3D).visible = false
		print("LW_LAKE hidden_count=", lk)
	if OS.get_cmdline_user_args().has("--lwskyoff"):
		for we9 in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var we9b := we9 as WorldEnvironment
			if we9b != null and we9b.environment != null:
				we9b.environment.background_mode = Environment.BG_COLOR
				we9b.environment.background_color = Color(0.35, 0.45, 0.60)
				we9b.environment.sky = null
				print("LW_SKYOFF applied path=", String(we9b.get_path()))
	if OS.get_cmdline_user_args().has("--lwnoclouds"):
		for sk in get_tree().root.find_children("*", "Node", true, false):
			if String(sk.name) == "LW_Sky3D":
				if "clouds_enabled" in sk:
					sk.set("clouds_enabled", false)
				if sk.get("sky") != null:
					var sks = sk.get("sky")
					if sks != null:
						if "clouds_enabled" in sks:
							sks.set("clouds_enabled", false)
						if sks.get("sky_material") != null:
							var skm = sks.get("sky_material")
							if skm is ShaderMaterial:
								(skm as ShaderMaterial).set_shader_parameter("clouds_enabled", false)
								(skm as ShaderMaterial).set_shader_parameter("cloud_coverage", 0.0)
								print("LW_NOCLOUDS shader_param_off")
				print("LW_NOCLOUDS node=", String(sk.get_path()), " clouds_enabled=", sk.get("clouds_enabled"))
	for ac7 in OS.get_cmdline_user_args():
		if ac7.begins_with("--lwcand"):
			var cl7 := _cand_list()
			print("CAND total=", cl7.size())
			if ac7 == "--lwcandlist":
				for j7 in cl7.size():
					var gj7 := cl7[j7] as GeometryInstance3D
					print("CAND j=", j7, " path=", String(gj7.get_path()), " class=", gj7.get_class())
			else:
				var pc7 := ac7.substr(9).split(",")
				var lo7b := int(pc7[0])
				var hi7b := int(pc7[1])
				var hc7 := 0
				for j8 in range(lo7b, mini(hi7b, cl7.size())):
					(cl7[j8] as GeometryInstance3D).visible = false
					hc7 += 1
				print("CAND hide=", lo7b, "..", hi7b, " hidden=", hc7)
	for ab7 in OS.get_cmdline_user_args():
		if ab7.begins_with("--lwbisect"):
			var bl7 := _bisect_list()
			print("BISECT total=", bl7.size())
			if ab7 == "--lwbisectlist":
				for i7 in bl7.size():
					print("BISECT i=", i7, " path=", String((bl7[i7] as Node).get_path()))
			else:
				var pr7 := ab7.substr(11).split(",")
				var lo7 := int(pr7[0])
				var hi7 := int(pr7[1])
				var hn7 := 0
				for i8 in range(lo7, mini(hi7, bl7.size())):
					var nd8 := bl7[i8] as Node3D
					if nd8 != null:
						nd8.visible = false
						hn7 += 1
				print("BISECT hide_range=", lo7, "..", hi7, " hidden=", hn7)
	if OS.get_cmdline_user_args().has("--lwhidemore"):
		for pn in ["/root/Main/World/TownGround_Asphalt", "/root/Main/World/TownGround_Paving", "/root/Main/@MeshInstance3D@40495"]:
			var pnode := get_node_or_null(pn)
			if pnode == null:
				print("LW_HIDEMORE missing=", pn)
				continue
			var pmi := pnode as MeshInstance3D
			if pmi != null and pmi.mesh != null:
				print("LW_HIDEMORE node=", pn, " override=", _ovr_desc(pmi), " aabb=", (pmi.global_transform * pmi.get_aabb()).position.snapped(Vector3(0.1,0.1,0.1)), "..", (pmi.global_transform * pmi.get_aabb()).end.snapped(Vector3(0.1,0.1,0.1)))
			(pnode as Node3D).visible = false
			print("LW_HIDEMORE hidden=", pn)
	for at7 in OS.get_cmdline_user_args():
		if at7.begins_with("--lwhidetiles="):
			var tl7 := at7.substr(13).split(",")
			for one7 in tl7:
				var tn7 := get_node_or_null("/root/Main/World/World_" + one7.strip_edges())
				if tn7 == null:
					print("LW_TILES missing=World_", one7)
					continue
				var mi7b := tn7 as MeshInstance3D
				if mi7b != null and mi7b.mesh != null:
					var sc7 := mi7b.mesh.get_surface_count()
					var sm7 := "NULL"
					if sc7 > 0:
						var m7 := mi7b.mesh.surface_get_material(0)
						sm7 = (m7.get_class() if m7 != null else "NULL")
					print("LW_TILES World_", one7, " surfaces=", sc7, " surf_mat=", sm7, " override=", _ovr_desc(mi7b), " aabb=", (mi7b.global_transform * mi7b.get_aabb()).position.snapped(Vector3(0.1,0.1,0.1)), "..", (mi7b.global_transform * mi7b.get_aabb()).end.snapped(Vector3(0.1,0.1,0.1)))
				else:
					print("LW_TILES World_", one7, " not_mesh=", tn7.get_class())
				(tn7 as Node3D).visible = false
				print("LW_TILES hidden=World_", one7)
	if OS.get_cmdline_user_args().has("--lwlevels"):
		var mnl := get_node_or_null("/root/Main")
		var ptsl := [Vector2(0,96), Vector2(0,104), Vector2(0,114), Vector2(0,126), Vector2(0,138),
			Vector2(9,104), Vector2(-9,104), Vector2(9,130), Vector2(-9,130), Vector2(0,141)]
		for pvl in ptsl:
			var hhl := 0.0
			if mnl != null and mnl.has_method("height_at"):
				hhl = float(mnl.height_at(pvl.x, pvl.y))
			var syl: float = _ground_y(pvl.x, pvl.y, 3.0)
			print("LW_LEVEL x=", pvl.x, " z=", pvl.y, " height_at=", snappedf(hhl, 0.01), " street_y=", snappedf(syl, 0.01), " delta=", snappedf(syl - hhl, 0.01))
		for tnl in ["egy_far_ground", "Streets", "Sidewalks", "Curbs", "StreetBase"]:
			var tnodel := get_node_or_null("/root/Main/World/" + tnl)
			if tnodel == null:
				print("LW_OVR missing=", tnl)
				continue
			var mil := tnodel as MeshInstance3D
			if mil != null:
				print("LW_OVR node=", tnl, " self=1 override=", _ovr_desc(mil))
			var nl := 0
			for tmil in tnodel.find_children("*", "MeshInstance3D", true, false):
				var tmm2 := tmil as MeshInstance3D
				if tmm2 == null:
					continue
				print("LW_OVR node=", tnl, " mi=", tmm2.name, " override=", _ovr_desc(tmm2))
				nl += 1
				if nl >= 2:
					break
		var wel: WorldEnvironment = null
		for wec in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var wec2 := wec as WorldEnvironment
			if wec2 != null and wec2.environment != null:
				wel = wec2
		if wel != null and wel.environment != null:
			print("FOG after_cycle begin=", snappedf(wel.environment.fog_depth_begin, 0.1), " end=", snappedf(wel.environment.fog_depth_end, 0.1), " color=", wel.environment.fog_light_color)
	if OS.get_cmdline_user_args().has("--lwcover") and _shot_cam != null:
		var cc := _shot_cam.global_position
		print("LW_COVER cam=", cc)
		var nc := 0
		for mc in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mic := mc as MeshInstance3D
			if mic == null or mic.mesh == null or not mic.is_visible_in_tree():
				continue
			var abc: AABB = mic.global_transform * mic.get_aabb()
			var pathc := String(mic.get_path())
			var is_water := pathc.to_lower().contains("water")
			var covers := abc.has_point(cc)
			if not covers and not is_water:
				continue
			if not covers and abc.size.x < 5.0:
				continue
			nc += 1
			if nc > 20:
				continue
			var infc := "NULL"
			if mic.mesh.get_surface_count() > 0:
				var mtc = mic.mesh.surface_get_material(0)
				if mtc is BaseMaterial3D:
					infc = "%s albedo=%s tex=%s" % [(mtc as BaseMaterial3D).resource_name, str((mtc as BaseMaterial3D).albedo_color), str((mtc as BaseMaterial3D).albedo_texture != null)]
				elif mtc is ShaderMaterial:
					infc = "shader:" + ((mtc as ShaderMaterial).shader.resource_path if (mtc as ShaderMaterial).shader != null else "null")
				else:
					infc = (mtc.get_class() if mtc != null else "NULL")
			print("LW_COVER path=", pathc, " covers_cam=", covers, " water=", is_water, " min=", abc.position.snapped(Vector3(0.1,0.1,0.1)), " max=", abc.end.snapped(Vector3(0.1,0.1,0.1)), " mat=", infc)
		print("LW_COVER total=", nc)
	if OS.get_cmdline_user_args().has("--lwdome") and _shot_cam != null:
		var cd := _shot_cam
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		var hitsd := 0
		for gy2 in range(0, 11):
			for gx2 in range(0, 13):
				var uvd := Vector2(0.44 + 0.22 * float(gx2) / 12.0, 0.40 + 0.20 * float(gy2) / 10.0)
				var od := cd.project_ray_origin(uvd * Vector2(800, 450))
				var dd2 := cd.project_ray_normal(uvd * Vector2(800, 450))
				var qd := PhysicsRayQueryParameters3D.create(od, od + dd2 * 200.0)
				var hd: Dictionary = get_viewport().find_world_3d().direct_space_state.intersect_ray(qd)
				if hd.is_empty():
					continue
				var pd: Vector3 = hd.get("position")
				if pd.y < 1.0 or pd.y > 12.0:
					continue
				hitsd += 1
				mn = Vector3(minf(mn.x, pd.x), minf(mn.y, pd.y), minf(mn.z, pd.z))
				mx = Vector3(maxf(mx.x, pd.x), maxf(mx.y, pd.y), maxf(mx.z, pd.z))
		print("LW_DOMEEXT hits=", hitsd, " min=", mn.snapped(Vector3(0.01,0.01,0.01)), " max=", mx.snapped(Vector3(0.01,0.01,0.01)), " size=", (mx - mn).snapped(Vector3(0.01,0.01,0.01)))
	if OS.get_cmdline_user_args().has("--lwmeshray") and _shot_cam != null:
		var cm := _shot_cam
		for uv2 in [Vector2(0.58, 0.48), Vector2(0.20, 0.80), Vector2(0.85, 0.72), Vector2(0.10, 0.55), Vector2(0.45, 0.95), Vector2(0.75, 0.90)]:
			var om := cm.project_ray_origin(uv2 * Vector2(800, 450))
			var dm := cm.project_ray_normal(uv2 * Vector2(800, 450))
			var best := 1e9
			var bestn := "none"
			var bestp := Vector3.ZERO
			for mm in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var mim := mm as MeshInstance3D
				if mim == null or mim.mesh == null or not mim.is_visible_in_tree():
					continue
				var abm: AABB = mim.global_transform * mim.get_aabb()
				if abm.has_point(om):
					continue
				var hitm = abm.intersects_ray(om, dm)
				if hitm == null:
					continue
				var dd: float = om.distance_to(hitm)
				if dd < best:
					best = dd
					bestn = String(mim.get_path())
					bestp = hitm
			print("LW_MESHRAY uv=", uv2, " nearest=", bestn, " d=", snappedf(best, 0.01), " pos=", bestp.snapped(Vector3(0.1,0.1,0.1)))
	if OS.get_cmdline_user_args().has("--lwheightfix"):
		var mn4 := get_node_or_null("/root/Main")
		var sp4 := get_viewport().find_world_3d().direct_space_state
		var pts4 := [Vector2(10, 90), Vector2(30, 110), Vector2(-30, 105), Vector2(50, 130), Vector2(-50, 125),
			Vector2(15, 150), Vector2(-15, 165), Vector2(70, 95), Vector2(-70, 155), Vector2(100, 120),
			Vector2(-100, 100), Vector2(0, 250), Vector2(300, 100), Vector2(-300, 200), Vector2(500, 500)]
		var dif4: Array = []
		for pv4 in pts4:
			var hf4 := 0.0
			if mn4 != null and mn4.has_method("height_at"):
				hf4 = float(mn4.height_at(pv4.x, pv4.y))
			var q4 := PhysicsRayQueryParameters3D.create(Vector3(pv4.x, hf4 + 80.0, pv4.y), Vector3(pv4.x, hf4 - 80.0, pv4.y))
			var h4: Dictionary = sp4.intersect_ray(q4)
			if h4.is_empty():
				print("HEIGHTFIX pt x=", pv4.x, " z=", pv4.y, " mesh=NONE")
				continue
			var df4: float = (h4.get("position") as Vector3).y - hf4
			dif4.append(df4)
			print("HEIGHTFIX pt x=", pv4.x, " z=", pv4.y, " height_at=", snappedf(hf4, 0.01), " mesh_y=", snappedf((h4.get("position") as Vector3).y, 0.01), " diff=", snappedf(df4, 0.01))
		if not dif4.is_empty():
			var mx4 := -1e9
			var sm4 := 0.0
			for d5 in dif4:
				mx4 = maxf(mx4, absf(d5))
				sm4 += d5
			var av4 := sm4 / float(dif4.size())
			var v4 := 0.0
			for d6 in dif4:
				v4 += (d6 - av4) * (d6 - av4)
			print("HEIGHTFIX_AFTER samples=", dif4.size(), " diff_max=", snappedf(mx4, 0.01), " diff_sd=", snappedf(sqrt(v4 / float(dif4.size())), 0.01), " pass=", "yes" if mx4 <= 0.1 else "no")
	if OS.get_cmdline_user_args().has("--lwheightdiff"):
		var mn3 := get_node_or_null("/root/Main")
		var sp3 := get_viewport().find_world_3d().direct_space_state
		var pts3 := [Vector2(0, 96), Vector2(0, 114), Vector2(0, 140), Vector2(20, 120), Vector2(-20, 120),
			Vector2(40, 100), Vector2(-40, 140), Vector2(60, 160), Vector2(-60, 80), Vector2(0, 200),
			Vector2(250, 250), Vector2(400, 400), Vector2(-450, -450), Vector2(600, 0), Vector2(0, 600)]
		var diffs: Array = []
		var i3 := 0
		for pv3 in pts3:
			i3 += 1
			var hf3 := 0.0
			if mn3 != null and mn3.has_method("height_at"):
				hf3 = float(mn3.height_at(pv3.x, pv3.y))
			var q3 := PhysicsRayQueryParameters3D.create(Vector3(pv3.x, hf3 + 80.0, pv3.y), Vector3(pv3.x, hf3 - 80.0, pv3.y))
			var h3: Dictionary = sp3.intersect_ray(q3)
			if h3.is_empty():
				print("HEIGHTDIFF i=", i3, " x=", pv3.x, " z=", pv3.y, " height_at=", snappedf(hf3, 0.01), " mesh_y=NONE")
				continue
			var my3: float = (h3.get("position") as Vector3).y
			var df3 := my3 - hf3
			diffs.append(df3)
			print("HEIGHTDIFF i=", i3, " x=", pv3.x, " z=", pv3.y, " height_at=", snappedf(hf3, 0.01), " mesh_y=", snappedf(my3, 0.01), " diff=", snappedf(df3, 0.01), " dist_origin=", snappedf(Vector2(pv3.x, pv3.y).length(), 0.1))
		if not diffs.is_empty():
			var dmin := 1e9
			var dmax := -1e9
			var dsum := 0.0
			for d3 in diffs:
				dmin = minf(dmin, d3)
				dmax = maxf(dmax, d3)
				dsum += d3
			var davg := dsum / float(diffs.size())
			var var3 := 0.0
			for d4 in diffs:
				var3 += (d4 - davg) * (d4 - davg)
			var dsd := sqrt(var3 / float(diffs.size()))
			print("HEIGHTDIFF samples=", diffs.size(), " diff_min=", snappedf(dmin, 0.01), " diff_max=", snappedf(dmax, 0.01), " diff_avg=", snappedf(davg, 0.01), " diff_sd=", snappedf(dsd, 0.01))
	if OS.get_cmdline_user_args().has("--lwgrid2") and _shot_cam != null:
		var wg2 := get_viewport().find_world_3d()
		var sg2 := wg2.direct_space_state
		var cg2 := _shot_cam
		var ymin := 1e9
		var ymax := -1e9
		var hits2 := 0
		var firstp := Vector3.ZERO
		var firstc: Node = null
		for gy3 in range(1, 13):
			for gx3 in range(1, 17):
				var uvg2 := Vector2(0.05 + 0.90 * float(gx3) / 17.0, 0.20 + 0.78 * float(gy3) / 13.0)
				var og2 := cg2.project_ray_origin(uvg2 * Vector2(800, 450))
				var dg2 := cg2.project_ray_normal(uvg2 * Vector2(800, 450))
				var qg2 := PhysicsRayQueryParameters3D.create(og2, og2 + dg2 * 400.0)
				var hg2: Dictionary = sg2.intersect_ray(qg2)
				if hg2.is_empty():
					continue
				hits2 += 1
				var pg2: Vector3 = hg2.get("position")
				ymin = minf(ymin, pg2.y)
				ymax = maxf(ymax, pg2.y)
				if firstc == null:
					firstc = hg2.get("collider") as Node
					firstp = pg2
		print("LW_GRID2 hits=", hits2, " y_min=", snappedf(ymin, 0.01), " y_max=", snappedf(ymax, 0.01), " cam_y=", snappedf(cg2.global_position.y, 0.01))
		if firstc != null:
			print("LW_GRID2 collider_path=", String(firstc.get_path()), " class=", firstc.get_class(), " pos=", firstp.snapped(Vector3(0.1,0.1,0.1)))
			var par := firstc.get_parent()
			if par != null:
				var kids: Array = []
				for k in par.get_children():
					kids.append(String(k.name) + ":" + k.get_class())
				print("LW_GRID2 parent=", String(par.get_path()), " siblings=", kids.slice(0, 12))
		var mn2 := get_node_or_null("/root/Main")
		if mn2 != null and mn2.has_method("height_at") and firstc != null:
			print("LW_GRID2 height_at_hit=", snappedf(float(mn2.height_at(firstp.x, firstp.z)), 0.01), " mesh_y=", snappedf(firstp.y, 0.01), " diff=", snappedf(firstp.y - float(mn2.height_at(firstp.x, firstp.z)), 0.01))
	if OS.get_cmdline_user_args().has("--lwgrid") and _shot_cam != null:
		var wg := get_viewport().find_world_3d()
		var sg := wg.direct_space_state
		var cg := _shot_cam
		var uniq := {}
		for gy in range(1, 13):
			for gx in range(1, 17):
				var uvg := Vector2(0.40 + 0.40 * float(gx) / 17.0, 0.35 + 0.35 * float(gy) / 13.0)
				var og := cg.project_ray_origin(uvg * Vector2(800, 450))
				var dg := cg.project_ray_normal(uvg * Vector2(800, 450))
				var qg := PhysicsRayQueryParameters3D.create(og, og + dg * 300.0)
				var hg: Dictionary = sg.intersect_ray(qg)
				if hg.is_empty():
					continue
				var colg := hg.get("collider") as Node
				var nmg: String = colg.name if colg != null else "?"
				var pg: Vector3 = hg.get("position")
				if not uniq.has(nmg):
					uniq[nmg] = {"n": 0, "p": pg}
				uniq[nmg]["n"] += 1
		for k in uniq.keys():
			print("LW_GRID collider=", k, " hits=", uniq[k]["n"], " sample_pos=", uniq[k]["p"].snapped(Vector3(0.1,0.1,0.1)))
	if OS.get_cmdline_user_args().has("--lwbig") and _shot_cam != null:
		var bc := 0
		var refb: Vector3 = _shot_cam.global_position
		for mb in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mib := mb as MeshInstance3D
			if mib == null or mib.mesh == null or not mib.is_visible_in_tree():
				continue
			var abb: AABB = mib.global_transform * mib.get_aabb()
			var vol := abb.size.x * abb.size.y * abb.size.z
			if vol < _argf("--lwbigvol", 25.0):
				continue
			var db: float = Vector2(abb.get_center().x - refb.x, abb.get_center().z - refb.z).length()
			if db > _argf("--lwbigd", 90.0):
				continue
			bc += 1
			if bc <= 40:
				var infb := "NULL"
				if mib.mesh.get_surface_count() > 0:
					var mtb = mib.mesh.surface_get_material(0)
					if mtb is BaseMaterial3D:
						infb = "%s albedo=%s" % [(mtb as BaseMaterial3D).resource_name, str((mtb as BaseMaterial3D).albedo_color)]
					elif mtb is ShaderMaterial:
						infb = "shader:" + (mtb as ShaderMaterial).shader.resource_path.get_file()
				print("LW_BIGSCAN path=", mib.get_path(), " d=", snappedf(db, 0.1), " size=", abb.size.snapped(Vector3(0.1,0.1,0.1)), " pos=", abb.position.snapped(Vector3(0.1,0.1,0.1)), " mat=", infb)
		print("LW_BIGSCAN total=", bc)
		if life != null:
			for an in life.animals:
				var nn2: Node3D = an["node"]
				if nn2 == null or not is_instance_valid(nn2):
					continue
				var abn := AABB()
				var f2 := true
				for m9 in nn2.find_children("*", "MeshInstance3D", true, false):
					var mi9 := m9 as MeshInstance3D
					if mi9 == null or mi9.mesh == null:
						continue
					var a9: AABB = mi9.global_transform * mi9.get_aabb()
					abn = a9 if f2 else abn.merge(a9)
					f2 = false
				print("LW_ANIMAL_H name=", nn2.name, " h_m=", snappedf(abn.size.y, 0.01), " w_m=", snappedf(maxf(abn.size.x, abn.size.z), 0.01), " y=", snappedf(abn.position.y, 0.01))
	if OS.get_cmdline_user_args().has("--lwrig") and life != null:
		life.rig_report()
	if OS.get_cmdline_user_args().has("--lwflat"):
		var fc := 0
		for m8 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi8 := m8 as MeshInstance3D
			if mi8 == null or mi8.mesh == null or not mi8.is_visible_in_tree():
				continue
			var ab8: AABB = mi8.global_transform * mi8.get_aabb()
			if ab8.size.y > 0.45 or ab8.size.x < 4.0 or ab8.size.z < 4.0:
				continue
			var ref8: Vector3 = _shot_cam.global_position if _shot_cam != null else Vector3.ZERO
			var d8: float = Vector2(ab8.get_center().x - ref8.x, ab8.get_center().z - ref8.z).length()
			if d8 > 80.0:
				continue
			var info8 := "NULL"
			if mi8.mesh.get_surface_count() > 0:
				var mt8 = mi8.mesh.surface_get_material(0)
				if mt8 is BaseMaterial3D:
					info8 = "%s albedo=%s tex=%s" % [(mt8 as BaseMaterial3D).resource_name, str((mt8 as BaseMaterial3D).albedo_color), str((mt8 as BaseMaterial3D).albedo_texture != null)]
				elif mt8 is ShaderMaterial:
					info8 = "shader:" + (mt8 as ShaderMaterial).shader.resource_path.get_file()
			fc += 1
			if fc <= 15:
				print("LW_FLATSCAN path=", mi8.get_path(), " d=", snappedf(d8, 0.1), " size=", ab8.size.snapped(Vector3(0.1,0.1,0.1)), " y=", snappedf(ab8.position.y, 0.01), " mat=", info8)
		print("LW_FLATSCAN total=", fc)
	var _matsub := ""
	for a7 in OS.get_cmdline_user_args():
		if a7.begins_with("--lwmat="):
			_matsub = a7.substr(7)
	if _matsub != "":
		var hitc := 0
		for m7 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi7 := m7 as MeshInstance3D
			if mi7 == null or mi7.mesh == null:
				continue
			var pth7 := String(mi7.get_path())
			var mok7 := false
			for msub1 in _matsub.split(","):
				if pth7.to_lower().contains(msub1.strip_edges().to_lower()):
					mok7 = true
			if not mok7:
				continue
			hitc += 1
			if hitc > 12:
				continue
			for si7 in mi7.mesh.get_surface_count():
				var mt7 = mi7.get_surface_override_material(si7)
				if mt7 == null:
					mt7 = mi7.mesh.surface_get_material(si7)
				var info7 := "NULL"
				if mt7 is BaseMaterial3D:
					var b7 := mt7 as BaseMaterial3D
					info7 = "%s albedo=%s shading=%d transp=%d tex=%s" % [b7.resource_name, str(b7.albedo_color), b7.shading_mode, b7.transparency, str(b7.albedo_texture != null)]
				elif mt7 is ShaderMaterial:
					info7 = "shader:" + (mt7 as ShaderMaterial).shader.resource_path.get_file()
				print("LW_MATSCAN path=", pth7, " surf=", si7, " mat=", info7)
		print("LW_MATSCAN total=", hitc)
	if OS.get_cmdline_user_args().has("--lwraycast") and _shot_cam != null:
		var w4 := get_viewport().find_world_3d()
		var sp4 := w4.direct_space_state
		var c4 := _shot_cam
		for uv in [Vector2(0.5, 0.95), Vector2(0.5, 0.85), Vector2(0.2, 0.92), Vector2(0.8, 0.92), Vector2(0.5, 0.5)]:
			var origin := c4.project_ray_origin(uv * Vector2(800, 450))
			var dir := c4.project_ray_normal(uv * Vector2(800, 450))
			var q4 := PhysicsRayQueryParameters3D.create(origin, origin + dir * 400.0)
			var h4: Dictionary = sp4.intersect_ray(q4)
			if h4.is_empty():
				print("LW_SCREENRAY uv=", uv, " HIT=none")
				continue
			var col := h4.get("collider") as Node
			var mnm := "?"
			if col is MeshInstance3D:
				var mm := col as MeshInstance3D
				var mt = mm.mesh.surface_get_material(0) if mm.mesh != null and mm.mesh.get_surface_count() > 0 else null
				if mt is BaseMaterial3D:
					mnm = (mt as BaseMaterial3D).resource_name + " albedo=" + str((mt as BaseMaterial3D).albedo_color) + " shading=" + str((mt as BaseMaterial3D).shading_mode)
				elif mt is ShaderMaterial:
					mnm = "shader:" + (mt as ShaderMaterial).shader.resource_path.get_file()
			print("LW_SCREENRAY uv=", uv, " hit=", (col.name if col != null else "?"), " d=", snappedf(origin.distance_to(h4.get("position")), 0.01), " pos=", h4.get("position"), " mat=", mnm)
	if OS.get_cmdline_user_args().has("--lwmeasure"):
		var w3 := get_viewport().find_world_3d()
		var sp := w3.direct_space_state
		for pz in [Vector3(0,0,80.5), Vector3(0,0,88.5), Vector3(0,0,76.0), Vector3(0,0,95.0)]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(pz.x, 300.0, pz.z), Vector3(pz.x, -100.0, pz.z))
			var hit: Dictionary = sp.intersect_ray(q)
			print("LW_GROUND_RAY at=(", pz.x, ",", pz.z, ") hit=", (not hit.is_empty()),
				" point=", (hit.get("position") if not hit.is_empty() else "NONE"),
				" collider=", ((hit.get("collider") as Node).name if not hit.is_empty() else "NONE"))
		var cnt := 0
		for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mi3 := m as MeshInstance3D
			if mi3 == null or mi3.mesh == null:
				continue
			var nm3 := String(mi3.name).to_lower()
			if not (nm3.contains("ground") or nm3.contains("terrain") or nm3.contains("floor") or nm3.contains("street") or nm3.contains("road") or nm3.contains("map") or nm3.contains("desert") or nm3.contains("sand")):
				continue
			var ab3: AABB = mi3.global_transform * mi3.get_aabb()
			var under: bool = (ab3.position.x <= 0.0 and ab3.end.x >= 0.0 and ab3.position.z <= 80.5 and ab3.end.z >= 80.5)
			print("LW_GROUND_MESH name=", mi3.name, " min=(%.1f, %.1f) max=(%.1f, %.1f) y=%.2f..%.2f under_0_80.5=%s" % [ab3.position.x, ab3.position.z, ab3.end.x, ab3.end.z, ab3.position.y, ab3.end.y, str(under)])
			cnt += 1
			if cnt >= 20:
				break
		print("LW_GROUND_MESH total=", cnt)
	if OS.get_cmdline_user_args().has("--lwdumpnear"):
		var cam3: Camera3D = _shot_cam
		if cam3 != null:
			var cp := cam3.global_position
			print("LW_NEARMESH cam=", cp, " fwd=", -cam3.global_transform.basis.z, " near=", cam3.near)
			var nn := 0
			for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var mi2 := m as MeshInstance3D
				if mi2 == null or mi2.mesh == null or not mi2.is_visible_in_tree():
					continue
				var d2: float = mi2.global_position.distance_to(cp)
				if d2 > _argf("--lwnear", 12.0):
					continue
				var ab: AABB = mi2.global_transform * mi2.get_aabb()
				var mat2 = null
				if mi2.material_override != null:
					mat2 = mi2.material_override
				elif mi2.mesh.get_surface_count() > 0:
					mat2 = mi2.mesh.surface_get_material(0)
				var mname := "NULL"
				var acol := "n/a"
				if mat2 is BaseMaterial3D:
					mname = (mat2 as BaseMaterial3D).resource_name
					acol = str((mat2 as BaseMaterial3D).albedo_color)
				elif mat2 is ShaderMaterial:
					mname = "shader:" + (mat2 as ShaderMaterial).shader.resource_path.get_file()
				nn += 1
				if nn <= 40:
					print("LW_NEARMESH ", mi2.name, " d=", snappedf(d2, 0.1), " aabb_pos=", ab.position.snapped(Vector3(0.1,0.1,0.1)), " aabb_size=", ab.size.snapped(Vector3(0.1,0.1,0.1)), " mat=", mname, " albedo=", acol)
			print("LW_NEARMESH total=", nn)
	if dn != null and dn.has_method("sun_report"):
		print(dn.sun_report())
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


func _ground_y(x: float, z: float, from_y: float = 80.0) -> float:
	var space := get_viewport().world_3d.direct_space_state
	var from := Vector3(x, from_y, z)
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
	# ٢٩-١٠: رقم من غير سياقه = رقم غلط. السيناريو والكثافة في نفس السطر.
	var _scene := "miniworld" if OS.get_cmdline_user_args().has("--miniworld") else "full"
	var _dens := 30 if OS.get_cmdline_user_args().has("--miniworld") else 100
	print("LW_STREET scene=", _scene, " density=", _dens, " animals=", mini(plan.size(), life.animals.size()),
		" civilians=", mini(spots.size(), life.hero_nodes.size()), " origin=", street_origin)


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
	# ٢٩-١٢ (main): اللاعب مش موجود وقت البناء، فالحياة بتتوزّع على الشبكة حوالين نقطة
	# اللعب القديمة. أول ما اللاعب يظهر، بنعيد التوزيع على الشبكة حوالين نقطة نزوله —
	# نفس التوزيع على الطرق، مش تكديس حوالين نقطة.
	if life != null and not _recenter_done and frames >= 5:
		var _plr := _find_player()
		if _plr != null:
			_recenter_done = true
			_spawn_ref = Vector3(_plr.global_position.x, 0.0, _plr.global_position.z)
			var _plen: float = life.road_len_within(_spawn_ref, 400.0, 12.0)
			var _cneed := int(ceil(_plen / 100.0 * _argf("--lwcivdensity", 6.0)))
			var _kneed := int(ceil(_plen / 100.0 * _argf("--lwcardensity", 2.5)))
			life._spawn_civilians(_cneed, _spawn_ref)
			life._spawn_cars(_kneed, _spawn_ref)
			_ln_next = frames + 1
			print("LW_LIFE_RECENTER ref=", _spawn_ref.snapped(Vector3(0.1, 0.1, 0.1)),
				" play_road_km=", snappedf(_plen / 1000.0, 0.01),
				" civilians=", _cneed, " cars=", _kneed, " frames=", frames)
			# ٢٩-١٢ (main): المعايير التلاتة من نقطة نزول اللاعب نفسها، مش من النقطة المركزية.
			var _sc30 := 0
			var _sk30 := 0
			var _sk50 := 0
			for _cc in life.civ:
				var _cp: Vector3 = _cc.get("pos", Vector3.ZERO)
				if Vector2(_cp.x - _spawn_ref.x, _cp.z - _spawn_ref.z).length() <= 30.0:
					_sc30 += 1
			for _ck in life.cars:
				var _ckp: Vector3 = _ck.get("pos", Vector3.ZERO)
				var _d5 := Vector2(_ckp.x - _spawn_ref.x, _ckp.z - _spawn_ref.z).length()
				if _d5 <= 30.0:
					_sk30 += 1
				if _d5 <= 50.0:
					_sk50 += 1
			_ln_ref = _spawn_ref
			_ln_src = "player_spawn"
			print("LIFE_IN_FRAME r=30m civilians=", _sc30, " cars=", _sk30,
				" cars50=", _sk50, " cars_avg50=", snappedf(float(_sk50), 0.1),
				" frames=", frames, " ok=", (_sc30 >= 1 and _sk50 >= 1),
				" ref=", _spawn_ref.snapped(Vector3(0.1, 0.1, 0.1)), " ref_src=player_spawn")
			print("LIFE_NEAR r=50m civilians=", _sc30, " cars=", _sk50, " ref=",
				_spawn_ref.snapped(Vector3(0.1, 0.1, 0.1)), " ref_src=player_spawn")
	if life != null:
		life.tick(delta, t)
		# ٢٩-١٢ (main): العربية بتتحرك ٦–١٢ م/ث فالفريم الواحد مش مقياس — بنعدّ كل فريم
		# وبنطبع المتوسط. النطاق ٥٠ متر زي ما main طلب.
		# ٢٩-١٢ (main): المتوسط لازم يكون من نقطة اللاعب — فريمات ما قبل ظهوره
		# (المرجع المركزي) ما بتتحسبش في المتوسط، وإلا الرقم بيختلط.
		var _plc := _find_player()
		if life.cars.size() > 0 and _plc != null:
			var _rf: Vector3 = _plc.global_position
			var _n50 := 0
			for _c5 in life.cars:
				var _q5: Vector3 = _c5.get("pos", Vector3.ZERO)
				if Vector2(_q5.x - _rf.x, _q5.z - _rf.z).length() <= 50.0:
					_n50 += 1
			_cars50_sum += float(_n50)
			_cars50_n += 1
			if _cars50_n >= 30 and not _carsavg_printed:
				_carsavg_printed = true
				print("LIFE_CARS_AVG r=50m avg=", snappedf(_cars50_sum / float(_cars50_n), 0.01),
					" frames=", _cars50_n, " last=", _n50,
					" ref=", _rf.snapped(Vector3(0.1, 0.1, 0.1)), " ref_src=player_spawn",
					" ok=", (_cars50_sum / float(_cars50_n) >= 0.7))
	if OS.get_cmdline_user_args().has("--lwground") and frames >= 5 and not _gr_done:
		_gr_done = true
		_probe_ground()
	if OS.get_cmdline_user_args().has("--lwcivwall") and life != null and not _ln_done:
		_ln_done = true
		var sp5 := get_viewport().find_world_3d().direct_space_state
		var inside := 0
		var checked := 0
		var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
		for c5 in life.civ:
			var p6: Vector3 = c5.get("pos", Vector3.ZERO)
			if p6 == Vector3.ZERO:
				continue
			checked += 1
			var blocked := 0
			for d5 in dirs:
				var o5 := Vector3(p6.x, p6.y + 1.0, p6.z)
				var q5 := PhysicsRayQueryParameters3D.create(o5, o5 + (d5 as Vector3) * 1.0)
				var h5: Dictionary = sp5.intersect_ray(q5)
				if not h5.is_empty():
					blocked += 1
			if blocked >= 3:
				inside += 1
			if checked >= 48:
				break
		print("CIV_WALL inside=", inside, " of=", checked, " rule=blocked_in_3_of_4_dirs_within_1m")
	# ٢٩-١٢ (main): LIFE_NEAR كان مربوط بكاميرا اللقطة بس (وهي مش موجودة في اللعب
	# العادي) — فكان مابيطبعش خالص. بقى المرجع: كاميرا اللقطة ← اللاعب ← نقطة الشارع،
	# وبيتطبع من غير فلاج كل ٣٠٠ فريم (وكل ٦٠ مع --lwlifenear).
	if life != null and frames >= _ln_next:
		_ln_next = frames + (60 if OS.get_cmdline_user_args().has("--lwlifenear") else 150)
		var rp4 := _ln_ref
		var ref_src := _ln_src
		if _shot_cam != null and is_instance_valid(_shot_cam) and _shot_cam.current:
			rp4 = _shot_cam.global_position
			ref_src = "shot_cam"
		else:
			var pl4 := _find_player()
			if pl4 != null:
				rp4 = pl4.global_position
				ref_src = "player"
		var nc4 := 0
		var ncar4 := 0
		var nan4 := 0
		for c4 in life.civ:
			var p4: Vector3 = c4.get("pos", Vector3.ZERO)
			if Vector2(p4.x - rp4.x, p4.z - rp4.z).length() <= 50.0:
				nc4 += 1
		for cr4 in life.cars:
			var p5b: Vector3 = cr4.get("pos", Vector3.ZERO)
			if Vector2(p5b.x - rp4.x, p5b.z - rp4.z).length() <= 50.0:
				ncar4 += 1
		for a4 in life.animals:
			var n4 = a4.get("node")
			if n4 != null and is_instance_valid(n4):
				var pp4: Vector3 = (n4 as Node3D).global_position
				if Vector2(pp4.x - rp4.x, pp4.z - rp4.z).length() <= 50.0:
					nan4 += 1
		var _c30 := 0
		var _k30 := 0
		for _c in life.civ:
			var _p: Vector3 = _c.get("pos", Vector3.ZERO)
			if Vector2(_p.x - rp4.x, _p.z - rp4.z).length() <= 30.0:
				_c30 += 1
		for _cr in life.cars:
			var _q: Vector3 = _cr.get("pos", Vector3.ZERO)
			if Vector2(_q.x - rp4.x, _q.z - rp4.z).length() <= 30.0:
				_k30 += 1
		var _k50 := 0
		for _cr2 in life.cars:
			var _q2: Vector3 = _cr2.get("pos", Vector3.ZERO)
			if Vector2(_q2.x - rp4.x, _q2.z - rp4.z).length() <= 50.0:
				_k50 += 1
		var _avg := (_cars50_sum / float(maxi(1, _cars50_n)))
		print("LIFE_IN_FRAME r=30m civilians=", _c30, " cars=", _k30,
			" cars50=", _k50, " cars_avg50=", snappedf(_avg, 0.01), " frames=", _cars50_n,
			" ok=", (_c30 >= 3 and _k50 >= 1 and _avg >= 0.7),
			" ref=", rp4.snapped(Vector3(0.1, 0.1, 0.1)), " ref_src=", ref_src)
		print("RESIDENTS_MOVE moving=", life.residents_moving(), " of=", life.residents.size(),
			" pos0=", (life.residents[0]["pos"] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)) if life.residents.size() > 0 else Vector3.ZERO)
		print("LIFE_NEAR r=50m civilians=", nc4, " cars=", ncar4, " animals=", nan4,
			" ref=", rp4.snapped(Vector3(0.1, 0.1, 0.1)), " ref_src=", ref_src,
			" totals civ=", life.civ.size(), " cars=", life.cars.size(), " animals=", life.animals.size())
	if dr != null and _shot_cam != null and _shot_cam.current and frames == 3:
		var nrd := 1e9
		var nry := 0.0
		for d9 in dr.doors:
			var pv9: Node3D = (d9 as Dictionary)["pivot"]
			if pv9 != null and is_instance_valid(pv9):
				var dd9 := _shot_cam.global_position.distance_to(pv9.global_position)
				if dd9 < nrd:
					nrd = dd9
					nry = pv9.global_position.y
		print("DOOR_CHECK cam_y=", snappedf(_shot_cam.global_position.y, 0.01), " nearest_door_y=", snappedf(nry, 0.01), " nearest_m=", snappedf(nrd, 0.01), " range_m=", 2.5)
	if dr != null:
		var rp := Vector3.ZERO
		if _shot_cam != null and _shot_cam.current:
			rp = _shot_cam.global_position
		else:
			var pl3 := _find_player()
			if pl3 != null:
				rp = pl3.global_position
		dr.tick(delta, rp)
	if au != null:
		var _ws: String = (wx.state if wx != null else "clear")
		var _day := true
		if dn != null:
			_day = dn.is_day()
		au.tick(delta, _ws, _day)


func status() -> Dictionary:
	return {
		"built": built,
		"frames": frames,
		"build_ms": build_ms,
		"hour": (dn.get_hour() if dn != null else -1.0),
	}


# نقطة على طريق حقيقي من ملف الخريطة (data/map_masaken_el_salam.json) — مش تخمين.
# بترجع [x, y, z, dx, dz] لنص الطريق، والارتفاع من height_at.
func _argf(key: String, dflt: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return float(a.substr(key.length() + 1))
	return dflt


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


# ═══════════════════════════════════════════════════════════════════════════
# ٢٩-١٢ (main): رقم واحد يفصل «الخامة فاتحة» عن «الإضاءة مغسّلة».
# --lwground بيطبع albedo كل ميش أرض + في نفس الكادر: ambient_light_energy
# و sun.light_energy (وشوية إعدادات تانية بتفسّر الرقم).
# ═══════════════════════════════════════════════════════════════════════════
func _active_env() -> Environment:
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var we := n as WorldEnvironment
		if we != null and we.environment != null:
			return we.environment
	return null


func _main_sun() -> DirectionalLight3D:
	for n in get_tree().get_nodes_in_group("sun"):
		var dl := n as DirectionalLight3D
		if dl != null and dl.visible and dl.light_energy > 0.001:
			return dl
	for n2 in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var dl2 := n2 as DirectionalLight3D
		if dl2 != null and dl2.visible and dl2.light_energy > 0.001:
			return dl2
	return null


func _probe_ground() -> void:
	var kw := ["ground", "terrain", "land", "sand", "desert", "floor", "road",
		"street", "pave", "plaza", "dirt", "patch", "soil", "zone_"]
	var scanned := 0
	var hits := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		scanned += 1
		var nm := String(mi.name).to_lower()
		var is_ground := false
		for k in kw:
			if nm.find(k) >= 0:
				is_ground = true
				break
		if not is_ground:
			continue
		hits += 1
		if hits > 20:
			continue
		for si in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si)
			var alb := "none"
			var texp := "none"
			var vc := "none"
			var rough := -1.0
			var metal := -1.0
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				alb = str(sm.albedo_color)
				texp = (sm.albedo_texture.resource_path.get_file() if sm.albedo_texture != null else "none")
				vc = str(sm.vertex_color_use_as_albedo)
				rough = snappedf(sm.roughness, 0.01)
				metal = snappedf(sm.metallic, 0.01)
			elif mat != null:
				alb = "<" + mat.get_class() + ">"
			print("GROUND_ALBEDO node=", String(mi.get_path()), " surf=", si,
				" albedo=", alb, " tex=", texp, " vcol=", vc,
				" rough=", rough, " metal=", metal)
	print("GROUND_SCAN meshes=", scanned, " ground_hits=", hits, " printed=", mini(hits, 20))
	var envx := _active_env()
	var sunx := _main_sun()
	print("GROUND_LIGHT ambient_src=", (envx.ambient_light_source if envx != null else -1),
		" ambient_color=", (envx.ambient_light_color if envx != null else "n/a"),
		" ambient_energy=", snappedf(envx.ambient_light_energy if envx != null else -1.0, 0.01),
		" sky_contrib=", snappedf(envx.ambient_light_sky_contribution if envx != null else -1.0, 0.01),
		" tonemap=", (envx.tonemap_mode if envx != null else -1),
		" exposure=", snappedf(envx.tonemap_exposure if envx != null else -1.0, 0.01),
		" sun_name=", (String(sunx.name) if sunx != null else "NONE"),
		" sun_energy=", snappedf(sunx.light_energy if sunx != null else -1.0, 0.01),
		" sun_color=", (sunx.light_color if sunx != null else "n/a"),
		" sun_rot=", (sunx.rotation_degrees.snapped(Vector3(0.1, 0.1, 0.1)) if sunx != null else "n/a"),
		" fog_begin=", snappedf(envx.fog_depth_begin if envx != null else -1.0, 1.0),
		" fog_end=", snappedf(envx.fog_depth_end if envx != null else -1.0, 1.0),
		" hour=", snappedf(dn.get_hour() if dn != null else -1.0, 0.01))


# ٢٩-١٢ (main): LakeWater مقابل Zone_Canal في نفس الكادر — وجود + ظهور + حجم.
func _probe_water() -> void:
	for lw in get_tree().root.find_children("*", "Node3D", true, false):
		var ln := String(lw.name).to_lower()
		if ln.find("lakewater") < 0 and ln.find("canal") < 0:
			continue
		var n3 := lw as Node3D
		var sz := Vector3.ZERO
		var mi9 := n3 as MeshInstance3D
		if mi9 != null and mi9.mesh != null:
			sz = mi9.get_aabb().size
		print("WATER name=", String(n3.name), " visible=", n3.is_visible_in_tree(),
			" pos=", n3.global_position.snapped(Vector3(0.1, 0.1, 0.1)),
			" size_m=", sz.snapped(Vector3(0.1, 0.1, 0.1)))


# اتجاه الشارع عند أقرب نقطة — من data/map_masaken_el_salam.json مباشرة.
func _road_dir(street: String, at: Vector3) -> Vector3:
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("LW_ROADDIR FAIL open street=", street)
		return Vector3.ZERO
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data == null or not (data is Dictionary):
		return Vector3.ZERO
	var best := Vector3.ZERO
	var bd := 1e18
	for r in (data.get("roads", []) as Array):
		if str(r.get("name", "")) != street:
			continue
		var pts: Array = r.get("pts", [])
		if pts.size() < 2:
			continue
		for i in range(0, pts.size() - 1):
			var a := Vector3(float(pts[i][0]), 0.0, float(pts[i][1]))
			var b := Vector3(float(pts[i + 1][0]), 0.0, float(pts[i + 1][1]))
			var dd := Vector2(a.x - at.x, a.z - at.z).length()
			if dd < bd:
				bd = dd
				best = b - a
	print("LW_ROADDIR street=", street, " at=", at.snapped(Vector3(0.1, 0.1, 0.1)),
		" best_len=", snappedf(best.length(), 0.01), " nearest_seg_m=", snappedf(bd, 0.1))
	if best.length() < 0.01:
		return Vector3.ZERO
	return best.normalized()


# ═══════════════════════════════════════════════════════════════════════════
# ٢٩-١٢ (main): نقطة الدخول الرسمية للقطة — بتتنادى من لوب الماتش الشغال.
# مفيش await جوه الدالة: الكاميرا تتحط، الفريم يتقرا، الملف يتكتب، ترجع bool.
# أول نداء = warming (false) · النداء اللي بعده = بيكتب الملف (true).
# ═══════════════════════════════════════════════════════════════════════════
func shot_ground(x: float, z: float, path: String, y: float = 2.7, look: Vector3 = Vector3.INF) -> void:
	# شرط التشغيل: --shot-ground=x,z[,y[,lx,ly,lz]] من main.gd بس.
	if _shot_cam == null or not is_instance_valid(_shot_cam):
		_shot_cam = Camera3D.new()
		_shot_cam.name = "LW_ShotCam"
		add_child(_shot_cam)
		_shot_cam.global_position = Vector3(x, y, z)
		var _lk: Vector3 = look if look != Vector3.INF else Vector3(x, y - 0.5, z + 30.0)
		_shot_cam.look_at(_lk, Vector3.UP)
		_shot_cam.fov = 70.0
		_shot_cam.current = true
		print("LW_SHOT_GROUND_SETUP x=", x, " y=", y, " z=", z, " pos=", _shot_cam.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		print("LW_SHOT_GROUND_FAIL no_viewport")
		return
	var tex := vp.get_texture()
	if tex == null:
		print("LW_SHOT_GROUND_FAIL no_texture")
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		print("LW_SHOT_GROUND_FAIL image_null")
		return
	var dir := path.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(path)
	var bytes := 0
	if FileAccess.file_exists(path):
		var ff := FileAccess.open(path, FileAccess.READ)
		if ff != null:
			bytes = ff.get_length()
			ff.close()
	print("LW_SHOT path=", path, " bytes=", bytes, " ok=", err == OK and bytes > 0,
		" w=", img.get_width(), " h=", img.get_height(), " err=", err)


func shot_now(path: String) -> bool:
	var vp := get_viewport()
	if vp == null:
		print("LW_SHOT path=", path, " bytes=0 ok=false reason=no_viewport")
		return false
	if _shot_cam == null or not is_instance_valid(_shot_cam):
		_shot_cam = Camera3D.new()
		_shot_cam.name = "LW_ShotCam"
		add_child(_shot_cam)
		var pl := _find_player()
		if pl != null:
			var fwd: Vector3 = -pl.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			_shot_cam.global_position = pl.global_position + Vector3(0.0, 14.0, 0.0) - fwd * 20.0
			var look: Vector3 = pl.global_position + Vector3(0.0, 6.0, 0.0) + fwd * 45.0
			_shot_cam.look_at(look, Vector3.UP)
			_shot_cam.fov = 70.0
			print("LW_SHOT_SETUP cam=player pos=", _shot_cam.global_position.snapped(Vector3(0.1, 0.1, 0.1)),
				" look=", look.snapped(Vector3(0.1, 0.1, 0.1)), " player=", pl.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
		else:
			_shot_cam.global_position = Vector3(0.0, 12.0, 100.0)
			_shot_cam.look_at(Vector3(0.0, 11.0, 110.0), Vector3.UP)
			_shot_cam.fov = 70.0
			print("LW_SHOT_SETUP cam=fallback player=NONE pos=", _shot_cam.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
		_shot_cam.current = true
		print("LW_SHOT path=", path, " bytes=0 ok=false reason=warming")
		return false
	var tex := vp.get_texture()
	if tex == null:
		print("LW_SHOT path=", path, " bytes=0 ok=false reason=no_texture")
		return false
	var img := tex.get_image()
	if img == null:
		print("LW_SHOT path=", path, " bytes=0 ok=false reason=image_null")
		return false
	if img.is_empty():
		print("LW_SHOT path=", path, " bytes=0 ok=false reason=image_empty w=", img.get_width(), " h=", img.get_height())
		return false
	var dir := path.get_base_dir()
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(path)
	var bytes := 0
	if FileAccess.file_exists(path):
		var ff := FileAccess.open(path, FileAccess.READ)
		if ff != null:
			bytes = ff.get_length()
			ff.close()
	var ok := (err == OK) and bytes > 0
	print("LW_SHOT path=", path, " bytes=", bytes, " ok=", ok,
		" w=", img.get_width(), " h=", img.get_height(), " err=", err)
	return ok


# نقاط شبكة الشوارع من data/map_masaken_el_salam.json — كل ~spacing متر على كل طريق.
func _build_road_points(spacing: float) -> Array:
	var out: Array = []
	var f := FileAccess.open("res://data/map_masaken_el_salam.json", FileAccess.READ)
	if f == null:
		print("LW_ROADS FAIL open")
		return out
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data == null or not (data is Dictionary):
		print("LW_ROADS FAIL parse")
		return out
	var total_len := 0.0
	for r in (data.get("roads", []) as Array):
		var pts: Array = r.get("pts", [])
		if pts.size() < 2:
			continue
		for i in range(0, pts.size() - 1):
			var a := Vector3(float(pts[i][0]), 0.0, float(pts[i][1]))
			var b := Vector3(float(pts[i + 1][0]), 0.0, float(pts[i + 1][1]))
			var seg := b - a
			var L := seg.length()
			if L < 0.5:
				continue
			total_len += L
			var d := seg / L
			var steps := maxi(1, int(L / spacing))
			for k in steps:
				var p := a + seg * (float(k) / float(steps))
				var y := 0.0
				if H != null and H.game != null and H.game.has_method("height_at"):
					y = float(H.game.height_at(p.x, p.z))
				out.append({"pos": Vector3(p.x, y, p.z), "dir": d})
	print("LW_ROADS points=", out.size(), " total_km=", snappedf(total_len / 1000.0, 0.01), " spacing_m=", spacing)
	return out
