#!/usr/bin/env python3
"""بوابة «مفيش رقم ينزل» — تقيس أرقام الشجرة وتقارنها بمحفوظ.
الاستخدام:
  python3 gate/counts.py --write     # يحفظ خط الأساس (مرة واحدة، أو بعد إضافة مقصودة)
  python3 gate/counts.py             # يقارن ويفشل لو أي رقم نزل
"""
import json, os, sys, glob, hashlib, datetime

DESC = {
    "البيوت": "ملفات موديلات المباني (glb) في models/buildings و models/city — مش عدد البيوت المبنية في الخريطة",
    "الأصول": "ملفات الأصول (glb/gltf/png/jpg/webp/hdr/tga/res) في models و textures و assets — بدون .import و.uid",
    "الصفحات": "ملفات المشاهد *.tscn في الشجرة كلها",
    "المسارات": "ملفات السكربتات *.gd في scripts/ + ملفات shaders/",
    "المشاهد": "ملفات *.tscn (نفس الصفحات — مقاسة منفصلة عشان تتقارن بالصفحات)",
    "الشخصيات": "ملفات موديلات الشخصيات glb في models/char و models/characters",
    "الأدوات": "ملفات الأدوات في tools/ و gate/ (gd · py · sh)",
    "الألعاب": "عناصر الأنماط/العائلات المقروءة من data/zone_modes.json — مش عدد الألعاب المبنية",
}
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, "gate", "counts.json")
REPORT = os.path.join(ROOT, "gate", "counts-report.md")

def _files(pattern):
    return sorted(os.path.relpath(p, ROOT) for p in glob.glob(os.path.join(ROOT, pattern), recursive=True)
                  if os.path.isfile(p) and not p.endswith(".import") and not p.endswith(".uid"))

def measure():
    c = {}
    c["البيوت"] = _files("models/buildings/**/*.glb") + _files("models/city/**/*.glb")
    # ٣٠-١٢: الملفات المؤرشفة بتتحسب برضه — الأرشيف مش حذف، فمفيش رقم ينزل.
    c["الأصول"] = [p for p in _files("models/**/*") + _files("textures/**/*") + _files("assets/**/*") + _files("archive/**/*")
                   if os.path.splitext(p)[1].lower() in (".glb", ".gltf", ".png", ".jpg", ".webp", ".hdr", ".tga", ".res")]
    c["الصفحات"] = _files("*.tscn") + _files("**/*.tscn")
    c["المسارات"] = _files("scripts/**/*.gd") + _files("shaders/**/*")
    c["المشاهد"] = _files("*.tscn") + _files("**/*.tscn")
    c["الشخصيات"] = _files("models/char/**/*.glb") + _files("models/characters/**/*.glb")
    c["الأدوات"] = _files("tools/**/*.gd") + _files("tools/**/*.py") + _files("tools/**/*.sh") + _files("gate/**/*.py") + _files("gate/**/*.sh")
    # الألعاب: أنماط + مراحل من الملفات
    games = []
    for p in ("data/zone_modes.json",):
        fp = os.path.join(ROOT, p)
        if os.path.exists(fp):
            try:
                d = json.load(open(fp, encoding="utf-8"))
                for k in ("modes", "families", "stages"):
                    if isinstance(d.get(k), list):
                        games += ["%s:%s" % (p, x.get("id") or x.get("name") if isinstance(x, dict) else x) for x in d[k]]
            except Exception:
                pass
    c["الألعاب"] = games
    return {k: sorted(set(v)) for k, v in c.items()}

LOG_GLOBS = ["/tmp/*.log"]
KEYS = {"البيوت": "houses_models", "الأصول": "assets", "الصفحات": "pages", "المسارات": "scripts",
        "المشاهد": "scenes", "الشخصيات": "characters", "الأدوات": "tools", "الألعاب": "games"}
CAT9 = "البيوت المبنية"
DESC9 = "عدد البيوت المبنية فعليًا في الخريطة — من سطر اللوج «HOUSES built=<n>» (مش من الشجرة)"

def last_built():
    """آخر قيمة HOUSES built= في أي لوج. None لو مفيش لوج."""
    val = None
    for g in LOG_GLOBS:
        for f in glob.glob(g):
            try:
                if os.path.getsize(f) > 80 * 1024 * 1024:
                    continue
                with open(f, encoding="utf-8", errors="ignore") as fh:
                    for line in fh:
                        i = line.find("HOUSES built=")
                        if i >= 0:
                            try:
                                val = int(line[i + 13:].split()[0])
                            except Exception:
                                pass
            except Exception:
                pass
    return val


def main():
    cur = measure()
    built = last_built()
    if "--write" in sys.argv:
        data = {k: {"count": len(v), "desc": DESC.get(k, ""), "paths": v} for k, v in cur.items()}
        if built is not None:
            data[CAT9] = {"count": built, "desc": DESC9, "paths": [], "source": "log:HOUSES built="}
        json.dump(data, open(BASE, "w", encoding="utf-8"), ensure_ascii=False)
        print("COUNTS WROTE " + " ".join("%s=%d" % (KEYS.get(k, k), len(v)) for k, v in cur.items()) + (" %s=%d" % (CAT9, built) if built is not None else " %s=skip(no_log)" % CAT9))
        return 0
    if not os.path.exists(BASE):
        print("COUNTS FAIL no baseline — run --write first"); return 2
    base = json.load(open(BASE, encoding="utf-8"))
    fails = []
    lines = []
    for k, v in cur.items():
        b = base.get(k)
        if b is None:
            fails.append((k, "missing_in_baseline", 0, len(v), [])); continue
        if len(v) < b["count"]:
            gone = sorted(set(b["paths"]) - set(v))
            fails.append((k, "drop", b["count"], len(v), gone))
        lines.append("| %s | %d | %d | %s | %s |" % (k, b["count"], len(v), "نزل" if len(v) < b["count"] else "ثابت/زاد", b.get("desc", "")))
    b9 = base.get(CAT9)
    if built is None:
        lines.append("| %s | %s | — | متخطّى (مفيش لوج خريطة) | %s |" % (CAT9, b9["count"] if b9 else "—", DESC9))
    elif b9 and built < b9["count"]:
        fails.append((CAT9, "drop", b9["count"], built, []))
        lines.append("| %s | %d | %d | نزل | %s |" % (CAT9, b9["count"], built, DESC9))
    else:
        lines.append("| %s | %s | %d | ثابت/زاد | %s |" % (CAT9, b9["count"] if b9 else "—", built, DESC9))
    stamp = datetime.datetime.now().isoformat(timespec="seconds")
    with open(REPORT, "w", encoding="utf-8") as fh:
        fh.write("# تقرير أرقام الشجرة — %s\n\n| الفئة | قبل | بعد | الحالة | إيه اللي بتعدّه بالظبط |\n|---|---|---|---|---|\n%s\n" % (stamp, "\n".join(lines)))
    if fails:
        for k, why, b, a, gone in fails:
            print("COUNT_DROP cat=%s (%s) why=%s before=%d after=%d removed=%d" % (KEYS.get(k, k), k, why, b, a, len(gone)))
            for g in gone[:10]:
                print("   REMOVED ", g)
        print("COUNTS FAIL")
        return 1
    print("COUNTS OK " + " ".join("%s=%d" % (KEYS.get(k, k), len(v)) for k, v in cur.items()))
    return 0

if __name__ == "__main__":
    sys.exit(main())
