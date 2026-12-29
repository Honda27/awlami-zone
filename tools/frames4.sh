#!/bin/bash
# frames4.sh — أربع كوادر من رندر حقيقي (xvfb + opengl3) في ماتش solo.
# بيطبع حجم كل صورة كدليل وجودها، وdraw_calls من لوج اللعبة.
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
timeout 200 "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 1280x720 \
  -- --mode=solo --perf > "$LOG" 2>&1 &
GPID=$!
snap() { # name wait_before
  sleep "$2"
  ffmpeg -loglevel error -y -f x11grab -video_size 1280x720 -i "$DISP" -frames:v 1 "/tmp/run-out/$1.png" 2>>/tmp/ffmpeg.log
  if [ -f "/tmp/run-out/$1.png" ]; then echo "FRAME $1 bytes=$(stat -c%s "/tmp/run-out/$1.png")"; else echo "FRAME $1 MISSING"; fi
}
snap plane 8
snap jump 4
snap chute 10
snap ground 25
wait "$GPID"; RC=$?
kill "$XPID" 2>/dev/null || true
echo "FRAMES_WALL rc=$RC"
grep -aE 'AUTOSTART|AUTO_START|PLANE |PLAYER |PERF fps=|PERF nodes=|VIEWGUN|SFX_BANK_LOAD|SFX_MISSING_TOTAL' "$LOG" | tail -20
echo "FRAME_FILES $(ls -1 /tmp/run-out/*.png 2>/dev/null | wc -l)"
