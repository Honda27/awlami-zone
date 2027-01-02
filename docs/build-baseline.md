# خط أساس الاستيراد — قبل الـAPK (٢٩-١٢)

الرقم اللي هيتقاس قبل/بعد أول APK مبني على GitHub.

| القياس | القيمة | الأمر |
|---|---|---|
| ملفات `.scn` في `.godot/imported` | **١** | `find .godot/imported -name "*.scn" \| wc -l` |
| أسطر `ERROR` في تشغيل اللوبي | **١١٠** | `xvfb-run -n 383 -s "-screen 0 960x410x24" /workspace/godot --path /tmp/wtD --resolution 960x410 -- --lobbyshot` |
| مسارات `res://` ناقصة | **٣٨ → ١٤** | `python3 tools/check_asset_paths.py --root .` |

**أول خطأ في اللوج (السبب الجذري):**
`Cannot open file 'res://.godot/imported/modern_tactical_carbine.glb-…scn'` — الأصول مش مستوردة، فكل `load()` بيرجع null.

**المتوقع بعد استيراد كامل (APK):** `.scn` بالألوف و`ERROR` قريب من صفر. لو الرقمين مااتغيروش، المشكلة مش في الاستيراد.

**اتصلح في نفس اليوم:** `models/char/military/ual_anims.res` (٦١ كليب · ٢٬٩٣٥٬٩٤٢ بايت) اتولّد من `soldier_animated_v1.glb` اللي كان في `addons-unused/` واتنسخ لـ`models/char/military/` — والأداة `tools/make_ual_anims.gd`.
