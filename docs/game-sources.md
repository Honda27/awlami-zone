# مصادر اللعبة — جرد واحد لكل مصدر بدليله

الفرع `canonical` · الكوميت `6d77959` · تاريخ القياس 2026-12-26.
الحزمة المقاسة: `awlami-zone-vc228.apk` — 227,507,700 بايت · 1,290 مدخل تحت `assets/`.

## إزاي كل خلية اتقاست

كل رقم في الجدول ده وراه أمر. مفيش خلية واحدة بالافتراض:

| الرمز | يعني إيه | الأمر اللي بيقيسه |
|---|---|---|
| T | الملف متتبَّع في الشجرة | `git ls-tree -r --name-only HEAD` |
| D | الملف موجود على القرص | `test -f <path>` |
| I | ليه استيراد | `<file>.import` + المسار اللي في `dest_files` |
| A | جوه الحزمة | `unzip -l awlami-zone-vc228.apk` ومقارنة `assets/<path>` |
| C | متوصّل في الكود | `grep -n` على `res://` (نص حرفي · بادئة const · `DirAccess` · اسم ملف · `images[].uri` جوه موديل متوصّل) |

## الخلاصة

- **56 مصدر** في الكتالوج: 42 منهم ليهم ملفات، و14 موجودين في الخطة/الكود ومش في الشجرة، و8 مجمّدين تحت `addons-unused/`.
- **3,833 ملف أصل** اتقاس (موديل · تكستشر · صوت · خط · شيدر · أيقونة · سكربت أدون).
- **524** منهم ليهم مدخل في حزمة vc228 (الحزمة فيها 1,290 مدخل أصلًا، منها ٥٥٠ ملف استيراد ومخرج استيراد (`.scn` · `.ctex` · `.oggvorbisstr` · `.fontdata`) جوه `.godot/`).
- **334 متوصّل** بمرجع فعلي في الكود. **3,499 مش متوصّل**، منهم **2,856** جوه المجمّد (`addons-unused/`).
- بره المجمّد: **974 ملف، 331 متوصّل** والباقي متسجّل في قايمة الفجوات تحت.
- **20** بند الكود/الخطة بيطلبه ومش موجود خالص.
- **520** ملف `.import` بلا أصل (المصدر نفسه مش في الشجرة).
- **62** مجموعة ملفات بنفس البايتات في مكانين — **105.7 ميجا** مكرّرة.

## جدول المصادر

الحالة: `wired` = في الحزمة ومتوصّل · `in_apk_unwired` = بيتشحن ومحدش بيستخدمه · `parked` = مجمّد بره الحزمة · `absent` = مطلوب ومش موجود.

| # | المصدر | النوع | المسار في الشجرة | ملفات | .import | جوه APK | متوصّل | الحالة | الترخيص | دليل الترخيص |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Quaternius Animated Human (Male_Casual · Male_LongSleeve) | model | `models/char/Male_Casual.glb` · `models/char/Male_LongSleeve.glb` | 2 | 2 | 2 | 2 | `wired` | CC0 1.0 | ASSET-LICENSES.md «char» |
| 2 | Quaternius Universal Animation Library 1+2 | model | `models/char/ual` | 6 | 5 | 6 | 3 | `wired` | CC0 1.0 | models/char/ual/LICENSE |
| 3 | Bip01 military soldier rig (own rig) | model | `models/char/military` | 12 | 11 | 12 | 4 | `wired` | own work | ASSET-LICENSES.md «military» |
| 4 | Microsoft Rocketbox avatars (12) | model | `models/char/rocketbox` | 12 | 12 | 12 | 12 | `wired` | MIT | ASSET-LICENSES.md «rocketbox» |
| 5 | Kenney Blocky characters (18) — يطلبها rig.gd ومش في الشجرة | model | `models/char/blocky` | 0 | 0 | 0 | 0 | `absent` | CC0 1.0 | scripts/rig.gd:53-55 |
| 6 | Rocketbox — نسخة تانية في char/rocketbox (بايتات مختلفة) | model | `char/rocketbox` | 40 | 40 | 40 | 0 | `in_apk_unwired` | MIT | ASSET-LICENSES.md «rocketbox» |
| 7 | KayKit Adventurers + Skeletons (منقول تحت legacy/) | model | `legacy/models/char/kaykit` | 16 | 16 | 16 | 1 | `wired` | CC0 1.0 | legacy/models/char/kaykit/LICENSE-Adventurers.txt |
| 8 | soldier.glb (جسم اللاعب) + vanguard diffuse | model | `models/soldier.glb` · `models/soldier_vanguard_vanguard_diffuse_tga.jpg` · `models/soldier_file2.jpg` | 3 | 3 | 3 | 2 | `wired` | own work | ASSET-LICENSES.md «military» |
| 9 | Quaternius guns (7) | model | `models/guns` | 7 | 7 | 7 | 7 | `wired` | CC0 1.0 | ASSET-LICENSES.md «weapons» |
| 10 | Polyy PBR guns — models/guns_polyy | model | `models/guns_polyy` | 3 | 3 | 3 | 1 | `wired` | CC0 1.0 | ASSET-LICENSES.md «weapons» |
| 11 | Polyy PBR guns — نسخة تانية في guns_polyy/ على الجذر | model | `guns_polyy` | 18 | 18 | 18 | 0 | `in_apk_unwired` | CC0 1.0 | ASSET-LICENSES.md «weapons» |
| 12 | KayKit + Kenney building kit | model | `models/buildings` | 51 | 51 | 51 | 51 | `wired` | CC0 1.0 | ASSET-LICENSES.md «buildings» |
| 13 | building kit — نسخة تانية في buildings/ على الجذر | model | `buildings` | 23 | 23 | 23 | 0 | `in_apk_unwired` | CC0 1.0 | ASSET-LICENSES.md «buildings» |
| 14 | Kenney City Kit (Roads) 2.2 + colormap | model | `models/city` | 7 | 7 | 7 | 3 | `wired` | CC0 1.0 | models/city/kenney-city-roads/Textures/LICENSE-colormap.txt |
| 15 | Kenney City Kit (Commercial) — city.gd بيمسحها ومش موجودة | model | `models/city/kenney-city-commercial` | 0 | 0 | 0 | 0 | `absent` | CC0 1.0 | scripts/world/city.gd:14 |
| 16 | Quaternius stylized nature (pine) | model | `models/sal` | 4 | 4 | 4 | 4 | `wired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 17 | props: desert · snow · rock · tree | model | `models/desert` · `models/snow` · `models/rock` · `models/tree` | 5 | 5 | 5 | 4 | `wired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 18 | Poly Haven photoscan meshes (models/ph) | model | `models/ph` | 3 | 3 | 3 | 3 | `wired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 19 | Poly Haven photoscan set: boulders + quiver tree (ph/) | model | `ph` | 21 | 17 | 21 | 0 | `in_apk_unwired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 20 | mintplane aircraft | model | `models/plane` | 4 | 4 | 4 | 1 | `wired` | CC0 1.0 | ASSET-LICENSES.md «vehicles» |
| 21 | Animation libraries (retargeted.res · rifle_idle.res) | model | `models/anim` | 2 | 0 | 2 | 2 | `wired` | own work | ASSET-LICENSES.md «military» |
| 22 | موديلات اللوت اللي world.gd بيطلبها كـ.fbx.scn — مش موجودة | model | `.godot/imported/AssaultRifle_1.fbx` | 0 | 0 | 0 | 0 | `absent` | unknown | scripts/world.gd:69-76 |
| 23 | PBR textures (textures/pbr) | texture | `textures/pbr` | 18 | 18 | 18 | 8 | `wired` | CC0 1.0 | ASSET-LICENSES.md «vfx» |
| 24 | Terrain textures (textures/terrain) | texture | `textures/terrain` | 13 | 13 | 13 | 13 | `wired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 25 | Desert textures (textures/desert) | texture | `textures/desert` | 5 | 5 | 5 | 5 | `wired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 26 | Gun textures (textures/guns) | texture | `textures/guns` | 3 | 3 | 3 | 3 | `wired` | CC0 1.0 | ASSET-LICENSES.md «weapons» |
| 27 | تكستشرات سايبة في textures/ (bark · grass · wall · roof · metal …) | texture | `@textures-loose` | 20 | 20 | 20 | 19 | `wired` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 28 | Poly Haven HDRI sky (sky_day.hdr) | texture | `textures/sky_day.hdr` · `addons-unused/sky_day.hdr` | 1 | 0 | 0 | 0 | `on_disk_unwired` | CC0 1.0 | ASSET-LICENSES.md «sky» |
| 29 | باك الصوت الأصلي (ملفات sfx/ على الجذر) | audio | `@sfx-loose` | 14 | 14 | 14 | 14 | `wired` | own work | ASSET-LICENSES.md «sounds» |
| 30 | مكتبة الصوت المشتركة (79 ogg) | audio | `sfx/library` | 79 | 79 | 79 | 79 | `wired` | CC0 1.0 / Gemini terms | ASSET-LICENSES.md «Shared audio library» |
| 31 | Kenney UI Pack (assets/ui/kenney_ui) | texture | `assets/ui/kenney_ui` | 82 | 82 | 82 | 82 | `wired` | CC0 1.0 | assets/ui/kenney_ui · scripts/hud.gd:578 |
| 32 | Shooter HUD — Kenney UI Pack mirror + Kenney Future font | texture | `shooter_hud` | 46 | 43 | 46 | 3 | `wired` | CC0 1.0 | shooter_hud/shooter_hud/README.md |
| 33 | IBM Plex Sans Arabic Bold + Noto Sans Arabic Regular | font | `fonts` | 2 | 2 | 2 | 2 | `wired` | SIL OFL 1.1 | ASSET-LICENSES.md «fonts» |
| 34 | أيقونات التطبيق (config/icon + 4 launcher icons) | icon | `@icons` | 0 | 0 | 0 | 0 | `absent` | own work | project.godot:24 · export_presets.cfg launcher_icons |
| 35 | شيدرات التضاريس وسور المنطقة | shader | `shaders` | 2 | 0 | 2 | 2 | `wired` | own work | shaders/ |
| 36 | Godot water shader | shader | `scripts/zone_water.gdshader` | 1 | 0 | 1 | 1 | `wired` | MIT | ASSET-LICENSES.md «water» |
| 37 | gloot inventory addon (مجمّد تحت addons-unused) | addon | `addons-unused/ui_lib/ui_library/addons/gloot` | 20 | 10 | 0 | 0 | `on_disk_unwired` | MIT | addons-unused/ui_lib/ui_library/LICENSES.md |
| 38 | مكتبة واجهة: MinimapSystem + Kenney icons + compass (مجمّدة، من غير gloot) | library | `@ui-lib-no-gloot` | 429 | 1 | 0 | 0 | `on_disk_unwired` | MIT + CC0 1.0 | addons-unused/ui_lib/ui_library/LICENSES.md |
| 39 | Nakama client — سكربت خاص، مفيش SDK في الشجرة | library | `scripts/nakama_client.gd` | 0 | 0 | 0 | 0 | `absent` | own code | scripts/nakama_client.gd:1-14 |
| 40 | Photon Fusion 3 — إعداد + App ID موجودين، الـSDK نفسه مش موجود | addon | `scripts/fusion_config.gd` | 0 | 0 | 0 | 0 | `absent` | SDK not vendored | project.godot [fusion] · scripts/fusion_config.gd |
| 41 | godotaddonpack (حزمة أدونات) — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | zip 26-12 /downloads/zone-addons-10-a1f4c2.zip |
| 42 | Jeh3no weapons — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | same zip |
| 43 | godot_vehicle_physics — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | same zip |
| 44 | Beehave (behaviour trees) — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | MIT | same zip |
| 45 | Steam Audio — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | same zip |
| 46 | quest_system — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | same zip |
| 47 | save_system — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | same zip |
| 48 | HBAO — مش في الشجرة | addon | — | 0 | 0 | 0 | 0 | `absent` | unknown | same zip |
| 49 | مجمّد: addons-unused/dels (أصول متشالة، مش ممسوحة) | model | `addons-unused/dels` | 1,897 | 1,542 | 0 | 0 | `parked` | mixed | POLICY.md (ممنوع المسح) |
| 50 | مجمّد: addons-unused/models-buildings | model | `addons-unused/models-buildings` | 477 | 0 | 0 | 0 | `parked` | CC0 1.0 | ASSET-LICENSES.md «buildings» |
| 51 | مجمّد: addons-unused/nature | model | `addons-unused/nature` | 329 | 0 | 0 | 2 | `parked` | CC0 1.0 | ASSET-LICENSES.md «nature» |
| 52 | مجمّد: addons-unused/vehicles | model | `addons-unused/vehicles` | 104 | 0 | 0 | 0 | `parked` | CC0 1.0 | ASSET-LICENSES.md «vehicles» |
| 53 | مجمّد: addons-unused/characters | model | `addons-unused/characters` | 10 | 0 | 0 | 0 | `parked` | unknown | addons-unused/characters |
| 54 | مجمّد: addons-unused/weapons | model | `addons-unused/weapons` | 6 | 0 | 0 | 0 | `parked` | unknown | addons-unused/weapons |
| 55 | مجمّد: addons-unused/models | model | `addons-unused/models` | 35 | 35 | 0 | 1 | `parked` | unknown | addons-unused/models |
| 56 | مجمّد: addons-unused/models-forest | model | `addons-unused/models-forest` | 1 | 1 | 0 | 0 | `parked` | unknown | addons-unused/models-forest |

## الفجوات

### ١) موجود ومش متوصّل (أعطال صامتة: الأصل بيتشحن ومحدش بيستخدمه)

| المصدر | مش متوصّل | من كام | الدليل |
|---|---|---|---|
| Quaternius Universal Animation Library 1+2 | 3 | 6 | `models/char/ual/rigged_waistcoat_diffuse.jpg` · `models/char/ual/rigged_waistcoat_normal.jpg` · `models/char/ual/rigged_waistcoat_orm.jpg` |
| Bip01 military soldier rig (own rig) | 8 | 12 | `models/char/military/Military_Rig_sm002_body_normal.png` · `models/char/military/Military_Rig_sm002_combat_knife_color.png` · `models/char/military/Military_Rig_sm002_combat_knife_normal.png` … (+5) |
| Rocketbox — نسخة تانية في char/rocketbox (بايتات مختلفة) | 40 | 40 | `char/rocketbox/Female_Adult_01.glb` · `char/rocketbox/Female_Adult_01_0.png` · `char/rocketbox/Female_Adult_02.glb` … (+37) |
| KayKit Adventurers + Skeletons (منقول تحت legacy/) | 15 | 16 | `legacy/models/char/kaykit/Barbarian.glb` · `legacy/models/char/kaykit/Barbarian_barbarian_texture.png` · `legacy/models/char/kaykit/Knight_knight_texture.png` … (+12) |
| soldier.glb (جسم اللاعب) + vanguard diffuse | 1 | 3 | `models/soldier_file2.jpg` |
| Polyy PBR guns — models/guns_polyy | 2 | 3 | `models/guns_polyy/full/modern_tactical_carbine_0.png` · `models/guns_polyy/full/modern_tactical_carbine_1.png` |
| Polyy PBR guns — نسخة تانية في guns_polyy/ على الجذر | 18 | 18 | `guns_polyy/full/belt_fed_light_machine_gun.glb` · `guns_polyy/full/belt_fed_light_machine_gun_0.png` · `guns_polyy/full/belt_fed_light_machine_gun_1.png` … (+15) |
| building kit — نسخة تانية في buildings/ على الجذر | 23 | 23 | `buildings/door_plank_m.glb` · `buildings/door_plank_m_wood_planks.png` · `buildings/roof_flat_deck_a.glb` … (+20) |
| Kenney City Kit (Roads) 2.2 + colormap | 4 | 7 | `models/city/road-crossroad.glb` · `models/city/road-crossroad_0.png` · `models/city/road-curve.glb` … (+1) |
| props: desert · snow · rock · tree | 1 | 5 | `models/desert/alpine-snow-village-alpine-village-squar-027f04a9-starter-scene.glb` |
| Poly Haven photoscan set: boulders + quiver tree (ph/) | 21 | 21 | `ph/boulder_01/boulder_01.bin` · `ph/boulder_01/boulder_01_2k.gltf` · `ph/boulder_01/textures/boulder_01_arm_2k.jpg` … (+18) |
| mintplane aircraft | 3 | 4 | `models/plane/mintplane_diffuse.jpg` · `models/plane/mintplane_normal.jpg` · `models/plane/mintplane_orm.jpg` |
| PBR textures (textures/pbr) | 10 | 18 | `textures/pbr/aerial_grass_rock_diff_1k.jpg` · `textures/pbr/aerial_grass_rock_nor_gl_1k.jpg` · `textures/pbr/aerial_grass_rock_rough_1k.jpg` … (+7) |
| تكستشرات سايبة في textures/ (bark · grass · wall · roof · metal …) | 1 | 20 | `textures/ground_normal.jpg` |
| Poly Haven HDRI sky (sky_day.hdr) | 1 | 1 | `addons-unused/sky_day.hdr` |
| Shooter HUD — Kenney UI Pack mirror + Kenney Future font | 43 | 46 | `shooter_hud/shooter_hud/bars/barBack_horizontalLeft.png` · `shooter_hud/shooter_hud/bars/barBack_horizontalMid.png` · `shooter_hud/shooter_hud/bars/barBack_horizontalRight.png` … (+40) |
| gloot inventory addon (مجمّد تحت addons-unused) | 20 | 20 | `addons-unused/ui_lib/ui_library/addons/gloot/editor/common/dict_editor.tscn` · `addons-unused/ui_lib/ui_library/addons/gloot/editor/common/dict_editor_test.tscn` · `addons-unused/ui_lib/ui_library/addons/gloot/editor/inventory_editor/inventory_editor.tscn` … (+17) |
| مكتبة واجهة: MinimapSystem + Kenney icons + compass (مجمّدة، من غير gloot) | 429 | 429 | `addons-unused/ui_lib/ui_library/compass_hud/assets/arrow_basic_e.png` · `addons-unused/ui_lib/ui_library/compass_hud/assets/arrow_basic_n.png` · `addons-unused/ui_lib/ui_library/compass_hud/assets/arrow_basic_s.png` … (+426) |

ملاحظة مقاسة: تكستشرات جنب موديل ومش مذكورة في `images[].uri` بتاعته = إما مدموجة جوه الـglb أو مش مستخدمة. مثال: `models/char/military/Military_Rig.glb` جواه 10 صور مدمجة (`bufferView`) و0 بـ`uri`، فالتكستشرات السايبة جنبه مش بتتحمّل منه.

المصادر المتكرّرة اللي كلها مش متوصّلة (نسخ تانية من أصول شغّالة):

| النسخة | الملفات | جوه APK | الأصل الشغّال |
|---|---|---|---|
| `char/rocketbox` | 40 | 40 | `models/char/rocketbox` |
| `guns_polyy` | 18 | 18 | `models/guns_polyy` |
| `buildings` | 23 | 23 | `models/buildings` |
| `ph` | 21 | 21 | `models/ph` |

### ٢) الكود بيطلبه ومش موجود

| المطلوب | مين بيطلبه | العدد | محروس؟ | إيه اللي بيحصل دلوقتي | التصرف |
|---|---|---|---|---|---|
| models/char/blocky/character-a..r.glb (18 موديل Kenney Blocky) | `scripts/rig.gd:2309` | 18 | أيوه | BLOCKY_DIR = "res://models/char/blocky/" · المجلد مش في git ls-tree ولا في APK vc228 | استوديو |
| models/city/kenney-city-commercial/ (طقم المدينة التجاري) | `scripts/world/city.gd:14` | 1 | أيوه | DirAccess.open("res://models/city/kenney-city-commercial/") · المجلد مش موجود | وكيل الخريطة |
| موديل لوت السلاح "akm" (AssaultRifle_1.fbx-db49fcf6….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "m416" (AssaultRifle2_1.fbx-1fa022f1….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "scarl" (AssaultRifle2_4.fbx-7502e3b9….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "g36c" (AssaultRifle_3.fbx-3a561f94….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "qbz95" (Bullpup_1.fbx-3f3102d8….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "ace32" (AssaultRifle_5.fbx-9c758e16….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "beryl" (AssaultRifle2_2.fbx-5da9b15f….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| موديل لوت السلاح "mutant" (AssaultRifle_4.fbx-560e8b25….scn) | `scripts/world.gd:69-76` | 1 | لأ | مسار مثبّت على res://.godot/imported/*.scn · مش في الشجرة ولا في APK vc228 | وكيل الخريطة |
| icon.png (config/icon) | `project.godot:24` | 1 | لأ | res://icon.png مش موجود | استوديو |
| icon_192.png · icon_432.png · icon_monochrome_432.png | `export_presets.cfg launcher_icons/*` | 4 | لأ | أربع مسارات res:// في بريسِت أندرويد · كلها مش موجودة | استوديو |
| أدون: godotaddonpack | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: jeh3no_weapons | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: godot_vehicle_physics | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: beehave | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: steam_audio | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: quest_system | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: save_system | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |
| أدون: hbao | `todo-01MAEG35Z7S5RKXPTC9WAN57NQ + docs/HANDOFF-merge-2026-12-24.md` | 1 | لأ | zip 26-12 (zone-addons-10-a1f4c2.zip) · مفيش مجلد بالاسم ده في canonical | استوديو |

### ٢-ب) مسارات حرفية في الكود ومش موجودة (كل `res://` ثابت مش بيتحل)

**49** مسار. الدليل: `grep -n` على الملف، والمسار نفسه مش في `git ls-tree` ولا على القرص.

| المسار المطلوب | مكان الطلب |
|---|---|
| `.godot/imported/AssaultRifle2_1.fbx-1fa022f17cedbe3fa2d4507c3526ec71.scn` | `scripts/world.gd:70` |
| `.godot/imported/AssaultRifle2_2.fbx-5da9b15fc04b1e26996983e76ecbc275.scn` | `scripts/world.gd:75` |
| `.godot/imported/AssaultRifle2_4.fbx-7502e3b96012ec39ef9a1a749a17b976.scn` | `scripts/world.gd:71` |
| `.godot/imported/AssaultRifle_1.fbx-db49fcf632018cc22582295cb78a08f1.scn` | `scripts/world.gd:69` |
| `.godot/imported/AssaultRifle_3.fbx-3a561f945a0f691dbacdf8e8fde2999f.scn` | `scripts/world.gd:72` |
| `.godot/imported/AssaultRifle_4.fbx-560e8b254e158e5ce876717f21247641.scn` | `scripts/world.gd:76` |
| `.godot/imported/AssaultRifle_5.fbx-9c758e16694608c1f2f8bbcaaed150c5.scn` | `scripts/world.gd:74` |
| `.godot/imported/Bullpup_1.fbx-3f3102d894c4642c4e87cd53bce1bfa9.scn` | `scripts/world.gd:73` |
| `fonts/NotoSansArabic-Bold.ttf` | `tools/demo_shadow.gd:170` |
| `icon.png` | `project.godot:20` |
| `icon_192.png` | `export_presets.cfg:96` |
| `icon_432.png` | `export_presets.cfg:97` |
| `icon_monochrome_432.png` | `export_presets.cfg:99` |
| `models/char/makehuman_male.glb` | `tools/demo_shadow.gd:2681` |
| `models/char/military/Military_Static.glb` | `tools/demo_shadow.gd:3580` |
| `models/char/military/Military_Walk.glb` | `tools/demo_shadow.gd:4185` |
| `models/guns/AR_tac.glb` | `tools/demo_shadow.gd:73` |
| `models/guns_q/AssaultRifle2_1.fbx` | `tools/demo_shadow.gd:1100` |
| `models/guns_q/AssaultRifle2_2.fbx` | `tools/demo_shadow.gd:1101` |
| `models/guns_q/AssaultRifle2_3.fbx` | `tools/demo_shadow.gd:1102` |
| `models/guns_q/AssaultRifle2_4.fbx` | `tools/demo_shadow.gd:1103` |
| `models/guns_q/AssaultRifle_1.fbx` | `tools/demo_shadow.gd:1095` |
| `models/guns_q/AssaultRifle_2.fbx` | `tools/demo_shadow.gd:1096` |
| `models/guns_q/AssaultRifle_3.fbx` | `tools/demo_shadow.gd:1097` |
| `models/guns_q/AssaultRifle_4.fbx` | `tools/demo_shadow.gd:1098` |
| `models/guns_q/AssaultRifle_5.fbx` | `tools/demo_shadow.gd:1099` |
| `models/guns_q/Bullpup_1.fbx` | `tools/demo_shadow.gd:1104` |
| `models/guns_q/Bullpup_2.fbx` | `tools/demo_shadow.gd:1105` |
| `models/guns_q/Bullpup_3.fbx` | `tools/demo_shadow.gd:1106` |
| `shaders/fabric.gdshader` | `tools/make_arms.gd:80` |
| `shooter_hud/bars/barBack_horizontalMid.png` | `shooter_hud/shooter_hud/hud.tscn:3` |
| `shooter_hud/bars/barBlue_horizontalMid.png` | `shooter_hud/shooter_hud/hud.tscn:5` |
| `shooter_hud/bars/barRed_horizontalMid.png` | `shooter_hud/shooter_hud/hud.tscn:4` |
| `shooter_hud/crosshairs/crosshair_c.png` | `shooter_hud/shooter_hud/hud.tscn:6` |
| `shooter_hud/crosshairs/crosshair_color_a.png` | `shooter_hud/shooter_hud/hud.tscn:7` |
| `shooter_hud/fonts/kenney_future.ttf` | `shooter_hud/shooter_hud/hud.tscn:8` |
| `shooter_hud/icons/icon_cross.png` | `shooter_hud/shooter_hud/killfeed.tscn:4` |
| `shooter_hud/icons/minimap_arrow_a.png` | `shooter_hud/shooter_hud/damage_indicator.tscn:3` |
| `shooter_hud/panels/panel_glass.png` | `shooter_hud/shooter_hud/killfeed.tscn:3` |
| `textures/Concrete034_color.jpg` | `tools/demo_shadow.gd:5295` |
| `textures/pbr/Asphalt014/Asphalt014_2K-JPG_Color.jpg` | `tools/demo_shadow.gd:3837` |
| `textures/pbr/Asphalt014/Asphalt014_2K-JPG_NormalDX.jpg` | `tools/demo_shadow.gd:3841` |
| `textures/pbr/Asphalt014/Asphalt014_2K-JPG_Roughness.jpg` | `tools/demo_shadow.gd:3847` |
| `textures/pbr/Concrete034/Concrete034_2K-JPG_NormalDX.jpg` | `tools/demo_shadow.gd:4297` |
| `textures/pbr/PavingStones131/PavingStones131_2K-JPG_Color.jpg` | `tools/demo_shadow.gd:3889` |
| `textures/pbr/PavingStones131/PavingStones131_2K-JPG_NormalDX.jpg` | `tools/demo_shadow.gd:3893` |
| `textures/sky/kloofendal_clear_1k.exr` | `tools/demo_shadow.gd:3784` |
| `textures/sky/venice_sunset_1k.exr` | `tools/demo_shadow.gd:3786` |
| `textures/sky_day.exr` | `tools/demo_shadow.gd:3788` |

### ٣) موجود بس استيراده باطل (`valid=false`) — الموديل بيتحمّل null

| الملف | الناقص | مين بيطلبه |
|---|---|---|
| `models/ph/boulder_01/boulder_01_2k.gltf` | `boulder_01.bin` + 3 تكستشر | `scripts/world/scenery.gd:202` |
| `models/ph/namaqualand_boulder_02/namaqualand_boulder_02_2k.gltf` | `namaqualand_boulder_02.bin` + 3 تكستشر | `scripts/world/scenery.gd:203` |
| `models/ph/quiver_tree_01/quiver_tree_01_2k.gltf` | `quiver_tree_01.bin` + 6 تكستشر | `scripts/world/scenery.gd:204` |
| `models/rock/moon_rock_01_1k.gltf` | `moon_rock_01.bin` + 3 تكستشر | `scripts/menu.gd:305` · `scripts/world/nature.gd:404` |
| `models/tree/tree_lod/tree_lod.gltf` | `tree_lod.bin` + 9 تكستشر | `tools/demo_shadow.gd:4100` (أداة تطوير) |

الدليل: `.import` نفسه مكتوب فيه `valid=false`، و`git ls-tree` على مجلد الأصل بيورّي الـ`.gltf` بس من غير `.bin` ولا `textures/`.

**التلاتة بتوع `models/ph` اتصلّحوا في الباتش**: الـ`.gltf` في `models/ph` و`ph/` بنفس البايتات بالظبط (نفس sha256)، فاتنقلت ملفات الحمولة الناقصة من `ph/` لـ`models/ph/` (إضافة بس، مفيش مسح ولا تعديل).

### ٤) استيراد بلا أصل

**520** ملف `.import` مصدره مش في الشجرة: `addons-unused`: 519 · `textures`: 1.

بالتوزيع على الامتداد: glb: 511 · png: 5 · gltf: 2 · jpg: 1 · hdr: 1.

يعني الـ"مجمّد" مش كامل: 511 موديل `.glb` اتحفظ لهم ملف الاستيراد بس، والملف نفسه مش موجود في أي كوميت.

### ٥) نفس البايتات في مكانين

**62** مجموعة. الأكبر:

| الملفات | الحجم المكرّر |
|---|---|
| `addons-unused/dels/buildings/chapel_gable_back_rubble_a_roof_tiles_big.png` · `addons-unused/dels/buildings/chapel_gable_front_rubble_a_roof_tiles_big.png` · `addons-unused/dels/buildings/chimney_gable_s50_a_roof_tiles_big.png` … | 138 نسخ |
| `addons-unused/dels/buildings/grave_variety_a_slate_quiet.png` · `addons-unused/dels/buildings/guardbox_b_slate_quiet.png` · `addons-unused/dels/buildings/tower_bell_slender_a_slate_quiet.png` … | 5 نسخ |
| `addons-unused/dels/char/quaternius/animated_human_0.png` · `addons-unused/models/char/quaternius/animated_human_0.png` · `char/rocketbox/Military_Male_01_0.png` … | 4 نسخ |
| `addons-unused/models/city/border_0.png` · `addons-unused/models/city/column_0.png` · `addons-unused/models/city/floor_0.png` … | 4 نسخ |
| `addons-unused/models/city/road-crossroad_0.png` · `addons-unused/models/city/road-curve_0.png` · `models/city/road-crossroad_0.png` … | 4 نسخ |
| `addons-unused/characters/military/soldier_animated_v1.glb` · `addons-unused/dels/char/military/soldier_animated_v1.glb` · `models/char/soldier_anim.glb` | 3 نسخ |
| `addons-unused/dels/char/soldier_anim_0.jpg` · `addons-unused/models/char/soldier_anim_0.jpg` · `models/char/soldier_anim_0.jpg` | 3 نسخ |
| `addons-unused/dels/char/soldier_anim_1.jpg` · `addons-unused/models/char/soldier_anim_1.jpg` · `models/char/soldier_anim_1.jpg` | 3 نسخ |
| `addons-unused/dels/char/soldier_anim_2.jpg` · `addons-unused/models/char/soldier_anim_2.jpg` · `models/char/soldier_anim_2.jpg` | 3 نسخ |
| `addons-unused/dels/char/soldier_anim_3.jpg` · `addons-unused/models/char/soldier_anim_3.jpg` · `models/char/soldier_anim_3.jpg` | 3 نسخ |
| `addons-unused/dels/char/soldier_anim_4.jpg` · `addons-unused/models/char/soldier_anim_4.jpg` · `models/char/soldier_anim_4.jpg` | 3 نسخ |
| `addons-unused/dels/char/soldier_anim_5.jpg` · `addons-unused/models/char/soldier_anim_5.jpg` · `models/char/soldier_anim_5.jpg` | 3 نسخ |

إجمالي المكرّر المهدور: **105.7 ميجا**.

### ٦) طلبات تعديل في ملفات مش بتاعتي (مش في الباتش)

| الملف | المشكلة | التعديل المطلوب | صاحبه |
|---|---|---|---|
| `scripts/world.gd:69-76` | 8 مسارات `res://.godot/imported/*.fbx-*.scn` مش موجودة — اللوت بيرجع لصندوق بدل موديل السلاح (`loot.gd:38-40` بيتحقق `ps != null` فمفيش كراش) | استبدال الجدول بمسارات موجودة: `models/guns_polyy/full/*.glb` أو `models/guns/*.glb` | وكيل الخريطة |
| `scripts/world/city.gd:14` | بيمسح `models/city/kenney-city-commercial/` — المجلد مش موجود ⇒ مفيش مبانٍ مدينة | إضافة `models/city/kenney-city-roads/` للمسح، أو تنزيل طقم Commercial | وكيل الخريطة |
| `scripts/world/nature.gd:404` | `models/rock/moon_rock_01_1k.gltf` استيراده باطل | تنزيل حمولة Poly Haven (bin + 3 تكستشر) أو التحويل لموديل موجود | وكيل الخريطة |
| `scripts/rig.gd:2309` | `models/char/blocky/` مش موجودة (18 موديل Kenney) | تنزيل الطقم أو شيل المسار | الاستوديو |

## اللي في الباتش

1. `docs/game-sources.md` (الملف ده) و`docs/game-sources.json` (مرجع يقراه أي وكيل بعد كده).
2. ملفات الحمولة الناقصة لـ`models/ph/` (3 موديلات: 3 `.bin` + 12 تكستشر) — منسوخة من `ph/` بنفس البايتات.
3. تصليح مسارات 3 مشاهد في `shooter_hud/` كانت بتشاور على `res://shooter_hud/bars/…` بدل `res://shooter_hud/shooter_hud/bars/…` (18 مرجع).

القياس فوق اتعمل على الكوميت `6d77959` **قبل** الباتش؛ سطور الباتش دي هي اللي بعده.

مفيش أي أصل اتشال أو اتمسح. مفيش تعديل في `world/` ولا `scripts/player.gd`.

