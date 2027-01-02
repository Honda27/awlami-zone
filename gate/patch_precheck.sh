#!/bin/bash
# patch_precheck.sh — فحص أي باتش قبل الدمج. بيمنع فئتين من الأعطال اتكررت:
#   ١) قراءة /proc أو /sys في كود اللعب (تجميد eof_reached على أندرويد).
#   ٢) باتش بيـload/preload ملف res:// مش موجود لا في الشجرة ولا في الباتش
#      (بوابة المسارات بتفشل البناء، أو load() بيرجع null وقت التشغيل).
# usage: gate/patch_precheck.sh <patch-file> [proj]
# exit:  0 = نضيف · 1 = فيه مشكلة
set -u
P="$1"
PROJ="${2:-${ZONE_PROJ:-/tmp/z220c}}"
[ -f "$P" ] || { echo "PRECHECK FAIL reason=no_patch file=$P"; exit 1; }
[ -d "$PROJ" ] || { echo "PRECHECK FAIL reason=no_project proj=$PROJ"; exit 1; }
fail=0

# ١) /proc/self أو /sys — ممنوع
if grep -qE '^\+.*(/proc/self|/sys/class)' "$P"; then
  echo "PRECHECK FAIL reason=proc_or_sys_read"
  grep -nE '^\+.*(/proc/self|/sys/class)' "$P" | head -3
  fail=1
fi

# ٢) كل مسار res:// في السطور المضافة لازم يكون موجود أو يتضاف في نفس الباتش
refs=$(grep -E '^\+' "$P" | grep -oE 'res://[A-Za-z0-9_./-]+' | sort -u)
nref=0
for r in $refs; do
  nref=$((nref + 1))
  rel="${r#res://}"
  [ -e "$PROJ/$rel" ] && continue
  grep -qE "^diff --git a/$rel b/$rel" "$P" && continue
  grep -qE "^\+\+\+ b/$rel$" "$P" && continue
  echo "PRECHECK MISSING file=$r"
  fail=1
done

if [ "$fail" -eq 0 ]; then
  echo "PRECHECK ok refs=$nref"
  exit 0
fi
echo "PRECHECK FAIL refs=$nref"
exit 1
