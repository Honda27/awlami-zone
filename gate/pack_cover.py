#!/usr/bin/env python3
"""pack_cover.py — كل مجلد تحت models/ لازم يبقى داخل حزمة أو استثناء مسمّى.

القاعدة (أمر main ٢ يناير ١٠:٢٧ ص): مفيش مجلد موديلات يفضل بره الحزم. المجلد اللي
مش في حزمة = أصول مش بتوصل للاعب ومش بتتنزّل. الاستثناء لازم يكون مكتوب بالاسم
وبسببه في data/pack_exceptions.json.

الاستخدام: python3 gate/pack_cover.py <project_root>
المخرج: PACKCOVER folders=<n> covered=<c> exceptions=<e> missing=<m>
الخروج: 0 لو missing=0، و1 لو فيه مجلد بره الحزم.
"""
import json, os, re, sys


def presets(root):
    p = os.path.join(root, 'export_presets.cfg')
    if not os.path.exists(p):
        return {}
    t = open(p, encoding='utf-8', errors='ignore').read()
    out = {}
    for b in re.split(r'(?=\[preset\.\d+\])', t):
        m = re.match(r'\[preset\.(\d+)\]', b)
        nm = re.search(r'^name="([^"]+)"', b, re.M)
        inf = re.search(r'^include_filter="([^"]*)"', b, re.M)
        if m and nm and nm.group(1).startswith('pack'):
            pats = [x.strip() for x in (inf.group(1) if inf else '').split(',') if x.strip()]
            out[nm.group(1)] = pats
    return out


def matches(path, pat):
    rx = '^' + ''.join('.*' if c == '*' else '.' if c == '?' else re.escape(c) for c in pat) + '$'
    return re.match(rx, path) is not None


def cover_hit(rel_files, pats):
    """المجلد مغطّى لو فيه ملف واحد حقيقي جواه بيطابقه باترن من الحزمة.
    (٢-١-٢٠٢٧: الحزم بقت بقائمة ملفات صريحة بدل globs، والباترن المطابق للمجلد
    الوهمي "models/x/x" كان هيقول MISSING على حزم سليمة.)"""
    exact = set(p for p in pats if '*' not in p and '?' not in p)
    globs = [p for p in pats if '*' in p or '?' in p]
    for f in rel_files:
        if f in exact:
            return True
        for g in globs:
            if matches(f, g):
                return True
    return False


def main() -> int:
    if len(sys.argv) < 2:
        print("PACKCOVER usage: pack_cover.py <project_root>")
        return 2
    root = sys.argv[1]
    models = os.path.join(root, 'models')
    if not os.path.isdir(models):
        print("PACKCOVER skip: no models/ dir")
        return 0
    folders = sorted(d for d in os.listdir(models) if os.path.isdir(os.path.join(models, d)))
    packs = presets(root)
    exc = {}
    ep = os.path.join(root, 'data', 'pack_exceptions.json')
    if os.path.exists(ep):
        try:
            exc = json.load(open(ep, encoding='utf-8')).get('folders', {})
        except Exception as e:
            print("PACKCOVER exception file not valid JSON:", e)
            return 1
    covered, exceptions, missing = [], [], []
    for f in folders:
        path = 'models/' + f
        # Godot's include_filter matches files under the dir (models/char/*), مش المجلد نفسه.
        rel = []
        for dirpath, _dirs, fnames in os.walk(os.path.join(models, f)):
            for fn in fnames:
                full = os.path.join(dirpath, fn)
                rel.append(os.path.relpath(full, root).replace(os.sep, '/'))
        hit = [name for name, pats in packs.items() if cover_hit(rel, pats)]
        if hit:
            covered.append((path, hit[0]))
        elif path in exc:
            exceptions.append((path, exc[path]))
        else:
            missing.append(path)
    print(f"PACKCOVER folders={len(folders)} covered={len(covered)} "
          f"exceptions={len(exceptions)} missing={len(missing)} packs={len(packs)}")
    for path, name in covered:
        print(f"  COVERED   {path} -> {name}")
    for path, why in exceptions:
        print(f"  EXCEPTION {path} -> {why}")
    for path in missing:
        print(f"  MISSING   {path}")
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main())
