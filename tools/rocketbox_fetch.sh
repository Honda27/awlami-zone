#!/bin/bash
# tools/rocketbox_fetch.sh — ينزّل Rocketbox من المصدر ويحوّل الأفاتارات لـglb على الرنر.
# usage: bash tools/rocketbox_fetch.sh [outdir]
set -uo pipefail
OUT="${1:-models/char/rocketbox}"
SRC=/tmp/rocketbox
BIN=/tmp/fbx2gltf
mkdir -p "$OUT"
if [ ! -d "$SRC" ]; then
  echo "== clone Rocketbox"
  git clone --depth 1 https://github.com/microsoft/Microsoft-Rocketbox "$SRC" || exit 1
fi
if [ ! -x "$BIN" ]; then
  echo "== fetch FBX2glTF 0.9.7"
  curl -fsSL -o "$BIN" https://github.com/facebookincubator/FBX2glTF/releases/download/v0.9.7/FBX2glTF-linux-x64 || exit 1
  chmod +x "$BIN" || exit 1
fi
n=0; fail=0
while IFS= read -r f; do
  base=$(basename "$f" .fbx)
  if "$BIN" --binary --input "$f" --output "$OUT/$base" >/dev/null 2>&1; then
    n=$((n+1))
  else
    fail=$((fail+1)); echo "FAIL $base"
  fi
done < <(find "$SRC" -name '*.fbx' ! -iname '*facial*' | sort)
echo "ROCKETBOX converted=$n failed=$fail"
echo "ROCKETBOX glb=$(ls -1 "$OUT"/*.glb 2>/dev/null | wc -l)"
du -sh "$OUT" 2>/dev/null || true
