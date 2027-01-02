#!/bin/bash
# بناء زون: بوابة مسارات الأصول -> استيراد -> تصدير. أي فشل في البوابة = مفيش بناء.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G=${GODOT_BIN:-/workspace/godot472/Godot_v4.7.2-stable_linux.x86_64}
OUT=${1:-/tmp/zone-build.apk}
cd "$ROOT" || exit 1

echo "== 0) الشجرة لازم تكون نضيفة"
if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
  echo "FAIL: git status مش فاضية — ادفع أو ارجع التغييرات قبل البناء"; git status --porcelain | head -10; exit 1
fi

echo "== 1) بوابة مسارات الأصول"
python3 tools/check_asset_paths.py --root . || { echo "FAIL: فيه مسار أصل ناقص — مفيش بناء"; exit 1; }

echo "== 2) استيراد"
$G --headless --path . --import > /tmp/zone-import.log 2>&1
echo "   scn=$(find .godot/imported -name '*.scn' 2>/dev/null | wc -l)"

echo "== 3) تصدير"
$G --headless --path . --export-release "Android" "$OUT" < /dev/null > /tmp/zone-export.log 2>&1
ls -l "$OUT" || { echo "FAIL: مفيش APK"; exit 1; }
echo "== 4) عدّ الأصول جوّه الـAPK (مش على الشجرة)"
echo "   scn_inside=$(unzip -l "$OUT" | grep -c '\.scn$')"
sha256sum "$OUT"
echo BUILD_OK
