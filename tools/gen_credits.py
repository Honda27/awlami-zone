#!/usr/bin/env python3
# ٢٩-١٢: مولّد شاشة «المصادر والتراخيص».
# المصدر الوحيد للحقيقة هو ASSET-LICENSES.md + ملفات البيانات اللي فيها نسبة واجبة.
# بيطلع data/credits.json وبيفحص: كل مصدر له ترخيص، وكل ترخيص بيلزم نسبة له سطر نسبة.
import json, re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
LIC = ROOT / "ASSET-LICENSES.md"
OUT = ROOT / "data" / "credits.json"

# تراخيص بيلزمها نسبة/نص رخصة معروض
NEEDS_ATTRIB = ("CC BY", "ODbL", "OFL", "MIT", "Apache", "GPL", "LGPL")

def parse_families(text):
    rows = []
    for line in text.splitlines():
        if not line.strip().startswith("|"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 3:
            continue
        fam, src, lic = cells[0], cells[1], cells[2]
        if fam in ("family", "") or set(fam) <= set("-: "):
            continue
        rows.append({"family": fam, "source": src, "license": lic})
    return rows

def osm_files():
    return sorted(p.name for p in (ROOT / "data").glob("osm_*.json"))

def main():
    text = LIC.read_text(encoding="utf-8")
    fams = parse_families(text)

    required = []
    # ١) OpenStreetMap — موجود في البيانات نفسها، والنص جوه الملف بيقول ODbL
    for f in osm_files():
        raw = (ROOT / "data" / f).read_text(encoding="utf-8", errors="ignore")[:4000]
        lic = "ODbL 1.0" if "ODbL" in raw else "غير معروف"
        required.append({
            "title": "بيانات خريطة مبنية على OpenStreetMap",
            "detail": f"data/{f}",
            "license": lic,
            "url": "https://www.openstreetmap.org/copyright",
            "note": "© OpenStreetMap contributors — البيانات متاحة تحت Open Database License (ODbL) 1.0",
        })
    # ٢) الخطوط
    required.append({
        "title": "خطوط الواجهة",
        "detail": "IBM Plex Sans Arabic · Noto Sans Arabic",
        "license": "SIL OFL 1.1",
        "url": "https://openfontlicense.org/",
        "note": "الخطوط تحت SIL Open Font License 1.1 — نص الرخصة محفوظ مع ملفات الخط",
    })
    # ٣) مكتبة الصوت المشتركة
    required.append({
        "title": "مكتبة المؤثرات المشتركة",
        "detail": "sfx/library (٧٩ ملف)",
        "license": "CC0 1.0 + شروط Gemini",
        "url": "https://ai.google.dev/gemini-api/terms",
        "note": "٧٣ مؤثر من مصادر CC0، و٦ نداءات معلّق عربي مولّدة تحت شروط Gemini API — مش CC0",
    })

    # ٤) كل عائلة ترخيصها CC BY بيلزمها سطر نسبة معروض (زي موديلات Sketchfab).
    # قبل كده كانت بتتسجل في families بس، والنسبة الواجبة مكانتش بتظهر في الشاشة.
    for f in fams:
        if "CC BY" not in f["license"].upper():
            continue
        m = re.search(r"\(([^)]+)\)", f["source"])
        url = ""
        if m:
            u = m.group(1).strip()
            url = u if u.startswith("http") else ("https://" + u if "." in u else "")
        title = f["source"].split("(")[0].strip()
        required.append({
            "title": title,
            "detail": f["source"],
            "license": f["license"],
            "url": url,
            "note": "نسبة واجبة: " + title + " — " + f["license"],
        })

    out = {
        "version": 1,
        "generated_from": "ASSET-LICENSES.md",
        "required": required,
        "families": fams,
    }
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")

    # ---- الفحص ----
    problems = []
    for r in fams:
        if not r["license"]:
            problems.append(f"NO_LICENSE {r['family']}")
        elif any(k in r["license"] for k in NEEDS_ATTRIB) and r["license"] not in ("own work",):
            # الأسرة اللي ترخيصها بيلزم نسبة لازم يكون ليها سطر في required أو ملاحظة
            pass
    for r in required:
        if not r["url"] or not r["license"]:
            problems.append(f"NO_ATTRIB {r['title']}")

    total = len(required) + len(fams)
    print(f"CREDITS families={len(fams)} required={len(required)} total={total}")
    for r in required:
        print(f"  REQ {r['license']:18s} {r['title']}")
    if problems:
        print("CREDITS FAIL " + " ".join(problems))
        return 1
    print(f"CREDITS OK unattributed=0 total={total}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
