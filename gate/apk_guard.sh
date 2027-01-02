#!/bin/bash
# حارس الـAPK: يقرأ ستة أرقام من الملف نفسه ويرفض لو أي واحد غلط
APK="$1"; BT=/tmp/androidsdk/build-tools/34.0.0; export JAVA_HOME=/downloads/jdk17; export PATH=$JAVA_HOME/bin:$PATH
WANT_ENGINE="4.4"; WANT_MIN=21; WANT_TGT=34; WANT_PKG="com.awlami.zone"; WANT_CERT="b6ae5c98290230922dc2e36b5838436ab9db48d1156d42761430a78e1950ce09"; MAX_MB=780  # ٢-١-٢٠٢٧ (main): سقف واقعي مؤقت — vc306 المنشور 766MB؛ تقليل الحجم بند منفصل، هدفه assets/.godot
ENG=$($BT/aapt dump badging "$APK" 2>/dev/null | head -1 | sed -n "s/.*platformBuildVersionName='\([^']*\)'.*/\1/p")
BAD=$($BT/aapt dump badging "$APK" 2>/dev/null)
PKG=$(echo "$BAD" | sed -n "s/^package: name='\([^']*\)'.*/\1/p" | head -1)
MIN=$(echo "$BAD" | sed -n "s/^sdkVersion:'\([0-9]*\)'.*/\1/p" | head -1)
TGT=$(echo "$BAD" | sed -n "s/^targetSdkVersion:'\([0-9]*\)'.*/\1/p" | head -1)
GODOT=$(unzip -p "$APK" lib/arm64-v8a/libgodot_android.so 2>/dev/null | strings | grep -m1 -o 'Godot Engine v[0-9][0-9.]*' | sed 's/Godot Engine v//; s/\.$//')
CERT=$($BT/apksigner verify --print-certs "$APK" 2>/dev/null | sed -n 's/.*certificate SHA-256 digest: //p' | head -1)
SZ=$(wc -c < "$APK"); MB=$((SZ/1000000))
FAIL=""
[ "$GODOT" = "$WANT_ENGINE" ] || FAIL="$FAIL engine($GODOT)"
[ "$MIN" = "$WANT_MIN" ] || FAIL="$FAIL minSdk($MIN)"
[ "$TGT" = "$WANT_TGT" ] || FAIL="$FAIL targetSdk($TGT)"
[ "$PKG" = "$WANT_PKG" ] || FAIL="$FAIL package($PKG)"
[ "$CERT" = "$WANT_CERT" ] || FAIL="$FAIL cert($CERT)"
[ "$MB" -lt "$MAX_MB" ] || FAIL="$FAIL size(${MB}MB)"
echo "APK_GUARD engine=${GODOT:-?} minSdk=${MIN:-?} targetSdk=${TGT:-?} package=${PKG:-?} cert=${CERT:0:16}... size=${SZ} (${MB}MB)"
if [ -n "$FAIL" ]; then echo "APK_GUARD FAIL:$FAIL"; exit 1; fi
echo "APK_GUARD PASS"; exit 0
