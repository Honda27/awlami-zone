#!/bin/bash
# Precheck gate for every build. Fails the build; prints PASS/FAIL per gate.
# Gates:
#  G1  default net_mode must be "offline"  (scripts/net.gd)
#  G2  Engine.max_physics_steps_per_frame must be 32 in main.gd (no silent downgrade)
#  G3  main.gd must parse (godot --check-only reports no Parse Error)
# Live gate G4 (AIRSTAT ground>0 after 30s, puppet count, net_mode) is run by the
# build owner in a real browser session and pasted into the build report.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="${GODOT:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
fail=0

nm=$(grep -n '^var mode = ' "$ROOT/scripts/net.gd" | head -1 | sed 's/.*= *"\([a-z]*\)".*/\1/')
if [ "$nm" = "offline" ]; then echo "G1 PASS default net_mode=offline"; else echo "G1 FAIL default net_mode=$nm"; fail=1; fi

n32=$(grep -c 'max_physics_steps_per_frame = 32' "$ROOT/scripts/main.gd")
if [ "$n32" -ge 2 ]; then echo "G2 PASS max_physics_steps_per_frame=32 sites=$n32"; else echo "G2 FAIL max_physics_steps_per_frame=32 sites=$n32"; fail=1; fi

if [ -x "$G" ]; then
  out=$("$G" --headless --path "$ROOT" --check-only --script scripts/main.gd 2>&1)
  if echo "$out" | grep -q 'Parse Error'; then echo "G3 FAIL main.gd parse"; echo "$out" | grep -m2 'Parse Error'; fail=1
  else echo "G3 PASS main.gd parses"; fi
else
  echo "G3 SKIP godot not found at $G"; fail=1
fi

[ "$fail" -eq 0 ] && echo "PRECHECK PASS" || echo "PRECHECK FAIL"
exit "$fail"
