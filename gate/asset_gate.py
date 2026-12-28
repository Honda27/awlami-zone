#!/usr/bin/env python3
"""بوابة الجودة: كل أصل بيدخل يتحسب — مثلثات · حجم تكسترة · ترخيص."""
import json, os, struct, sys, io
from PIL import Image

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
LIC = os.path.join(ROOT, "ASSET-LICENSES.md")

def license_rows(path):
    rows = {}
    if not os.path.exists(path):
        return rows
    for ln in open(path, encoding="utf-8"):
        ln = ln.strip()
        if not ln.startswith("|") or ln.startswith("|---") or ln.startswith("| family"):
            continue
        c = [x.strip() for x in ln.strip("|").split("|")]
        if len(c) >= 3:
            rows[c[0].lower()] = c[2]
    return rows

def glb_info(p):
    d = open(p, "rb").read()
    if len(d) < 20:
        return 0, [], 0
    ln = struct.unpack("<I", d[12:16])[0]
    js = json.loads(d[20:20 + ln])
    tris = 0
    for m in js.get("meshes", []):
        for pr in m.get("primitives", []):
            if "indices" in pr:
                tris += js["accessors"][pr["indices"]]["count"] // 3
            else:
                pos = pr["attributes"].get("POSITION")
                if pos is not None:
                    tris += js["accessors"][pos]["count"] // 3
    dims = []
    bin_off = 20 + ln + 8
    for im in js.get("images", [])[:4]:
        bv = im.get("bufferView")
        if bv is None:
            continue
        v = js["bufferViews"][bv]
        start = bin_off + v.get("byteOffset", 0)
        raw = d[start:start + v["byteLength"]]
        try:
            dims.append(Image.open(io.BytesIO(raw)).size)
        except Exception:
            pass
    return tris, dims, len(js.get("images", []))

def obj_info(p):
    tris = 0
    for ln in open(p, "r", errors="ignore"):
        if ln.startswith("f "):
            tris += len(ln.split()) - 3
    return tris, [], 0

def family(rel):
    top = rel.split(os.sep)[0]
    return top

lic = license_rows(LIC)
fams = {}
unlicensed = []
for dirpath, _, files in os.walk(os.path.join(ROOT, "models")):
    for f in files:
        ext = f.lower().rsplit(".", 1)[-1]
        if ext not in ("glb", "gltf", "obj", "fbx"):
            continue
        p = os.path.join(dirpath, f)
        rel = os.path.relpath(p, os.path.join(ROOT, "models"))
        fam = family(rel)
        try:
            if ext == "glb":
                tris, dims, ntex = glb_info(p)
            elif ext == "obj":
                tris, dims, ntex = obj_info(p)
            else:
                tris, dims, ntex = -1, [], 0
        except Exception as e:
            tris, dims, ntex = -2, [], 0
        rec = fams.setdefault(fam, {"files": 0, "tris": 0, "unmeasured": 0, "tex": 0,
                                    "max_tex": 0, "lic": lic.get(fam.lower(), "—")})
        rec["files"] += 1
        rec["tex"] += ntex
        if tris < 0:
            rec["unmeasured"] += 1
        else:
            rec["tris"] += tris
        for w, h in dims:
            rec["max_tex"] = max(rec["max_tex"], max(w, h))
        if rec["lic"] == "—":
            unlicensed.append(rel)

print("| العائلة | ملفات | مثلثات | غير مقاس | تكسترات | أقصى تكسترة | الترخيص |")
print("|---|---|---|---|---|---|---|")
tf = tt = tu = tn = 0
for fam in sorted(fams):
    r = fams[fam]
    tf += r["files"]; tt += r["tris"]; tu += r["unmeasured"]; tn += r["tex"]
    print(f"| {fam} | {r['files']} | {r['tris']:,} | {r['unmeasured']} | {r['tex']} | {r['max_tex']}px | {r['lic']} |")
print(f"| **الإجمالي** | **{tf}** | **{tt:,}** | **{tu}** | **{tn}** | | |")
print()
print("assets_without_license_family=", len(unlicensed))
for u in unlicensed[:20]:
    print("  -", u)
