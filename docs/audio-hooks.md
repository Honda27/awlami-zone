# نقاط استدعاء الصوت — خطافات جاهزة

مرجع الأسطر: كوميت `b03f50c` على `canonical` (خطوط الملفات بتتحرك مع أي باتش، فاقرأ الدالة مش الرقم لو الرقم اختلف).

## الجدول

| الحدث | الملف:السطر | الدالة / المسار | المتغيرات المتاحة وقت النداء | الحالة |
|---|---|---|---|---|
| إطلاق | `scripts/character.gd:441` ثم النداء `:486-489` | `try_fire(target)` | `weapon` (نص)، `spec` (قاموس السلاح)، `clips[weapon]`، `cooldown`، `air` (`ground/fall/chute/plane`)، `dead`، `reload_left`، `global_position`، `muzzle` | موجود: `sound.stream = game.shot_sounds.get(weapon, …)` + `sound.pitch_scale = randf_range(0.94,1.06)` + `sound.play()` |
| إطلاق بعيد (شبكة) | `scripts/main.gd:2880` | `spawn_shot(from, to)` | `from` (Vector3)، `to` | موجود: `Sfx.play("shot", from, -2.0)` |
| بداية تلقيم | `scripts/player.gd:533-535` | `action("reload")` | `global_position`، `weapon` | موجود: `Sfx.play("reload", global_position, -3.0)` ثم `start_reload()` |
| نهاية تلقيم | `scripts/character.gd` — `reload_left` (ابحث عنه) | `_physics_process` | `reload_left`، `clips[weapon]`، `weapon` | **مفيش نداء** — نقطة إضافة |
| تبديل مخزن/سلاح | `scripts/player.gd:257` | `_build_view_gun(kind)` | `kind` (نص)، `fname` (ملف الـglb) | **مفيش نداء** — نقطة إضافة |
| زناد فارغ | `scripts/character.gd:436` | `try_fire` → `if clips[weapon] <= 0: start_reload(); return false` | `weapon`، `clips[weapon]`، `reserve[weapon]` | **مفيش نداء** — نقطة إضافة |
| خطوة | `scripts/player.gd:723-725` | `_physics_process` (بعد `move_and_slide`) | `surf` (`"sand"`/`"asphalt"`/`"grass"`)، `pitch` (0.90/1.00/1.10)، `sprinting` (bool)، `velocity` (Vector3)، `global_position` | موجود: `Sfx.play("step", global_position, -8.0, pitch)` — التوقيت `FEEL.footstep_walk_ms=460` / `footstep_sprint_ms=320` |
| قفز | `scripts/player.gd:518-527` | `action("jump")` | `air`، `stance`، `is_on_floor()`، `velocity.y` | **مفيش نداء** — نقطة إضافة (فيه ٤ فروع: طيارة/سقوط حر/وقوف/قفزة عادية) |
| هبوط | `scripts/character.gd:583` | بعد `print("LANDED …")` في `_physics_process` | `global_position`، `air` (القيمة قبل التغيير: `fall`/`chute`/`plane`)، `velocity` | موجود: `Sfx.play("land", global_position, -4.0)` |
| فتح المظلة | `scripts/character.gd` — `open_chute()` | `open_chute()` | `global_position`، `air` | **مفيش نداء** — نقطة إضافة |
| ضرر | `scripts/character.gd:512` `take_damage(amount, attacker, ignore_armor, head)` والنداء `:528` | `take_damage` | `amount` (float)، `head` (bool)، `armor`، `helmet_durability`، `hp`، `attacker` | هابتيك بس: `_buzz(45 if amount < 20.0 else 80, "hurt")` — **مفيش صوت** |
| إصابة (hitmarker) | `scripts/hud.gd:178-181` | `mark_hit(head)` | `head` (bool)، `hit` (مدة العلامة = 0.2 ث) | موجود: `Sfx.play("hit", Vector3.ZERO, -6.0)` |
| موت / إنها | `scripts/character.gd:547` | بعد `dead = true` ثم `game.on_death(self, attacker)` | `attacker`، `global_position`، `weapon` | **مفيش نداء** — نقطة إضافة |
| انهيار (لاعب) | `scripts/character.gd` — `downed = true` | `take_damage` | `down_timer` (30 ث) | **مفيش نداء** — نقطة إضافة |

## مكتبة الأصوات الحالية (للمرجع)
`scripts/sfx.gd` → `FILES`: `shot` (٣ ملفات) · `reload` (٢) · `step` (٤) · `land` · `explosion` · `hit`.
`Sfx.play(kind, at, db = 0.0, pitch = 1.0)` — الـ`pitch` بارامتر رابع أضفته لتمييز أرضية الخطوة.
ملفات على القرص: `sfx/*.ogg|wav` — `ambience_wind` · `explosion` · `hit1` · `land` · `music_drums` · `reload1/2` · `shot1/2` · `shot_rifle.wav` · `step1-4`.

## إذن التعديل (ملكية)
- **مسموح لوكيل الصوت:** `scripts/sfx.gd` بالكامل (المكتبة والمزج)، وإضافة **سطر `Sfx.play(...)` واحد** عند كل نقطة مذكورة فوق في `character.gd` / `player.gd` / `hud.gd`، وأي ملفات صوت جديدة تحت `sfx/`.
- **ممنوع:** تغيير منطق الطلق/الحركة/التلقيم، أو أي سطر من طبقة الإحساس (`FEEL` في `player.gd`) أو سطورها المطبوعة (`RECOIL` · `MUZZLE` · `SHELL` · `CAM_SHAKE` · `HITMARKER` · `SWAY` · `FOOTSTEP` · `MOVE` · `FOV` · `FEEL_SUMMARY`) — دي مقاسة ومتفق عليها.
- **ممنوع:** `world/` (ملك وكيل الخريطة) و`main.gd` غير سطر `spawn_shot` المذكور.
- أي نداء جديد لازم يطبع سطره: `SFX kind=<name> at=<event>` عشان القاعدة «اللي مش بيتطبع = مش موجود».
