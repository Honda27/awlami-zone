#!/bin/bash
# tools/fetch_pack.sh — ينزّل حزمة موديلات على الرَنر ويحوّل أي FBX/OBJ لـglb.
# usage: bash tools/fetch_pack.sh <zip_url> <out_dir> [name]
#   zip_url : لينك مباشر لملف zip (Drive المباشر أو opengameart أو GitHub release)
#   out_dir : مسار الوجهة داخل المشروع، مثال models/monsters/quaternius
# بيطبع: PACK downloaded=… glb=… converted=… failed=… size=…
set -uo pipefail
URL="${1:?usage: fetch_pack.sh <zip_url> <out_dir> [name]}"
OUT="${2:?usage: fetch_pack.sh <zip_url> <out_dir> [name]}"
NAME="${3:-pack}"
TMP=/tmp/pack_$NAME
BIN=/tmp/fbx2gltf
mkdir -p "$OUT" "$TMP"
echo "== download $NAME"
curl -fsSL -o "$TMP/pack.zip" "$URL" || { echo "PACK FAIL download $NAME"; exit 1; }
echo "PACK downloaded=$NAME bytes=$(stat -c%s "$TMP/pack.zip")"
unzip -q -o "$TMP/pack.zip" -d "$TMP/x" || { echo "PACK FAIL unzip $NAME"; exit 1; }
n_fbx=$(find "$TMP/x" -iname '*.fbx' | wc -l)
n_glb=$(find "$TMP/x" -iname '*.glb' | wc -l)
n_obj=$(find "$TMP/x" -iname '*.obj' | wc -l)
echo "PACK contents fbx=$n_fbx glb=$n_glb obj=$n_obj"
# glb جاهز: انسخه زي ما هو
find "$TMP/x" -iname '*.glb' -exec cp {} "$OUT/" \; 2>/dev/null || true
# fbX: حوّله بـFBX2glTF
if [ "$n_fbx" -gt 0 ]; then
  if [ ! -x "$BIN" ]; then
    curl -fsSL -o "$BIN" https://github.com/facebookincubator/FBX2glTF/releases/download/v0.9.7/FBX2glTF-linux-x64 || { echo "PACK FAIL fbx2gltf"; exit 1; }
    chmod +x "$BIN"
  fi
  conv=0; fail=0
  while IFS= read -r f; do
    b=$(basename "$f" .fbx)
    if "$BIN" --binary --input "$f" --output "$OUT/$b" >/tmp/conv_$NAME.log 2>&1 && [ -f "$OUT/$b.glb" ]; then
      conv=$((conv+1))
    else
      fail=$((fail+1)); echo "PACK CONVFAIL $b: $(tail -2 /tmp/conv_$NAME.log | tr '\n' ' ' | cut -c1-200)"
    fi
  done < <(find "$TMP/x" -iname '*.fbx')
  echo "PACK converted=$conv failed=$fail"
fi
echo "PACK glb=$(find "$OUT" -iname '*.glb' | wc -l) size=$(du -sh "$OUT" | cut -f1)"
