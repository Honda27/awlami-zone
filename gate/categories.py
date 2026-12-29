#!/usr/bin/env python3
"""بوابة الفئات: تفشل لو أي فئة في data/categories.json عندها connected=0.
usage: python3 gate/categories.py [data/categories.json]
"""
import json, sys

path = sys.argv[1] if len(sys.argv) > 1 else "data/categories.json"
data = json.load(open(path))
cats = data["categories"] if isinstance(data, dict) else data
REQUIRED = ["characters","buildings","vehicles","weapons","props","nature","textures","hdri",
            "audio_ambience","audio_sfx","ui","animations","vfx","terrain","decals"]
ids = [c["id"] for c in cats]
missing = [r for r in REQUIRED if r not in ids]
zero = [c["id"] for c in cats if not c.get("connected")]
for c in cats:
    print("CATEGORY %-16s available=%-6s connected=%-6s %s" % (c["id"], c.get("available"), c.get("connected"), c.get("status","")))
print("GATE categories=%d required=%d missing_ids=%d zero_connected=%d" % (len(cats), len(REQUIRED), len(missing), len(zero)))
if missing:
    print("GATE missing ids:", ",".join(missing))
if zero:
    print("GATE zero:", ",".join(zero))
sys.exit(1 if (missing or zero) else 0)
