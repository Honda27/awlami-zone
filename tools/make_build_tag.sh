#!/bin/bash
# Generates scripts/build_tag.gd so BUILD_TAG identifies THIS build:
#   BUILD_TAG vc<versionCode>-<short-commit>  ·  BUILD_SHA <full sha>  ·  BUILD_STAMP <YYYY-MM-DDTHH:MM>
# Run before every export. Never hand-edit scripts/build_tag.gd.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CODE="${1:-$(grep -m1 '^version/code=' "$ROOT/export_presets.cfg" | cut -d= -f2)}"
# ٢-١-٢٠٢٧ (main): في CI الـsha الحقيقي هو GITHUB_SHA — الشجرة هناك بتتعدّل أثناء البناء
# (export_presets/project.godot/build_tag نفسه) فحساب «dirty» هناك مالوش معنى وبيطلع +d كدب.
if [ -n "${GITHUB_SHA:-}" ]; then
  FULL="$GITHUB_SHA"
  HASH="$GITHUB_SHA"
else
  FULL=$(git -C "$ROOT" rev-parse HEAD)
  HASH=$(git -C "$ROOT" rev-parse --short HEAD)
fi
DIRTY=$(git -C "$ROOT" status --porcelain --untracked-files=no | grep -v -e '\.godot/' -e 'scripts/build_tag.gd' | head -1 || true)
STAMP=$(date +%Y-%m-%dT%H:%M)
if [ -z "${GITHUB_SHA:-}" ] && [ -n "$DIRTY" ]; then
  if [ "${RELEASE:-0}" = "1" ]; then
    echo "BUILD_TAG REFUSED: tree is dirty (+d) — a shipping build must name a real commit. Commit or stash first." >&2
    git -C "$ROOT" status --porcelain --untracked-files=no | grep -v -e '\.godot/' -e 'scripts/build_tag.gd' | head -5 >&2
    exit 2
  fi
  # ٢-١-٢٠٢٧ (main): العلامة كانت بتتحط على HASH وبعدها ${HASH:0:7} بيقصّها — فضلت صامتة.
  SHORT_MARK="+d"
fi
TAG="vc${CODE}-${HASH:0:7}${SHORT_MARK:-}"
cat > "$ROOT/scripts/build_tag.gd" <<EOF
extends RefCounted
# مولَّد آليًا بواسطة tools/make_build_tag.sh — متعدّلوش بإيد.
# الشكل: BUILD_TAG vc<versionCode>-<commit> · BUILD_SHA <sha كامل> · BUILD_STAMP <وقت البناء>
class_name BuildTag
const TAG := "${TAG}"
const SHA := "${FULL}"
const STAMP := "${STAMP}"
EOF
echo "BUILD_TAG -> $TAG"
