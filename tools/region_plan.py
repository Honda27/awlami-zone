#!/usr/bin/env python3
"""خطة توزيع الأصول على كل الخريطة — منطقة ← قطع ← عدد. الأرقام من data/map_masaken_el_salam.json."""
import json, sys, math

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
d = json.load(open(ROOT + "/data/map_masaken_el_salam.json", encoding="utf-8"))
blds = d["buildings"]
ex, ez = d["extent_m"]
cx = [sum(p[0] for p in b["poly"]) / len(b["poly"]) for b in blds]
cz = [sum(p[1] for p in b["poly"]) / len(b["poly"]) for b in blds]
print("extent=", ex, ez, "buildings=", len(blds))
print("x=", round(min(cx), 1), round(max(cx), 1), " z=", round(min(cz), 1), round(max(cz), 1))

# ٤×٥ شبكة — كل خلية منطقة
NX, NZ = 4, 5
x0, x1 = min(cx), max(cx); z0, z1 = min(cz), max(cz)
grid = {}
for i in range(len(blds)):
    gx = min(NX - 1, int((cx[i] - x0) / (x1 - x0 + 1e-6) * NX))
    gz = min(NZ - 1, int((cz[i] - z0) / (z1 - z0 + 1e-6) * NZ))
    grid.setdefault((gx, gz), []).append(i)

rows = []
for gz in range(NZ):
    for gx in range(NX):
        idx = grid.get((gx, gz), [])
        if not idx:
            continue
        mx = sum(cx[i] for i in idx) / len(idx)
        mz = sum(cz[i] for i in idx) / len(idx)
        rows.append({"gx": gx, "gz": gz, "n": len(idx), "x": round(mx, 1), "z": round(mz, 1),
                     "tri_area": round(sum(blds[i]["area_m2"] for i in idx))})
rows.sort(key=lambda r: -r["n"])
print("\nregion  buildings  center_x  center_z  built_m2")
for k, r in enumerate(rows, 1):
    r["id"] = "R%02d" % k
    print(f'{r["id"]}  {r["n"]:5d}  {r["x"]:9.1f}  {r["z"]:9.1f}  {r["tri_area"]:9d}')

json.dump({"regions": rows, "grid": [NX, NZ]}, open(ROOT + "/data/region_plan.json", "w"), ensure_ascii=False, indent=1)
print("\nwrote data/region_plan.json regions=", len(rows))
