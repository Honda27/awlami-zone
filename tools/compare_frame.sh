#!/bin/bash
# tools/compare_frame.sh — رندر كادر المقارنة تحت xvfb (الرَنر ما عندوش شاشة).
set -uo pipefail
GODOT=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
mkdir -p /tmp/run-out
if command -v xvfb-run >/dev/null 2>&1; then
  xvfb-run -a "$GODOT" --path "$PWD" --rendering-driver opengl3 --resolution 1280x720 --script tools/compare_frame.gd 2>&1 | tail -60
else
  echo "COMPARE no xvfb-run — trying without"
  "$GODOT" --path "$PWD" --rendering-driver opengl3 --resolution 1280x720 --script tools/compare_frame.gd 2>&1 | tail -60
fi
ls -la /tmp/run-out/ 2>/dev/null | head -5
if [ -f /tmp/run-out/compare.png ]; then
  echo "COMPARE_B64_BEGIN bytes=$(stat -c%s /tmp/run-out/compare.png)"
  base64 -w 76 /tmp/run-out/compare.png
  echo "COMPARE_B64_END"
fi
