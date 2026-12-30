#!/usr/bin/env python3
"""gate/glb_anims.py — يقرا ملف GLB ويطلّع عدد الأنيميشن وأسماهم والعظام.

مش محتاج محرك ولا Godot: بيقرا هيدر GLB وجزء JSON جواه (glTF 2.0).
الاستخدام:
  python3 gate/glb_anims.py FILE [FILE...]
  python3 gate/glb_anims.py --json FILE [FILE...]

المخرج لكل ملف سطر:
  NAME<TAB>anims=N<TAB>joints=M<TAB>clips=a,b,c
exit 1 لو أي ملف مش GLB صالح أو مالوش جزء JSON.
"""
import json
import os
import struct
import sys

GLB_MAGIC = 0x46546C67
CHUNK_JSON = 0x4E4F534A


def glb_json(path):
    with open(path, "rb") as f:
        head = f.read(12)
        if len(head) < 12:
            raise ValueError("ملف أقصر من هيدر GLB")
        magic, _ver, _length = struct.unpack("<III", head)
        if magic != GLB_MAGIC:
            raise ValueError("مش GLB (magic غلط)")
        while True:
            h = f.read(8)
            if len(h) < 8:
                break
            clen, ctype = struct.unpack("<II", h)
            data = f.read(clen)
            if ctype == CHUNK_JSON:
                return json.loads(data.decode("utf-8"))
    raise ValueError("مفيش جزء JSON جوه الـGLB")


def measure(path):
    j = glb_json(path)
    anims = [a.get("name", "?") for a in j.get("animations", [])]
    skins = j.get("skins", [])
    joints = len(skins[0].get("joints", [])) if skins else 0
    return {"file": path, "name": os.path.basename(path), "anims": len(anims),
            "joints": joints, "clips": anims}


def main(argv):
    as_json = "--json" in argv
    files = [a for a in argv if not a.startswith("--")]
    if not files:
        print(__doc__.strip())
        return 1
    out, bad = [], 0
    for p in files:
        try:
            out.append(measure(p))
        except Exception as e:  # ملف تالف = فشل، مش صفر
            bad += 1
            if as_json:
                out.append({"file": p, "name": os.path.basename(p), "error": str(e)})
            else:
                print("%s\tERROR\t%s" % (os.path.basename(p), e))
    if as_json:
        print(json.dumps(out, ensure_ascii=False, indent=1))
    else:
        for r in out:
            if "error" in r:
                continue
            print("%s\tanims=%d\tjoints=%d\tclips=%s" % (r["name"], r["anims"], r["joints"], ",".join(r["clips"])))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
