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
