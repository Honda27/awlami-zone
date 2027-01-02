#!/bin/bash
# tools/houseshot.sh — يشغّل اللعبة على شاشة وهمية ويطلّع كادرين البيت (الدور التاني + الباب).
# الاستخدام (من run.yml): bash tools/houseshot.sh --tplearly --doorsenter --houseshot
# اللي بيتطلب: سطر DOORS_ENTER + سطر HOUSHSHOT floor2_probe + الـPNG في run-out.
set -uo pipefail
PROJ="${ZONE_PROJ:-$PWD}"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p /workspace/shots "$OUT"
if [ "$#" -gt 0 ]; then USER_ARGS="$*"; else USER_ARGS="--flatpress --autoconfirm --tplearly --doorsenter --houseshot"; fi
echo "HOUSESHOT_RUN proj=$PROJ args=$USER_ARGS godot=$G"
[ -x "$G" ] || { echo "HOUSESHOT no_godot at $G"; exit 2; }
# رندر برمجي: الـrunner ماعندهوش GPU. llvmpipe بيدّي OpenGL 3.3 وهو اللي Godot بيطلبه.
export LIBGL_ALWAYS_SOFTWARE=1
export GALLIUM_DRIVER=llvmpipe
if ! command -v xvfb-run >/dev/null 2>&1; then
  echo "HOUSESHOT installing xvfb"
  sudo apt-get update -qq >/dev/null 2>&1 || true
  sudo apt-get install -y -qq xvfb >/dev/null 2>&1 || true
fi
RUN=( "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 960x540 -- "$@" )
[ "$#" -gt 0 ] || RUN=( "$G" --path "$PROJ" --rendering-driver opengl3 --resolution 960x540 -- --flatpress --autoconfirm --tplearly --doorsenter --houseshot )
LOG="$OUT/houseshot.log"
if command -v xvfb-run >/dev/null 2>&1; then
  timeout 420 xvfb-run -a -s "-screen 0 1280x720x24" "${RUN[@]}" 2>&1 | tee "$LOG"
else
  echo "HOUSESHOT no_xvfb — trying without a display"
  timeout 420 "${RUN[@]}" 2>&1 | tee "$LOG"
fi
rc=${PIPESTATUS[0]}
echo "HOUSESHOT exit=$rc"
echo "== shots dir"
ls -l /workspace/shots 2>/dev/null || true
cp -f /workspace/shots/house_*.png "$OUT/" 2>/dev/null || true
echo "== numbers"
grep -aE 'DOORS_ENTER|HOUSHSHOT' "$LOG" | tail -20 || true
for f in "$OUT"/house_*.png; do [ -f "$f" ] && echo "SHOT $(basename "$f") bytes=$(stat -c%s "$f")"; done
exit "$rc"
