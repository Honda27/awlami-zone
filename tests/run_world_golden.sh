#!/bin/sh
# بوابة world_golden: بتبني العالم وتقارن أرقامه بالمرجع. exit 1 = فشل.
GODOT="${GODOT:-/workspace/bin/Godot_v4.4-stable_linux.x86_64}"
cd "$(dirname "$0")/.." || exit 2
LOG=/tmp/world_golden.log
xvfb-run -a -s "-screen 0 390x844x24" "$GODOT" --path . --rendering-driver opengl3 \
  --resolution 390x844 res://tests/world_golden.tscn -- --portrait --map=desert > "$LOG" 2>&1
RC=$?
grep -E "GOLDEN " "$LOG"
exit $RC
