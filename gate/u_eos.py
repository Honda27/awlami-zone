#!/usr/bin/env python3
"""U-EOS-1 (Unity) · حالة EOS على أندرويد: الـdefine والإعداد.

المرجع الرسمي (EOS-Contrib/eos_plugin_for_unity · Documentation~/disable_plugin_per_platform.md):
  EOS_DISABLE بيقفل: سكربتات EOS SDK · سكربتات العينات (ما عدا EOSHostManager) ·
  أي IPreprocessBuildWithReport (يعني EOSConfigBuildValidator مش بيشتغل) · كل وظائف EOSManager
  (المكوّن بيفضل موجود بس فاضي). والـDLL ممكن يتحمّل برضه.

الحكم:
  FAIL      = الـdefine مش في تعريفات أندرويد والإعداد ناقص → البناء هيقع زي #٨
  PASS-OFF  = الـdefine موجود (EOS مقفول بشكل مقصود)
  UNCERTAIN = الـdefine مش موجود والإعداد كامل → EOS شغال، يتأكد إن ده المقصود
كود الخروج: 0 · 1 FAIL · 2 UNCERTAIN · 3 INCOMPLETE
الاستخدام: python3 gate/u_eos.py --root <project>
"""
import sys, os, re, glob, json

FIELDS = ["ProductName", "ProductId", "SandboxId", "DeploymentId", "ClientId", "ClientSecret"]

def android_defines(root):
    p = os.path.join(root, "ProjectSettings", "ProjectSettings.asset")
    try:
        txt = open(p, encoding="utf-8", errors="replace").read()
    except OSError:
        return None
    m = re.search(r"scriptingDefineSymbols:\s*\n((?:\s+\w+:.*\n)+)", txt)
    if not m:
        return {}
    out = {}
    for ln in m.group(1).splitlines():
        if ":" in ln:
            k, v = ln.split(":", 1)
            out[k.strip()] = [d for d in v.strip().split(";") if d]
    return out

def find_config(root):
    best = None
    for p in glob.glob(os.path.join(root, "Assets", "**", "*.asset"), recursive=True):
        try:
            if os.path.getsize(p) > 512 * 1024:
                continue
            txt = open(p, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        if "SandboxId" in txt and "ProductId" in txt and "ClientId" in txt:
            empty = [f for f in FIELDS if not re.search(r"%s:\s*\S+" % f, txt)]
            return os.path.relpath(p, root), empty
    return best, []

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    defs = android_defines(root)
    if defs is None:
        print("EOS_GATE FAIL reason=no_ProjectSettings.asset read=0")
        return 3
    android = defs.get("Android") or defs.get("Android " ) or []
    has = "EOS_DISABLE" in android
    cfg, empty = find_config(root)
    # المشروع اللي مالوش EOS خالص: البوابة مش بتشهد، مش FAIL
    eos_pkg = False
    try:
        deps = json.load(open(os.path.join(root, "Packages", "manifest.json"), encoding="utf-8")).get("dependencies", {})
        eos_pkg = any("eos" in d.lower() for d in deps)
    except Exception:
        pass
    eos_present = eos_pkg or cfg is not None or any("EOSManager" in (open(p, encoding="utf-8", errors="ignore").read() if os.path.isfile(p) else "") for p in glob.glob(os.path.join(root, "Assets", "**", "*.cs"), recursive=True)[:200])
    if not eos_present and "EOS_DISABLE" not in android:
        print("EOS_GATE platforms=0 eos_in_project=false status=SKIP (المشروع مالوش EOS — البوابة مش بتشهد)")
        return 0
    complete = cfg is not None and not empty

    if not has and not complete:
        status, code = "FAIL", 1
    elif has:
        status, code = "PASS-OFF", 0
    else:
        status, code = "UNCERTAIN", 2

    print("EOS_GATE platforms=%d android_defines=%d eos_disable=%s config=%s empty_fields=%s status=%s"
          % (len(defs), len(android), str(has).lower(), cfg or "-", ",".join(empty) or "0", status))
    if not has and not complete:
        print("  إصلاح فوري: أضف EOS_DISABLE لتعريفات أندرويد (Player > Android > Scripting Define Symbols)")
    if has:
        print("  ملاحظة: EOS مقفول — اللوبي/الدخول عبر EOS مش شغال في البناء ده")
    return code

if __name__ == "__main__":
    sys.exit(main())
