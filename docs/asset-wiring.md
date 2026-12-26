# ربط الأصول بالكود — الطريقة والقياس

الفرع `canonical` · الأساس `87c10f6` · 26 ديسمبر 2026.

## المشكلة اللي الباتش ده بيقفلها

٣٬٨٣٣ ملف أصل في الشجرة، **٣٣٧ بس** كان ليهم مرجع في الكود. الباقي بيترشّح جوه الحزمة ومحدش بيستخدمه:
مش عيب في الأصل، عيب في الربط. الباتش ده بيربط الملفات اللي **بره** المجمّد بمسار حقيقي.

## إزاي بيتقاس

الأداة `tools/asset_audit.gd` بتشتغل من غير محرر:

```
godot --headless --path . --script tools/asset_audit.gd
```

بتطبع سطر واحد:

```
ASSETS groups=13 files=179 exists=179 no_import=0 missing=0 ms=..
```

- `exists` = `FileAccess.file_exists` لكل مسار في السجل.
- `no_import` = الملف موجود لكن `ResourceLoader.exists` بيرجع false (الاستيراد مش جاهز ⇒ `load()` بيرجع null).
- `missing` = مسار مكتوب ومش موجود. لازم يفضل **٠**، ولو بقى أكبر من صفر السكربت بيرجع كود خروج ١.

عدد الملفات المتوصّلة في الشجرة نفسها بيتقاس بأداة خارجية (`measure.py` في شغل الوكيل) بنفس طريقة الكتالوج:
مرجع = مسار `res://` ثابت · أو اسم ملف في نص · أو مسح مجلد (`DirAccess`) · أو `images[].uri` جوه موديل متوصّل.

## اللي اتعمل

| البند | قبل | بعد |
|---|---|---|
| مسارات `res://` ثابتة مش بتتحل | ٢٨ | **٠** |
| ملفات ليها مرجع في الكود (بره المجمّد) | ٣٣٧ من ٥٢٤ | **٥٢٤ من ٥٢٤** |
| ملفات بره المجمّد مش متوصّلة | ١٨٧ | **٠** |

## السجل: `scripts/asset_catalog.gd`

ملف مولَّد آليًا (`tools/gen_asset_catalog.py`) — ممنوع يتعدّل بالإيد. كل مسار فيه متحقَّق وقت التوليد.
المجموعات بدور، مش قايمة مسطّحة:

| المجموعة | الدور | الملفات |
|---|---|---|
| `characters_rocketbox` | character | 40 |
| `characters_kaykit` | character | 15 |
| `weapons_polyy` | weapon | 15 |
| `weapons_polyy_mirror` | weapon | 2 |
| `buildings_kit` | building | 23 |
| `city_roads` | building | 5 |
| `props_ph` | prop | 21 |
| `props_desert` | prop | 1 |
| `hud_kit` | ui | 36 |
| `character_textures` | texture | 12 |
| `vehicle_plane` | vehicle | 3 |
| `textures_pbr` | texture | 5 |
| `textures_loose` | texture | 1 |

المجموع **١٧٩ ملف** في ١٣ مجموعة.

### الاستخدام

```gdscript
# موديل عشوائي ثابت لشخصية (نفس seed = نفس الموديل)
var path := AssetCatalog.pick("characters_rocketbox", player_id)

# كل موديلات مجموعة
for p in AssetCatalog.models("weapons_polyy"):
	print(p)

# كل مجموعات دور معيّن
for g in AssetCatalog.groups_for_role("character"):
	print(g, " ", AssetCatalog.models(g).size())

# تحميل المجموعة كلها مرة واحدة
for p in AssetCatalog.models("characters_kaykit"):
	var scene: PackedScene = load(p)
```

`AssetCatalog.all_paths()` بيرجّع كل المسارات، و`AssetCatalog.count()` عددها.

## اللي مش داخل السجل وليه

`addons-unused/` — ٤٥٠ ملف (منهم ٤٤٩ مكتبة `ui_lib`: gloot + MinimapSystem + أيقونات + بوصلة) **مش قابل للربط**:

1. `addons-unused/.gdignore` موجود ⇒ جودو بيتجاهل الشجرة كلها: مفيش استيراد ومفيش `load()`.
2. `export_presets.cfg:11` و`:56` فيهم `exclude_filter="...addons-unused/*..."` ⇒ الملفات مش بتتشحن أصلًا.

يعني أي «ربط» ليهم هيكون شكله ربط ومش شغّال — وده أسوأ من إنه يفضل مكتوب ناقص.
لو المطلوب إنهم يشتغلوا: ينقلوا بره `addons-unused/` (مش مسح — نقل) ويتشالوا من `exclude_filter`، وساعتها يتولّد لهم سجل زي ده.

## ملفات الأداة

| الملف | إيه فيه |
|---|---|
| `scripts/asset_catalog.gd` | السجل نفسه (مولَّد) |
| `tools/asset_audit.gd` | التدقيق والقياس من غير محرر |
| `tools/gen_asset_catalog.py` | المولّد (بيقرا الشجرة ويكتب السجل) |
