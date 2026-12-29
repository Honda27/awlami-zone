#!/bin/bash
# device_gate.sh — بوابة الجهاز: تفتح الـAPK على محاكي أندرويد وتصوّره وتقيسه.
# تفشل لو: التطبيق وقع · الشاشة سودة · مفيش فريم اتغير في ٤٥ ثانية.
# تطبع سطر واحد: DEVICE ok=true/false fps_avg=.. crash=.. lum=.. diff=..
# الاستخدام: device_gate.sh <apk> <outdir> [activity]
set -u
APK="${1:?apk}"; OUT="${2:-/tmp/device}"; ACT="${3:-com.awlami.zone/com.godot.game.GodotApp}"
PKG="com.awlami.zone"
mkdir -p "$OUT"
adb wait-for-device
adb shell input keyevent 82 >/dev/null 2>&1 || true
adb install -r "$APK" > "$OUT/install.txt" 2>&1 || { echo "DEVICE ok=false crash=install_failed"; exit 1; }
adb logcat -c >/dev/null 2>&1 || true
adb shell am start -n "$ACT" > "$OUT/start.txt" 2>&1 || true
sleep 45
adb exec-out screencap -p > "$OUT/shot1.png"
sleep 6
adb exec-out screencap -p > "$OUT/shot2.png"
adb logcat -d > "$OUT/logcat.txt" 2>/dev/null || true
adb shell dumpsys gfxinfo "$PKG" > "$OUT/gfx.txt" 2>/dev/null || true
CRASH=0
grep -qE 'FATAL EXCEPTION|has died|ANR in' "$OUT/logcat.txt" && CRASH=1
RES=$(python3 - "$OUT" <<'PY'
import sys, zlib, struct, os
out=sys.argv[1]
def png_mean(p):
    d=open(p,'rb').read()
    if len(d)<100: return -1
    # فك PNG بسيط: نستخدم zlib على IDAT مع فلترة بايت لكل سطر
    import re
    w=h=None; idat=b''
    i=8
    while i < len(d):
        ln=struct.unpack('>I', d[i:i+4])[0]; typ=d[i+4:i+8]; data=d[i+8:i+8+ln]
        if typ==b'IHDR': w,h=struct.unpack('>II', data[:8])
        elif typ==b'IDAT': idat+=data
        elif typ==b'IEND': break
        i += 12+ln
    if not w or not h: return -1
    raw=zlib.decompress(idat)
    bpp=4
    stride=w*bpp
    prev=bytearray(stride); tot=0; n=0
    pos=0
    for y in range(h):
        f=raw[pos]; pos+=1
        line=bytearray(raw[pos:pos+stride]); pos+=stride
        for x in range(stride):
            a=line[x-bpp] if x>=bpp else 0
            b=prev[x]
            c=prev[x-bpp] if x>=bpp else 0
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
    return tot/n if n else -1
m1=png_mean(os.path.join(out,'shot1.png')); m2=png_mean(os.path.join(out,'shot2.png'))
print(f"{m1:.1f} {m2:.1f} {abs(m2-m1):.1f}")
PY
)
LUM=$(echo "$RES" | cut -d' ' -f2); DIFF=$(echo "$RES" | cut -d' ' -f3)
FPS=$(sed -n 's/.*Total frames rendered: \([0-9]*\).*/\1/p' "$OUT/gfx.txt" | head -1)
OK=true; WHY=""
[ "$CRASH" = "1" ] && { OK=false; WHY="$WHY crash"; }
python3 -c "import sys; sys.exit(0 if float('${LUM:-0}')>2 else 1)" 2>/dev/null || { OK=false; WHY="$WHY black_screen"; }
python3 -c "import sys; sys.exit(0 if float('${DIFF:-0}')>0.05 else 1)" 2>/dev/null || { OK=false; WHY="$WHY no_frame_change"; }
echo "DEVICE ok=$OK fps_avg=${FPS:-na} crash=$CRASH lum=${LUM:-na} diff=${DIFF:-na} why=${WHY:-none}"
[ "$OK" = "true" ]
