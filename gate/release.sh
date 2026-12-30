#!/bin/bash
# gate/release.sh — بيشغّل كل بوابة في gate/ ويكتب release-report.md.
#
# ٣٠-١٢ (main): النسخة القديمة كانت بتشغّل ٤ بوابات بس (assets · platforms · licenses · p0)
# وبعدها تكتب «ALL GATES PASS» — يعني كانت بتشهد على «كل البوابات» وهي مشغّلة ربعهم،
# وبـSKIP_P0=1 كانت تقدر تتخطى بوابة وتفضل تقول ALL PASS.
# القاعدة من دلوقتي:
#   ١) كل ملف في gate/*.sh و gate/*.py لازم يكون مسجّل تحت (gate / needs / warn / helper).
#      ملف مش مسجّل = BLOCKED (بوابة موجودة ومش مربوطة = أخطر من مفيش بوابة).
#   ٢) بوابة من نوع needs ومفيش مدخلها (APK أو باتش) = INCOMPLETE، مش PASS.
#   ٣) بوابة رجّعت ٢ (nomeasure) = INCOMPLETE، مش PASS.
#   ٤) «ALL GATES PASS» بتتكتب بس لما كل بوابة مسجّلة كـgate تكون اتشغلت وعدّت،
#      ومفيش needs ناقص مدخلها.
#
# exit: 0 = كل البوابات اتشغلت وعدّت · 1 = بوابة فشلت · 2 = ناقص قياس/مدخل
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/.." && pwd)"
R="$ROOT/release-report.md"
SHA=$(cd "$ROOT" && git rev-parse HEAD 2>/dev/null || echo unknown)
VER=$(grep -m1 'version/name=' "$ROOT/export_presets.cfg" 2>/dev/null | cut -d'"' -f2)
CODE=$(grep -m1 'version/code=' "$ROOT/export_presets.cfg" 2>/dev/null | cut -d= -f2)
APK="${APK_PATH:-}"; PATCH="${PATCH_PATH:-}"

# kind | file | mode | why     (mode: root=باخد ROOT · noargs=بيقرا من الشجرة لوحده · apk · patch)
REG=(
"gate|assets.sh|root|مسارات res:// + عائلات الأصول"
"gate|platforms.sh|root|برستات التصدير"
"gate|licenses.sh|root|سطر رخصة لكل عائلة"
"gate|anim_check.sh|root|١٢ كليب × ٤ شخصيات + تشغيل"
"gate|p0-landing.sh|root|ماتش كامل ٣ مرات"
"gate|survive_gate.sh|root|٣ تشغيلات تعيش"
"gate|counts.py|noargs|مفيش رقم بينزل"
"gate|asset_paths.py|noargs|مسار مصدر في نسخة مصدّرة"
"gate|exclude_check.py|noargs|الاستثناء مش بيمس موديلات"
"gate|asset_gate.py|root|جودة كل أصل"
"needs|apk_guard.sh|apk|حارس الـAPK: ٦ أرقام من الملف"
"needs|export_cover.py|apk|كل res:// جوه الـAPK"
"needs|patch_precheck.sh|patch|فحص الباتش قبل الدمج"
"warn|categories.py|noargs|وضع تحذير لحد ما كل فئة > 0 (بيعدّ فعلًا، بس مش بيمنع)"
"helper|paths.py||مساعد لـassets.sh"
"helper|glb_anims.py||قارئ GLB لـanim_check.sh"
"helper|make_packs.py||مولّد مانيفست، مش بوابة"
"helper|gate.workflow.yml.txt||ملف CI مرجعي"
)

fail=0; incomplete=0; warn=0; pass=0
declare -A SEEN=()
{
  echo "# release-report"
  echo
  echo "- commit: \`$SHA\`"
  echo "- version: \`$VER\` (code \`$CODE\`)"
  echo "- date: $(date -Iseconds)"
  echo "- files: $(cd "$ROOT" && git ls-files | wc -l)"
  echo "- glb: $(find "$ROOT/models" -name '*.glb' 2>/dev/null | wc -l)"
  echo
  echo "## gates"
} > "$R"

for row in "${REG[@]}"; do
  IFS='|' read -r kind file mode why <<< "$row"
  SEEN["$file"]=1
  path="$HERE/$file"
  [ -e "$path" ] || { echo "- $file: MISSING (مسجّل ومش موجود)" >> "$R"; fail=1; continue; }
  case "$kind" in
    helper)
      echo "- $file: HELPER — $why" >> "$R"; continue ;;
    warn)
      out=$(cd "$ROOT" && python3 "$path" 2>&1); rc=$?
      echo "- $file: WARN (rc=$rc) — $why" >> "$R"; echo "---- $file (warn, exit $rc)"; echo "$out" | tail -4
      warn=$((warn+1)); continue ;;
    needs)
      if [ "$mode" = "apk" ]; then input="$APK"; need="APK_PATH"; else input="$PATCH"; need="PATCH_PATH"; fi
      if [ -z "$input" ]; then
        echo "- $file: INCOMPLETE — محتاج \$$need · $why" >> "$R"
        echo "---- $file: SKIPPED (مفيش \$$need)"; incomplete=$((incomplete+1)); continue
      fi
      if [ "$mode" = "apk" ] && [ "$file" = "export_cover.py" ]; then
        out=$(cd "$ROOT" && python3 "$path" "$ROOT" "$input" 2>&1); rc=$?
      else
        out=$(bash "$path" "$input" "$ROOT" 2>&1); rc=$?
      fi ;;
    gate)
      if [ "$file" = "p0-landing.sh" ] && [ "${SKIP_P0:-0}" = "1" ]; then
        echo "- $file: INCOMPLETE — SKIP_P0=1 (تخطّي صريح مش PASS)" >> "$R"
        incomplete=$((incomplete+1)); continue
      fi
      case "$file" in
        *.py) out=$(cd "$ROOT" && python3 "$path" ${mode:+$( [ "$mode" = root ] && echo "$ROOT" )} 2>&1); rc=$? ;;
        *)    out=$(bash "$path" "$ROOT" 2>&1); rc=$? ;;
      esac ;;
  esac
  case "$rc" in
    0) echo "- $file: PASS — $why" >> "$R"; pass=$((pass+1)) ;;
    2) echo "- $file: NOMEASURE — $why" >> "$R"; incomplete=$((incomplete+1)) ;;
    *) echo "- $file: FAIL (rc=$rc) — $why" >> "$R"; fail=$((fail+1)) ;;
  esac
  echo "---- $file (exit $rc)"; echo "$out" | tail -6
done

# كل ملف بوابة في المجلد لازم يكون مسجّل
for f in "$HERE"/*.sh "$HERE"/*.py; do
  b="$(basename "$f")"
  [ "$b" = "release.sh" ] && continue
  [ -n "${SEEN[$b]:-}" ] || { echo "- $b: UNREGISTERED — بوابة موجودة ومش مربوطة بالـrelease" >> "$R"; echo "---- $b: UNREGISTERED"; fail=$((fail+1)); }
done

if [ "$fail" -gt 0 ]; then RESULT="BLOCKED — بوابة فشلت أو مش مربوطة"; code=1
elif [ "$incomplete" -gt 0 ]; then RESULT="INCOMPLETE — $incomplete بوابة ماتقاستش (مفيش مدخل/محرك)"; code=2
else RESULT="ALL GATES PASS — $pass بوابة اتشغلت وعدّت"; code=0; fi
{
  echo
  echo "## result"
  echo "- pass=$pass · fail=$fail · incomplete=$incomplete · warn=$warn"
  echo "- $RESULT"
} >> "$R"
echo "RELEASEGATE result=$([ $code -eq 0 ] && echo pass || { [ $code -eq 1 ] && echo blocked || echo incomplete; }) pass=$pass fail=$fail incomplete=$incomplete warn=$warn"
echo "report: $R"
exit $code
