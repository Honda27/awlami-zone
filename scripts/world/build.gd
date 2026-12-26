extends RefCounted
# وحدة التجميع — بناء العالم بالترتيب (تفكيك 26-12، معيار مهند #2).
# المسؤولية: ترتيب نداءات الوحدات فقط. مفيش منطق هنا.
const NatureMod = preload("res://scripts/world/nature.gd")
const GrassMod = preload("res://scripts/world/grass.gd")
const MaterialsMod = preload("res://scripts/world/materials.gd")
const SceneryMod = preload("res://scripts/world/scenery.gd")
const ZonemapMod = preload("res://scripts/world/zonemap.gd")
const TerrainMod = preload("res://scripts/world/terrain.gd")
const WaterMod = preload("res://scripts/world/water.gd")
const LootMod = preload("res://scripts/world/loot.gd")
const RoadsMod = preload("res://scripts/world/roads.gd")
const CityMod = preload("res://scripts/world/city.gd")
var H = null


func _init(host) -> void:
	H = host



func _step(step_name: String, fn: Callable) -> void:
	var t := Time.get_ticks_msec()
	fn.call()
	print("BUILD step=", step_name, " ms=", Time.get_ticks_msec() - t, " at=", Time.get_ticks_msec())


func run(g):
	H._nature = H.NatureMod.new(H)
	H._grass = H.GrassMod.new(H)
	H._materials = H.MaterialsMod.new(H)
	H._scenery = H.SceneryMod.new(H)
	H._zonemap = H.ZonemapMod.new(H)
	H._terrain = H.TerrainMod.new(H)
	H._water = H.WaterMod.new(H)
	H._loot = H.LootMod.new(H)
	H._roads = H.RoadsMod.new(H)
	H._city = H.CityMod.new(H)
	var _bt0 := Time.get_ticks_msec()
	H.game = g
	if OS.get_cmdline_user_args().has("--miniworld"):
		H.world_density = 0.3
	print("WORLD_DENSITY=", H.world_density, " miniworld=", OS.get_cmdline_user_args().has("--miniworld"))
	_step("make_materials", H._materials.make_materials)
	H.game.mats = H.mats
	_step("make_terrain", H._terrain.make_terrain)
	_step("make_streets", H._roads.make_streets)
	_step("build_road_grid", H._roads.build_road_grid)
	_step("make_city", H._city.make_city)
	_step("make_zone_map", H._zonemap.make_zone_map)
	_step("make_horizon", H._scenery.make_horizon)
	# 24-12: مع --housemodels بنبني البيوت كمان حتى لو البلدة اتحملت (عشان نشوف مبانٍ حقيقية).
	if not H.zone_map_ok or OS.get_cmdline_user_args().has("--housemodels"):
		_step("make_houses", H._city.make_houses)
	if OS.get_cmdline_user_args().has("--housemodels"):
		_step("make_street_buildings", H._city.make_street_buildings)
	_step("make_water", H._water.make_water)
	_step("make_borders", H._scenery.make_borders)
	_step("make_outfits", H._scenery.make_outfits)
	_step("make_trees", H._nature.make_trees)
	_step("make_tree_shadows", H._nature.make_tree_shadows)
	_step("make_near_trees", H._nature.make_near_trees)
	_step("make_rocks", H._nature.make_rocks)
	_step("place_ph_models", H._scenery.place_ph_models)
	_step("make_grass", H._grass.make_grass)
	_step("paint_nature", H._nature.paint_nature)
	H._grass.make_grass_near()
	H._loot.make_loot_renderers()
	print("WORLD_BUILD ms=", Time.get_ticks_msec() - _bt0, " density=", H.world_density, " trees=", H.tree_spots.size(), " houses_spots=", H.game.house_spots.size(), " grass_far=", H.grass_count, " grass_near=", H.near_grass_count)

	# 24-12: قياس مباشر لأرقام الرسم بعد بناء العالم (بدل انتظار 60 ثانية بروب)
	# بنأجلها ٣ ثواني عشان تكون بعد أول فريم مرسوم مش وقت التحميل
	H.get_tree().create_timer(3.0).timeout.connect(func():
		print("PERFDIRECT draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			" objects=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		# جرد الميشات المرئية بالفئة (أول كلمة في الاسم) — عشان نعرف مين بيعمل النداءات
		var _cats := {}
		for _mi in H.get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var _m2 := _mi as MeshInstance3D
			if _m2 == null or _m2.mesh == null or not _m2.is_visible_in_tree():
				continue
			var _nm := String(_m2.name).to_lower()
			var _cat := _nm.split("_")[0].split("-")[0]
			_cats[_cat] = int(_cats.get(_cat, 0)) + 1
		var _ks := _cats.keys()
		_ks.sort_custom(func(a, b): return int(_cats[a]) > int(_cats[b]))
		var _out := ""
		for _i3 in mini(12, _ks.size()):
			_out += "%s=%d " % [_ks[_i3], int(_cats[_ks[_i3]])]
		print("MESHCATS visible=", _cats.values().reduce(func(a,b): return a+b, 0), " ", _out))
