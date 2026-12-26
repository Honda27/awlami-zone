#!/bin/bash
# gate/anim_check.sh — يتأكد إن الشخصية عندها أنميشن بيتشغّل فعلًا وقت اللعب.
# يشغّل اللعبة headless، ويعدّ أسطر HUMAN_STATE وأسماء الكليبات اللي اشتغلت.
# pass: >=1 سطر HUMAN_STATE و>=2 كليب مختلف. fail غير كده.
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
GODOT="${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
SECS="${ANIM_SECS:-90}"
OUT="${ANIM_OUT:-/tmp/anim-check}"; mkdir -p "$OUT"
LOG="$OUT/run.log"
[ -x "$GODOT" ] || { echo "FAIL: godot not found at $GODOT"; exit 1; }

timeout "$SECS" "$GODOT" --headless --path "$ROOT" >"$LOG" 2>&1
rc=$?

states=$(grep -ac 'HUMAN_STATE' "$LOG" || true)
nulls=$(grep -ac 'HUMAN_ANIM null' "$LOG" || true)
crash=$(grep -acE 'SCRIPT ERROR|Stack overflow' "$LOG" || true)
# أسماء الكليبات اللي ظهرت في أسطر HUMAN_STATE (cur=<name>)
clips=$(grep -a 'HUMAN_STATE' "$LOG" | grep -oE 'cur=[A-Za-z0-9_]+' | sort -u | wc -l)
list=$(grep -a 'HUMAN_STATE' "$LOG" | grep -oE 'cur=[A-Za-z0-9_]+' | sort -u | tr '\n' ' ')

echo "anim_check: exit=$rc · HUMAN_STATE=$states · distinct_clips=$clips · HUMAN_ANIM_null=$nulls · errors=$crash"
[ -n "$list" ] && echo "clips: $list"

fail=0
[ "$states" -lt 1 ] && { echo "FAIL: مفيش أي HUMAN_STATE في اللوج — الأنميشن مش موصول"; fail=1; }
[ "$clips" -lt 2 ] && { echo "FAIL: أقل من كليبين مختلفين ($clips) — الشخصية واقفة على كليب واحد"; fail=1; }
[ "$crash" -gt 0 ] && { echo "FAIL: كراش/خطأ سكربت في التشغيل"; grep -aE 'SCRIPT ERROR|Stack overflow' "$LOG" | head -5; fail=1; }
echo "== anim gate: $([ $fail -eq 0 ] && echo PASS || echo FAIL) · log=$LOG"
exit $fail
