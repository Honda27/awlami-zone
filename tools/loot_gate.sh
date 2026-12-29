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
# ٢٩-١٢: هيدلس الأول — أسرع بكتير من xvfb (بناء العالم بالرندر البرمجي بياخد ١٠+ دقيقة).
# سقف زمن صريح عشان أي تعليق يبان كرقم، مش job بيفضل شغال لحد ما الـ60 دقيقة تخلص.
MATCH_TIMEOUT="${MATCH_TIMEOUT:-900}"
set +e
t0=$(date +%s)
timeout "$MATCH_TIMEOUT" "$G" --headless --path "$PROJ" -- --lootgate 2>&1 \
  | grep -aE 'LOOTGATE|LOOT_TABLE|LOOT_QUEUE|LOOT_DONE|CHEST_OPEN|BAG_REJECT|SUPPLY_DROP|SCRIPT ERROR|Parse Error' | tee -a "$LOG"
rc2=${PIPESTATUS[0]}
if [ "$rc2" = "124" ]; then say "LOOT_GATE stage2 timeout=${MATCH_TIMEOUT}s"; fi
if [ "$rc2" != "0" ] && command -v xvfb-run >/dev/null 2>&1; then
  say "LOOT_GATE stage2 headless_rc=$rc2 — retry with xvfb"
  timeout "$MATCH_TIMEOUT" xvfb-run -a "$G" --path "$PROJ" --resolution 960x540 -- --lootgate 2>&1 \
    | grep -aE 'LOOTGATE|LOOT_TABLE|LOOT_QUEUE|LOOT_DONE|CHEST_OPEN|BAG_REJECT|SUPPLY_DROP|SCRIPT ERROR|Parse Error' | tee -a "$LOG"
  rc2=${PIPESTATUS[0]}
fi
set -e
say "LOOT_GATE stage2 rc=$rc2 wall_s=$(( $(date +%s) - t0 ))"

ok=1
# ٣٠-١٢: سقف الكثافة — ١٢٠٠ فرش + ٦٠٠ صندوق = ١٨٠٠ عقدة لوت في الماتش كحد أقصى.
LOWN=$(grep -aoE 'LOOTGATE_SPAWN .*' "$LOG" | tail -1 | grep -oE 'loot_now=[0-9]+' | cut -d= -f2)
if [ -n "${LOWN:-}" ]; then
  say "LOOT_GATE density loot_now=$LOWN cap=1800"
  [ "$LOWN" -le 1800 ] || { ok=0; say "LOOT_GATE density_fail loot_now=$LOWN > 1800"; }
else
  ok=0
  say "LOOT_GATE density_fail loot_now_missing"
fi
grep -aq 'LOOTGATE_OK 1' "$LOG" || ok=0
grep -aq 'LOOTGATE_MATCH_OK 1' "$LOG" || ok=0
[ "$rc1" = "0" ] || ok=0
[ "$rc2" = "0" ] || ok=0
say "LOOT_GATE ok=$ok rc1=$rc1 rc2=$rc2 log=$LOG"
[ "$ok" = "1" ] || exit 1
