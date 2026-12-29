#!/bin/bash
# عزل الأصول اللي رخصتها مش مثبتة — شغّله من جذر المشروع.
# الاستخدام:
#   bash isolate-unlicensed.sh            # معاينة بس (dry run)
#   bash isolate-unlicensed.sh --apply    # ينفّذ النقل فعليًا
#
# بينقل العائلات السبعة لـ addons-unused/unlicensed/ بنفس الهيكل،
# وبيسجّل manifest.json فيه كل ملف اتنقل وحجمه.

set -u
ROOT="$(pwd)"
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1

DEST="$ROOT/addons-unused/unlicensed"
TARGETS=(
  "models/guns_polyy"
  "models/weapons"
  "models/char/military"
  "models/char/new"
  "models/plane"
  "models/tree"
  "assets/library/characters-soldiers-monsters"
)

if [ ! -d "$ROOT/models" ]; then
  echo "مش جذر مشروع — مفيش مجلد models هنا: $ROOT"
  exit 1
fi

echo "root=$ROOT  apply=$APPLY"
TOTAL_FILES=0
TOTAL_BYTES=0
MANIFEST="$DEST/manifest.tsv"
if [ "$APPLY" = "1" ]; then
  mkdir -p "$DEST"
  printf "from\tto\tbytes\n" > "$MANIFEST"
fi

for t in "${TARGETS[@]}"; do
  if [ ! -e "$ROOT/$t" ]; then
    echo "SKIP (مش موجود) $t"
    continue
  fi
  n=$(find "$ROOT/$t" -type f | wc -l)
  b=$(find "$ROOT/$t" -type f -printf '%s\n' 2>/dev/null | awk '{s+=$1} END {print s+0}')
  TOTAL_FILES=$((TOTAL_FILES + n))
  TOTAL_BYTES=$((TOTAL_BYTES + b))
  echo "MOVE $t  files=$n bytes=$b"
  if [ "$APPLY" = "1" ]; then
    mkdir -p "$DEST/$(dirname "$t")"
    if git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
      git -C "$ROOT" mv "$t" "$DEST/$t" 2>/dev/null || mv "$ROOT/$t" "$DEST/$t"
    else
      mv "$ROOT/$t" "$DEST/$t"
    fi
    find "$DEST/$t" -type f -printf "%s\t$t/%f\n" 2>/dev/null | awk -F'\t' -v t="$t" '{print t"/"$2"\t'$DEST'/"t"/"$2"\t"$1}' >> "$MANIFEST"
  fi
done

echo "TOTAL files=$TOTAL_FILES bytes=$TOTAL_BYTES"
if [ "$APPLY" = "1" ]; then
  echo "manifest: $MANIFEST"
  echo "بعد النقل: افتح المشروع في جودت واتأكد إن مفيش مشهد مكسور، وشيل أي مرجع ليهم."
else
  echo "دي معاينة بس. للتنفيذ: bash isolate-unlicensed.sh --apply"
fi
