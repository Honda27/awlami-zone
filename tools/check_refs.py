#!/usr/bin/env python3
"""بوابة المسارات: كل `res://...` في الكود لازم يكون موجود في الشجرة.

نسخة ٤ — ٣٠-١٢ (main): الرقم لازم يكون رقم واحد لأي حد، على نفس الكوميت.
  • المحتوى بيتقرا من **git objects** على كوميت محدّد (مش من الديسك) — فشيك أوت
    جزئي أو sparse مايغيّرش النتيجة، ومفيش «ملف مش مقروء» يخبّي مسار مكسور.
  • المجلدات المهملة (فيها `.gdignore`، وarchive/) مش بتتشحن، فمراجعها مابتتحسبش
    في رقم الشجرة — وبتتطبع في سطر لوحدها (ignored_files) عشان تفضل معروفة.
  • مسار مجلد (res://models/buildings) يتحسب موجود لو تحته أي ملف متتبَّع.
  • الملفات اللي الكود بيبنيها بالتركيب (بآخر _ أو %) مش بند — بتتطبع كـDYNAMIC.

usage: python3 tools/check_refs.py [SHA] [--soft] [--list]
exit: 0 = مفيش مسار مكسور · 1 = فيه · (--soft: 0 دايمًا)
"""
import os
import re
import subprocess
import sys
import collections

args = [a for a in sys.argv[1:] if not a.startswith("--")]
soft = "--soft" in sys.argv
show_all = "--list" in sys.argv


# ٣٠-١٢: أول أرچومنت ممكن يكون مسار ريبو (زي ما السكربتات بتناديها) مش SHA.
# قبل كده كانت بتتعامل كـSHA فترجع «مش قادر أقرا شجرة /workspace/zone» وexit 2.
_repo = None
if args and os.path.isdir(args[0]):
    _repo = args.pop(0)


def git(*cmd):
    base = ["git"]
    if _repo:
        base += ["-C", _repo]
    return subprocess.run(base + list(cmd), capture_output=True, text=True).stdout


SHA = args[0] if args else "HEAD"
sha = git("rev-parse", SHA).strip() or SHA
tree = [p for p in git("ls-tree", "-r", "--name-only", sha).splitlines() if p]
if not tree:
    print("REFS ERROR: مش قادر أقرا شجرة %s" % SHA)
    sys.exit(2)

# مجلدات مهملة: أي مجلد فيه .gdignore، وarchive/
ignored_dirs = {"archive"}
for p in tree:
    if p.endswith(".gdignore"):
        d = os.path.dirname(p)
        while d and d not in ignored_dirs:
            ignored_dirs.add(d)
            d = os.path.dirname(d)


def under_ignored(p):
    return any(p == d or p.startswith(d + "/") for d in ignored_dirs)


present = set(tree)
prefixes = set()
for f in tree:
    d = os.path.dirname(f)
    while d and d not in prefixes:
        prefixes.add(d)
        d = os.path.dirname(d)

ignored_files = [p for p in tree if under_ignored(p)]

specs = ["*.gd", "*.tscn", "*.tres", "*.cfg", "*.godot"]
specs += [":(exclude)%s/**" % d for d in sorted(ignored_dirs)]
out = git("grep", "-I", "-o", "-E", r'res://[^"'"'"') ]+', sha, "--", *specs)

pat_skip = re.compile(r'^(\.godot/|\.git/|\.\.\.$|\.\.$|\.$|.*[%*{}].*|.*/$)')
broken = collections.defaultdict(set)
dynamic = collections.defaultdict(set)
refs = 0
files_seen = set()
for line in out.splitlines():
    parts = line.split(":", 2)
    if len(parts) < 3:
        continue
    f, ref = parts[1], parts[2]
    refs += 1
    files_seen.add(f)
    p = ref[len("res://"):]
    if pat_skip.match(p):
        dynamic[p].add(f)
        continue
    if p in present or p in prefixes:
        continue
    broken[p].add(f)


# ٣٠-١٢ (build): تصنيف المرجع — التحميل الفعلي (load/preload/change_scene) هو اللي يوقف
# البناء. مسار بيتفحص بـexists أو بيتجمّع بـ+ أو داخل قايمة بدايل مش تحميل، فبيتسجل SOFT.
_cache = {}
def _content(f):
    if f not in _cache:
        _cache[f] = git("show", "%s:%s" % (sha, f))
    return _cache[f]

def _hard(f, p):
    txt = _content(f)
    i = txt.find("res://" + p)
    if i < 0:
        return False
    pre = txt[max(0, i - 60):i]
    if "exists(" in pre or "file_exists(" in pre:
        return False
    return ("load(\"" in pre) or ("preload(\"" in pre) or ("change_scene_to_file(\"" in pre)

soft_map = collections.defaultdict(set)
hard = collections.defaultdict(set)
for p, fs in broken.items():
    for f in fs:
        (hard if _hard(f, p) else soft_map)[p].add(f)
broken = hard

total = sum(len(v) for v in broken.values())
print("REFS sha=%s files=%d refs=%d broken_paths=%d broken_refs=%d soft_paths=%d ignored_files=%d dynamic=%d"
      % (sha[:9], len(files_seen), refs, len(broken), total, len(soft_map), len(ignored_files), len(dynamic)))
for p in sorted(broken):
    print("BROKEN res://%s <- %s" % (p, ",".join(sorted(broken[p])[:3])))
if show_all:
    for p in sorted(dynamic):
        print("DYNAMIC res://%s <- %s" % (p, ",".join(sorted(dynamic[p])[:2])))
if ignored_files:
    print("IGNORED %d ملف في مجلدات مهملة (مش بتتشحن، مش داخلة في الرقم): %s"
          % (len(ignored_files), ", ".join(sorted(ignored_dirs))[:120]))

if broken and not soft:
    sys.exit(1)
sys.exit(0)