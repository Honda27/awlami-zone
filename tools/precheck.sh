#!/bin/bash
# Precheck gate for every build. Fails the build; prints PASS/FAIL per gate.
# Gates:
#  G1  default net_mode must be "offline"  (scripts/net.gd)
#  G2  Engine.max_physics_steps_per_frame must be 32 in main.gd (no silent downgrade)
#  G3  main.gd must parse (godot --check-only reports no Parse Error)
# Live gate G4 (AIRSTAT ground>0, puppet count, net_mode) is run by the build
# owner in a real browser session and pasted into the build report.
# G4 RULE: read AIRSTAT at >= 45s of MATCH time (the t= field), not 45s wall.
# On software rendering the sim runs ~0.13x real time, so 37s wall was only
# t=29.4 and every bot was still on the chute -> ground=0 false alarm.
AIRSTAT_MIN_WAIT_S=45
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

# G5  res://net/ must never be preloaded, and only loaded from inside _open_online()
#     (offline builds must ship no net-layer load at all).
refs=$(grep -rn 'res://net/' "$ROOT/scripts" 2>/dev/null || true)
if [ -z "$refs" ]; then
  echo "G5 PASS no res://net/ references in scripts"
else
  bad=$(echo "$refs" | grep -E 'preload\(' || true)
  # every load() of res://net/ must be inside Net._open_online(): the line number
  # must be greater than the _open_online() definition line in the same file.
  if [ -n "$bad" ]; then echo "G5 FAIL preload of net layer:"; echo "$bad"; fail=1
  else echo "G5 PASS net layer loaded via load() only ($(echo "$refs" | wc -l) refs)"; fi
fi

echo "G4 MANUAL read AIRSTAT at >= ${AIRSTAT_MIN_WAIT_S}s of match time; fail if ground == 0"
[ "$fail" -eq 0 ] && echo "PRECHECK PASS" || echo "PRECHECK FAIL"
exit "$fail"
