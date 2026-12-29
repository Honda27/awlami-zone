# تغطية الحزم — قاعدة التصدير (٢٩-١٢)

## اللي الحزم الخمسة بتغطيه
`models/char` · `models/guns` · `models/guns_polyy` · `models/anim` · `models/plane` · `models/sal` · `models/buildings` · `models/city`

## اللي مش في أي حزمة — **يفضل في الـAPK، ممنوع يتستثنى**
`models/desert` · `models/rock` · `models/snow` · `models/palms` · `models/street` · `models/tree` · `models/living` · `models/clothing` · `models/characters` · `models/ph` · `models/weapons`

**ممنوع أي `exclude_filter` فيه `models/*` عام.** أي استثناء لازم يسمّي مجلد مغطى بحزمة، أو مجلد عدّى الفحصين تحت.

## الفحصين قبل أي استثناء
1. **صفر إشارة**: `grep` على `scripts/` و`data/` و`*.tscn` بالمسار الكامل — أي إشارة = الاستثناء ممنوع.
2. **الملف موجود في المكان الجديد** لو الكود اتوجّه ليه.

الأداة: `python3 gate/exclude_check.py` — بتفشل لو أي نمط مستثنى عليه إشارة.

## حادثة ٢٩-١٢ (اتصلحت)
الفلتر القديم كان بيستثني `models/ph/*` (**٢١ إشارة**) و`models/char/quaternius/*` (**١٠ إشارات**) — يعني ٣١ مرجع كانوا هيفقدوا موديلاتهم في الحزمة. اترجّعوا في كوميت `1097a57`.
