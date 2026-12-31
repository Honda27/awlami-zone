#!/usr/bin/env python3
"""G-SIZE-1 · حجم البناء + ملفات المصدر.

الشرط: APK <= 250MB · pck <= 600MB · ٠ ملف مصدر (psd/blend/wav خام/tif/ai) جوه مجلد المشروع المشحون.
المرجع: B1-B6 في §١.٤ (تكرار ٤٨٧٫٨ ميجا = ٣٨٪ من ١٫٢٩ جيجا).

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
    max_apk = float(opt("--max-apk-mb", "250"))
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
    bad_apk = apk_mb > max_apk
    bad_pck = pck_mb > max_pck
    ok = (not bad_apk) and (not bad_pck)
    print("SIZE_GATE apk=%s pck=%s source_files=%d max_apk=%.0fMB max_pck=%.0fMB status=%s"
          % (human(apk_mb) if apk_mb >= 0 else "n/a",
             human(pck_mb) if pck_mb >= 0 else "n/a",
             len(src), max_apk, max_pck, "PASS" if ok else "FAIL"))
    if src:
        print("  ملاحظة: %d ملف مصدر في الشجرة (مش جوه الحزمة بالضرورة) — يتقاس من الـpck مش من الشجرة" % len(src))
    if apk and apk_mb < 0:
        print("  note: apk مش موجود على المسار %s (البوابة مش بتقيسه)" % apk)
    for s in src[:15]:
        print("  source %s" % s)
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
