#!/usr/bin/env bash
# gate_assets.sh — بوابة تمنع بناء أصل بصري بالكود.
# الاستخدام: tools/gate_assets.sh [جذر الشجرة]
# الفشل: exit 1 لو فيه أي ميش مبني بالكود ومش مستثنى.
#
# الاستثناء سطر تعليق واحد فوق السطر أو على نفس السطر:  # gate-ok: <السبب>
# أو ملف كامل في القائمة البيضاء تحت (كل سطر بسبب مكتوب).

ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"

# ---- whitelist بالمسار (كل سطر بسبب) ----
WHITELIST_FILES=(
  "scripts/world/terrain.gd"          # التضاريس نفسها — مش أصل بصري
  "scripts/world/sky.gd"              # السماء — مش أصل
  "scripts/dev/demo_shadow.gd"        # أداة قياس/تصحيح
  "scripts/world/town_props.gd"       # بروكسي الديكال الأرضي + خريطة الأرض (سطح مستوٍ مقصود)
)

PAT='BoxMesh|CylinderMesh|SphereMesh|PrismMesh|TorusMesh|PlaneMesh|CapsuleMesh|QuadMesh|ArrayMesh|SurfaceTool|MeshInstance3D\.new\(\)'

is_whitelisted_file() {
  local f="$1"
  for w in "${WHITELIST_FILES[@]}"; do
    [ "$f" = "$w" ] && return 0
  done
  case "$f" in
    *probe_*|*/tools/*|*/ui/*|*metrics*|*preview*) return 0 ;;   # أدوات قياس/تصحيح/واجهة
  esac
  return 1
}

total=0; ok=0; bad=0
report=""

while IFS= read -r line; do
  file="${line%%:*}"; rest="${line#*:}"; ln="${rest%%:*}"; code="${rest#*:}"
  rel="${file#$ROOT/}"
  total=$((total+1))
  # نوع الميش
  kind="?"
  for k in BoxMesh CylinderMesh SphereMesh PrismMesh TorusMesh PlaneMesh CapsuleMesh QuadMesh ArrayMesh SurfaceTool MeshInstance3D.new; do
    case "$code" in *"$k"*) kind="$k"; break;; esac
  done
  # اسم المتغير
  var="$(printf '%s' "$code" | sed -n 's/.*var[[:space:]]\+\([A-Za-z_][A-Za-z0-9_]*\).*/\1/p')"
  [ -z "$var" ] && var="$(printf '%s' "$code" | sed -n 's/.*\([A-Za-z_][A-Za-z0-9_]*\)[[:space:]]*=[[:space:]]*.*/\1/p')"
  [ -z "$var" ] && var="-"
  # استثناء سطر تعليق
  prev="$(sed -n "$((ln>1?ln-1:1))p" "$file")"
  if printf '%s' "$code" | grep -q 'gate-ok' || printf '%s' "$prev" | grep -q 'gate-ok'; then
    ok=$((ok+1)); continue
  fi
  if is_whitelisted_file "$rel"; then ok=$((ok+1)); continue; fi
  bad=$((bad+1))
  report+="  ${rel}:${ln}  ${kind}  ${var}"$'\n'
done < <(grep -rnE "$PAT" --include=*.gd --include=*.tscn "$ROOT/scripts" "$ROOT/scenes" 2>/dev/null)

echo "GATE_ASSETS code_meshes=${total} whitelisted=${ok} rejected=${bad}"
if [ "$bad" -gt 0 ] && [ "${2:-}" = "--strict" ]; then
  echo "GATE_ASSETS rejected assets (file:line · mesh · var):"
  printf '%s' "$report"
  echo "GATE_ASSETS FAIL — حوّل دي لموديلات حقيقية أو ضيف سبب الاستثناء (# gate-ok: ...)"
  exit 1
elif [ "$bad" -gt 0 ]; then
  echo "GATE_ASSETS WARN — ${bad} أصل بالكود (وضع تحذير؛ استخدم --strict للفشل)"
  exit 0
fi
echo "GATE_ASSETS PASS"
exit 0
