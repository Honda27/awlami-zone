extends RefCounted
class_name AssetCatalog
## سجل الأصول المربوط بالكود — مولَّد آليًا، ممنوع يتعدّل بالإيد.
##
## كل مسار هنا موجود على القرص ومتحقَّق وقت التوليد، ومربوط بمجموعة لها دور.
## المستهلك: أي سكربت بياخد موديل/تكستشر من مجموعة بدل مسار ثابت.
## القياس: tools/asset_audit.gd — يعدّ الموجود والناقص واللي من غير استيراد.
## الأساس: 87c10f6 · الملفات: 179 · المجموعات: 14
## المولّد: tools/gen_asset_catalog.py

const BASE_COMMIT := "87c10f6"

const GROUPS := {
	"characters_rocketbox": {
		"role": "character",
		"models": [
			"res://models/char/rocketbox/Female_Adult_01.glb",
			"res://models/char/rocketbox/Female_Adult_02.glb",
			"res://models/char/rocketbox/Female_Adult_03.glb",
			"res://models/char/rocketbox/Female_Adult_04.glb",
			"res://models/char/rocketbox/Female_Adult_05.glb",
			"res://models/char/rocketbox/Female_Adult_06.glb",
			"res://models/char/rocketbox/Female_Adult_04.glb",
			"res://models/char/rocketbox/Male_Adult_02.glb",
			"res://models/char/rocketbox/Male_Adult_03.glb",
			"res://models/char/rocketbox/Male_Adult_04.glb",
			"res://models/char/rocketbox/Male_Adult_05.glb",
			"res://models/char/rocketbox/Male_Adult_06.glb",
			"res://char/rocketbox/Military_Female_01.glb",
			"res://char/rocketbox/Military_Female_02.glb",
			"res://char/rocketbox/Military_Male_01.glb",
			"res://char/rocketbox/Military_Male_02.glb",
			"res://char/rocketbox/Military_Male_03.glb",
			"res://char/rocketbox/Military_Male_04.glb",
			"res://char/rocketbox/Military_Male_05.glb",
			"res://char/rocketbox/Military_Male_06.glb",
		],
		"textures": [
			"res://char/rocketbox/Female_Adult_01_0.png",
			"res://char/rocketbox/Female_Adult_02_0.png",
			"res://char/rocketbox/Female_Adult_03_0.png",
			"res://char/rocketbox/Female_Adult_04_0.png",
			"res://char/rocketbox/Female_Adult_05_0.png",
			"res://char/rocketbox/Female_Adult_06_0.png",
			"res://char/rocketbox/Male_Adult_01_0.png",
			"res://char/rocketbox/Male_Adult_02_0.png",
			"res://char/rocketbox/Male_Adult_03_0.png",
			"res://char/rocketbox/Male_Adult_04_0.png",
			"res://char/rocketbox/Male_Adult_05_0.png",
			"res://char/rocketbox/Male_Adult_06_0.png",
			"res://char/rocketbox/Military_Female_01_0.png",
			"res://char/rocketbox/Military_Female_02_0.png",
			"res://char/rocketbox/Military_Male_01_0.png",
			"res://char/rocketbox/Military_Male_02_0.png",
			"res://char/rocketbox/Military_Male_03_0.png",
			"res://char/rocketbox/Military_Male_04_0.png",
			"res://char/rocketbox/Military_Male_05_0.png",
			"res://char/rocketbox/Military_Male_06_0.png",
		],
	},
	"characters_kaykit": {
		"role": "character",
		"models": [
			"res://legacy/models/char/kaykit/Barbarian.glb",
			"res://legacy/models/char/kaykit/Mage.glb",
			"res://legacy/models/char/kaykit/Rogue.glb",
			"res://legacy/models/char/kaykit/Rogue_Hooded.glb",
			"res://legacy/models/char/kaykit/Skeleton_Mage.glb",
			"res://legacy/models/char/kaykit/Skeleton_Minion.glb",
			"res://legacy/models/char/kaykit/Skeleton_Rogue.glb",
		],
		"textures": [
			"res://legacy/models/char/kaykit/Barbarian_barbarian_texture.png",
			"res://legacy/models/char/kaykit/Knight_knight_texture.png",
			"res://legacy/models/char/kaykit/Mage_mage_texture.png",
			"res://legacy/models/char/kaykit/Rogue_Hooded_rogue_texture.png",
			"res://legacy/models/char/kaykit/Rogue_rogue_texture.png",
			"res://legacy/models/char/kaykit/Skeleton_Mage_skeleton_texture.png",
			"res://legacy/models/char/kaykit/Skeleton_Minion_skeleton_texture.png",
			"res://legacy/models/char/kaykit/Skeleton_Rogue_skeleton_texture.png",
		],
	},
	"weapons_polyy": {
		"role": "weapon",
		"models": [
			"res://guns_polyy/full/bolt_action_sniper_rifle.glb",
			"res://guns_polyy/full/compact_polymer_pistol.glb",
			"res://guns_polyy/full/pump_action_shotgun.glb",
		],
		"textures": [
			"res://guns_polyy/full/belt_fed_light_machine_gun_0.png",
			"res://guns_polyy/full/belt_fed_light_machine_gun_1.png",
			"res://guns_polyy/full/bolt_action_sniper_rifle_0.png",
			"res://guns_polyy/full/bolt_action_sniper_rifle_1.png",
			"res://guns_polyy/full/compact_polymer_pistol_0.png",
			"res://guns_polyy/full/compact_polymer_pistol_1.png",
			"res://guns_polyy/full/compact_submachine_gun_0.png",
			"res://guns_polyy/full/compact_submachine_gun_1.png",
			"res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__AR_2.glb",
			"res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__AR_3.glb",
			"res://guns_polyy/full/pump_action_shotgun_0.png",
			"res://guns_polyy/full/pump_action_shotgun_1.png",
		],
	},
	"weapons_polyy_mirror": {
		"role": "weapon",
		"textures": [
			"res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__AR_4.glb",
			"res://assets/library/quaternius-guns/models__guns__quaternius__SciFiModularGuns__AR_5.glb",
		],
	},
	"buildings_kit": {
		"role": "building",
		"models": [
			"res://models/buildings/door_plank_m.glb",
			"res://models/buildings/roof_flat_deck_a.glb",
			"res://models/buildings/wall_ashlar_a.glb",
			"res://models/buildings/wall_ashlar_door_m.glb",
			"res://models/buildings/wall_ashlar_window_a.glb",
			"res://models/buildings/wall_cob_a.glb",
			"res://models/buildings/wall_cob_door_m.glb",
			"res://models/buildings/wall_cob_window_a.glb",
		],
		"textures": [
			"res://models/buildings/door_plank_m_wood_planks.png",
			"res://models/buildings/roof_flat_deck_a_square_flags.png",
			"res://models/buildings/wall_ashlar_a_stone_ashlar.png",
			"res://models/buildings/wall_ashlar_door_m_stone_ashlar.png",
			"res://models/buildings/wall_ashlar_window_a_stone_ashlar.png",
			"res://models/buildings/wall_cob_a_bone_plaster.png",
			"res://models/buildings/wall_cob_a_stone_rubble.png",
			"res://models/buildings/wall_cob_door_m_bone_plaster.png",
			"res://models/buildings/wall_cob_door_m_stone_ashlar.png",
			"res://models/buildings/wall_cob_door_m_wood_timber.png",
			"res://models/buildings/wall_cob_window_a_bone_plaster.png",
			"res://models/buildings/wall_cob_window_a_ink_glass.png",
			"res://models/buildings/wall_cob_window_a_stone_ashlar.png",
			"res://models/buildings/wall_cob_window_a_stone_rubble.png",
			"res://models/buildings/wall_cob_window_a_wood_timber.png",
		],
	},
	"city_roads": {
		"role": "building",
		"models": [
			"res://models/city/road-crossroad.glb",
			"res://models/city/road-curve.glb",
		],
		"textures": [
			"res://models/city/kenney-city-roads/Textures/colormap.png",
			"res://models/city/road-crossroad_0.png",
			"res://models/city/road-curve_0.png",
		],
	},
	"props_ph": {
		"role": "prop",
		"models": [
			"res://models/ph/boulder_01/boulder_01_2k.gltf",
			"res://models/ph/namaqualand_boulder_02/namaqualand_boulder_02_2k.gltf",
			"res://models/ph/quiver_tree_01/quiver_tree_01_2k.gltf",
			"res://ph/quiver_tree_01/quiver_tree_01_lod.gltf",
		],
		"textures": [
			"res://models/ph/boulder_01/textures/boulder_01_arm_2k.jpg",
			"res://models/ph/boulder_01/textures/boulder_01_diff_2k.jpg",
			"res://models/ph/boulder_01/textures/boulder_01_nor_gl_2k.jpg",
			"res://models/ph/namaqualand_boulder_02/textures/namaqualand_boulder_02_arm_2k.jpg",
			"res://models/ph/namaqualand_boulder_02/textures/namaqualand_boulder_02_diff_2k.jpg",
			"res://models/ph/namaqualand_boulder_02/textures/namaqualand_boulder_02_nor_gl_2k.jpg",
			"res://ph/quiver_tree_01/Image.png",
			"res://models/ph/quiver_tree_01/textures/quiver_tree_01_leaf_arm_2k.jpg",
			"res://models/ph/quiver_tree_01/textures/quiver_tree_01_leaf_diff_2k.jpg",
			"res://models/ph/quiver_tree_01/textures/quiver_tree_01_leaf_nor_gl_2k.jpg",
			"res://models/ph/quiver_tree_01/textures/quiver_tree_01_trunk_arm_2k.jpg",
			"res://models/ph/quiver_tree_01/textures/quiver_tree_01_trunk_diff_2k.jpg",
			"res://models/ph/quiver_tree_01/textures/quiver_tree_01_trunk_nor_gl_2k.jpg",
		],
		"data": [
			"res://models/ph/boulder_01/boulder_01.bin",
			"res://models/ph/namaqualand_boulder_02/namaqualand_boulder_02.bin",
			"res://models/ph/quiver_tree_01/quiver_tree_01.bin",
			"res://models/quiver_tree_01/quiver_tree_01_lod.bin",
		],
	},
	"props_desert": {
		"role": "prop",
		"models": [
			"res://models/desert/alpine-snow-village-alpine-village-squar-027f04a9-starter-scene.glb",
		],
	},
	"hud_kit": {
		"role": "ui",
		"models": [
			"res://shooter_hud/shooter_hud/damage_indicator.tscn",
			"res://shooter_hud/shooter_hud/hud.tscn",
			"res://shooter_hud/shooter_hud/killfeed.tscn",
		],
		"textures": [
			"res://shooter_hud/shooter_hud/bars/barBack_horizontalLeft.png",
			"res://shooter_hud/shooter_hud/bars/barBack_horizontalRight.png",
			"res://shooter_hud/shooter_hud/bars/barBlue_horizontalLeft.png",
			"res://shooter_hud/shooter_hud/bars/barBlue_horizontalRight.png",
			"res://shooter_hud/shooter_hud/bars/barGreen_horizontalMid.png",
			"res://shooter_hud/shooter_hud/bars/barRed_horizontalLeft.png",
			"res://shooter_hud/shooter_hud/bars/barRed_horizontalRight.png",
			"res://shooter_hud/shooter_hud/crosshairs/crosshair_a.png",
			"res://shooter_hud/shooter_hud/crosshairs/crosshair_b.png",
			"res://shooter_hud/shooter_hud/crosshairs/crosshair_color_b.png",
			"res://shooter_hud/shooter_hud/crosshairs/crosshair_color_c.png",
			"res://shooter_hud/shooter_hud/crosshairs/crosshair_color_d.png",
			"res://shooter_hud/shooter_hud/crosshairs/crosshair_d.png",
			"res://shooter_hud/shooter_hud/icons/audioOn.png",
			"res://shooter_hud/shooter_hud/icons/cart.png",
			"res://shooter_hud/shooter_hud/icons/gear.png",
			"res://shooter_hud/shooter_hud/icons/home.png",
			"res://shooter_hud/shooter_hud/icons/icon_circle.png",
			"res://shooter_hud/shooter_hud/icons/minimap_arrow_b.png",
			"res://shooter_hud/shooter_hud/icons/minimap_arrow_c.png",
			"res://shooter_hud/shooter_hud/icons/minimap_arrow_d.png",
			"res://shooter_hud/shooter_hud/icons/musicOn.png",
			"res://shooter_hud/shooter_hud/icons/pause.png",
			"res://shooter_hud/shooter_hud/icons/target.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_notch_bl.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_notch_br.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_notch_tl.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_notch_tr.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_notches.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_notches_top.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_screws.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_tab.png",
			"res://shooter_hud/shooter_hud/panels/panel_glass_tab_blade.png",
		],
	},
	"character_textures": {
		"role": "texture",
		"textures": [
			"res://models/char/rocketbox/Female_Adult_05.glb",
			"res://models/char/rocketbox/Female_Adult_06.glb",
			"res://models/char/rocketbox/Male_Adult_01.glb",
			"res://models/char/rocketbox/Male_Adult_02.glb",
			"res://models/char/rocketbox/Male_Adult_03.glb",
			"res://models/char/rocketbox/Male_Adult_04.glb",
			"res://models/char/rocketbox/Male_Adult_05.glb",
			"res://models/char/rocketbox/Male_Adult_06.glb",
			"res://models/char/ual/rigged_waistcoat_diffuse.jpg",
			"res://models/char/ual/rigged_waistcoat_normal.jpg",
			"res://models/char/ual/rigged_waistcoat_orm.jpg",
			"res://models/soldier_file2.jpg",
		],
	},
	"vehicle_plane": {
		"role": "vehicle",
		"textures": [
			"res://assets/plane/mintplane_diffuse.jpg",
			"res://assets/plane/mintplane_normal.jpg",
			"res://assets/plane/mintplane_orm.jpg",
		],
	},
	"textures_pbr": {
		"role": "texture",
		"textures": [
			"res://textures/pbr/aerial_grass_rock_rough_1k.jpg",
			"res://textures/pbr/bark_diff_1k.jpg",
			"res://textures/pbr/bark_nor_gl_1k.jpg",
			"res://textures/pbr/bark_rough_1k.jpg",
			"res://textures/pbr/leaves_diff_1k.jpg",
		],
	},
	"textures_loose": {
		"role": "texture",
		"textures": [
			"res://textures/ground_normal.jpg",
		],
	},
}

static func group_names() -> PackedStringArray:
	var out := PackedStringArray()
	for k in GROUPS.keys():
		out.append(String(k))
	return out


static func has_group(name: String) -> bool:
	return GROUPS.has(name)


static func group(name: String) -> Dictionary:
	if not GROUPS.has(name):
		return {}
	return GROUPS[name]


static func role(name: String) -> String:
	return String(group(name).get("role", ""))


static func models(name: String) -> Array:
	return group(name).get("models", [])


static func textures(name: String) -> Array:
	return group(name).get("textures", [])


static func data(name: String) -> Array:
	return group(name).get("data", [])


static func groups_for_role(want: String) -> PackedStringArray:
	var out := PackedStringArray()
	for k in GROUPS.keys():
		if String(GROUPS[k].get("role", "")) == want:
			out.append(String(k))
	return out


static func all_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for k in GROUPS.keys():
		for key in ["models", "textures", "data"]:
			for p in GROUPS[k].get(key, []):
				out.append(String(p))
	return out


static func count() -> int:
	return all_paths().size()


## اختيار ثابت (نفس seed = نفس الموديل) عشان الماتش يتكرر بنفس الشكل.
static func pick(name: String, seed_value: int) -> String:
	var arr := models(name)
	if arr.is_empty():
		return ""
	return String(arr[absi(seed_value) % arr.size()])

