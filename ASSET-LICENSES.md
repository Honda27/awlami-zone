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

### Shared audio library

The current game bank is the field-recording revision. See `sfx/library/CREDITS.txt` for CC BY 3.0 attribution and change notices, and `sfx/library/index.json` for recorded lineage. Unmapped alternate recordings are retained in `legacy/sfx/library_recordings_unmapped/` and the prior bank is also retained as an independent source archive.

See `sfx/library/index.json` for the original author, source URL, source file, license and measured loudness of each new sound. The 73 effects and music assets derive from CC0 sources. The 6 generated Arabic announcer cues are marked separately under [Gemini API terms](https://ai.google.dev/gemini-api/terms) and are not offered as CC0. Prior assets remain in `sfx/`.
| gloot | gloot inventory addon (github.com/peter-kish/gloot) — moved out of addons-unused/ to addons/gloot | MIT |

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
