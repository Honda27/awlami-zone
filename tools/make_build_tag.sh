#!/bin/bash
# Generates scripts/build_tag.gd so BUILD_TAG identifies THIS build:
#   BUILD_TAG vc<versionCode> <short-commit> <YYYY-MM-DDTHH:MM>
# Run before every export. Never hand-edit scripts/build_tag.gd.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CODE=$(grep -m1 '^version/code=' "$ROOT/export_presets.cfg" | cut -d= -f2)
HASH=$(git -C "$ROOT" rev-parse --short HEAD)
DIRTY=$(git -C "$ROOT" status --porcelain --untracked-files=no | grep -v -e '\.godot/' -e 'scripts/build_tag.gd' | head -1 || true)
STAMP=$(date +%Y-%m-%dT%H:%M)
if [ -n "$DIRTY" ]; then
  if [ "${RELEASE:-0}" = "1" ]; then
    echo "BUILD_TAG REFUSED: tree is dirty (+d) — a shipping build must name a real commit. Commit or stash first." >&2
    git -C "$ROOT" status --porcelain --untracked-files=no | grep -v -e '\.godot/' -e 'scripts/build_tag.gd' | head -5 >&2
    exit 2
  fi
  HASH="${HASH}+d"
fi
TAG="vc${CODE} ${HASH} ${STAMP}"
cat > "$ROOT/scripts/build_tag.gd" <<EOF
extends RefCounted
# مولَّد آليًا بواسطة tools/make_build_tag.sh — متعدّلوش بإيد.
# الشكل: BUILD_TAG vc<versionCode> <commit> <وقت البناء>
class_name BuildTag
const TAG := "${TAG}"
EOF
echo "BUILD_TAG -> $TAG"
