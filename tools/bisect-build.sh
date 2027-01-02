#!/bin/bash
# bisect-build.sh — يبني نسخة من كوميت محدد وينشرها prerelease باسم bisect-<short>.
# الغرض: تضييق الفرق بين نسخة عاشت ونسخة ماتت. البناء رخيص، التجربة غالية —
# فالسكربت بيبني ويرفع بس، ومابيحاكيش ومابينشرش latest.
# usage: tools/bisect-build.sh <commit> [proj]
set -u
C="$1"; PROJ="${2:-${ZONE_PROJ:-/tmp/z220c}}"
cd "$PROJ" || exit 3
SHORT=$(git rev-parse --short "$C") || exit 3
TAG="bisect-$SHORT"
KS=/home/sandbox/.vault/awlami-keystore-b6ae-new-store-password-2026-12-05-7e3983/password
[ -f "$KS" ] || { echo "BISECT FAIL reason=no_keystore_pass (materialize from vault first)"; exit 2; }
git checkout -q "$C" || exit 3
VC=$((900 + $(git rev-list --count "$C")))
OUT="/tmp/bisect-$SHORT.apk"
ZONE_PROJ="$PROJ" GITHUB_TOKEN="$(cat /tmp/ghtok2)" bash tools/zone-build.sh apk "$VC" "$OUT" 2>&1 | tail -4
APK="${OUT%.apk}-signed.apk"
[ -f "$APK" ] || { echo "BISECT FAIL reason=no_apk commit=$SHORT"; exit 1; }
SHA=$(sha256sum "$APK" | cut -d' ' -f1)
echo "BISECT built commit=$SHORT vc=$VC size=$(stat -c%s "$APK") sha256=$SHA"
echo "BISECT next: upload as prerelease tag=$TAG, then device run; record SURVIVE sec + teardown"
