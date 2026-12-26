#!/bin/bash
# 25-12: حارس اسم الحزمة — البناء يفشل لو applicationId اتغيّر.
# السبب: أربع أيقونات «Awlamy Zone» اتثبتت على تليفون مهند لأن اسم الحزمة اتغيّر
# عبر التاريخ (com.awlami.zone ثم com.awlami.awlamy3d). الاسم المثبّت:
PINNED="com.awlami.awlamy3d"
cd "$(dirname "$0")/.." || exit 1
got=$(grep -m1 '^package/unique_name=' export_presets.cfg | sed 's/.*="\(.*\)"/\1/')
vc=$(grep -m1 '^version/code=' export_presets.cfg | cut -d= -f2)
if [ "$got" != "$PINNED" ]; then
  echo "BUILD BLOCKED: applicationId=\"$got\" but the pinned one is \"$PINNED\""
  echo "Changing the package name installs a SECOND app on users' phones instead of updating."
  exit 1
fi
echo "PACKAGE OK name=$got versionCode=$vc"
