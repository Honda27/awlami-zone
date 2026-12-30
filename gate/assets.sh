#!/bin/bash
# gate/assets.sh — every res:// file path named in scripts/ must exist, and the mandatory asset
# families must be present. Exit 0 = pass, 1 = fail.
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
fail=0
echo "== assets gate: $ROOT"
missing=$(python3 "$(dirname "$0")/paths.py" "$ROOT"); prc=$?
# ٣٠-١٢: لو المساعد نفسه وقع، «مفيش ناقص» مش نتيجة — القياس ماتمّش.
if [ "$prc" -ne 0 ]; then
  echo "FAIL: paths.py رجع $prc — القياس ماتمّش (مش معناها إن كل المسارات سليمة)"; fail=1
elif [ -n "$missing" ]; then
  echo "FAIL: code references res:// paths that do not exist:"
  echo "$missing" | head -40
  fail=1
else
  echo "ok: every res:// path named in scripts/ exists"
fi
check() { # family, path, min count, glob
  local name="$1" dir="$2" min="$3" glob="$4" n
  n=$(find "$ROOT/$dir" -name "$glob" 2>/dev/null | wc -l)
  if [ "$n" -lt "$min" ]; then echo "FAIL: $name — found $n, need >= $min ($dir/$glob)"; fail=1
  else echo "ok: $name = $n"; fi
}
check characters models/char 7 '*.glb'
check soldier    models 1 'soldier.glb'
check plane      models/plane 1 '*.glb'
check buildings  models/buildings 8 '*.glb'
check weapons    models 20 '*.glb'
check maps       models 3 '*-starter-scene.glb'
check sounds     sfx 5 '*.ogg'
check fonts      fonts 1 '*.ttf'
[ -f "$ROOT/main.tscn" ] && echo "ok: main.tscn" || { echo "FAIL: main.tscn missing"; fail=1; }
[ -f "$ROOT/project.godot" ] && echo "ok: project.godot" || { echo "FAIL: project.godot missing"; fail=1; }
echo "== assets gate: $([ $fail -eq 0 ] && echo PASS || echo FAIL)"
exit $fail
