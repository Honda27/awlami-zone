#!/usr/bin/env python3
"""حجم الحمولة اللي فلتر تصدير أندرويد بيختارها من الشجرة (مش حجم الـAPK نفسه).
الاستخدام: python3 tools/export_size.py [preset_index]
"""
import fnmatch, os, sys, re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
idx = sys.argv[1] if len(sys.argv) > 1 else "1"

def preset(i):
    txt = open(os.path.join(ROOT, "export_presets.cfg"), encoding="utf-8").read()
    m = re.search(r"\[preset\.%s\]\n(.*?)\n\[preset\.%s\.options\]" % (i, i), txt, re.S)
    block = m.group(1)
    def get(k):
        mm = re.search(r'^%s="(.*)"$' % k, block, re.M)
        return mm.group(1) if mm else ""
    return get("include_filter"), get("exclude_filter")

inc, exc = preset(idx)
exts = [e.strip().lstrip("*") for e in inc.split(",") if e.strip().startswith("*.")]
excls = [e.strip() for e in exc.split(",") if e.strip()]
skip_dirs = {".godot", ".git", "build"}

n = tot = 0
by_ext = {}
for dp, dn, fs in os.walk(ROOT):
    rel = os.path.relpath(dp, ROOT)
    parts = [] if rel == "." else rel.split(os.sep)
    if parts and parts[0] in skip_dirs:
        dn[:] = []; continue
    dn[:] = [d for d in dn if not (not parts and d in skip_dirs)]
    for f in fs:
        p = os.path.join(dp, f)
        r = os.path.relpath(p, ROOT).replace(os.sep, "/")
        if not any(r.endswith(e) for e in exts): continue
        def _m(pat, path):
            rx = "^" + re.escape(pat).replace(r"\*", ".*").replace(r"\?", ".") + "$"
            return re.match(rx, path) is not None
        if any(_m(x, r) for x in excls): continue
        sz = os.path.getsize(p)
        n += 1; tot += sz
        e = os.path.splitext(f)[1].lower()
        by_ext[e] = by_ext.get(e, 0) + sz
print("EXPORT_PAYLOAD preset=%s files=%d bytes=%d mb=%.1f" % (idx, n, tot, tot / 1048576))
for e, s in sorted(by_ext.items(), key=lambda x: -x[1])[:8]:
    print("   %-8s %.1f MB" % (e, s / 1048576))
