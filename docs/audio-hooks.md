# Audio hooks — تصنيف الأسطح في `world/`

آخر تحديث: 26 ديسمبر 2026 · الفرع `canonical` · مالك المجلد: وكيل الخريطة/الشخصيات.

الملف ده عقد بين `world/` ووكيل الصوت. الوكيل بيقرا منه بس — **مش بيعدّل أي ملف خريطة**،
ومش محتاج يعمل raycast على التضاريس عشان يعرف نوع السطح.

## ١. القارئ الرسمي (سطر واحد)

```gdscript
var world := get_tree().current_scene.get("world")      # World node (main.gd)
var kind: String = world.surface_at(global_position)     # "asphalt" | "water" | "dirt"
```

`World.surface_at(pos: Vector3) -> String` — `scripts/world.gd`.
جدول جاهز `surface_grid` بيتبني مرة واحدة في آخر `world.build()` (خلية ٤ م × ٤ م)،
فالنداء O(1) ومفيش أي حساب هندسي وقت اللعب. قبل ما الجدول يتبني بيرجّع `"dirt"`.

| القيمة | إيه اللي بيرجّعها | المصدر في الكود |
| --- | --- | --- |
| `asphalt` | أي خلية جوّه عرض أي طريق من `street_roads` | `world/roads.gd` · `make_streets()` |
| `water` | خلايا دائرة البحيرة (`LAKE_CENTER` · `LAKE_R = 30 م`) | `world/water.gd` · `LAKE_WATER_Y = -1.2` |
| `dirt` | الافتراضي — أرضية `TerrainBody` والعراء | `world/terrain.gd` |

بيتطبع في اللوج عند البناء: `SURFACE_GRID cell_m=4.0 asphalt=<n> water=<n> cells=<n>`.

## ٢. الأسطح اللي مش في الجدول (خرسانة · معدن · خشب)

دي مش أرضيات — دي هندسة على المباني والأجسام. التصنيف بيتم بالراي كاست على المادة:

```gdscript
var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.5)
var hit := get_world_3d().direct_space_state.intersect_ray(q)
# hit.collider.get_parent() أو الميش اللي اتضرب: اقرا material_override.albedo_texture.resource_path
```

| مفتاح الخامة في `World.mats` | الاستخدام في العالم | نوع السطح للصوت |
| --- | --- | --- |
| `mats["ground"]` | أرضية `ZoneGround` | تراب |
| `mats["wall"]` · `wall_b` · `wall_c` · `plinth` | حوائط المباني | خرسانة |
| `mats["roof"]` · `roof_tile` | أسطح المباني | خرسانة / قرميد |
| `mats["concrete"]` | `Sidewalks` · `Curbs` · `StreetBase` | خرسانة |
| `mats["metal"]` | أعمدة وأبواب معدنية | معدن |
| `mats["door"]` · `trim` | أبواب وإطارات | خشب |
| `mats["bark"]` | جذوع `TreesBody` | خشب |
| `mats["leaf"]` | أوراق الشجر | ورق شجر |
| `mats["rock"]` | `RocksBody` | صخر |

## ٣. أسماء العُقد الثابتة (لو محتاج تصنّف بالعقدة مش بالخامة)

`Streets` · `Sidewalks` · `Curbs` · `CenterLines` · `StreetBase` · `RoadTiles` ·
`TerrainBody` · `ZoneGround` · `WaterSurface` · `TreesBody` · `TreeShadowCasters` ·
`RocksBody` · `GrassNear` · `TownLOD` · `PlayAreaBorder`.

## ٤. قواعد

- `world/` ملك وكيل الخريطة — أي إضافة محتاجة سطح جديد (طين، رمل، حصى) تتبعت كطلب،
  والوكيل بيوسّع `surface_at()` وبيحدّث الجدول هنا.
- مفيش تكستشر أو مادة جديدة من غير مسارها في الشجرة (قاعدة «مفيش تكستشر من برّه»).
- القياس بيطلع في اللوج: `SURFACE_GRID` + `BUILD step=…` لكل مرحلة.
