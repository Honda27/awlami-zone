#!/bin/bash
# perf_solo.sh — يشغّل اللعبة headless بماتش solo وبيقيس بناء العالم.
# الاستخدام على الرانر:  tools/perf_solo.sh  (بيرجع سطر PERF_WALL + سطور PERF/ZONE/WORLD)
# المخرجات: زمن بناء العالم · أول فريم · عدد العقد · الميموري · الـtick
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$(pwd)}
LIMIT=${PERF_LIMIT:-420}
LOG=${PERF_LOG:-/tmp/perf_solo.log}
mkdir -p /tmp/run-out
# ٢٩-١٢: بوابة صحة القياس — أي رقم على شجرة مش مستوردة مرفوض.
OGG=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c oggvorbisstr || true)
SCN=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c '\.scn$' || true)
echo "IMPORT_CHECK oggvorbisstr=$OGG scenes=$SCN"
if [ "${OGG:-0}" -eq 0 ] || [ "${SCN:-0}" -eq 0 ]; then
  echo "IMPORT_CHECK FAIL: الشجرة مش مستوردة (oggvorbisstr=$OGG scenes=$SCN) — مفيش قياس على شجرة مكسورة"
  exit 1
fi
echo "PERF_BIN $G"
echo "PERF_PROJ $PROJ"
echo "PERF_HEAD $(cd "$PROJ" && git rev-parse --short HEAD 2>/dev/null || echo unknown)"
T0=$(date +%s)
timeout "$LIMIT" "$G" --headless --path "$PROJ" -- --mode=solo --perf 2>&1 | tee "$LOG" | tail -5
RC=$?
T1=$(date +%s)
echo "PERF_WALL seconds=$((T1-T0)) limit=$LIMIT rc=$RC timed_out=$([ $RC -eq 124 ] && echo true || echo false)"
echo "IMPORTED_OGG n=$(ls "$PROJ/.godot/imported" 2>/dev/null | grep -c oggvorbisstr || echo 0)"
echo "SOURCE_OGG n=$(find "$PROJ/sfx" -name '*.ogg' 2>/dev/null | wc -l)"
echo "IMPORT_STALE n=$(find "$PROJ/.godot/imported" -name '*.oggvorbisstr' -newer "$PROJ/sfx" 2>/dev/null | wc -l)"
echo "PERF_LINES $(grep -ac 'PERF ' "$LOG" || true)"
grep -aE 'PERF |WORLD_BUILD|WORLD |ZONE_CFG|PLAYER |tick=|MEM|mem_mb|nodes=' "$LOG" | tail -25
# ٢٩-١٢: خط زمني لعدد العقد — بيورّي البناء واقف فين بالظبط مش بس إنه ما خلصش.
echo "== NODES_TIMELINE (first time each node count appears) =="
awk '/PERF /{ if (match($0,/nodes=[0-9]+/)) { n=substr($0,RSTART+6,RLENGTH-6); if (!(n in seen)) { seen[n]=1; printf "NODES t_line=%d nodes=%s\n", NR, n } } }' "$LOG" | tail -25
echo "NODES_FINAL $(grep -ao 'nodes=[0-9]*' "$LOG" | tail -1)"
echo "BUILD_STALLED_AT $(grep -ao 'nodes=[0-9]*' "$LOG" | tail -1) after $(grep -ac 'PERF ' "$LOG") perf lines"
