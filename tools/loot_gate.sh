#!/bin/bash
# loot_gate.sh — بوابة الغنائم، مرحلتين على مشروع Godot حقيقي.
#   ١) الجدول: data/loot/loot_table.json — تحقق + ١٠٠ ألف لفة ومقارنة النسب بالمستهدف.
#   ٢) الماتش: اللعبة نفسها بـ --lootgate — نقاط ظهور حقيقية، اللاعب بيلاقي غنائم،
#      بيفتح صناديق، وكل رقم مطبوع.
# البوابة بتفشل لو أي مرحلة رجعت بكود غير صفر أو لو أي سطر أرقام ناقص.
# usage: tools/loot_gate.sh [--quick]   (quick = ماتش بس، بدون إعادة الجدول)
set -uo pipefail
G="${G:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
PROJ="${ZONE_PROJ:-$(cd "$(dirname "$0")/.." && pwd)}"
OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
LOG="$OUT/loot_gate.log"
: > "$LOG"
say() { echo "$@" | tee -a "$LOG"; }

if [ ! -x "$G" ]; then say "LOOT_GATE FAIL godot_missing $G"; exit 3; fi
say "LOOT_GATE start proj=$PROJ godot=$("$G" --version 2>/dev/null | head -1)"

rc1=0
if [ "${1:-}" != "--quick" ]; then
  say "== stage 1: table + rates"
  set +e
  "$G" --headless --path "$PROJ" --script tools/loot_gate.gd 2>&1 \
    | grep -aE 'LOOTGATE|LOOT_TABLE|SCRIPT ERROR|Parse Error' | tee -a "$LOG"
  rc1=${PIPESTATUS[0]}
  set -e
  say "LOOT_GATE stage1 rc=$rc1"
fi

say "== stage 2: full match (--lootgate)"
set +e
if command -v xvfb-run >/dev/null 2>&1; then
  xvfb-run -a "$G" --path "$PROJ" --resolution 960x540 -- --lootgate 2>&1 \
    | grep -aE 'LOOTGATE|LOOT_TABLE|LOOT_QUEUE|LOOT_DONE|CHEST_OPEN|BAG_REJECT|SUPPLY_DROP|SCRIPT ERROR|Parse Error' | tee -a "$LOG"
else
  "$G" --headless --path "$PROJ" -- --lootgate 2>&1 \
    | grep -aE 'LOOTGATE|LOOT_TABLE|LOOT_QUEUE|LOOT_DONE|CHEST_OPEN|BAG_REJECT|SUPPLY_DROP|SCRIPT ERROR|Parse Error' | tee -a "$LOG"
fi
rc2=${PIPESTATUS[0]}
set -e
say "LOOT_GATE stage2 rc=$rc2"

ok=1
grep -aq 'LOOTGATE_OK 1' "$LOG" || ok=0
grep -aq 'LOOTGATE_MATCH_OK 1' "$LOG" || ok=0
[ "$rc1" = "0" ] || ok=0
[ "$rc2" = "0" ] || ok=0
say "LOOT_GATE ok=$ok rc1=$rc1 rc2=$rc2 log=$LOG"
[ "$ok" = "1" ] || exit 1
