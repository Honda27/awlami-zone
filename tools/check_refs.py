#!/usr/bin/env python3
"""بوابة المسارات: كل `res://...` في السكربتات والمشاهد لازم يكون موجود على الديسك.
usage: python3 tools/check_refs.py [--strict]   (بدون --strict: تحذير، exit 0)
"""
import os, re, subprocess, sys, collections

strict = "--strict" in sys.argv

def tracked():
    try:
        out = subprocess.run(["git", "ls-files"], capture_output=True, text=True).stdout
        return [l for l in out.splitlines() if l]
    except Exception:
        acc = []
        for root, dirs, fs in os.walk("."):
            dirs[:] = [d for d in dirs if d not in (".git", ".godot")]
            for f in fs:
                acc.append(os.path.relpath(os.path.join(root, f), "."))
        return acc

files = tracked()
present = set(files)
pat = re.compile(r'res://([^"\'\)\s]+)')
broken = collections.defaultdict(set)
for f in files:
    if not f.endswith((".gd", ".tscn", ".tres", ".cfg", ".godot")):
        continue
    if f.startswith("archive/"):
        continue
    try:
        txt = open(f, encoding="utf-8", errors="ignore").read()
    except Exception:
        continue
    for m in pat.finditer(txt):
        p = m.group(1)
        if p.endswith("/") or "%" in p or "*" in p or p.startswith(".godot/"):
            continue
        if p in present:
            continue
        broken[p].add(f)

total = sum(len(v) for v in broken.values())
print("REFS files=%d broken_paths=%d broken_refs=%d" % (len(files), len(broken), total))
for p in sorted(broken)[:40]:
    print("BROKEN res://%s <- %s" % (p, ",".join(sorted(broken[p])[:3])))
if strict and broken:
    sys.exit(1)
sys.exit(0)
