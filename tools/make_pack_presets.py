#!/usr/bin/env python3
"""بيصلّح بريسيتس الحزم: export_filter=customized + export_files بقائمة الملفات الحقيقية.
Godot في وضع "custom" بياخد export_files بس — وinclude_filter مش بيحدد حاجة،
وعشان كده كل حزمة كانت بتطلع ~810 ميجا (المشروع كله).
"""
import os, re, glob, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CFG = os.path.join(ROOT, "export_presets.cfg")
DIRS = {
    "pack-characters": "models/char",
    "pack-weapons": "models/guns",
    "pack-vehicles": "models/plane",
    "pack-buildings": "models/buildings",
}

def files_for(d):
    out = []
    for p in glob.glob(os.path.join(ROOT, d, "**", "*"), recursive=True):
        if os.path.isfile(p) and not p.endswith((".import", ".uid")):
            out.append("res://" + os.path.relpath(p, ROOT).replace(os.sep, "/"))
    return sorted(out)

txt = open(CFG, encoding="utf-8").read()
for name, d in DIRS.items():
    i = txt.find('name="%s"' % name)
    if i < 0:
        print("PACK missing preset", name); continue
    start = txt.rfind("[preset.", 0, i)
    end = txt.find("[preset.", i)
    block = txt[start:end]
    fl = files_for(d)
    total = sum(os.path.getsize(os.path.join(ROOT, f[6:])) for f in fl)
    nb = re.sub(r'export_filter="[^"]*"', 'export_filter="customized"', block)
    arr = 'export_files=PackedStringArray(%s)' % ", ".join('"%s"' % f for f in fl)
    if "export_files=" in nb:
        nb = re.sub(r'export_files=PackedStringArray\([^)]*\)', arr, nb)
    else:
        nb = nb.replace('export_filter="customized"', 'export_filter="customized"\n' + arr, 1)
    txt = txt[:start] + nb + txt[end:]
    print("PACK %-16s dir=%-18s files=%-5d mb=%.1f" % (name, d, len(fl), total / 1048576))
open(CFG, "w", encoding="utf-8").write(txt)
print("PACKS written")
