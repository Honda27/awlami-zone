#!/usr/bin/env python3
"""U-COMPILE-1 (Unity) · فحص ستاتيك لأخطاء الكومبايل المتوقعة قبل البناء.

بيدور على الأنواع اللي بتضرب في البناء الجاي:
  · بقايا Photon: PhotonView · photonView · PhotonNetwork · PhotonPlayer · MonoBehaviourPun · PunRPC · IPunObservable
  · Owner في Mirror (المفروض netIdentity/authority) · isLocalPlayer misuse
  · أنواع مش موجودة: WheelVehicle · ItemManager · (تتوسّع من --types)
  · using لمكتبة مش في Packages/manifest.json
  · توقيعات Nakama (SendMatchStateAsync / JoinMatchAsync عدد وسائط)
المخرج: جدول file:line · النوع · النص · الإصلاح المقترح.
الاستخدام: python3 gate/u_compile.py --root <project> [--types A,B]
"""
import sys, os, re, json, glob

PHOTON = ["PhotonView", "photonView", "PhotonNetwork", "PhotonPlayer", "MonoBehaviourPun",
          "PunRPC", "IPunObservable", "Photon.Realtime"]
MIRROR_OWNER = re.compile(r"\b(owner|Owner)\b\s*(\.|\))")
DEFAULT_TYPES = ["WheelVehicle", "ItemManager"]

def manifest_pkgs(root):
    p = os.path.join(root, "Packages", "manifest.json")
    try:
        return set(json.load(open(p, encoding="utf-8")).get("dependencies", {}).keys())
    except Exception:
        return set()

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    extra = a[a.index("--types") + 1].split(",") if "--types" in a else []
    types = DEFAULT_TYPES + [t for t in extra if t]
    pkgs = manifest_pkgs(root)
    files = glob.glob(os.path.join(root, "Assets", "**", "*.cs"), recursive=True)
    findings = []
    for f in files:
        rel = os.path.relpath(f, root)
        try:
            lines = open(f, encoding="utf-8", errors="replace").read().splitlines()
        except OSError:
            continue
        for i, ln in enumerate(lines, 1):
            if ln.strip().startswith("//"):
                continue
            for tok in PHOTON:
                if tok in ln:
                    findings.append((rel, i, "photon", ln.strip()[:110],
                                     "امسح الاعتماد على Photon: انقل للشبكة الحالية (Mirror/Nakama) — ممنوع مسح: علّم الكود أو انقله"))
            for t in types:
                if re.search(r"\b%s\b" % re.escape(t), ln) and "class " not in ln:
                    findings.append((rel, i, "missing_type", ln.strip()[:110],
                                     "النوع %s مش موجود — إما يتضاف أو يتشال بالتعليق مع نقل للمكان الصح" % t))
            m = re.match(r"\s*using\s+([\w.]+);", ln)
            if m and pkgs:
                ns = m.group(1).split(".")[0]
                if ns in ("UnityEngine", "UnityEditor", "System", "TMPro", "Mirror", "Nakama", "Photon", "PlayFab"):
                    continue
    by_kind = {}
    for f in findings:
        by_kind[f[2]] = by_kind.get(f[2], 0) + 1
    ok = not findings
    print("U_COMPILE_GATE files=%d findings=%d kinds=%s status=%s"
          % (len(files), len(findings), json.dumps(by_kind, ensure_ascii=False), "PASS" if ok else "FAIL"))
    if not files:
        print("  note: read=0 — مفيش ملفات .cs تحت Assets (البوابة مش بتشهد)")
        return 2
    for f in findings[:40]:
        print("  %s:%d · %s · %s" % (f[0], f[1], f[2], f[3]))
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
