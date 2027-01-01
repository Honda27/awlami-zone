#!/usr/bin/env python3
"""بوابة الاستثناء: أي نمط في exclude_filter بتاع أندرويد بيمس موديلات، لازم يعدي فحصين:
  ١) صفر إشارة في scripts/ · data/ · *.tscn
  ٢) لو فيه إشارة → يفشل ويطبع المرجع
الاستخدام: python3 gate/exclude_check.py
"""
import re, glob, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def android_excludes():
    txt = open(os.path.join(ROOT, "export_presets.cfg"), encoding="utf-8").read()
    i = txt.index("[preset.1]"); j = txt.index("[preset.1.options]")
    m = re.search(r'exclude_filter="(.*)"', txt[i:j])
    return [p.strip() for p in m.group(1).split(",") if p.strip()]

def rx(pat):
    return re.compile("^" + re.escape(pat).replace("\\*", ".*").replace("\\?", ".") + "$")

def refs():
    out = set()
    files = (glob.glob(os.path.join(ROOT, "scripts/**/*.gd"), recursive=True)
             + glob.glob(os.path.join(ROOT, "data/**/*.json"), recursive=True)
             + glob.glob(os.path.join(ROOT, "*.tscn")))
    for f in files:
        try: txt = open(f, encoding="utf-8", errors="ignore").read()
        except Exception: continue
        for m in re.finditer(r"res://([A-Za-z0-9_\-./]+)", txt):
            out.add(m.group(1))
    return out

def main():
    r = refs(); bad = 0; checked = 0
    for pat in android_excludes():
        if not pat.startswith(("models/", "ph/", "guns_polyy/", "char/")):
            continue
        if pat.split("/")[0] not in ("models", "ph", "guns_polyy", "char"):
            continue
        rr = rx(pat); checked += 1
        hits = sorted(x for x in r if rr.match(x))
        if hits:
            bad += 1
            print("EXCLUDE_BAD pattern=%s refs=%d" % (pat, len(hits)))
            for h in hits[:5]:
                print("   REF ", h)
    print("EXCLUDE_CHECK patterns=%d bad=%d" % (checked, bad))
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main())
