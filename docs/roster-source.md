# مصدر الروستر — تحقيق (٢٩-١٢)

## الملفات
`models/char/roster/` — ١٢ GLB: `Awlamy_Durriya` · `Awlamy_Nour` · `Awlamy_Hassan` · `Awlamy_Aqab`، ولكل واحد `_LOD1` و`_LOD2`.

## المصدر: مش مسجّل
مفيش في المشروع أي سجل لمصدر الروستر: لا في `ASSET-LICENSES.md`، ولا `docs/game-sources.md` (كلمة roster مش موجودة فيه)، ولا `LICENSE` جوه المجلد، ولا في رسائل كوميتات الإضافة (`69daed4` → `c363387`، ٢٩-١٢).

## الأدلة من داخل الملفات
- `asset.generator = "Khronos glTF Blender I/O v4.2.83"`.
- `skins[0].name = "Awlamy_Rig"`، ٧٢ عقدة كلها `mixamorig:*`.
- خامات وتكستشرات بأسماء Mixamo: `Ch06_*` · `Ch12_*` · `Ch22_*` · `Ch23_*`.
- مفيش `copyright` ولا `author` في `asset`.
- ٢٦٬٨٧٤ مثلث و١٢ أنيميشن في `Awlamy_Durriya.glb`.

**استنتاج (مش حقيقة مسجّلة):** شكلهم شخصيات Mixamo أُعيد تجهيزها وتسميتها جوه المشروع.

## شروط Mixamo — من صفحات Adobe (اتقرأت ٢٩-١٢)
المصدر الرسمي الوحيد اللي بيقول «commercial» صريح هو صفحة المساعدة:
- https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html
  «You can use both characters and animations royalty free for personal, commercial, and non-profit projects including: … Create video games.»

بند إعادة التوزيع مش في صفحة المساعدة ولا في الـPDF الرسمي (`Mixamo Additional Terms`, ٢٠٢١ — اللي فيه بند منع استخدام المخرجات في تدريب أنظمة AI/ML بس). البند موجود في منشور Adobe Community المثبّت:
- https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400
  «As you can see above, really the only thing you can't do is distribute the raw character and animation files. … You may not distribute the files to customers or non-team members however.»
  وفي جدول الأمثلة: «NO … Blueprints, templates, or asset packages for video game engines which redistribute character or animation raw files as the product».

## حساب التنزيل
مفيش أي دليل في سجلاتنا إن التحميل كان بحساب مهند — مفيش إيميل ولا سجل تنزيل. وصفحة Adobe بتقول إن Mixamo بيحفظ آخر شخصية مستخدمة بس، فمفيش تاريخ تنزيلات على السيرفر يتفتش فيه.
