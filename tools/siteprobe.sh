#!/bin/bash
# siteprobe.sh — قياس نقطة محددة في العالم: بناء كامل ثم siteprobe (بيكتب SITE ... ويقفل).
# الترتيب: --siteprobe مسار في build.gd، مش في مسار اللعب العادي. مينفعش مع --frames4.
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
DISP=${SHOT_DISPLAY:-:99}
mkdir -p /tmp/run-out
LOG=/tmp/siteprobe.log
OGG=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c oggvorbisstr || true)
SCN=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c '\.scn$' || true)
echo "IMPORT_CHECK oggvorbisstr=$OGG scenes=$SCN"
[ "${OGG:-0}" -gt 0 ] && [ "${SCN:-0}" -gt 0 ] || { echo "IMPORT_CHECK FAIL — شجرة مش مستوردة"; exit 1; }
Xvfb "$DISP" -screen 0 1280x720x24 >/tmp/xvfb.log 2>&1 &
XPID=$!
sleep 2
export DISPLAY="$DISP"
echo "RUN renderer=opengl3 display=$DISP"
timeout 900 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 844x390 \
  -- --mode=solo --seed=12345 --siteprobe ${ARGS:-} > "$LOG" 2>&1
RC=$?
kill "$XPID" 2>/dev/null || true
echo "PROBE_WALL rc=$RC"
grep -aE 'SITE |WORLD_BUILD|STEP |AUTO_START|FRAME_|GFX ' "$LOG" | head -70
echo "== errors =="
grep -aE 'SCRIPT ERROR|ERROR:|Parse Error|Cannot |failed|Condition "' "$LOG" | head -20
echo "LOG_LINES $(wc -l < "$LOG" 2>/dev/null || echo 0)"
echo "== tail 40 =="
tail -40 "$LOG"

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
if [ "${GATE_RC:-0}" -ne 0 ]; then echo "GATE FAIL — أخطاء تصريف، الرن مش ناجح"; exit 1; fi
echo "GATE PASS — صفر أخطاء تصريف"
