#!/usr/bin/env python3
"""بوابة الفئات (وضع تحذير لحد ما كل فئة توصل >0).

- تطبع جدول الـ١٥ فئة: available · connected · المصدر · الحالة.
- تفشل **بس** لو فئة كانت `connected > 0` في الـbaseline ونزلت لصفر (تراجع).
- الفئات اللي لسه صفر تطلع PENDING، مش FAIL.

usage: python3 gate/categories.py [data/categories.json] [--baseline FILE]
"""
import json, os, sys

args = [a for a in sys.argv[1:]]
baseline_path = None
if "--baseline" in args:
    i = args.index("--baseline")
    baseline_path = args[i + 1]
    del args[i:i + 2]
path = args[0] if args else "data/categories.json"

data = json.load(open(path))
cats = data["categories"] if isinstance(data, dict) else data
REQUIRED = ["characters","buildings","vehicles","weapons","props","nature","textures","hdri",
            "audio_ambience","audio_sfx","ui","animations","vfx","terrain","decals"]

baseline = {}
if baseline_path is None:
    guess = os.path.join(os.path.dirname(path), "categories.baseline.json")
    baseline_path = guess if os.path.exists(guess) else None
if baseline_path and os.path.exists(baseline_path):
    bd = json.load(open(baseline_path))
    bl = bd["categories"] if isinstance(bd, dict) else bd
    baseline = {c["id"]: int(c.get("connected") or 0) for c in bl}

ids = [c["id"] for c in cats]
missing = [r for r in REQUIRED if r not in ids]
regressions = []
pending = []
for c in cats:
    conn = int(c.get("connected") or 0)
    was = baseline.get(c["id"], 0)
    if conn == 0:
        state = "PENDING" if was == 0 else "REGRESSION"
        if state == "REGRESSION":
            regressions.append(c["id"])
        else:
            pending.append(c["id"])
    else:
        state = "OK"
    print("CATEGORY %-16s available=%-6s in_apk=%-6s connected=%-4s source=%-24s %s"
          % (c["id"], c.get("available"), c.get("in_apk"), conn, (c.get("best_source") or "-")[:24], state))
print("GATE mode=warn categories=%d required=%d missing_ids=%d pending=%d regressions=%d"
      % (len(cats), len(REQUIRED), len(missing), len(pending), len(regressions)))
if missing:
    print("GATE missing ids:", ",".join(missing))
if pending:
    print("GATE pending:", ",".join(pending))
if regressions:
    print("GATE REGRESSION (كان >0 ونزل صفر):", ",".join(regressions))
sys.exit(1 if (missing or regressions) else 0)
