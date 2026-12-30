#!/bin/bash
# lobby_start_probe.sh — يفتح اللعبة على اللوبي بالرسم (Xvfb)، يحقن لمسة حقيقية على
# زرار «ابدأ اللعب»، ويطبع: STARTBTN · OVERLAY · STARTBTN_TOUCH/MOUSE · STARTBTN_RESULT.
set -uo pipefail
PROJ="$(cd "$(dirname "$0")/.." && pwd)"
G="${G:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
DISP="${DISP:-:98}"
LOG=/tmp/lobby_start.log
export DISPLAY="$DISP"
Xvfb "$DISP" -screen 0 844x390x24 >/tmp/xvfb_lobby.log 2>&1 &
XPID=$!
sleep 2
if command -v xdpyinfo >/dev/null 2>&1; then
  if ! xdpyinfo -display "$DISP" >/dev/null 2>&1; then
    echo "DISPLAY_CHECK FAIL display=$DISP"; kill "$XPID" 2>/dev/null; exit 1
  fi
fi
echo "DISPLAY_CHECK display=$DISP ok=1"
timeout 90 "$G" --path "$PROJ" --display-driver x11 --rendering-driver opengl3 --resolution 844x390 \
  -- --startprobe > "$LOG" 2>&1
RC=$?
kill "$XPID" 2>/dev/null || true
echo "LOBBY_PROBE_WALL rc=$RC"
grep -aE '^STARTBTN |^OVERLAY |^STARTBTN_TOUCH |^STARTBTN_MOUSE |^STARTBTN_RESULT |^FLAT_START |^FACES |^TOPBAR |^LOBBY_RP ' "$LOG" | head -40
exit 0
