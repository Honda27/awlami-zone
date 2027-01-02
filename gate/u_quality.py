#!/usr/bin/env python3
"""U-QUALITY-1 (Unity) · مستويات الجودة للموبايل: shadowDistance <= 60 · cascades <= 2 · msaa <= 2 · vsync = 0.
الاستخدام: python3 gate/u_quality.py --root <project> [--max-shadow 60]
"""
import sys, os, re

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    max_shadow = float(a[a.index("--max-shadow") + 1]) if "--max-shadow" in a else 60.0
    p = os.path.join(root, "ProjectSettings", "QualitySettings.asset")
    try:
        txt = open(p, encoding="utf-8", errors="replace").read()
    except OSError:
        print("U_QUALITY_GATE files_read=0 status=INCOMPLETE (مفيش QualitySettings.asset — البوابة مش بتشهد)"); return 3
    blocks = re.split(r"\n  - serializedVersion", txt)
    levels = []
    for b in blocks[1:]:
        name = re.search(r"name:\s*(\S+)", b)
        if not name: continue
        d = re.search(r"shadowDistance:\s*([0-9.]+)", b); c = re.search(r"shadowCascades:\s*(\d+)", b)
        m = re.search(r"msaaSampleCount:\s*(\d+)", b); v = re.search(r"vSyncCount:\s*(\d+)", b)
        levels.append({"name": name.group(1), "dist": float(d.group(1)) if d else None,
                       "casc": int(c.group(1)) if c else None, "msaa": int(m.group(1)) if m else None,
                       "vsync": int(v.group(1)) if v else None})
    bad = [l for l in levels if (l["dist"] is not None and l["dist"] > max_shadow)
           or (l["casc"] is not None and l["casc"] > 2) or (l["msaa"] is not None and l["msaa"] > 2)
           or (l["vsync"] is not None and l["vsync"] != 0)]
    ok = bool(levels) and not bad
    print("U_QUALITY_GATE levels=%d max_shadow=%.0f bad=%d status=%s" % (len(levels), max_shadow, len(bad), "PASS" if ok else "FAIL"))
    if not levels:
        print("  note: read=0 — مفيش مستويات مقروءة (البوابة مش بتشهد)"); return 3
    for l in levels:
        print("  level %-14s shadowDistance=%s cascades=%s msaa=%s vsync=%s" % (l["name"], l["dist"], l["casc"], l["msaa"], l["vsync"]))
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
