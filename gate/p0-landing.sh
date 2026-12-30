#!/bin/bash
# gate/p0-landing.sh — P0: plane -> jump -> landing -> control returns. Runs the match 3 times.
# Pass requires, in every run: "MATCH start" logged, "ALIVE" logged after it, and zero SCRIPT ERROR
# or stack-overflow lines. Any crash fails the gate.
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
GODOT="${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
RUNS="${P0_RUNS:-3}"; SECS="${P0_SECS:-90}"
OUT="${P0_OUT:-/tmp/p0-logs}"; mkdir -p "$OUT"
# ٣٠-١٢: محرك مش موجود = ماتقاستش (exit 2) — مش فشل كود ومش PASS.
[ -x "$GODOT" ] || { echo "NOMEASURE: godot binary not found at $GODOT"; exit 2; }
fail=0
for i in $(seq 1 "$RUNS"); do
  LOG="$OUT/p0-run$i.log"
  timeout "$SECS" "$GODOT" --headless --path "$ROOT" >"$LOG" 2>&1
  crash=$(grep -acE 'SCRIPT ERROR|Stack overflow|Program crashed|Segmentation' "$LOG" || true)
  match=$(grep -ac 'MATCH start' "$LOG" || true)
  alive=$(grep -ac 'ALIVE' "$LOG" || true)
  echo "run $i: match=$match alive=$alive errors=$crash"
  if [ "$crash" -gt 0 ] || [ "$match" -eq 0 ] || [ "$alive" -eq 0 ]; then
    echo "FAIL: run $i (see $LOG)"; grep -aE 'SCRIPT ERROR|Stack overflow' "$LOG" | head -5
    fail=1
  fi
done
echo "== p0 gate: $([ $fail -eq 0 ] && echo PASS || echo FAIL)"
exit $fail
