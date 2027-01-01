#!/usr/bin/env python3
"""بوابة «مسار مصدر في نسخة مصدّرة» — تفشل لو ظهر استخدام جديد.

السبب: في النسخة المصدّرة مفيش `.glb` ولا `.png` خام. اللي بيتشحن هو
`<file>.import` + المورد المستورد (`.scn` / `.ctex`). فأي
`FileAccess.file_exists("res://x.png")` بيرجع false، وأي `DirAccess` بيتفلتر
بامتداد مصدر بيرجع فاضي — والكود شغال في الشجرة وبايب في النسخة اللي بتنزل.

المقيس في apk vc303-a9cb601: 412 ملف `.glb.import` و**صفر** `.glb`.

الاستخدام:
  python3 gate/asset_paths.py          # يفشل لو فيه مخالفة
  python3 gate/asset_paths.py --list   # يعرض كل المواضع المصابة

الاستثناء: سطر فيه أو فوقه `ALLOW_SOURCE_PATH` (زي fallback بعد
`ResourceLoader.exists`) بيتخطى.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_EXT = ('.png', '.jpg', '.jpeg', '.webp', '.glb', '.gltf', '.wav', '.ogg',
           '.ttf', '.hdr', '.tga', '.exr', '.bmp', '.svg')
CALL = re.compile(r'(FileAccess\.file_exists|DirAccess\.open)\s*\(')
ALLOW = 'ALLOW_SOURCE_PATH'


def _arg(line, start):
    depth = 1
    buf = ''
    for ch in line[start:]:
        if ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
            if depth == 0:
                break
        buf += ch
    return buf.strip()


def _resolve(lines, idx, arg):
    if arg.startswith('"') or arg.startswith("'"):
        return arg
    m = re.match(r'[\w\.]+', arg)
    if not m:
        return arg
    nm = m.group(0).split('.')[-1]
    for j in range(idx, max(-1, idx - 120), -1):
        mm = re.search(r'\bvar\s+' + re.escape(nm) + r'\s*(?::[^=]+)?:?=\s*(.+)$', lines[j])
        if mm:
            return mm.group(1).strip()
    return '?'


def scan():
    bad = []
    marked = []
    for p in sorted(glob.glob(os.path.join(ROOT, 'scripts', '**', '*.gd'), recursive=True)):
        rel = os.path.relpath(p, ROOT)
        lines = open(p, encoding='utf-8', errors='ignore').read().split('\n')
        for i, line in enumerate(lines):
            if line.lstrip().startswith('#'):
                continue
            for m in CALL.finditer(line):
                if ALLOW in line or (i > 0 and ALLOW in lines[i - 1]):
                    # ١-١-٢٧ (main): العلامة بتقفل بوابة، فلازم تتحسب. الرقم بيطلع
                    # في كل رن — لو بيتزايد يبقى البوابة بتتعلم تتجاهل.
                    marked.append((rel, i + 1))
                    continue
                arg = _arg(line, m.end())
                src = _resolve(lines, i, arg)
                low = src.lower()
                if not any(e in low for e in SRC_EXT):
                    continue
                # مسارات مش res:// (user:// أو مسار مطلق) مش من شغل البوابة دي
                if 'res://' not in low and 'globalize_path' not in low and not arg.startswith('"res://'):
                    continue
                if 'res://data/' in low or 'res://.godot' in low:
                    continue
                bad.append((rel, i + 1, m.group(1), arg[:60], src[:80]))
    return bad, marked


MODELS_KEEP = os.path.join(ROOT, 'tools', 'model_filter.py')
DIR_OPEN = re.compile(r'DirAccess\.open\(\s*"res://([^"]+)"')
CONST_DIR = re.compile(r'^const\s+(\w+)\s*:?=\s*"res://([^"]+/)"', re.M)


def keep_prefixes():
    txt = open(MODELS_KEEP, encoding='utf-8').read()
    m = re.search(r'KEEP_ALWAYS\s*=\s*\(([^)]*)\)', txt, re.S)
    if not m:
        return ()
    return tuple(re.findall(r"'([^']+)'", m.group(1)))


def scanned_model_dirs():
    """مجلدات models/ اللي الكود بيفتحها بـDirAccess أو بثابت مسار."""
    dirs = set()
    for p in sorted(glob.glob(os.path.join(ROOT, 'scripts', '**', '*.gd'), recursive=True)):
        txt = open(p, encoding='utf-8', errors='ignore').read()
        for m in DIR_OPEN.finditer(txt):
            d = m.group(1)
            if d.startswith('models/'):
                dirs.add(d)
        for m in CONST_DIR.finditer(txt):
            name, d = m.group(1), m.group(2)
            if d.startswith('models/') and name.isupper():
                dirs.add(d)
    return sorted(dirs)


def keep_gate():
    keep = keep_prefixes()
    bad = []
    for d in scanned_model_dirs():
        dn = d if d.endswith('/') else d + '/'
        if not any(dn.startswith(k) for k in keep):
            bad.append(d)
    return keep, bad


def main():
    bad, marked = scan()
    if '--list' in sys.argv:
        for rel, ln, fn, arg, src in bad:
            print('%s:%d %s(%s) <- %s' % (rel, ln, fn, arg, src))
    if bad:
        print('ASSET_PATHS FAIL n=%d allow_marked=%d' % (len(bad), len(marked)))
        for rel, ln, fn, arg, src in bad[:20]:
            print('  %s:%d %s(%s)' % (rel, ln, fn, arg))
        print('الاصلاح: ResourceLoader.exists ثم load، أو trim_suffix(".import") '
              'في تعداد DirAccess. لو الاستخدام شرعي اكتب %s.' % ALLOW)
        return 1
    keep, bad_keep = keep_gate()
    if bad_keep:
        print('ASSET_PATHS KEEP_FAIL n=%d' % len(bad_keep))
        for d in bad_keep:
            print('  مجلد بيتعدّد ومش محمي في model_filter.KEEP_ALWAYS: %s' % d)
        return 1
    print('ASSET_PATHS OK n=0 allow_marked=%d keep_prefixes=%d scanned_model_dirs=%d'
          % (len(marked), len(keep), len(scanned_model_dirs())))
    for rel, ln in marked:
        print('  allow_marked %s:%d' % (rel, ln))
    return 0


if __name__ == '__main__':
    sys.exit(main())
