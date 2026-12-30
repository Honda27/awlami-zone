#!/usr/bin/env python3
# texchk.py — بوابة التكستشرات: كل .import بيرفض لو الـremap بتاعه مش موجود في الكاش.
# ٣٠-١٢: السبب الجذري للألوان الفلات — .import بيطلب path.s3tc والكاش فيه ctex العادي بس،
# فـload() بترجع null و albedo_texture بيفضل فاضي والمادة بتترسم لون فلات.
# عدّادين منفصلين: live (اللي في اللعبة) و unused (addons-unused/* — مجلد ميت).
# live_null بس هو اللي بيفشل. unused_null بيظهر برقمه عشان محدش يخفيه.
# الاستخدام: texchk.py <project> [--warn]
import os, re, sys

proj = sys.argv[1] if len(sys.argv) > 1 else "."
strict = "--warn" not in sys.argv[2:]

def _resolve(proj, r):
    if r.startswith("res://"):
        r = r[6:]
    return os.path.join(proj, r.lstrip("/"))


live_total = live_ok = 0
unused_total = unused_ok = 0
live_null = []
unused_null = []

for root, dirs, files in os.walk(proj):
    parts = root.split(os.sep)
    if ".git" in parts or ".godot" in parts:
        continue
    for fn in files:
        if not fn.endswith(".import"):
            continue
        p = os.path.join(root, fn)
        rel = os.path.relpath(p, proj).replace(os.sep, "/")
        unused = rel.startswith("addons-unused/")
        if unused:
            unused_total += 1
        else:
            live_total += 1
        try:
            txt = open(p, encoding="utf-8", errors="replace").read()
        except OSError:
            (unused_null if unused else live_null).append(rel + ":unreadable")
            continue
        m = re.search(r'^\[remap\]\s*$(.*?)(?=^\[|\Z)', txt, re.S | re.M)
        remaps = []
        if m:
            for line in m.group(1).splitlines():
                mm = re.match(r'\s*path(?:\.\w+)?\s*=\s*"([^"]+)"', line)
                if mm:
                    remaps.append(mm.group(1))
        if not remaps:
            (unused_null if unused else live_null).append(rel + ":no_remap")
            continue
        # ٣٠-١٢: مسار الـremap في .import مكتوب `res://.godot/imported/...`، وos.path.join
        # بيلزق الـproj قدامه فيبقى `proj/res://...` — مسار مستحيل، فالعدّاد كان بيطلع
        # live_ok=0 على ٥٤١٤ تكستشر واللعبة بتعرضها عادي. المسار بيتشال منه res:// الأول.
        if any(os.path.exists(_resolve(proj, r)) for r in remaps):
            if unused:
                unused_ok += 1
            else:
                live_ok += 1
        else:
            (unused_null if unused else live_null).append(rel)

def short(lst, n=30):
    s = ", ".join(lst[:n])
    return s + (" ...(+%d)" % (len(lst) - n) if len(lst) > n else "")

print("TEXCHK live total=%d live_ok=%d live_null=%d [%s] unused_null=%d of=%d [%s]" % (
    live_total, live_ok, len(live_null), short(live_null),
    len(unused_null), unused_total, short(unused_null, 10)))

if live_null and strict:
    print("TEXCHK FAIL — %d تكستشر في اللعبة مش هتتحمّل، هتترسم لون فلات" % len(live_null))
    sys.exit(1)
if live_null:
    print("TEXCHK_WARN — %d تكستشر في اللعبة مش هتتحمل (وضع قياس، مش بوابة بناء)" % len(live_null))
sys.exit(0)
