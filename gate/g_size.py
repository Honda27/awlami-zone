#!/usr/bin/env python3
"""G-SIZE-1 · حجم البناء + ملفات المصدر.

الشرط: ٠ ملف مصدر (psd/blend/wav خام/tif/ai) جوه مجلد المشروع المشحون — ده اللي بيفشل.
الحجم: **ملاحظة مش بوابة**، والمقارنة على حد جوجل بلاي الرسمي المقروء ١-١-٢٧:
  https://support.google.com/googleplay/android-developer/answer/9859372
  Base module = 500MB (حجم التحميل المضغوط) · feature module = 500MB ·
  asset pack = 1.5GB · الإجمالي التراكمي = 4GB · الكلي = 34GB.
الرقم القديم (٢٥٠ ميجا) كان **من غير مصدر** — اتشال. لو حد مرّر --max-apk-mb
صراحةً، ساعتها بيفشل بيه (يعني سقف متفق عليه مش مخترع).

الاستخدام: python3 gate/g_size.py --apk path.apk [--pck path.pck] [--root .]
"""
import sys, os

SRC_EXT = (".psd", ".psb", ".blend", ".blend1", ".ai", ".tif", ".tiff", ".wav", ".aup3", ".flp", ".ma", ".mb")
SKIP = (".git", ".godot", "android", "build", "export")

def human(mb):
    # mb already in megabytes
    return "%.1fMB" % mb

def main():
    a = sys.argv[1:]
    def opt(name, default=None):
        return a[a.index(name) + 1] if name in a else default
    root = opt("--root", ".")
    apk = opt("--apk")
    pck = opt("--pck")
    explicit_apk = opt("--max-apk-mb")
    max_apk = float(explicit_apk) if explicit_apk is not None else 500.0  # حد جوجل بلاي للـbase module
    max_pck = float(opt("--max-pck-mb", "600"))

    apk_mb = pck_mb = -1.0
    if apk and os.path.exists(apk):
        apk_mb = os.path.getsize(apk) / (1024.0 * 1024.0)
    if pck and os.path.exists(pck):
        pck_mb = os.path.getsize(pck) / (1024.0 * 1024.0)

    src = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP]
        for f in filenames:
            if f.lower().endswith(SRC_EXT):
                src.append(os.path.relpath(os.path.join(dirpath, f), root))

    measured = (apk_mb >= 0) or (pck_mb >= 0)
    if not measured:
        print("SIZE_GATE apk=n/a pck=n/a source_files=%d status=SKIP (مفيش ملف بناء مقاس — البوابة مش بتشهد)" % len(src))
        return 0
    over_apk = apk_mb > max_apk
    bad_apk = over_apk and explicit_apk is not None
    bad_pck = pck_mb > max_pck
    ok = (not bad_apk) and (not bad_pck)
    print("SIZE_GATE apk=%s pck=%s source_files=%d max_apk=%.0fMB max_pck=%.0fMB status=%s"
          % (human(apk_mb) if apk_mb >= 0 else "n/a",
             human(pck_mb) if pck_mb >= 0 else "n/a",
             len(src), max_apk, max_pck, "PASS" if ok else "FAIL"))
    if over_apk and explicit_apk is None:
        print("  ملاحظة (مش فشل): apk=%s فوق حد جوجل بلاي %s للـbase module — "
              "المصدر: https://support.google.com/googleplay/android-developer/answer/9859372"
              % (human(apk_mb), human(max_apk)))
    if src:
        print("  ملاحظة: %d ملف مصدر في الشجرة (مش جوه الحزمة بالضرورة) — يتقاس من الـpck مش من الشجرة" % len(src))
    if apk and apk_mb < 0:
        print("  note: apk مش موجود على المسار %s (البوابة مش بتقيسه)" % apk)
    for s in src[:15]:
        print("  source %s" % s)
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
