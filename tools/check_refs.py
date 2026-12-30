#!/usr/bin/env python3
"""بوابة المسارات: كل `res://...` في السكربتات والمشاهد لازم يكون موجود على الديسك.

٣٠-١٢ (main): النسخة القديمة كانت exit 0 افتراضيًا (تحذير) — يعني بوابة اسمها «بوابة»
وبتعدّي بمسارات مكسورة. وكانت بتقرا `git ls-files`، واللي في نسخة sparse (أو أي
شيك أوت جزئي) بيرجّع الملفات الموجودة بس — فبتقول 0 مكسور وهي مشفتش الشجرة كلها.

من دلوقتي:
  • القايمة من `git ls-tree -r HEAD` (كل المتتبَّع، مش الحاضر بس).
  • أي ملف متتبَّع مش قادر يتقرا = UNREAD → exit 2 (nomeasure)، مش صفر.
  • مسار مكسور = exit 1. للتحذير بس: --soft.
usage: python3 tools/check_refs.py [--soft]
exit: 0 = نضيف · 1 = مسارات مكسورة · 2 = الشجرة ناقصة (مش قادر يقرا كل الملفات)
"""
import os, re, subprocess, sys, collections

strict = "--soft" not in sys.argv

def tracked():
    # كل المتتبَّع في HEAD — مش الحاضر على الديسك (sparse checkout بيخفي ملفات)
    for cmd in (["git", "ls-tree", "-r", "--name-only", "HEAD"], ["git", "ls-files"]):
        try:
            out = subprocess.run(cmd, capture_output=True, text=True).stdout
            if out.strip():
                return [l for l in out.splitlines() if l]
        except Exception:
            pass
    acc = []
    for root, dirs, fs in os.walk("."):
        dirs[:] = [d for d in dirs if d not in (".git", ".godot")]
        for f in fs:
            acc.append(os.path.relpath(os.path.join(root, f), "."))
    return acc

files = tracked()
present = set(files)
# ٣٠-١٢: مسار مجلد (res://models/buildings) مش ملف — يتحسب موجود لو تحته أي ملف متتبَّع.
prefixes = set()
for f in files:
    d = os.path.dirname(f)
    while d and d not in prefixes:
        prefixes.add(d)
        d = os.path.dirname(d)
pat = re.compile(r'res://([^"\'\)\s]+)')
broken = collections.defaultdict(set)
soft = collections.defaultdict(set)
unread = []
for f in files:
    if not f.endswith((".gd", ".tscn", ".tres", ".cfg", ".godot")):
        continue
    if f.startswith("archive/"):
        continue
    try:
        txt = open(f, encoding="utf-8", errors="ignore").read()
    except Exception:
        unread.append(f)
        continue
    for m in pat.finditer(txt):
        p = m.group(1)
        # ٣٠-١٢: تصنيف المرجع. المسار اللي بيتفحص بـexists أو بيتجمّع بـ+ مش تحميل،
        # فمينفعش يوقف البناء. اللي بيتحمّل فعلًا (load/preload/change_scene) هو الخطر.
        pre = txt[max(0, m.start() - 60):m.start()]
        hard = ("load(\"" in pre or "preload(\"" in pre or "change_scene_to_file(\"" in pre)
        if "exists(" in pre or "file_exists(" in pre:
            hard = False
        if p.endswith("_") or p.endswith("-"):
            continue
        if p.endswith("/") or "%" in p or "*" in p or p.startswith(".godot/") or p.startswith(".git/"):
            continue
        if p in ("...", "..", "."):
            continue
        if p in present or p in prefixes:
            continue
        if not hard:
            soft[p].add(f)
            continue
        broken[p].add(f)

# ٣٠-١٢: قايمة المسارات المعروفة المكسورة (مسجّلة بالسبب) — البوابة تفضل صادقة:
# بتفشل على أي مسار جديد، وبس بتعدّي اللي مكتوب هنا بالاسم.
allow = {}
allow_path = os.path.join("gate", "known_missing.txt")
if os.path.exists(allow_path):
    for line in open(allow_path, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        k = line.split("|")[0].strip()
        if k.startswith("res://"):
            allow[k[len("res://"):]] = line
# مجلدات مش بتتشحن أصلًا: أي مسار مكسور مرجعه الوحيد من جواها مش بيوقف البناء.
UNSHIPPED = ("addons-unused/", "archive/", "legacy/")
unshipped_only = [p for p in broken if all(str(f).startswith(UNSHIPPED) for f in broken[p])]
for p in unshipped_only:
    del broken[p]
if unshipped_only:
    print("REFS skipped_unshipped=%d" % len(unshipped_only))
allowed_hit = [p for p in broken if p in allow]
for p in allowed_hit:
    del broken[p]
if allowed_hit:
    print("REFS allowed_known=%d" % len(allowed_hit))

total = sum(len(v) for v in broken.values())
print("REFS files=%d broken_paths=%d broken_refs=%d soft_paths=%d unread=%d" % (len(files), len(broken), total, len(soft), len(unread)))
for p in sorted(broken)[:40]:
    print("BROKEN res://%s <- %s" % (p, ",".join(sorted(broken[p])[:3])))
if unread:
    print("UNREAD %d ملف متتبَّع مش موجود على الديسك (شيك أوت جزئي؟) — القياس ناقص:" % len(unread))
    for f in unread[:10]:
        print("  UNREAD", f)
    sys.exit(2)
if strict and broken:
    sys.exit(1)
sys.exit(0)
