#!/bin/bash
# frame_shot.sh — كادر واحد من الرانر (xvfb + opengl3) + أرقام الفتح.
# بيطبع: FRAME_FIRST · rss_mb · nodes · tex_loaded=n/total · SHOT path
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
LIMIT=${SHOT_LIMIT:-240}
MAP=${SHOT_MAP:-0}
mkdir -p /workspace/shots /tmp/run-out
LOG=/tmp/frame_shot.log
T0=$(date +%s%3N)
timeout "$LIMIT" xvfb-run -a -s "-screen 0 1280x720x24" "$G" --path "$PROJ" \
  --rendering-driver opengl3 --resolution 1280x720 --quit-after 4000 \
  -- --map="$MAP" --egypt --seed=12345 --perfshot > "$LOG" 2>&1 &
PID=$!
RSSLOG=/tmp/frame_rss.log; : > "$RSSLOG"
( while kill -0 "$PID" 2>/dev/null; do
    grep VmRSS "/proc/$PID/status" 2>/dev/null | awk '{print $2}' >> "$RSSLOG"; sleep 1
  done ) &
WATCH=$!
wait "$PID"; RC=$?
kill "$WATCH" 2>/dev/null || true
T1=$(date +%s%3N)
echo "FRAME_WALL ms=$((T1-T0)) rc=$RC limit_s=$LIMIT"
echo "FRAME_FIRST $(grep -a 'PERF first_frame_ms' "$LOG" | tail -1 | sed 's/.*PERF //')"
echo "rss_mb=$(sort -n "$RSSLOG" 2>/dev/null | tail -1 | awk '{printf "%d", $1/1024}')"
grep -aE 'PERF nodes=|PERF sw_fps|tex_loaded|TEX |WORLD_BUILD|ZONE_CFG' "$LOG" | tail -12
SHOT=/workspace/shots/close.png
if [ -f "$SHOT" ]; then
  cp "$SHOT" /tmp/run-out/frame.png
  echo "SHOT /tmp/run-out/frame.png bytes=$(stat -c%s "$SHOT")"
else
  echo "SHOT missing"
fi
echo "ERR_SHADER $(grep -ac 'Program linking failed' "$LOG" || true)"
echo "ERR_TEX $(grep -ac 'Failed loading resource' "$LOG" || true)"
