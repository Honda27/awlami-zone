#!/bin/bash
# apk_shot.sh — صورة من جوه الـAPK نفسه، مش من الهارنس.
#
# ١) يبني APK x86_64 من نفس الكوميت (البريسِت في الريبو أرم٦٤ بس ⇒ بيتقلب وقت التصدير ويرجع).
# ٢) ينزّل emulator + system image (run.yml بينزّل platform-tools بس، مش المحاكي).
# ٣) يركّب، يفتح، يدوس «ابدأ اللعب»، ويستنى لحد ما اللاعب يبقى على الأرض.
# ٤) يصوّر بـadb exec-out screencap -p.
# ٥) يطبع سطر واحد: APKSHOT displayed_ms= match_start_ms= air= frames=
#
# مفيش صلاحية workflow محتاجة — بينشغل من run.yml بـ script=tools/apk_shot.sh
set -uo pipefail

OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
SDK=/tmp/androidsdk
ADB="$SDK/platform-tools/adb"
SDKM="$SDK/cmdline-tools/latest/bin/sdkmanager"
AVDM="$SDK/cmdline-tools/latest/bin/avdmanager"
PROJ="${ZONE_PROJ:-$PWD}"
PKG=com.awlami.zone
ACT=$PKG/com.godot.game.GodotApp
IMG="system-images;android-33;google_apis;x86_64"
APK="$OUT/zone-x86_64.apk"
SHOT="$OUT/frame_apk.png"
LOG="$OUT/apk_game.log"
# أقصى انتظار للوصول للأرض — المحاكي بيرسم ~٣ إطار/ثانية، فالنزول بياخد دقايق.
WAIT_S="${WAIT_S:-2700}"

SHA=$(git -C "$PROJ" rev-parse --short HEAD 2>/dev/null || echo none)
echo "APKSHOT start sha=$SHA out=$OUT wait_s=$WAIT_S"

# ---------- ١) تصدير x86_64 ----------
cp "$PROJ/export_presets.cfg" /tmp/presets.apkshot.bak
# ٣٠-١٢ (main): البريسِت لازم يترجّع حتى لو التصدير فشل أو السكربت اتقطع — وإلا
# البناء الجاي على أرم٦٤ هيطلع غلط لأن x86_64 فاضل مقلوب.
restore_presets() { cp -f /tmp/presets.apkshot.bak "$PROJ/export_presets.cfg" 2>/dev/null || true; }
trap restore_presets EXIT INT TERM
sed -i 's|^architectures/arm64-v8a=true|architectures/arm64-v8a=false|; s|^architectures/x86_64=false|architectures/x86_64=true|' "$PROJ/export_presets.cfg"
grep -nE '^architectures/(arm64-v8a|x86_64)=' "$PROJ/export_presets.cfg" | head -4
rm -f "$APK"
"$G" --headless --path "$PROJ" --export-release Android "$APK" 2>&1 \
  | grep -aiE '^ERROR|failed' | grep -viE 'fusion|DPITexture' | head -5 || true
restore_presets
if [ ! -f "$APK" ]; then
  echo "APKSHOT ok=false why=export_failed sha=$SHA"
  exit 1
fi
echo "APKSHOT apk_bytes=$(stat -c%s "$APK")"

# ---------- توقيع لو مش موقّع ----------
if ! unzip -l "$APK" 2>/dev/null | grep -qE 'META-INF/[^ ]+\.(RSA|DSA|EC)$'; then
  KS="$OUT/debug.keystore"
  if [ ! -f "$KS" ]; then
    keytool -genkeypair -keystore "$KS" -storepass android -keypass android \
      -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
      -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1 || echo "APKSHOT keytool_failed"
  fi
  AS=$(command -v apksigner 2>/dev/null || ls "$SDK"/build-tools/*/apksigner 2>/dev/null | head -1)
  if [ -n "$AS" ]; then
    "$AS" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
      --out "${APK%.apk}-signed.apk" "$APK" > "$OUT/sign.txt" 2>&1 && APK="${APK%.apk}-signed.apk"
    echo "APKSHOT signed=$(basename "$APK")"
  else
    echo "APKSHOT apksigner_not_found"
  fi
fi

# ---------- ٢) المحاكي ----------
sudo bash -c 'echo "KERNEL==\"kvm\", GROUP=\"kvm\", MODE=\"0666\", OPTIONS+=\"static_node=kvm\"" > /etc/udev/rules.d/99-kvm4all.rules; udevadm control --reload-rules; udevadm trigger --name-match=kvm' >/dev/null 2>&1 || true
ls -l /dev/kvm 2>&1 | head -1
yes | "$SDKM" --sdk_root="$SDK" --licenses >/dev/null 2>&1 || true
"$SDKM" --sdk_root="$SDK" "emulator" "$IMG" 2>&1 | tail -3
echo no | "$AVDM" create avd -n apkshot -k "$IMG" -d pixel_5 --force 2>&1 | tail -2

"$SDK/emulator/emulator" -avd apkshot -no-window -no-audio -no-boot-anim -no-snapshot \
  -gpu swiftshader_indirect -accel on -memory 3072 > "$OUT/emulator.log" 2>&1 &
EMU=$!
echo "APKSHOT emulator_pid=$EMU"

"$ADB" wait-for-device
BOOT_S=0
for i in $(seq 1 120); do
  B=$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')
  if [ "$B" = "1" ]; then BOOT_S=$((i * 5)); break; fi
  sleep 5
done
echo "APKSHOT boot_done_s=$BOOT_S"
if [ "$BOOT_S" = "0" ]; then
  tail -20 "$OUT/emulator.log"
  echo "APKSHOT ok=false why=emulator_boot_timeout"
  exit 1
fi
"$ADB" shell input keyevent 82 >/dev/null 2>&1 || true

# ---------- ٣) التركيب والتشغيل ----------
"$ADB" install -r "$APK" > "$OUT/install.txt" 2>&1 || {
  tail -5 "$OUT/install.txt"
  echo "APKSHOT ok=false why=install_failed"
  exit 1
}
echo "APKSHOT install=ok"
"$ADB" logcat -c >/dev/null 2>&1 || true
T0=$(date +%s)
W=$("$ADB" shell wm size | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\1/p' | head -1)
H=$("$ADB" shell wm size | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\2/p' | head -1)
W=${W:-1080}; H=${H:-2340}
"$ADB" shell am start -n "$ACT" > "$OUT/start.txt" 2>&1 || true

# ---------- ٤) استنى match_start — مش وقت ثابت ----------
# ٣٠-١٢ (main): sleep 45 مش كفاية، الإميوليتور بيرندر ~٣ إطار/ثانية. بندوس «ابدأ اللعب»
# (نص العرض، ٨٠٪) وخانة الشخصية (٢٠٪، ٧٥٪) كل ٢٠ ثانية لحد ما MATCH start يطلع، أو ١٥ دقيقة.
MATCH_MS=-1
MATCH_WAIT_S="${MATCH_WAIT_S:-900}"
ELAPSED=0
while [ "$ELAPSED" -lt "$MATCH_WAIT_S" ]; do
  sleep 20
  ELAPSED=$(( $(date +%s) - T0 ))
  "$ADB" logcat -d -v brief > "$LOG" 2>/dev/null || true
  if grep -q 'MATCH start' "$LOG"; then
    MATCH_MS=$((ELAPSED * 1000))
    echo "APKSHOT match_start_ms=$MATCH_MS"
    break
  fi
  if grep -qE 'FATAL EXCEPTION|ANR in com\.awlami\.zone|Process com\.awlami\.zone.*has died' "$LOG"; then
    echo "APKSHOT crash_before_match t=${ELAPSED}s"
    break
  fi
  "$ADB" shell input tap $((W / 2)) $((H * 80 / 100)) >/dev/null 2>&1 || true
  "$ADB" shell input tap $((W * 20 / 100)) $((H * 75 / 100)) >/dev/null 2>&1 || true
done
if [ "$MATCH_MS" -lt 0 ]; then echo "APKSHOT match_start_ms=missing t=${ELAPSED}s"; fi

AIR="none"
FRAMES=0
ELAPSED=$(( $(date +%s) - T0 ))
while [ "$ELAPSED" -lt "$WAIT_S" ]; do
  sleep 20
  ELAPSED=$(( $(date +%s) - T0 ))
  "$ADB" logcat -d -v brief > "$LOG" 2>/dev/null || true
  FRAMES=$(grep -c 'PLAYER air=' "$LOG" 2>/dev/null || echo 0)
  LASTAIR=$(grep -o 'PLAYER air=[a-z]*' "$LOG" 2>/dev/null | tail -1 | sed 's/PLAYER air=//')
  if [ -n "$LASTAIR" ]; then AIR="$LASTAIR"; fi
  if [ "$ELAPSED" -ge 60 ] && [ $((ELAPSED % 120)) -lt 20 ]; then
    echo "APKSHOT tick t=${ELAPSED}s air=$AIR player_lines=$FRAMES"
  fi
  if [ "$AIR" = "ground" ]; then
    echo "APKSHOT reached_ground t=${ELAPSED}s"
    break
  fi
  if grep -qE 'FATAL EXCEPTION|ANR in com\.awlami\.zone|Process com\.awlami\.zone.*has died' "$LOG"; then
    echo "APKSHOT crash_detected t=${ELAPSED}s"
    break
  fi
done

# ---------- ٥) الصورة ----------
sleep 5
"$ADB" exec-out screencap -p > "$SHOT" 2>/dev/null || true
cp -f "$SHOT" "$OUT/shot1.png" 2>/dev/null || true
DISP_MS=$(( ($(date +%s) - T0) * 1000 ))
BYTES=$(stat -c%s "$SHOT" 2>/dev/null || echo 0)
"$ADB" logcat -d -v brief > "$LOG" 2>/dev/null || true
"$ADB" shell dumpsys gfxinfo "$PKG" > "$OUT/gfx.txt" 2>/dev/null || true
kill "$EMU" >/dev/null 2>&1 || true

# ---------- ٦) ليه التطبيق بيقفل — من اللوج نفسه ----------
# ٣٠-١٢ (مهند): «الجيم بيقفل لوحده». البند ده بيسبق أي حاجة تانية، فالسطر ده إلزامي.
CLOSE_REASON="none"
CLOSE_STAGE="none"
if grep -qE 'FATAL EXCEPTION' "$LOG"; then CLOSE_REASON="fatal_exception"
elif grep -qE 'ANR in com\.awlami\.zone' "$LOG"; then CLOSE_REASON="anr"
elif grep -qE 'signal 11|SIGSEGV' "$LOG"; then CLOSE_REASON="sigsegv"
elif grep -qE 'signal 6|SIGABRT' "$LOG"; then CLOSE_REASON="sigabrt"
elif grep -qE 'lowmemorykiller|lmkd.*Kill' "$LOG"; then CLOSE_REASON="lowmemorykiller"
elif grep -qE 'OutOfMemoryError|java\.lang\.OutOfMemory' "$LOG"; then CLOSE_REASON="out_of_memory"
elif grep -qE 'Process com\.awlami\.zone.*has died|Force finishing activity.*com\.awlami\.zone' "$LOG"; then CLOSE_REASON="process_died"
elif grep -qE 'E/Godot|ERROR:.*Godot' "$LOG"; then CLOSE_REASON="godot_error"
fi
if [ "$MATCH_MS" -lt 0 ]; then CLOSE_STAGE="before_match"
elif [ "$AIR" = "plane" ]; then CLOSE_STAGE="in_plane"
elif [ "$AIR" = "fall" ] || [ "$AIR" = "chute" ]; then CLOSE_STAGE="in_air"
elif [ "$AIR" = "ground" ]; then CLOSE_STAGE="in_match_ground"
else CLOSE_STAGE="after_match_start_air_${AIR}"
fi
RSS_MB=$(grep -oE 'rss_mb=[0-9]+' "$LOG" | tail -1 | cut -d= -f2)
RSS_MB=${RSS_MB:-unknown}
grep -nE 'FATAL EXCEPTION|ANR in com\.awlami\.zone|signal 11|SIGSEGV|SIGABRT|lowmemorykiller|OutOfMemoryError|E/Godot|has died' "$LOG" | head -12 > "$OUT/close_lines.txt" 2>/dev/null || true
echo "CLOSE reason=$CLOSE_REASON at=$CLOSE_STAGE ms=$DISP_MS rss_mb=$RSS_MB"

echo "APKSHOT displayed_ms=$DISP_MS match_start_ms=$MATCH_MS air=$AIR frames=$FRAMES shot_bytes=$BYTES sha=$SHA"
if [ "$BYTES" -lt 1000 ]; then
  echo "APKSHOT ok=false why=empty_screenshot"
  exit 1
fi
echo "APKSHOT ok=true"
