#!/usr/bin/env python3
"""U-GRADLE-1 v2 (Unity/Android) · مين بيجرّ androidx.core 1.15 على AGP 7.4.2 — والحل الصحيح.

المصدر (٣١ ديسمبر): `com.unity.purchasing 5.6.2` → `IAPAndroidDependencies.cs` →
`com.android.billingclient:billing:9.0.0` → POM بيثبّت `androidx.core:1.15.0` → D8 في AGP 7.4.2 بيقع
(AGP 8.5 notes · Issue #266599585 «missing nest members»).

الحلول المقبولة (بترتيب الأفضلية):
  1) تنزيل `com.unity.purchasing` لأقل من 5.6 (billing < 9 → POM مش بيثبّت core) — أنضف: سطر واحد، صفر قوالب
  2) تثبيت صريح `androidx.core` ≤ 1.13.1 (force في mainTemplate.gradle **و** *Dependencies.xml)

الحكم:
  PASS = فيه تثبيت ≤1.13.1 (path=pin) · أو purchasing < 5.6/غايب (path=purchasing)
  FAIL = مفيش الاتنين
كود الخروج: 0 · 1 FAIL · 2 UNCERTAIN (AGP 8.x) · 3 INCOMPLETE
الاستخدام: python3 gate/u_gradle.py --root <unity_project>
"""
import sys, os, re, glob, json

SAFE_CORE = (1, 13, 1)
SAFE_PURCHASING = (5, 6, 0)

def ver(s):
    try:
        parts = [int(x) for x in re.findall(r"\d+", s)[:3]]
        while len(parts) < 3:
            parts.append(0)
        return tuple(parts)
    except Exception:
        return (0, 0, 0)

def read(p):
    try:
        return open(p, encoding="utf-8", errors="replace").read()
    except OSError:
        return ""

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    files = []
    for pat in ("Assets/Plugins/Android/**/*.gradle", "Assets/Plugins/Android/*.properties",
                "ProjectSettings/*.asset"):
        files += glob.glob(os.path.join(root, pat), recursive=True)

    agp = compile_sdk = None
    pins = []
    read_n = 0
    for p in files:
        txt = read(p)
        if not txt:
            continue
        read_n += 1
        m = re.search(r"com\.android\.tools\.build:gradle:([0-9.]+)", txt)
        if m:
            agp = m.group(1)
        m = re.search(r"compileSdk(?:Version)?\s*[= ]\s*(\d+)", txt)
        if m:
            compile_sdk = int(m.group(1))
        for m in re.finditer(r"force\s+['\"]androidx\.core:core(?:-ktx)?:([0-9.]+)['\"]", txt):
            pins.append(m.group(1))

    # 31-12: compileSdk وAGP من إعدادات المشروع نفسها، مش "?" — الرقم الفاضي مش رقم.
    ps = read(os.path.join(root, "ProjectSettings", "ProjectSettings.asset"))
    m = re.search(r"AndroidTargetSdkVersion:\s*(\d+)", ps)
    target_sdk = int(m.group(1)) if m else None
    m = re.search(r"AndroidMinSdkVersion:\s*(\d+)", ps)
    min_sdk = int(m.group(1)) if m else None
    if compile_sdk is None and target_sdk:
        compile_sdk = target_sdk          # في يونيتي 2022.3 الاتنين بيقروا من نفس الإعداد

    pv = read(os.path.join(root, "ProjectSettings", "ProjectVersion.txt"))
    m = re.search(r"m_EditorVersion:\s*([0-9.]+[a-z]?[0-9]*)", pv)
    editor = m.group(1) if m else None
    # AGP اللي بييجي مع كل نسخة محرر (يونيتي بيحدده من نسخته، مش من الريبو)
    AGP_BY_EDITOR = {"2019.4": "3.6.0", "2020.3": "4.0.1", "2021.3": "7.1.2",
                     "2022.3": "7.4.2", "6000.0": "8.7.0", "6000.1": "8.7.0"}
    agp_expected = None
    if editor:
        mm = ".".join(editor.split(".")[:2])
        agp_expected = AGP_BY_EDITOR.get(mm)
    if agp is None and agp_expected:
        agp = agp_expected + "*"   # * = متوقع من إصدار المحرر، مش مقروء من ملف

    purchasing = None
    man = os.path.join(root, "Packages", "manifest.json")
    try:
        deps = json.load(open(man, encoding="utf-8")).get("dependencies", {})
        purchasing = deps.get("com.unity.purchasing")
    except Exception:
        pass

    pin_ok = any(ver(p) <= SAFE_CORE for p in pins)
    purch_ok = purchasing is None or ver(purchasing) < SAFE_PURCHASING
    agp_major = int(agp.split(".")[0]) if agp else None

    path = "pin" if pin_ok else ("purchasing" if purch_ok else "none")
    if pin_ok or purch_ok:
        status, code = "PASS", 0
    else:
        status, code = "FAIL", 1
    if agp_major and agp_major >= 8:
        status, code = "UNCERTAIN", 2
    if not files and purchasing is None:
        status, code = "INCOMPLETE", 3

    print("GRADLE_GATE files_read=%d agp=%s compileSdk=%s targetSdk=%s minSdk=%s editor=%s purchasing=%s core_pins=%s path=%s status=%s"
          % (read_n, agp or "?", (compile_sdk if compile_sdk else ("auto" if target_sdk == 0 else "?")), ("auto(0)" if target_sdk == 0 else (target_sdk or "?")),
             min_sdk or "?", editor or "?", purchasing or "absent",
             ",".join(sorted(set(pins))) or "none", path, status))
    if compile_sdk is None and target_sdk == 0:
        print("  compileSdk=auto: ProjectSettings AndroidTargetSdkVersion=0 يعني «أعلى SDK مثبّت على جهاز البناء» — بيتحدد وقت البناء")
    if agp and agp.endswith("*"):
        print("  agp=%s متوقع من إصدار المحرر %s (يونيتي بيحدده، مش الريبو) — مش مقروء من ملف" % (agp.rstrip("*"), editor))
    if status == "FAIL":
        print("  إصلاح: نزّل com.unity.purchasing لأقل من 5.6 (billing < 9) — أنضف من force — أو اثبّت androidx.core ≤1.13.1 في مكانين")
    if path == "purchasing" and purchasing:
        print("  المسار: purchasing %s → billing < 9 → مفيش androidx.core 1.15 في الشجرة" % purchasing)
    return code

if __name__ == "__main__":
    sys.exit(main())
