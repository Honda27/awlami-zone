#!/bin/bash
# tools/rocketbox_fetch.sh — ٤ شخصيات Rocketbox بس (sparse checkout، مش ١٠ جيجا) + تحويل لـglb.
# usage: bash tools/rocketbox_fetch.sh [outdir]
set -uo pipefail
OUT="$(pwd)/${1:-models/char/rocketbox}"
SRC=/tmp/rocketbox
BIN=/tmp/fbx2gltf
REPO=https://github.com/microsoft/Microsoft-Rocketbox
AVS="Female_Adult_01 Male_Adult_01 Female_Adult_02 Male_Adult_02"
mkdir -p "$OUT"

if [ ! -d "$SRC/.git" ]; then
  echo "== sparse clone Rocketbox (4 avatars only)"
  git clone --filter=blob:none --sparse --depth 1 "$REPO" "$SRC" || exit 1
  paths=""
  for a in $AVS; do paths="$paths Assets/Avatars/Adults/$a"; done
  # من غير cd — الـOUT نسبي والـcwd لازم يفضل جذر المشروع
  git -C "$SRC" sparse-checkout set $paths || exit 1
  echo "ROCKETBOX checkout dirs=$(echo $paths | wc -w) size=$(du -sh "$SRC" | cut -f1)"
fi

if [ ! -x "$BIN" ]; then
  echo "== fetch FBX2glTF 0.9.7"
  curl -fsSL -o "$BIN" https://github.com/facebookincubator/FBX2glTF/releases/download/v0.9.7/FBX2glTF-linux-x64 || exit 1
  chmod +x "$BIN" || exit 1
fi

n=0; fail=0
for a in $AVS; do
  for f in $(find "$SRC/Assets/Avatars/Adults/$a" -name '*.fbx' 2>/dev/null); do
    base=$(basename "$f" .fbx)
    case "$base" in *_facial) continue;; esac
    if "$BIN" --binary --input "$f" --output "$OUT/$a" >/tmp/conv.log 2>&1 && [ -f "$OUT/$a.glb" ]; then
      n=$((n+1))
    elif "$BIN" --input "$f" --output "$OUT/$a" >/tmp/conv.log 2>&1 && [ -f "$OUT/$a.glb" ]; then
      n=$((n+1))
    else
      fail=$((fail+1)); echo "FAIL $a/$base: $(tail -3 /tmp/conv.log | tr '\n' ' ' | cut -c1-300)"
    fi
  done
  # الخامات لو موجودة
  find "$SRC/Assets/Avatars/Adults/$a" -name '*.png' -o -name '*.tga' 2>/dev/null | while read -r t; do cp "$t" "$OUT/" 2>/dev/null; done
done
echo "ROCKETBOX converted=$n failed=$fail glb=$(find "$OUT" -name '*.glb' | wc -l) size=$(du -sh "$OUT" | cut -f1)"
for g in $(find "$OUT" -name '*.glb'); do echo "ROCKETBOX glb=$(basename "$g") bytes=$(stat -c%s "$g")"; done
