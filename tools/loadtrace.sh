#!/bin/bash
# loadtrace.sh — قايمة كل مسار أصل اللعبة بتحاول تحمّله وهي شغالة.
#
# الطريقة: جودت بـ--verbose بيطبع سطر لكل مورد بيحمّله (Loading resource: res://...).
# ده قياس من التشغيل نفسه، مش استنتاج من الشجرة ومش grep على الكود.
#
# المخرجات في $OUT_DIR:
#   verbose.log     اللوج الكامل
#   loadtrace.txt   المسارات الفريدة مرتّبة
#   loadtrace_counts.txt  كم مرة اتحمّل كل مسار
set -uo pipefail

OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
PROJ="${ZONE_PROJ:-$PWD}"
RUN_S="${RUN_S:-900}"
VLOG="$OUT/verbose.log"

SHA=$(git -C "$PROJ" rev-parse --short HEAD 2>/dev/null || echo none)
echo "LOADTRACE begin sha=$SHA run_s=$RUN_S t=$(date -u +%H:%M:%S)"

T0=$(date +%s)
timeout "$RUN_S" "$G" --headless --path "$PROJ" --verbose -- --mode=solo --seed=12345 > "$VLOG" 2>&1
RC=$?
TOT=$(( $(date +%s) - T0 ))
echo "LOADTRACE_END rc=$RC total_s=$TOT verbose_bytes=$(stat -c%s "$VLOG" 2>/dev/null || echo 0)"

# كل مسار res:// ظهر في اللوج — من سطور التحميل وغيرها
grep -aoE 'res://[A-Za-z0-9_./@%+-]+' "$VLOG" 2>/dev/null | sort | uniq -c | sort -rn > "$OUT/loadtrace_counts.txt"
awk '{print $2}' "$OUT/loadtrace_counts.txt" | sort -u > "$OUT/loadtrace.txt"

N=$(wc -l < "$OUT/loadtrace.txt")
echo "LOADTRACE unique_paths=$N"
echo "--- more than 1 occurrence: ---"
awk '$1 > 1 {print $1, $2}' "$OUT/loadtrace_counts.txt" | head -15
echo "--- by top folder ---"
sed 's|^res://||' "$OUT/loadtrace.txt" | cut -d/ -f1 | sort | uniq -c | sort -rn | head -20
echo "--- first 20 paths ---"
head -20 "$OUT/loadtrace.txt"

# هل اللعبة وصلت للأرض فعلًا؟ القايمة دي مالهاش معنى لو التشغيل وقع قبل كده.
echo "--- stage markers ---"
grep -aoE '(MATCH start|PLANE_EXIT at_x=[0-9.]+|air=ground)' "$VLOG" 2>/dev/null | sort -u | head -5
