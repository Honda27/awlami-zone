#!/bin/bash
# alive.sh — اختبار واحد: هل الرن بيكمّل ٢٠ دقيقة بلا شغل؟
# مفيش استيراد، مفيش جودت، مفيش ذاكرة. sleep وطباعة كل دقيقة.
set -uo pipefail
OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
T0=$(date +%s)
echo "ALIVE begin t=$(date -u +%H:%M:%S) sleep_s=${SLEEP_S:-1200}"
for i in $(seq 1 $(( ${SLEEP_S:-1200} / 60 ))); do
  sleep 60
  echo "ALIVE t=$(( $(date +%s) - T0 ))s disk_avail_mb=$(df -m / | awk 'NR==2{print $4}') mem_avail_mb=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 0)"
done
echo "ALIVE_END survived_s=$(( $(date +%s) - T0 )) verdict=completed"
