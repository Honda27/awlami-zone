#!/usr/bin/env python3
"""بوابة مسارات الأصول: تفشل البناء على المسار المكشوف الناقص فقط.

خمس مرات اتشال أصل في صمت: rawmodels/*.glb · addons/ · *.gdshader · models/ph · zone_maps.gd.
القاعدة: المسار الناقص اللي عليه حراسة صريحة (ResourceLoader.exists / FileAccess.file_exists /
if not ... / != null) في السطور القريبة = تحذير. المكشوف = فشل البناء.

usage: python3 tools/check_asset_paths.py [--root .] [--window 6] [--quiet]
exit 0 = مفيش مسار مكشوف ناقص · exit 1 = فيه
"""
import os, re, sys, argparse

EXTS = ('.gd', '.tscn', '.tres', '.godot')
STATIC = re.compile(r'["\']res://([^"\']+)["\']')
BUILT = re.compile(r'["\']res://([^"\']*[/])["\']\s*(\+|%|\.path_join)')
SKIP_DIRS = {'.godot', '.git', 'build'}
GUARD_PAT = re.compile(r'ResourceLoader\.exists|FileAccess\.file_exists|if not |if !|\bhas\(|!= null|== null|DirAccess\.dir_exists')
IDENT = re.compile(r'(?:const|var)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?::=|:)')

def walk(root):
    for dp, dn, fn in os.walk(root):
        rel = os.path.relpath(dp, root)
        if any(rel == s or rel.startswith(s + os.sep) for s in SKIP_DIRS):
            dn[:] = []; continue
        for f in fn:
            if f.endswith(EXTS):
                yield os.path.join(dp, f)

def norm(p): return p.replace('\\', '/').lstrip('/')

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', default='.')
    ap.add_argument('--window', type=int, default=6)
    ap.add_argument('--quiet', action='store_true')
    ap.add_argument('--fail-on-addons', action='store_true',
                    help='افشل على مسارات الأدونات كمان (الافتراضي: تتفلتر)')
    a = ap.parse_args()
    root = os.path.abspath(a.root)
    total = built = 0
    built_list = []
    missing = []   # (rel, line, target, guarded, srcline)
    for path in walk(root):
        try: lines = open(path, encoding='utf-8', errors='replace').read().splitlines()
        except OSError: continue
        rel = norm(os.path.relpath(path, root))
        for i, line in enumerate(lines):
            for m in STATIC.finditer(line):
                t = norm(m.group(1))
                if '%s' in t or '%d' in t or t.endswith('/'): continue
                total += 1
                if os.path.exists(os.path.join(root, t)): continue
                lo, hi = max(0, i - a.window), min(len(lines), i + a.window + 1)
                guarded = any(GUARD_PAT.search(lines[k]) for k in range(lo, hi))
                if not guarded:
                    im = IDENT.search(line)
                    if im:
                        var = im.group(1)
                        vpat = re.compile(r'\b' + re.escape(var) + r'\b')
                        for k, l2 in enumerate(lines):
                            if k == i or not vpat.search(l2):
                                continue
                            if re.search(r'==\s*null|!=\s*null|ResourceLoader\.exists|file_exists', l2):
                                guarded = True
                                break
                missing.append((rel, i + 1, 'res://' + t, guarded, line.strip()[:100]))
            for m in BUILT.finditer(line):
                built += 1
                t = norm(m.group(1))
                built_list.append((rel, i + 1, 'res://' + t + '<built>', None, line.strip()[:100]))

    missing = [m for m in missing if m[3] is not None]
    third = [m for m in missing if m[0].startswith('addons/')]
    dev = [m for m in missing if m[0].startswith('tools/')]
    real = [m for m in missing if not m[0].startswith('addons/') and not m[0].startswith('tools/')]
    guarded = [m for m in real if m[3]]
    open_ = [m for m in real if not m[3]]
    print('== بوابة مسارات الأصول')
    print('  مسارات ثابتة: %d · مسارات مبنية: %d' % (total, built))
    print('  ناقص: %d  ->  محروس: %d · مكشوف: %d' % (len(real), len(guarded), len(open_)))
    if third:
        print('  أدونات (متفلترة، مش بتفشل البناء): %d' % len(third))
    if dev:
        print('  أدوات تطوير tools/ (متفلترة، مش بتتفل في اللعبة): %d' % len(dev))
    if not a.quiet:
        if guarded:
            print('  == محروس (تحذير — الكود بيتعامل مع الغياب):')
            for rel, ln, t, g, src in guarded:
                print('    %s:%d  %s' % (rel, ln, t))
        if built_list:
            print('  == مسارات مبنية (مراجعة بشرية):')
            for rel, ln, t, g, src in built_list:
                print('    %s:%d  %s  <- %s' % (rel, ln, t, src))
    if open_:
        print('  == مكشوف ناقص (يفشل البناء):')
        for rel, ln, t, g, src in open_:
            print('    %s:%d  %s\n        %s' % (rel, ln, t, src))
        if a.fail_on_addons or True:
            print('== القرار: مرفوض — %d مسار مكشوف ناقص' % len(open_))
            return 1
    print('== القرار: مقبول — صفر مسار مكشوف ناقص')
    return 0

if __name__ == '__main__':
    sys.exit(main())
