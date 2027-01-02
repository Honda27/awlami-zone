#!/bin/bash
# tools/compare_frame.sh — رندر كادر المقارنة تحت xvfb (الرَنر ما عندوش شاشة).
# الاستخدام: tools/compare_frame.sh [--left=res://...] [--right=res://...] [--out=/tmp/run-out/x.png]
set -uo pipefail
GODOT=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
mkdir -p /tmp/run-out
if command -v xvfb-run >/dev/null 2>&1; then
 xvfb-run -a "$GODOT" --path "$PWD" --rendering-driver opengl3 --resolution 1280x720 --script tools/compare_frame.gd -- "$@" 2>&1 | tail -40
else
 echo "COMPARE no xvfb-run — trying without"
 "$GODOT" --path "$PWD" --rendering-driver opengl3 --resolution 1280x720 --script tools/compare_frame.gd -- "$@" 2>&1 | tail -40
fi
ls -la /tmp/run-out/ 2>&1 | head -5
