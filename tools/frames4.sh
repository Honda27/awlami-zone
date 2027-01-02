#!/bin/bash
# frames4.sh — أربع كوادر من جوه اللعبة نفسها (get_viewport → save_png). مفيش ffmpeg/xwd.
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
DISP=${SHOT_DISPLAY:-:99}
mkdir -p /tmp/run-out
LOG=/tmp/frames4.log
OGG=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c oggvorbisstr || true)
SCN=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c '\.scn$' || true)
echo "IMPORT_CHECK oggvorbisstr=$OGG scenes=$SCN"
[ "${OGG:-0}" -gt 0 ] && [ "${SCN:-0}" -gt 0 ] || { echo "IMPORT_CHECK FAIL — شجرة مش مستوردة"; exit 1; }
# ٣٠-١٢: عدّاد التكستشرات — في وضع القياس تحذير مش فشل (البوابة الصارمة في zone-build.sh).
python3 "$PROJ/tools/texchk.py" "$PROJ" --warn 2>/dev/null | head -2 || true
# ٣٠-١٢: الشاشة كانت 1280x720 — فباس 2340x1080 كان بيموت rc=1 قبل ما يفتح نافذة،
# والبوابة كانت بتطلع measurement_missing على نسبتين من التلاتة. الشاشة بقت أكبر من
# أكبر باس (2340x1080)، والمقاس الحقيقي بيتحدد بـ--resolution.
Xvfb "$DISP" -screen 0 2560x1200x24 >/tmp/xvfb.log 2>&1 &
XPID=$!
sleep 2
export DISPLAY="$DISP"
echo "RUN renderer=opengl3 display=$DISP"
timeout 720 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 844x390 \
  -- --mode=solo --perf --frames4 --seed=12345 ${ARGS:-} > "$LOG" 2>&1
RC=$?
# ٣٠-١٢: `kill $XPID` كان هنا — فباس B وC كانوا بيشتغلوا والشاشة ميتة
# ("Unable to create DisplayServer, all display drivers failed"), والبوابة كانت
# بتطلع measurement_missing على نسبتين. الشاشة بتتقفل بعد آخر باس.
echo "FRAMES_WALL rc=$RC"
# ٣٠-١٢: LOOT_RENDER بيطبع كل ثانية فكان بياكل الـhead كله ويخفي CHUNKINFO — فصلته لوحده.
grep -aE 'LOOT_RENDER |LOOT_ ' "$LOG" | tail -3
# ٣٠-١٢: قسمته تلات قوايم — الـhead الواحد كان بيقص GROUNDPX وFRAME_GROUND_Y.
# ٣٠-١٢: قسمته تلات قوايم. `head -30` واحد كان بيقص NADIR وPALE وPALM_MASK —
# الرقم كان بيتقاس في اللعبة وبيتوه في الملخص، والملخص هو اللي بيتقرأ.
grep -aE 'FRAME_PROOF |CHUTE |CHUTE_MESHES |CHARSHOT |HEROSHOT |FRAME_PLAN|FRAME_DONE|FRAME_SAVED|FRAME_TICK|FRAME_VP|FRAME_GROUND_T0|FRAME_GROUND_Y' "$LOG" | head -30
grep -aE 'LOADING |GROUND_ALBEDO_FULL |GROUND_LIVE |GROUND_UNIFORMS |MACRO_GUARD |TEX_PARAM |TEX_FALLBACK |TEX_MISSING |PALM_MAT |HUD_BTN |HUD_PIX |GFX ' "$LOG" | head -30
grep -aE 'TERRAIN_LIVE |EYE |CAM100 |NADIR |NADIR2 |NADIR2B |NADIR3 |NADIR4 |NADIR5 |NADIR_DIFF |NADIR_PARAMS |ML_PROBE |BRIGHT |PALE |PALM_MASK |PALM_NOISE |PALM_NODES |SANDCLIP |ROADPX |GROUNDPX |GROUNDHIT |FOG |TERRAIN |WORLDCOUNT |CHUNKINFO |CHUNK at |WORLD_BUILD |SITE |PLANEDBG |PLANE |CAMGAP |PLANEPROBE |PLANESHOT ' "$LOG" | head -70
grep -aE 'WARNBOX |HUDDBG |HUD_OVERLAP' "$LOG" | head -25
grep -aE 'USER_ARGS|AUTO_START|AUTOSTART|PLANE |PLAYER air=|SFX_BANK_LOAD|SFX_MISSING_TOTAL|PERF fps=' "$LOG" | head -24
# ٣٠-١٢ (طلب main): «Animation not found» بتاعة المحرك مش بتحمل اسم الملف — بنطبع
# العدّاد + أول ٣ سطور قبلها و٣ بعدها، عشان السطر اللي قبلها ينسبها لملف.
ANIM_N=$(grep -ac "Animation not found" "$LOG" 2>/dev/null); ANIM_N=${ANIM_N:-0}
echo "ANIMERR total=$ANIM_N"
if [ "$ANIM_N" -gt 0 ]; then
  FIRST=$(grep -an "Animation not found" "$LOG" | head -1 | cut -d: -f1)
  FROM=$((FIRST-3)); [ "$FROM" -lt 1 ] && FROM=1
  TO=$((FIRST+3))
  echo "ANIMERR ctx first_line=$FIRST range=$FROM..$TO"
  sed -n "${FROM},${TO}p" "$LOG" | cut -c1-240
  echo "ANIMERR clips=[$(grep -aoE 'Animation not found[^\"]*' "$LOG" | sort -u | head -5 | tr '\n' ' ')]"
fi
echo "LOG_LINES $(wc -l < "$LOG" 2>/dev/null || echo 0)"
echo "== files =="
for f in lobby plane chute ground charshot heroshot; do
  p="/tmp/run-out/frame_$f.png"
  if [ -s "$p" ]; then echo "FRAME $f bytes=$(stat -c%s "$p")"; else echo "FRAME $f MISSING"; fi
done
echo "FRAME_FILES $(ls -1 /tmp/run-out/frame_*.png 2>/dev/null | wc -l)"

# ==== pass B: نسبة تليفون مهند 2340x1080 — نتأكد إن الكانفس بيطلع 844x390 ====
echo "== pass B: 2340x1080 =="
LOG2=/tmp/frames4-probe.log
FRAME_OUT=/tmp/run-out-probe timeout 120 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 2340x1080 \
  -- --mode=solo --perf --frames4 --seed=12345 ${ARGS:-} > "$LOG2" 2>&1
PRC=$?
echo "PROBE_WALL rc=$PRC"
if [ "$PRC" != "0" ]; then echo "PROBE_TAIL:"; tail -6 "$LOG2" | cut -c1-200; fi
grep -aE 'FRAME_VP|FRAME_PLAN|FRAME_SAVED' "$LOG2" | head -6
echo "PROBE_FILES $(ls -1 /tmp/run-out-probe/frame_*.png 2>/dev/null | wc -l)"

# ==== pass C: ١٦:٩ — بوابة تخطيط الـHUD على نسبة تالتة ====
echo "== pass C: 1280x720 (16:9) =="
LOG3=/tmp/frames4-169.log
FRAME_OUT=/tmp/run-out-169 timeout 120 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 1280x720 \
  -- --mode=solo --perf --frames4 --seed=12345 ${ARGS:-} > "$LOG3" 2>&1
P169=$?
echo "PROBE169_WALL rc=$P169"
if [ "$P169" != "0" ]; then echo "PROBE169_TAIL:"; tail -6 "$LOG3" | cut -c1-200; fi
grep -aE 'HUDDBG canvas=|HUD_OVERLAP|HUDDBG buttons ' "$LOG3" | head -12
# ٣٠-١٢: نفس سطر اللاعب على ١٦:٩ — cam_gap/visible للمقارنة مع ٢٫١٦:١
grep -aE 'PLAYER air=|CAMGAP ' "$LOG3" | tail -3

kill "$XPID" 2>/dev/null || true

# ٣٠-١٢ (main): لو tune_ground اتخطّت، القيم عمرها ما وصلت للميش والأرض هتفضل فاتحة —
# والرن هيطلع أخضر وهو مش مصلَّح. الطباعة لوحدها مش إشارة: ده بوابة.
if grep -aq 'TUNE_GROUND skipped' "$LOG"; then
  echo "TUNE_GROUND FAIL — tune_ground اتخطّت، القيم مش على المادة الحية"
  exit 1
fi
if ! grep -aq 'TERRAIN_LIVE phase=after' "$LOG"; then
  echo "TUNE_GROUND FAIL — مفيش قياس بعد tune_ground (measurement_missing)"
  exit 1
fi

# ==== بوابة تخطيط الـHUD: أي تراكب = الرن فاشل (طلب main) ====
_hud_gate() {
  local f="$1" tag="$2"
  [ -f "$f" ] || { echo "HUDGATE tag=$tag log_missing"; return 1; }
  local pairs btn
  # عدد الأزواج **المختلفة** مش عدد السطور — الزوج الواحد بيتطبع كل فريم.
  # ٣٠-١٢: صفر من غير قياس مش صفر. لازم سطر HUDDBG buttons موجود، وإلا البوابة فاشلة.
  if ! grep -aqE 'HUDDBG buttons live=' "$f" 2>/dev/null; then
    echo "HUDGATE tag=$tag measurement_missing (مفيش HUDDBG — الرن مامرّاش --huddbg)"
    return 1
  fi
  pairs=$(grep -aoE 'HUD_OVERLAP [^ ]+ x [^ ]+' "$f" 2>/dev/null | sort -u | wc -l); pairs=${pairs:-0}
  btn=$(grep -aoE 'overlaps=[0-9]+' "$f" 2>/dev/null | tail -1 | cut -d= -f2); btn=${btn:-0}
  echo "HUDGATE tag=$tag pairs=$pairs btn_overlaps=$btn"
  if [ "$pairs" -gt 0 ] || [ "$btn" -gt 0 ]; then
    grep -aE 'HUD_OVERLAP .* x .*' "$f" | head -10
    return 1
  fi
  return 0
}
HUD_RC=0
_hud_gate "$LOG" "844x390" || HUD_RC=1
_hud_gate "$LOG2" "2340x1080" || HUD_RC=1
_hud_gate "$LOG3" "1280x720" || HUD_RC=1
if [ "$HUD_RC" -ne 0 ]; then echo "HUDGATE FAIL — تراكب في تخطيط الـHUD"; exit 1; fi
echo "HUDGATE PASS — صفر تراكب على التلات نسب"

# ==== بوابة التصريف (٣٠-١٢): اللعبة بتشتغل نصها واللوج فيه Parse Error والرن يقول success.
# العالم كله اختفى مرة كده والبوابة عدّت. أي خطأ تصريف = الرن فاشل.
_gate_log() {
  local f="$1"
  [ -f "$f" ] || { echo "GATE $f MISSING"; return 1; }
  local n
  n=$(grep -acE 'Parse Error|Compilation failed|Failed to load script' "$f" 2>/dev/null)
  n=${n:-0}
  echo "GATE_ERRORS file=$f n=$n"
  if [ "$n" -gt 0 ]; then
    grep -aE 'Parse Error|Compilation failed|Failed to load script' "$f" | head -5
    return 1
  fi
  return 0
}
_gate_log "$LOG" || GATE_RC=1
[ -f "$LOG2" ] && { _gate_log "$LOG2" || GATE_RC=1; }
if [ "${GATE_RC:-0}" -ne 0 ]; then echo "GATE FAIL — أخطاء تصريف، الرن مش ناجح"; exit 1; fi
echo "GATE PASS — صفر أخطاء تصريف"
