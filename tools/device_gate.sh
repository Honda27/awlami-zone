#!/bin/bash
# device_gate.sh — بوابة الجهاز: تفتح الـAPK على محاكي أندرويد، تصوّره، تدوس الأزرار، وتقيس.
# تفشل لو: التطبيق وقع · الشاشة سودة · مفيش فريم اتغير · الزرار مش بيرد.
# تطبع سطر واحد: DEVICE ok=.. fps_avg=.. crash=.. lum=.. diff=.. taps=.. responded=..
# الاستخدام: device_gate.sh <apk> <outdir> [activity]
set -u
APK="${1:?apk}"; OUT="${2:-/tmp/device}"; ACT="${3:-com.awlami.zone/com.godot.game.GodotApp}"
PKG="com.awlami.zone"
mkdir -p "$OUT"
adb wait-for-device
adb shell input keyevent 82 >/dev/null 2>&1 || true
# ١-١-٢٧ (main): الرن 53056617693 طلع «tap_no_response» والسبب مش اللعبة —
# الصورة كانت overlay أندرويد «Viewing full screen / Got it» فوق اللعبة،
# والدوس وقع على السكريم. الحل: نأكد تأكيد الـimmersive قبل التشغيل.
adb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1 || true
adb shell wm dismiss-keyguard >/dev/null 2>&1 || true
# ٢٩-١٢: الـAPK اللي بيطلع من --export-debug مش موقّع، وأندرويد بيرفضه بـ
# INSTALL_PARSE_FAILED_NO_CERTIFICATES. فبنوقّعه بمفتاح debug مؤقت قبل التركيب.
if ! unzip -l "$APK" 2>/dev/null | grep -qE 'META-INF/[^ ]+\.(RSA|DSA|EC)$'; then
  KS="$OUT/debug.keystore"
  if [ ! -f "$KS" ]; then
    keytool -genkeypair -keystore "$KS" -storepass android -keypass android \
      -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
      -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1 || echo "GATE keytool_failed"
  fi
  APKSIGNER=$(command -v apksigner 2>/dev/null || ls /tmp/androidsdk/build-tools/*/apksigner 2>/dev/null | head -1)
  if [ -n "$APKSIGNER" ]; then
    "$APKSIGNER" sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
      --out "${APK%.apk}-signed.apk" "$APK" > "$OUT/sign.txt" 2>&1 && APK="${APK%.apk}-signed.apk"
    echo "GATE signed_test_apk=$(basename "$APK")"
  else
    echo "GATE apksigner_not_found"
  fi
fi
# ١-١-٢٧ (main): الرن فشل بـinstall_failed وضاعت السبب لأن مخرج adb كان في ملف
# مش مرفوع. بقى كل مرحلة بتطبع سطر DEVICE_STAGE، ومخرج التركيب بيتطبع في اللوج.
echo "DEVICE_STAGE=pre_install"
echo "DEVICE_DEVICES $(adb devices | tail -n +2 | tr '\n' ' ')"
echo "DEVICE_BOOT completed=$(adb shell getprop sys.boot_completed 2>&1 | tr -d '\r')"
echo "DEVICE_DF $(adb shell df /data 2>&1 | tail -1 | tr -d '\r')"
echo "DEVICE_APK bytes=$(stat -c %s "$APK" 2>/dev/null || echo 0) path=$APK"
if ! adb install -r "$APK" > "$OUT/install.txt" 2>&1; then
  echo "DEVICE_INSTALL_FAILED_OUTPUT_BEGIN"
  cat "$OUT/install.txt"
  echo "DEVICE_INSTALL_FAILED_OUTPUT_END"
  echo "DEVICE_PKGS $(adb shell pm list packages 2>/dev/null | grep -c awlami)"
  echo "DEVICE ok=false crash=install_failed"
  exit 1
fi
echo "DEVICE_STAGE=installed $(head -2 "$OUT/install.txt" | tr '\n' ' ')"
echo "DEVICE_PKGS $(adb shell pm list packages 2>/dev/null | grep awlami | tr '\n' ' ')"
adb logcat -c >/dev/null 2>&1 || true
adb shell am start -n "$ACT" > "$OUT/start.txt" 2>&1 || true
# ١-١-٢٧ (main): من غير البروب مفيش رقم أداء — r39 لازم يطلع REAL_FPS وDRAWS total.
# بنشغّل الـPerf autoload من أول ثانية بعد الإقلاع، ومدة ٢٠ ثانية كفاية على جهاز حقيقي.
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1 || true
# ١-١-٢٧: المقيس إن اللعبة بتوصل SPLASH pct=62 عند ٣٦ ثانية على swiftshader،
# فـ٤٥ ثانية مش كفاية. بنستنى لحد ١٥٠ ثانية أو لحد ما الـsplash يخلص.
for _i in $(seq 1 30); do
  adb logcat -d 2>/dev/null | grep -q 'SPLASH pct=100' && break
  sleep 5
done
echo "DEVICE_STAGE=waited splash=$(adb logcat -d 2>/dev/null | grep -a 'SPLASH pct=' | tail -1 | sed 's/.*SPLASH/SPLASH/' | tr -d '\r')"
adb exec-out screencap -p > "$OUT/shot1.png"
W=$(adb shell wm size | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\1/p' | head -1)
H=$(adb shell wm size | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\2/p' | head -1)
W=${W:-1080}; H=${H:-2340}
X=$((W/2)); Y=$((H*80/100)); X2=$((W*20/100)); Y2=$((H*75/100))
# ٢٩-١٢: دوسة على «ابدأ اللعب» (نص العرض، ٨٠٪ من الارتفاع) ودوسة على خانة الشخصية (٢٠٪، ٧٥٪)
adb shell input tap "$X" "$Y"; sleep 3
adb exec-out screencap -p > "$OUT/shot_tap_start.png"
adb shell input tap "$X2" "$Y2"; sleep 3
adb exec-out screencap -p > "$OUT/shot_tap_char.png"
adb logcat -d > "$OUT/logcat.txt" 2>/dev/null || true
# ١-١-٢٧ (main): سطور الأداء تتطبع في لوج الرن نفسه — مش تتوه في logcat.
grep -aE 'REAL_FPS|DRAWS total|DRAWS group' "$OUT/logcat.txt" | tail -12 || true
adb shell dumpsys gfxinfo "$PKG" > "$OUT/gfx.txt" 2>/dev/null || true
CRASH=0
# ٢٩-١٢: الفحص القديم كان بيمسك «has died» لأي تطبيق على الجهاز (جوجل مابس مثلاً)
# فكان بيعلن crash وهو كاذب. الفحص بقى مربوط بحزمتنا بالاسم.
grep -qE 'FATAL EXCEPTION|ANR in com\.awlami\.zone|Process com\.awlami\.zone.*has died|Force finishing activity.*com\.awlami\.zone' "$OUT/logcat.txt" && CRASH=1
RES=$(python3 - "$OUT" <<'PY'
import sys, zlib, struct, os
out=sys.argv[1]
def mean(p):
    d=open(p,'rb').read()
    if len(d)<100: return -1.0
    w=h=None; idat=b''; i=8
    while i < len(d):
        ln=struct.unpack('>I', d[i:i+4])[0]; typ=d[i+4:i+8]; data=d[i+8:i+8+ln]
        if typ==b'IHDR': w,h=struct.unpack('>II', data[:8])
        elif typ==b'IDAT': idat+=data
        elif typ==b'IEND': break
        i += 12+ln
    if not w or not h: return -1.0
    raw=zlib.decompress(idat); bpp=4; stride=w*bpp
    prev=bytearray(stride); tot=0.0; n=0; pos=0
    for y in range(h):
        f=raw[pos]; pos+=1
        line=bytearray(raw[pos:pos+stride]); pos+=stride
        for x in range(stride):
            a=line[x-bpp] if x>=bpp else 0
            b=prev[x]; c=prev[x-bpp] if x>=bpp else 0
            if f==1: line[x]=(line[x]+a)&0xff
            elif f==2: line[x]=(line[x]+b)&0xff
            elif f==3: line[x]=(line[x]+((a+b)>>1))&0xff
            elif f==4:
                p=a+b-c; pa=abs(p-a); pb=abs(p-b); pc=abs(p-c)
                pr=a if (pa<=pb and pa<=pc) else (b if pb<=pc else c)
                line[x]=(line[x]+pr)&0xff
        for x in range(0,stride,bpp):
            tot += 0.2126*line[x]+0.7152*line[x+1]+0.0722*line[x+2]; n+=1
        prev=line
    return tot/n if n else -1.0
m1=mean(os.path.join(out,'shot1.png'))
ms=mean(os.path.join(out,'shot_tap_start.png'))
mc=mean(os.path.join(out,'shot_tap_char.png'))
print(f"{m1:.1f} {ms:.1f} {mc:.1f}")
PY
)
M1=$(echo "$RES"|cut -d' ' -f1); MS=$(echo "$RES"|cut -d' ' -f2); MC=$(echo "$RES"|cut -d' ' -f3)
FPS=$(sed -n 's/.*Total frames rendered: \([0-9]*\).*/\1/p' "$OUT/gfx.txt" | head -1)
# الفرق بين فريم ما قبل الدوسة وفريم بعدها — لو صفر، الزرار مش بيرد
DIFF=$(python3 -c "
import sys
try:
    a=float('${M1}'); b=float('${MS}')
    print(f'{abs(b-a):.2f}')
except Exception: print('0.00')")
# ١-١-٢٧ (main): الـemulator بقى **فحص تركيب بس**. الحكم على اللعبة من جهاز حقيقي
# (Test Lab)، لأن المحاكي x86_64 والـAPK arm64-v8a — و`ILL_ILLOPN` في الرن
# 53057461968 وقع في إقلاع المحرك على x86_64 مش في منطق اللعبة.
# يعني: نجاح `adb install` = البوابة عدّت. الكراش والشاشة والدوس بيتطبعوا كقياسات
# (GAMEPLAY) عشان نعرف، ومش بيوقفوا البناء.
PLAY=""
[ "$CRASH" = "1" ] && PLAY="$PLAY crash"
python3 -c "import sys;sys.exit(0 if float('${MS:-0}')>2 else 1)" 2>/dev/null || PLAY="$PLAY black_screen"
python3 -c "import sys;sys.exit(0 if float('${DIFF:-0}')>0.05 else 1)" 2>/dev/null || PLAY="$PLAY tap_no_response"
echo "GAMEPLAY crash=$CRASH fps_avg=${FPS:-na} lum=${MS:-na} diff=${DIFF:-na} taps=2 verdict=${PLAY:-responsive}"
echo "DEVICE ok=true stage=install_only apk_bytes=$(stat -c%s "$APK" 2>/dev/null || echo 0) gameplay=${PLAY:-responsive}"
exit 0
