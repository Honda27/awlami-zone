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
Xvfb "$DISP" -screen 0 1280x720x24 >/tmp/xvfb.log 2>&1 &
XPID=$!
sleep 2
export DISPLAY="$DISP"
echo "RUN renderer=opengl3 display=$DISP"
timeout 720 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 844x390 \
  -- --mode=solo --perf --frames4 --seed=12345 ${ARGS:-} > "$LOG" 2>&1
RC=$?
kill "$XPID" 2>/dev/null || true
echo "FRAMES_WALL rc=$RC"
grep -aE 'LOOT_RENDER |LOOT_ |TERRAIN |WORLDCOUNT |CHUNKINFO |CHUNK |WORLD_BUILD |SITE |FRAME_PLAN|FRAME_DONE|FRAME_SAVED|FRAME_TICK|FRAME_VP|FRAME_GROUND_T0|FRAME_GROUND_Y|PALM_MAT|GFX ' "$LOG" | head -36
grep -aE 'USER_ARGS|AUTO_START|AUTOSTART|PLANE |PLAYER air=|SFX_BANK_LOAD|SFX_MISSING_TOTAL|PERF fps=' "$LOG" | head -24
echo "LOG_LINES $(wc -l < "$LOG" 2>/dev/null || echo 0)"
echo "== files =="
for f in lobby plane chute ground; do
  p="/tmp/run-out/frame_$f.png"
  if [ -s "$p" ]; then echo "FRAME $f bytes=$(stat -c%s "$p")"; else echo "FRAME $f MISSING"; fi
done
echo "FRAME_FILES $(ls -1 /tmp/run-out/frame_*.png 2>/dev/null | wc -l)"

# ==== pass B: نسبة تليفون مهند 2340x1080 — نتأكد إن الكانفس بيطلع 844x390 ====
echo "== pass B: 2340x1080 =="
LOG2=/tmp/frames4-probe.log
FRAME_OUT=/tmp/run-out-probe timeout 90 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 2340x1080 \
  -- --mode=solo --perf --frames4 --seed=12345 > "$LOG2" 2>&1
echo "PROBE_WALL rc=$?"
grep -aE 'FRAME_VP|FRAME_PLAN|FRAME_SAVED' "$LOG2" | head -6
echo "PROBE_FILES $(ls -1 /tmp/run-out-probe/frame_*.png 2>/dev/null | wc -l)"
