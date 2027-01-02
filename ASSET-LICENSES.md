# ASSET-LICENSES

| family | source | license |
|---|---|---|
| char | Quaternius Animated Human + Male_Casual/Male_LongSleeve (quaternius.com) | CC0 1.0 |
| rocketbox | Microsoft Rocketbox avatars (github.com/microsoft/Microsoft-Rocketbox) | MIT |
| quaternius | Universal Animation Library 1 + 2 | CC0 1.0 |
| kaykit | KayKit Adventurers / Skeletons (kaylousberg.itch.io) | CC0 1.0 |
| military | Bip01 soldier set (own rig, Mixamo-compatible) | own work |
| buildings | KayKit + Kenney city/world kits | CC0 1.0 |
| city | Kenney city kit | CC0 1.0 |
| city-commercial | Kenney City Kit Commercial 2.1 (kenney.nl · mirror opengameart.org/content/city-kit-commercial, uploader kenney) | CC0 1.0 |
| nature | Quaternius nature + Poly Haven trees/rocks | CC0 1.0 |
| vehicles | Kenney vehicle kit + tactical pack | CC0 1.0 |
| weapons | Quaternius guns + polyy PBR guns + KayKit weapons | CC0 1.0 |
| sounds | own sfx pack + CC0 sound pack | CC0 1.0 / own |
| vfx | CC0 VFX textures + blood decals | CC0 1.0 |
| water | Godot water shader (MIT) | MIT |
| sky | Poly Haven HDRIs (polyhaven.com) | CC0 1.0 |
| fonts | IBM Plex Sans Arabic (OFL) + Noto Sans Arabic (OFL) | SIL OFL 1.1 |
| egypt-props | Egyptian Boat by anybody (sketchfab.com/3d-models/egyptian-boat-e1fe51efcfaf4c0da17b9ccd505691f5) | CC BY 4.0 — «Egyptian Boat by anybody» |
| egypt-props | Poly Haven ceramic_pot (polyhaven.com/a/ceramic_pot) | CC0 1.0 |
| animals | camel_slim.glb + donkey_slim.glb (grab3d، عبر وكيل المصادر) | CC0 1.0 |
| textures | Poly Haven coast_sand_01 (polyhaven.com/a/coast_sand_01) | CC0 1.0 |
| forest | Low Poly Forest Tree Pack — 99.Miles (https://sketchfab.com/3d-models/low-poly-forest-tree-pack-5ff5a51e74324845a4e4905f182dfb2b) | CC BY 4.0 — «Low Poly Forest Tree Pack by 99.Miles» |

### Shared audio library

The current game bank is the field-recording revision. See `sfx/library/CREDITS.txt` for CC BY 3.0 attribution and change notices, and `sfx/library/index.json` for recorded lineage. Unmapped alternate recordings are retained in `legacy/sfx/library_recordings_unmapped/` and the prior bank is also retained as an independent source archive.

See `sfx/library/index.json` for the original author, source URL, source file, license and measured loudness of each new sound. The 73 effects and music assets derive from CC0 sources. The 6 generated Arabic announcer cues are marked separately under [Gemini API terms](https://ai.google.dev/gemini-api/terms) and are not offered as CC0. Prior assets remain in `sfx/`.
| roster | Awlamy_Durriya · Awlamy_Nour · Awlamy_Hassan · Awlamy_Aqab + LOD1/LOD2 (`models/char/roster/`, ١٣ ملف GLB) — Mixamo (mixamo.com) | Mixamo licence — استخدام تجاري مجاني بلا نسبة |
| gloot | gloot inventory addon (github.com/peter-kish/gloot) — moved out of addons-unused/ to addons/gloot | MIT |

### Roster — Mixamo (اتوثّق ٢ يناير ٢٠٢٧)

المسار: `models/char/roster/` — ١٢ ملف: الأربعة الأساسيين + `_LOD1` و`_LOD2` لكل واحد.
الأحجام: `Awlamy_Durriya.glb` ٦٬٣٣٩٬٨١٦ بايت · `Awlamy_Nour.glb` ٦٬١٧٤٬٢٤٠ · `Awlamy_Aqab.glb` ٦٬٤٥٣٬٩٠٤ · `Awlamy_Hassan.glb` ٤٬٤٦٥٬٢٤٤` (والباقي LOD أصغر).

الدليل الموجود **جوه الملفات نفسها** (مفيش غيره):
- `asset.generator = "Khronos glTF Blender I/O v4.2.83"` — متصدّر من Blender.
- الريج: `skins[0].name = "Awlamy_Rig"` وكل العظام باسم `mixamorig:*` (٧٢ عقدة) — ريج Mixamo.
- الخامات/التكستشرات بأسماء Mixamo: `Ch06_*` (نور) · `Ch12_*` (حسن) · `Ch22_*` (درية) · `Ch23_*` (عقاب).
- مفيش حقل `copyright` ولا `author` جوه أي ملف من الأربعة.

**الحالة: موثّقة (٢ يناير ٢٠٢٧).** الريج والخامات Mixamo، وشروط Mixamo بتسمح بالاستخدام التجاري من غير نسبة. النص بالحرف من صفحة الأسئلة الشائعة (آخر تحديث ١٤ سبتمبر ٢٠٢١) — https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html:

> You can use both characters and animations royalty free for personal, commercial, and non-profit projects including: … Create video games.

نص الرخصة محفوظ مع الملفات في `models/char/roster/LICENSE-MIXAMO.txt`. التفاصيل في `docs/roster-source.md`.

## OpenStreetMap — ODbL 1.0 (نسبة مصدر إلزامية)

**المصدر:** خريطة المشروع مبنية على بيانات © مساهمو OpenStreetMap، متاحة تحت
Open Database License (ODbL) v1.0 — https://www.openstreetmap.org/copyright

**نص النسبة المطلوب عرضه في اللعبة (شاشة الحقوق):**

> بيانات الخريطة © مساهمو OpenStreetMap، متاحة تحت رخصة Open Database License (ODbL) v1.0.
> Map data © OpenStreetMap contributors, available under the Open Database License (ODbL) v1.0.

**الحالة:** النص مكتوب هنا، **ولسه مش معروض جوه اللعبة**. شاشة الحقوق في `scripts/menu.gd`
(مش من ملفات وكيل الخريطة) — لازم تُضاف هناك.

## MakeHuman — أداة بناء (المخرَج CC0، الكود AGPL)

**المصدر:** https://raw.githubusercontent.com/makehumancommunity/makehuman/master/LICENSE.md
(الملف نفسه من ريبو المشروع — مش صفحة ويكي).

- **كود MakeHuman:** AGPL v3. **إحنا مش بنشحن كوده ولا MPFB جوه اللعبة** — بيستعملوا كأداة بناء بس.
- **أصول MakeHuman** (الميش الأساسي، الـtargets، الخامات، الهدوم، الأوضاع): **CC0 1.0 Universal**.
- **المخرَج من MakeHuman** — بالنص من الملف: «no output from MakeHuman contains any trace of program logic …
  Exports to files (FBX, OBJ, DAE, MHX2…), Exports via direct integration (import via MPFB) …
  We regard these things as your data» ⇒ **الموديل المصدَّر ملكنا بلا شرط.**

**ما يُشحن في اللعبة:** ملفات GLB مولّدة. **ما لا يُشحن:** أي كود أو ملفات من توزيعة MakeHuman أو MPFB.

## Kenney Survival Kit 2.0
- **الرخصة: CC0 1.0** — من `License.txt` جوّه الباكد نفسه (`addons-unused/kenney-survival/LICENSE.txt`):
  «License: (Creative Commons Zero, CC0) http://creativecommons.org/publicdomain/zero/1.0/ — You can use this content for personal, educational, and commercial purposes.»
- المصدر: `https://opengameart.org/sites/default/files/kenney_survival-kit.zip` (مرآة Kenney الرسمية على OpenGameArt) · الصفحة: `https://kenney.nl/assets/survival-kit`
- المحتوى: ٨٠ موديل GLB · ١٢٬٦٦٥ مثلث · ١٫٥ ميجا · تكستشر مشترك `Textures/colormap.png`
- الاستخدام عندنا: عدّة/معسكرات عند نقاط التفتيش — **مش مبانٍ**.

## Quaternius — LowPoly Buildings (Buildings pack by @Quaternius)
- **الرخصة: CC0** — صفحة المصدر على OpenGameArt `https://opengameart.org/content/lowpoly-buildings` (الحقل License(s): CC0)، والباكد نفسه مفيهوش ملف رخصة.
- المصدر: `https://opengameart.org/sites/default/files/Buildings%20pack%20by%20%40Quaternius_0.zip`
- المحتوى: ١٠ مبانٍ (House · House2-5 · Flat · Flat2 · Shop · Bank · Hospital) بصيغ OBJ/FBX/Blend + ٦ تكستشرات.
- التحويل: `tools/obj2glb.py` (بايثون قياسي، مفيش بلندر على البوكس) → `models/buildings/quaternius/*.glb` + `Textures/`.

## Audio — The Essential Retro Video Game Sound Effects Collection (512 sounds)
- License: CC0 1.0 Universal — https://creativecommons.org/publicdomain/zero/1.0/
- Author: Juhani Junkala (SubspaceAudio) · source: https://opengameart.org/content/512-sound-effects-8-bit-style
- Ambience files: CC0 · syncopika et al. (each row in data/audio_catalog.json names its source_page and author)
- Fetched by tools/fetch_audio.sh into assets/audio/<category>/ (521 files, 49,279,360 bytes).

## Medieval Village MegaKit (J-Ponzo)
- License: CC0 — see LICENSE in https://github.com/J-Ponzo/gltf-medieval-village-megakit
- Fetched by tools/fetch_assets.sh into models/buildings/medieval-megakit/ (176 glTF).

## Stylized Nature (walterpalladino mirror of Quaternius Ultimate Stylized Nature)
- Mirror license: MIT — https://github.com/walterpalladino/godot-quaternius-ultimate-stylized-nature/blob/main/LICENSE
- Original assets: Quaternius, CC0 — https://quaternius.com
- Fetched by tools/fetch_assets.sh into models/nature/quaternius/ (63 models).

## أصول معزولة — رخصتها مش مثبتة (٢٩-١٢)
- ٣٤٨ ملف · ١٧٢٬٨٨٢٬٢٦٩ بايت اتنقلوا لـ`addons-unused/unlicensed/` بنفس الهيكل (manifest: `addons-unused/unlicensed/manifest.tsv`).
- العائلات: `models/guns_polyy` · `models/weapons` · `models/char/military` · `models/char/new` · `models/plane` · `models/tree` · `assets/library/characters-soldiers-monsters`.
- **مفيش ملف اتحذف** — كله اتنقل. الأكبر: `models/char/military` (٦٧ ملف · ٧١٬٣٩٩٬١٢١ بايت).
- السكربت: `tools/isolate-unlicensed.sh` (معاينة بدون `--apply`).
