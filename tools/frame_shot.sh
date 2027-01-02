#!/bin/bash
# frame_shot.sh — كادر واحد من الرانر (xvfb + opengl3) + أرقام الفتح.
# بيطبع: FRAME_WALL · FRAME_FIRST · rss_mb · nodes · TEX_LOADED · SHOT · وآخر ٤٠ سطر من لوج اللعبة.
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
LIMIT=${SHOT_LIMIT:-240}
MAP=${SHOT_MAP:-0}
mkdir -p /workspace/shots /tmp/run-out
LOG=/tmp/frame_shot.log
echo "FRAME_BIN $G"
echo "FRAME_HEAD $(cd "$PROJ" && git rev-parse --short HEAD 2>/dev/null || echo unknown)"
echo "FRAME_XVFB $(command -v xvfb-run || echo MISSING)"
T0=$(date +%s%3N)
( timeout "$LIMIT" xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path "$PROJ" \
    --rendering-driver opengl3 --resolution 1280x720 --quit-after 4000 \
    -- --map="$MAP" --egypt --seed=12345 --perfshot 2>&1 | tee "$LOG" | tail -3 ) &
BG=$!
RSSMAX=0
while kill -0 "$BG" 2>/dev/null; do
  R=$(ps -eo rss,args | grep -i '[G]odot_v4' | awk '{s+=$1} END {print s+0}')
  [ "${R:-0}" -gt "$RSSMAX" ] && RSSMAX=$R
  sleep 1
done
wait "$BG"; RC=$?
T1=$(date +%s%3N)
echo "FRAME_WALL ms=$((T1-T0)) rc=$RC limit_s=$LIMIT log_lines=$(wc -l < "$LOG" 2>/dev/null || echo 0)"
echo "FRAME_FIRST $(grep -a 'PERF first_frame_ms' "$LOG" 2>/dev/null | tail -1 | sed 's/.*PERF //')"
echo "rss_mb=$((RSSMAX/1024))"
grep -aE 'PERF nodes=|PERF sw_fps|TEX_LOADED|WORLD_BUILD|ZONE_CFG|PLAYER |ERROR' "$LOG" 2>/dev/null | tail -15
SHOT=/workspace/shots/close.png
if [ -f "$SHOT" ]; then cp "$SHOT" /tmp/run-out/frame.png; echo "SHOT /tmp/run-out/frame.png bytes=$(stat -c%s "$SHOT")"; else echo "SHOT missing"; fi
echo "ERR_SHADER $(grep -ac 'Program linking failed' "$LOG" 2>/dev/null || true)"
echo "ERR_TEX $(grep -ac 'Failed loading resource' "$LOG" 2>/dev/null || true)"
echo "== last 40 lines of the game log =="
tail -40 "$LOG" 2>/dev/null || true
