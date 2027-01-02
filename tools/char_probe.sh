#!/bin/bash
# char_probe.sh — قياس شاشة الشخصيات من غير تليفون.
# بيشغّل اللعبة على شاشة افتراضية، يدوس «ابدأ» (lobby --startprobe)،
# وبعدها char_select --charprobe بيلمس الكارت المختار وزرار التأكيد ويطبع النتيجة.
# المطلوب منه: CHAR_LOAD · CHARSELECT thumbs · CARD_PRESS · CHARPROBE_RESULT.
set -uo pipefail
# ٣١-١٢: args زي UNREF_EXCLUDE=0 بتتفسّر كمتغيرات بيئة (قياس مراحل الحجم)
for _a in "$@"; do case "$_a" in *=*) export "$_a" ;; esac; done
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
DISP=${SHOT_DISPLAY:-:99}
mkdir -p /tmp/run-out
LOG=/tmp/charprobe.log

SCN=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c '\.scn$' || true)
echo "IMPORT_CHECK scenes=$SCN"
[ "${SCN:-0}" -gt 0 ] || { echo "IMPORT_CHECK FAIL — شجرة مش مستوردة"; exit 1; }

Xvfb "$DISP" -screen 0 2560x1200x24 >/tmp/xvfb_char.log 2>&1 &
XPID=$!
sleep 2
export DISPLAY="$DISP"
DISP_OK=0
if command -v xdpyinfo >/dev/null 2>&1; then
  for i in 1 2 3; do
    if xdpyinfo -display "$DISP" >/dev/null 2>&1; then DISP_OK=1; break; fi
    sleep 1
  done
  echo "DISPLAY_CHECK display=$DISP xdpyinfo=$DISP_OK"
  if [ "$DISP_OK" != "1" ]; then echo "DISPLAY_CHECK FAIL"; tail -5 /tmp/xvfb_char.log; kill "$XPID" 2>/dev/null; exit 1; fi
else
  kill -0 "$XPID" 2>/dev/null && DISP_OK=1
  echo "DISPLAY_CHECK display=$DISP xdpyinfo=missing xvfb_alive=$DISP_OK"
fi
echo "RUN charprobe renderer=opengl3 display=$DISP res=844x390"
timeout 900 "$G" --path "$PROJ" --display-driver x11 --rendering-driver opengl3 --resolution 844x390 \
  -- --touch --seed=12345 --startprobe --charprobe > "$LOG" 2>&1
RC=$?
echo "CHARPROBE_WALL rc=$RC"
kill "$XPID" 2>/dev/null || true

echo "== الأصول اللي اتحملت فعلًا =="
grep -aE '^ASSETLOAD ' "$LOG" | head -3
echo "== الأرجومنتس اللي وصلت للتطبيق =="
grep -aE '^ARGV ' "$LOG" | head -3
echo "== مسار الزر =="
grep -aE '^FLAT_START |^STARTBTN_TOUCH |^STARTBTN_MOUSE |^STARTBTN_RESULT ' "$LOG" | head -10
echo "== تحميل الشخصيات =="
grep -aE '^CHAR_LOAD |^THUMB_SKIP |^THUMB_LOAD_FAIL |^HERO_LOAD_|^ROSTER_SRC |^ROSTER_MISS ' "$LOG" | head -30
echo "== الصور والكروت =="
grep -aE '^CHARSELECT thumbs=|^CARDS n=' "$LOG" | tail -8
echo "== الأداء والتكستشرات =="
grep -aE 'TEX_MB=|DRAW_CALLS=|^Z FPS=|avg_frame_ms=' "$LOG" | tail -6
echo "== اللمس =="
grep -aE '^CARD_PRESS |^CHARPROBE |^CHARPROBE_RESULT |^CHARSELECT_CONFIRM ' "$LOG" | head -12
echo "== آخر ٤٠ سطر من لوج اللعبة =="
tail -40 "$LOG" 2>/dev/null | cut -c1-200
echo "== أول ١٠ سطور =="
head -10 "$LOG" 2>/dev/null | cut -c1-200
echo "== كادر =="
ls -l /tmp/run-out/charprobe*.png 2>/dev/null | head -5

FAIL=0
THUMBS=$(grep -aoE '^CHARSELECT thumbs=[0-9]+' "$LOG" | tail -1 | grep -oE '[0-9]+$'); THUMBS=${THUMBS:-0}
ROSTER=$(grep -aoE 'roster=[0-9]+' "$LOG" | tail -1 | grep -oE '[0-9]+$'); ROSTER=${ROSTER:-0}
CARDP=$(grep -ac '^CARD_PRESS ' "$LOG" || true); CARDP=${CARDP:-0}
RES=$(grep -ac '^CHARPROBE_RESULT ' "$LOG" || true); RES=${RES:-0}
echo "CHARGATE thumbs=$THUMBS roster=$ROSTER card_press=$CARDP result_lines=$RES"
[ "$RES" -gt 0 ] || { echo "CHARGATE FAIL — الشاشة ماطلعتش سطر نتيجة"; FAIL=1; }
[ "$CARDP" -gt 0 ] || { echo "CHARGATE FAIL — الضغط على الكارت ماعملش CARD_PRESS"; FAIL=1; }
[ "$THUMBS" -eq "$ROSTER" ] || { echo "CHARGATE FAIL — صور $THUMBS من $ROSTER"; FAIL=1; }
# ٣١-١٢ (main): كادر للأصل نفسه — مهند بيشك في أي «تم» من غير صورة، وحقه.
# مشهد قياس منفصل مش تغيير في سين اللعبة: بيحمّل الـGLB بـGLTFDocument ويصوّر فريم.
echo "== كادر الأصل =="
PREV=/tmp/run-out/asset_preview_vanguard.png
if [ -f "$PROJ/models/char/imported/vanguard_2k.glb" ]; then
  timeout 300 "$G" --path "$PROJ" --display-driver x11 --rendering-driver opengl3 --resolution 800x800 \
    --script res://tools/asset_preview.gd -- res://models/char/imported/vanguard_2k.glb "$PREV" 2>&1 \
    | grep -aE 'ASSETPREVIEW' | head -8
  PRC=${PIPESTATUS[0]}
  echo "ASSETPREVIEW_END rc=$PRC file=$PREV"
  [ "$PRC" -eq 0 ] || FAIL=1
else
  echo "ASSETPREVIEW skipped why=no_model"
fi

exit "$FAIL"
