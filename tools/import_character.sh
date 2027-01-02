#!/bin/bash
# Imports Mixamo-style character GLBs the same way every time:
#   copy -> default import -> switch to VRAM/Basis textures -> reimport -> verify clips.
# Usage: tools/import_character.sh SRC.glb NAME [DEST_DIR]
#   NAME becomes <DEST_DIR>/<NAME>.glb   (DEST_DIR defaults to models/char)
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
G="${GODOT:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
SRC="$1"; NAME="$2"; DEST="${3:-models/char}"
mkdir -p "$ROOT/$DEST"
cp "$SRC" "$ROOT/$DEST/$NAME.glb"
echo "IMPORT copied -> $DEST/$NAME.glb ($(stat -c%s "$ROOT/$DEST/$NAME.glb") bytes)"
"$G" --headless --path "$ROOT" --import > /tmp/import_$NAME.log 2>&1 || true
IMP="$ROOT/$DEST/$NAME.glb.import"
[ -f "$IMP" ] || { echo "IMPORT FAIL no .import generated"; exit 1; }
sed -i 's|^gltf/embedded_image_handling=.*|gltf/embedded_image_handling=2|' "$IMP"
grep -q 'gltf/embedded_image_handling=2' "$IMP" || echo 'gltf/embedded_image_handling=2' >> "$IMP"
"$G" --headless --path "$ROOT" --import > /tmp/import_${NAME}_vram.log 2>&1 || true
echo "IMPORT vram=2 ok"
"$G" --headless --path "$ROOT" --script tools/verify_soldier.gd -- "res://$DEST/$NAME.glb" 2>&1 | grep '^VERIFY' || true
