#!/bin/bash
# gate/anim_check.sh — بوابة الأنميشن: بتعدّ اللي اسمها عليه، وبتفشل لو الرقم مش مطابق.
#
# ٣٠-١٢ (main): البوابة القديمة كانت بتعدّي بـ«>=1 سطر HUMAN_STATE و>=2 كليب مختلف»،
# والإدّعاء إن الروستر ١٢ كليب × ٤ شخصيات. يعني كانت بتشهد على حاجة مش بتقيسها.
# من دلوقتي طبقتين، والاتنين لازم يتقاسوا:
#
#   الطبقة ١ — ثابتة (مفيش محرك): كل شخصية في data/roster.json ملفها موجود، وفيه
#     clips_expected أنيميشن بالظبط، ونفس مجموعة الكليبات في كل الشخصيات، والعظام > 0.
#   الطبقة ٢ — تشغيل (محتاجة Godot): اللعبة بتشغّل أنميشن فعلًا — HUMAN_STATE >= 1،
#     صفر HUMAN_ANIM null، وعدد الكليبات المختلفة اللي ظهرت >= min_runtime_clips.
#
# النتيجة سطر واحد:
#   ANIMGATE RESULT pass|fail|nomeasure static=… runtime=… chars=… clips=… joints=… runtime_clips=… log=…
# pass = الطبقتين اتقاسوا وطابقوا. لو المحرك مش موجود: nomeasure (exit 2) — مش pass.
#
# الاستخدام:
#   bash gate/anim_check.sh [ROOT] [--static-only]
#   GODOT_BIN=/path/to/godot ANIM_SECS=90 bash gate/anim_check.sh
# exit: 0 = pass · 1 = fail · 2 = nomeasure
set -u
ROOT="$(cd "${1:-$(cd "$(dirname "$0")/.." && pwd)}" && pwd)"
[ "${2:-}" = "--static-only" ] && STATIC_ONLY=1 || STATIC_ONLY=0
GODOT="${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
SECS="${ANIM_SECS:-90}"
OUT="${ANIM_OUT:-/tmp/anim-check}"; mkdir -p "$OUT"
LOG="$OUT/run.log"
ROSTER="$ROOT/data/roster.json"

fail=0
say_fail() { echo "FAIL: $*"; fail=1; }

# ---------- الطبقة ١: قياس الأصول نفسها ----------
[ -f "$ROSTER" ] || { echo "ANIMGATE RESULT fail static=no-roster runtime=skip"; echo "FAIL: مفيش data/roster.json — مفيش عقد تقيسه"; exit 1; }

read -r EXP_CHARS EXP_CLIPS MIN_RT < <(python3 - "$ROSTER" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
print(d.get("characters_expected", 0), d.get("clips_expected", 0), d.get("min_runtime_clips", 1))
PY
)

[ "$EXP_CHARS" -gt 0 ] && [ "$EXP_CLIPS" -gt 0 ] || {
  echo "ANIMGATE RESULT fail static=no-contract runtime=skip"
  echo "FAIL: العقد ناقص في data/roster.json — characters_expected=$EXP_CHARS clips_expected=$EXP_CLIPS"
  exit 1
}

mapfile -t CHAR_FILES < <(python3 - "$ROSTER" "$ROOT" <<'PY'
import json, os, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
root = sys.argv[2]
for c in d.get("characters", []):
    p = str(c.get("path", "")).replace("res://", "")
    print(os.path.join(root, p))
PY
)

GOT_CHARS=${#CHAR_FILES[@]}
[ "$GOT_CHARS" -eq "$EXP_CHARS" ] || say_fail "عدد الشخصيات في العقد $GOT_CHARS مش $EXP_CHARS"

MISSING=0
for f in "${CHAR_FILES[@]}"; do
  [ -f "$f" ] || { say_fail "ملف شخصية مش موجود: ${f#$ROOT/}"; MISSING=1; }
done

GLB_JSON_FILE="$OUT/glb.json"; : > "$GLB_JSON_FILE"
if [ "$MISSING" -eq 0 ]; then
  python3 "$ROOT/gate/glb_anims.py" --json "${CHAR_FILES[@]}" > "$GLB_JSON_FILE" || say_fail "قراية GLB فشلت (ملف تالف)"
  python3 - "$EXP_CLIPS" "$EXP_CHARS" "$GLB_JSON_FILE" <<'PY'
import json, sys
exp_clips, exp_chars = int(sys.argv[1]), int(sys.argv[2])
rows = json.load(open(sys.argv[3], encoding="utf-8"))
bad = 0
sets = {}
for r in rows:
    if "error" in r:
        print("FAIL: %s — %s" % (r["name"], r["error"])); bad = 1; continue
    sets[r["name"]] = tuple(sorted(r["clips"]))
    print("ANIM %-28s anims=%-3d joints=%-3d %s" % (r["name"], r["anims"], r["joints"], ",".join(r["clips"])))
    if r["anims"] != exp_clips:
        print("FAIL: %s فيها %d أنيميشن، والعقد %d" % (r["name"], r["anims"], exp_clips)); bad = 1
    if r["joints"] <= 0:
        print("FAIL: %s مفيهاش عظام (skins=0) — مش هيقدر يتحرك" % r["name"]); bad = 1
if len(sets) != exp_chars:
    print("FAIL: قريت %d شخصية، والعقد %d" % (len(sets), exp_chars)); bad = 1
if len(set(sets.values())) > 1:
    print("FAIL: مجموعة الكليبات مختلفة بين الشخصيات — مش نفس الروستر"); bad = 1
sys.exit(bad)
PY
  [ $? -ne 0 ] && fail=1
fi

STATIC=$([ "$fail" -eq 0 ] && echo ok || echo bad)

# ---------- الطبقة ٢: تشغيل حقيقي ----------
RUNTIME="skip"; RT_CLIPS=0
if [ "$fail" -eq 0 ] && [ "$STATIC_ONLY" -eq 0 ]; then
  if [ ! -x "$GODOT" ]; then
    RUNTIME="nomeasure"
    echo "NOMEASURE: مفيش محرك على $GODOT — الطبقة التشغيلية ماتقاستش"
  else
    timeout "$SECS" "$GODOT" --headless --path "$ROOT" >"$LOG" 2>&1
    rc=$?
    states=$(grep -ac 'HUMAN_STATE' "$LOG" || true)
    nulls=$(grep -ac 'HUMAN_ANIM null' "$LOG" || true)
    crash=$(grep -acE 'SCRIPT ERROR|Stack overflow' "$LOG" || true)
    RT_CLIPS=$(grep -a 'HUMAN_STATE' "$LOG" | grep -oE 'cur=[A-Za-z0-9_]+' | sort -u | wc -l)
    rt_list=$(grep -a 'HUMAN_STATE' "$LOG" | grep -oE 'cur=[A-Za-z0-9_]+' | sort -u | tr '\n' ' ')
    echo "runtime: exit=$rc HUMAN_STATE=$states runtime_clips=$RT_CLIPS null=$nulls errors=$crash"
    [ -n "${rt_list:-}" ] && echo "runtime clips: $rt_list"
    [ "$states" -lt 1 ] && { say_fail "مفيش HUMAN_STATE في اللوج — الأنميشن مش موصول"; }
    [ "$nulls" -gt 0 ] && { say_fail "HUMAN_ANIM null ظهر $nulls مرة"; }
    [ "$crash" -gt 0 ] && { say_fail "خطأ سكربت في التشغيل"; grep -aE 'SCRIPT ERROR|Stack overflow' "$LOG" | head -5; }
    [ "$RT_CLIPS" -lt "$MIN_RT" ] && { say_fail "كليبات ظهرت $RT_CLIPS وأقل مطلوب $MIN_RT"; }
    RUNTIME=$([ "$fail" -eq 0 ] && echo ok || echo bad)
  fi
elif [ "$STATIC_ONLY" -eq 1 ]; then
  RUNTIME="static-only"
fi

if [ "$fail" -ne 0 ]; then
  RESULT=fail
elif [ "$RUNTIME" = "nomeasure" ]; then
  RESULT=nomeasure
else
  RESULT=pass
fi

JOINTS=$(python3 -c 'import json,sys
try:
    r=json.load(open(sys.argv[1],encoding="utf-8"))
    print(r[0].get("joints",0) if r else 0)
except Exception:
    print(0)' "$GLB_JSON_FILE" 2>/dev/null || echo 0)
echo "ANIMGATE RESULT $RESULT static=$STATIC runtime=$RUNTIME chars=$GOT_CHARS clips=$EXP_CLIPS joints=$JOINTS runtime_clips=$RT_CLIPS log=$LOG"
case "$RESULT" in
  pass) exit 0 ;;
  fail) exit 1 ;;
  *) exit 2 ;;
esac
