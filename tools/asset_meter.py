#!/usr/bin/env python3
"""Zone asset-wiring meter.

modes:
  paths  -> static res:// literals in code that do not resolve to a real file
  wired  -> asset files that have a real code reference

scope: repo code/scenes/config; .git, .godot, addons-unused, docs, legacy excluded
as *sources of references* (files inside them can still be referenced).
"""
import os, re, sys, json
from collections import Counter

ROOT = '.'
CODE_EXT = {'.gd', '.tscn', '.tres', '.godot', '.cfg', '.gdshader', '.json'}
SKIP_DIRS = {'.git', '.godot', 'addons-unused', 'docs', 'legacy'}
RES_RE = re.compile(r'res://([^"\'\\\s)\]\},;]+)')


def walk_code(root):
    for dp, dns, fns in os.walk(root):
        dns[:] = [d for d in dns if d not in SKIP_DIRS]
        for fn in fns:
            if os.path.splitext(fn)[1].lower() in CODE_EXT:
                yield os.path.join(dp, fn)


def rel(root, p):
    return os.path.relpath(p, root).replace(os.sep, '/')


def all_files(root):
    out = set()
    for dp, dns, fns in os.walk(root):
        dns[:] = [d for d in dns if d != '.git']
        for fn in fns:
            out.add(rel(root, os.path.join(dp, fn)))
    return out


def scan_paths(root):
    files = all_files(root)
    broken, total, seen = [], 0, set()
    for f in walk_code(root):
        r = rel(root, f)
        try:
            txt = open(f, encoding='utf-8', errors='replace').read()
        except OSError:
            continue
        for i, line in enumerate(txt.split('\n'), 1):
            for m in RES_RE.finditer(line):
                p = m.group(1).split('?')[0]
                if not p or p.startswith('/') or p.endswith('/'):
                    continue
                if any(c in p for c in '{}$%*'):
                    continue
                total += 1
                if p in files:
                    continue
                if os.path.isdir(os.path.join(root, p)):
                    continue  # directory target (DirAccess), not a file load
                # a literal ending in _ - / that is a prefix of a real file is a
                # concatenation (const prefix + name), not a path of its own
                if p[-1] in '_-/' and any(x.startswith(p) for x in files):
                    continue
                key = (p, r)
                if key in seen:
                    continue
                seen.add(key)
                broken.append({'path': p, 'site': f'{r}:{i}'})
    return total, broken


def load_catalog(root):
    return json.load(open(os.path.join(root, 'docs/game-sources.json')))


def build_refs(root, skip_catalog=False):
    literals, quoted, dirs = set(), set(), set()
    for f in walk_code(root):
        if skip_catalog and rel(root, f) == 'scripts/asset_catalog.gd':
            continue  # the catalog is the output, not a source of references
        try:
            txt = open(f, encoding='utf-8', errors='replace').read()
        except OSError:
            continue
        for m in RES_RE.finditer(txt):
            p = m.group(1).split('?')[0]
            if not p:
                continue
            literals.add(p)
            if p.endswith('/'):
                dirs.add(p)
        for m in re.finditer(r'"([^"\n]{2,180})"', txt):
            quoted.add(m.group(1))
        for m in re.finditer(r"'([^'\n]{2,180})'", txt):
            quoted.add(m.group(1))
    return literals, quoted, dirs


def wired_mode(root, verbose=True, skip_catalog=False):
    cat = load_catalog(root)
    universe = {}
    for s in cat['sources']:
        for f in s['file_list']:
            universe[f['path']] = s['id']
    literals, quoted, dirs = build_refs(root, skip_catalog)
    res = {}
    for p in universe:
        if not os.path.exists(os.path.join(root, p)):
            res[p] = ('missing_on_disk', None)
            continue
        b = os.path.basename(p)
        stem = os.path.splitext(b)[0]
        if p in literals:
            res[p] = ('literal', None)
        elif b in quoted:
            res[p] = ('name', None)
        elif stem in quoted and any(p.startswith(d) for d in dirs):
            res[p] = ('stem', None)
        else:
            hit = [d for d in dirs if p.startswith(d) and len(d) > 3]
            res[p] = ('dir', min(hit, key=len)) if hit else ('none', None)
    # textures referenced from a wired .gltf
    for p in list(universe):
        if not p.endswith('.gltf') or res[p][0] not in ('literal', 'name', 'dir'):
            continue
        try:
            d = json.load(open(os.path.join(root, p), encoding='utf-8', errors='replace'))
        except Exception:
            continue
        items = list(d.get('images') or []) + list(d.get('buffers') or [])
        for im in items:
            u = im.get('uri')
            if not u or u.startswith('data:'):
                continue
            t = os.path.normpath(os.path.join(os.path.dirname(p), u)).replace(os.sep, '/')
            if t in universe and res[t][0] == 'none':
                res[t] = ('uri', p)
    c = Counter(v[0] for v in res.values())
    wired = [p for p, v in res.items() if v[0] in ('literal', 'name', 'dir', 'uri', 'stem')]
    res = {p: v for p, v in res.items() if v[0] != 'missing_on_disk'}
    parked = [p for p in wired if p.startswith('addons-unused/')]
    if verbose:
        print('refs: literals=%d quoted=%d dirs=%d universe=%d' % (len(literals), len(quoted), len(dirs), len(universe)))
        print('by kind:', dict(c))
        print('WIRED total=%d (inside addons-unused=%d, outside=%d)' % (len(wired), len(parked), len(wired) - len(parked)))
        outside = [p for p in universe if not p.startswith('addons-unused/')]
        w_out = [p for p in wired if not p.startswith('addons-unused/')]
        print('OUTSIDE parked: files=%d wired=%d unwired=%d' % (len(outside), len(w_out), len(outside) - len(w_out)))
        cat_wired = {f['path'] for s in cat['sources'] for f in s['file_list'] if f['wired']}
        mine = set(wired)
        print('agreement: catalog=%d mine=%d both=%d cat_only=%d mine_only=%d' % (
            len(cat_wired), len(mine), len(cat_wired & mine), len(cat_wired - mine), len(mine - cat_wired)))
        for p in sorted(cat_wired - mine)[:12]:
            print('   catalog_only:', p)
        for p in sorted(mine - cat_wired)[:12]:
            print('   mine_only:  ', p, res[p][0])
    return res, wired


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'paths'
    root = ROOT
    if '--root' in sys.argv:
        root = sys.argv[sys.argv.index('--root') + 1]
    if mode == 'paths':
        total, broken = scan_paths(root)
        cat = load_catalog(root)
        cat_set = {(m['path'], m['site']) for m in cat['missing_literals']}
        mine = {(b['path'], b['site']) for b in broken}
        print('PATHS literals=%d broken=%d' % (total, len(broken)))
        for b in sorted(broken, key=lambda x: x['site']):
            print("  BROKEN %s  @ %s" % (b['path'], b['site']))
        print('catalog=49 mine=%d | cat_only(already fixed)=%d mine_only=%d' % (len(broken), len(cat_set - mine), len(mine - cat_set)))
        for p, s in sorted(mine - cat_set):
            print('   + %s @ %s' % (p, s))
    elif mode == 'wired':
        wired_mode(root)


if __name__ == '__main__':
    main()
