#!/bin/bash
# import_time.sh — قياس الاستيراد لوحده: كام ثانية، وكام ملف في كل دقيقة.
# السبب: بناء الـAPK بيموت عند خطوة الاستيراد، ولازم رقم قبل أي قرار.
# بيشتغل من run.yml بـ script=tools/import_time.sh و import=false (هو بيعمل الاستيراد بنفسه).
set -uo pipefail

OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
PROJ="${ZONE_PROJ:-$PWD}"
LOG="$OUT/import.log"

SHA=$(git -C "$PROJ" rev-parse --short HEAD 2>/dev/null || echo none)
echo "IMPORT_BEGIN proj=$PROJ sha=$SHA glb=$(find "$PROJ/models" "$PROJ/assets" -name '*.glb' 2>/dev/null | wc -l) t=$(date -u +%H:%M:%S)"

T0=$(date +%s)
"$G" --headless --path "$PROJ" --import > "$LOG" 2>&1 &
PID=$!
PEAK=0
while kill -0 "$PID" 2>/dev/null; do
  sleep 60
  if ! kill -0 "$PID" 2>/dev/null; then break; fi
  EL=$(( $(date +%s) - T0 ))
  IMP=$(ls "$PROJ/.godot/imported" 2>/dev/null | wc -l)
  [ "$IMP" -gt "$PEAK" ] && PEAK=$IMP
  echo "IMPORT t=${EL}s imported_files=$IMP"
done
wait "$PID"
RC=$?
TOT=$(( $(date +%s) - T0 ))
IMP=$(ls "$PROJ/.godot/imported" 2>/dev/null | wc -l)
echo "IMPORT_END rc=$RC total_s=$TOT imported_files=$IMP peak=$PEAK"
echo "--- last 8 lines of the import log ---"
tail -8 "$LOG" 2>/dev/null
