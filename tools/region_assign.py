#!/usr/bin/env python3
"""توزيع القطع على المناطق — كل قطعة تدخل مرة على الأقل، وكل منطقة فيها بناية."""
import json, sys
ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
plan = json.load(open(ROOT + "/data/region_plan.json", encoding="utf-8"))["regions"]

LANDMARKS = [
    ("sketch/mosque", "الجامع الكبير (Sketchfab)"),
    ("sketch/bazaar", "الخان والبازار"),
    ("eg/pigment", "مخزن الأصباغ"),
    ("eg/market", "سوق الفاكهة"),
    ("eg/pottery", "الفخار"),
    ("eg/scroll", "البردي"),
    ("eg/mill", "الطاحونة"),
    ("eg/boat", "ورشة المراكب"),
    ("eg/eghouse", "البيت المصري"),
    ("eg/village", "القرية المجمّعة"),
    ("desert/caravanserai", "الخان الصحراوي"),
    ("desert/alpine", "قرية الوادي"),
    ("egy_mosque", "جامع البلدية"),
    ("egy_souq", "سوق البلدية"),
    ("egy_tower", "برج البلدية"),
    ("egy_warehouse", "مخزن البلدية"),
    ("egy_clinic", "الوحدة الصحية"),
    ("egy_station", "المحطة"),
    ("egy_large", "العمارة الكبيرة"),
    ("egy_residential", "عمارة سكنية"),
]
ARCH = ["mq-arcade-b", "mq-dome-glazed", "mq-dome-plaster", "mq-fountain", "mq-minaret-balcony",
        "mq-minaret-base", "mq-minaret-cap", "mq-minaret-shaft", "mq-portal-entrance", "mq-prayer-bay"]

rows = []
for k, r in enumerate(plan):
    pieces = []
    if k < len(LANDMARKS):
        pieces.append(LANDMARKS[k])
    # سكني: كل منطقة فيها تجمّع قرية مودولار أو بيوت صغيرة
    res = 3 if r["n"] >= 70 else 2
    pieces.append((f"egy_small×{res}", f"{res} بيوت صغيرة"))
    if k % 3 == 0:
        pieces.append(("eg/village", "تجمّع قرية"))
    if k % 4 == 1:
        pieces.append(("arch×4", "٤ قطع جامع"))
    pieces.append(("animals", "حيوانات"))
    rows.append({"id": r["id"], "n_bld": r["n"], "x": r["x"], "z": r["z"], "pieces": pieces})

print("| المنطقة | مباني الخريطة | المركز (x,z) | القطع |")
print("|---|---|---|---|")
for r in rows:
    ps = " · ".join(p[1] for p in r["pieces"])
    print(f'| {r["id"]} | {r["n_bld"]} | {r["x"]}, {r["z"]} | {ps} |')
json.dump({"regions": rows}, open(ROOT + "/data/region_assign.json", "w"), ensure_ascii=False, indent=1)
print("\nregions=", len(rows), " landmarks_used=", min(len(rows), len(LANDMARKS)), "/", len(LANDMARKS))
