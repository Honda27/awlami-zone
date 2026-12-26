#!/bin/bash
# survive_gate.sh — بوابة العيشة: ٣ تشغيلات، كلهم لازم يعيشوا MIN_SEC ثانية بدون كراش.
# تشغيل واحد ناجح مش دليل. البوابة ترجع FAIL لو أي تشغيل وقع، وبكده تمنع النشر.
#
# usage:  gate/survive_gate.sh [proj] [runs] [min_sec]
# env:    SURVIVE_GATE_RUN_CMD  أمر بديل للتشغيل (بيتنفذ بـbash -c، واللوج بيتحوّل لملف)
#         GODOT                مسار باينري المحرك (افتراضي: /workspace/godot44/...)
#         BUILD_BUDGET         أقصى ثواني للبناء+اللعب في التشغيل الواحد (افتراضي 420)
#         OUT_DIR              مكان اللوجات (افتراضي /tmp/survive-gate)
# exit:   0 = pass 3/3 · 1 = fail · 2 = خطأ إعداد
set -u
PROJ="${1:-${ZONE_PROJ:-/tmp/z220c}}"
RUNS="${2:-3}"
MIN_SEC="${3:-60}"
G="${GODOT:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
BUDGET="${BUILD_BUDGET:-420}"
OUT="${OUT_DIR:-/tmp/survive-gate}"
mkdir -p "$OUT" || exit 2

[ -d "$PROJ" ] || { echo "SURVIVE_GATE FAIL reason=no_project proj=$PROJ"; exit 2; }
[ "$RUNS" -ge 1 ] 2>/dev/null || { echo "SURVIVE_GATE FAIL reason=bad_runs runs=$RUNS"; exit 2; }

pass=0
best=0
fail_reason=""
for i in $(seq 1 "$RUNS"); do
  MAP=$(( (i - 1) % 3 ))
  LOG="$OUT/run$i-map$MAP.log"
  if [ -n "${SURVIVE_GATE_RUN_CMD:-}" ]; then
    timeout "$BUDGET" bash -c "$SURVIVE_GATE_RUN_CMD" >"$LOG" 2>&1
  else
    timeout "$BUDGET" xvfb-run -a "$G" --path "$PROJ" -- --map="$MAP" --mapshot --gatefire >"$LOG" 2>&1
  fi
  rc=$?

  sec=$(grep -ao 'SURVIVE sec=[0-9]*' "$LOG" | sed 's/.*=//' | sort -n | tail -1)
  [ -n "$sec" ] || sec=0
  crash=""
  grep -aqE 'Program crashed|signal 11|Segmentation fault|CRASH' "$LOG" && crash="yes"
  # النار إلزامية: الكراش مابيظهرش بالحركة لوحدها — لازم سطر GATEFIRE في اللوج
  if [ "${SURVIVE_GATE_REQUIRE_FIRE:-1}" = "1" ]; then
    grep -aq 'GATEFIRE n=' "$LOG" || crash="${crash:+$crash,}no_fire"
  fi
  # بوابة النشر: NOT_IN_TREE count=0 مطلوب (٤٩٢ خطأ !is_inside_tree = ٤٩٢ عيب)
  nit="skip"
  if [ "${SURVIVE_GATE_REQUIRE_NOT_IN_TREE:-1}" = "1" ]; then
    nit=$(grep -ao 'NOT_IN_TREE count=[0-9]*' "$LOG" | sed 's/.*=//' | sort -n | tail -1)
    [ -n "$nit" ] || nit="missing"
    if [ "$nit" != "0" ]; then crash="${crash:+$crash,}not_in_tree_$nit"; fi
  fi
  # ١٢٤ = timeout قتل العملية: مش كراش بذاته، لكن لو مفيش SURVIVE كفاية يبقى فشل برضه
  if [ -z "$crash" ] && [ "$sec" -ge "$MIN_SEC" ]; then
    pass=$((pass + 1))
    echo "SURVIVE_GATE run=$i map=$MAP sec=$sec crash=0 rc=$rc OK"
  else
    [ -z "$fail_reason" ] && fail_reason="run${i}_sec${sec}${crash:+_crash}${rc:+_rc$rc}"
    echo "SURVIVE_GATE run=$i map=$MAP sec=$sec crash=${crash:-0} rc=$rc FAIL log=$LOG"
  fi
  [ "$sec" -gt "$best" ] && best="$sec"
done

if [ "$pass" -eq "$RUNS" ]; then
  echo "SURVIVE_GATE pass=$pass/$RUNS min_sec=$MIN_SEC best_sec=$best logs=$OUT"
  exit 0
fi
echo "SURVIVE_GATE FAIL pass=$pass/$RUNS min_sec=$MIN_SEC best_sec=$best why=$fail_reason logs=$OUT"
exit 1
