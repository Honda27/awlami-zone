# سجل الأخطاء — قواعد مستخرجة من إصلاحات حقيقية

## ١) المحرف المخفي بيكسر البارس (`U+200E`)
**الأعراض:** `Parse Error: Invisible text direction control character present in the string`.
**القاعدة:** أي ملف جودت جاي من بره (وكيل/مولّد) يتفحص قبل التركيب:
`python3 -c "s=open(p).read(); print([hex(ord(c)) for c in s if c in '\u200e\u200f\u202a\u202b\u202c\u202d\u202e'])"` — لو فيه، يتشال.
**السبب:** محارف تحكّم الاتجاه بتتحط جوّه النصوص العربية وبتخلي جودت يرفض الملف كله، مش السطر بس.

## ٢) `hud.game` مش موجود على `hud_flat.gd`
**الأعراض:** `Invalid access to property or key 'game' on a base object of type 'Control (hud_flat.gd)'` كل فريم.
**القاعدة:** أي موديول خارجي بياخد مرجع للـHUD يقرا الخصائص بـ`get("name")` ويتحقق من `null`، مش بـ`.name` مباشرة. التوقيع الصح: دالة `_player()` واحدة بترجع `null` لو الخاصية مش موجودة.

## ٣) توقيع `hit_radius_of(id, base_r)` مش `hit_radius_of(id)`
**القاعدة:** قبل تركيب أي موديول، افتح توقيع كل دالة بتتوصّل وطابقه بالسطر اللي في الهيدر — الهيدر بيكتب الاسم بس مش دايماً الباراميترز.

## ٤) `KHR_mesh_quantization` مش مدعوم في جودت
**القاعدة:** أي GLB من 3dassets لازم نسخة float32. الفحص: `js['extensionsUsed']` لازم ميكونش فيه `KHR_mesh_quantization`.

## ٥) `class_name` في `addons/` مش متسجل قبل أول `--import`
**الأعراض:** `Could not find type "MapCanvas"` / `Identifier "RegionNames" not declared`.
**القاعدة:** بعد إضافة أي `class_name` جديد، `godot --headless --import` مرة قبل أي تشغيل.
