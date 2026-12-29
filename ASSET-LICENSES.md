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
| roster | Awlamy_Durriya · Awlamy_Nour · Awlamy_Hassan · Awlamy_Aqab + LOD1/LOD2 (`models/char/roster/`, ١٢ ملف GLB) | **غير موثّقة — المصدر مش مسجّل** |
| gloot | gloot inventory addon (github.com/peter-kish/gloot) — moved out of addons-unused/ to addons/gloot | MIT |

### Roster — المصدر مش مسجّل (٢٩-١٢)

المسار: `models/char/roster/` — ١٢ ملف: الأربعة الأساسيين + `_LOD1` و`_LOD2` لكل واحد.
الأحجام: `Awlamy_Durriya.glb` ٦٬٣٣٩٬٨١٦ بايت · `Awlamy_Nour.glb` ٦٬١٧٤٬٢٤٠ · `Awlamy_Aqab.glb` ٦٬٤٥٣٬٩٠٤ · `Awlamy_Hassan.glb` ٤٬٤٦٥٬٢٤٤` (والباقي LOD أصغر).

الدليل الموجود **جوه الملفات نفسها** (مفيش غيره):
- `asset.generator = "Khronos glTF Blender I/O v4.2.83"` — متصدّر من Blender.
- الريج: `skins[0].name = "Awlamy_Rig"` وكل العظام باسم `mixamorig:*` (٧٢ عقدة) — ريج Mixamo.
- الخامات/التكستشرات بأسماء Mixamo: `Ch06_*` (نور) · `Ch12_*` (حسن) · `Ch22_*` (درية) · `Ch23_*` (عقاب).
- مفيش حقل `copyright` ولا `author` جوه أي ملف من الأربعة.

**الحالة: الرخصة مش موثقة.** مفيش سجل تنزيل ولا إيميل ولا سطر في المشروع بيقول منين جت. لازم تتحقق قبل أي إصدار مدفوع — التفاصيل في `docs/roster-source.md`.
