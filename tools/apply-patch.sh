#!/bin/bash
# apply-patch.sh — المسار الوحيد لدمج أي باتش. بيمنع الأخطاء اللي حصلت فعلًا:
#   ١) gate/patch_precheck.sh أولًا: ممنوع /proc أو /sys، وممنوع load() لملف مش موجود.
#   ٢) git apply --3way، ولو حصل تعارض بيرجع بكود 2 عشان يتحل بإيد — مش يتعوّض بتخمين.
# usage: tools/apply-patch.sh <patch> [proj]
set -u
P="$1"; PROJ="${2:-${ZONE_PROJ:-/tmp/z220c}}"
cd "$PROJ" || exit 3
bash gate/patch_precheck.sh "$P" "$PROJ" || { echo "APPLY_PATCH refused=precheck"; exit 1; }
git update-index --refresh >/dev/null 2>&1
git apply --3way "$P" 2>&1 | tail -12
rc=${PIPESTATUS[0]}
if [ "$rc" -ne 0 ]; then echo "APPLY_PATCH failed rc=$rc — حل التعارض بإيدك"; exit 2; fi
if grep -rq '^<<<<<<<' scripts/ 2>/dev/null; then echo "APPLY_PATCH conflicts=yes"; exit 2; fi
echo "APPLY_PATCH ok"
