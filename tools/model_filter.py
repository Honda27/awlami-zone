#!/usr/bin/env python3
"""model_filter.py — يخلي الـAPK يشيل الموديلات اللي الكود بيشاور عليها بس.

جودوت بيصدّر بـexport_filter="all_resources" + exclude_filter. الاستبعاد العام `models/*`
كان بيشيل كل الموديلات (1394 ملف، 382 ميجا) — فالكود بيشاور على أصول مش موجودة في الـAPK.
السكربت ده بيقرا المسارات `res://models/...` من الكود، ويستبدل `models/*` في exclude_filter
بقايمة صريحة بالموديلات اللي **مش** مستخدمة.

الاستخدام: python3 tools/model_filter.py <project_root>
يطبع سطر: MODEL_FILTER referenced=.. unused=.. referenced_bytes=.. unused_bytes=..
"""
import os, re, sys

EXT = r'(?:glb|gltf|bin|tscn|tres|res|gd|png|jpg|jpeg|ttf|otf|ogg|wav|hdr|gdshader|json)'
PAT = re.compile(r'res://([A-Za-z0-9_\-./]+\.' + EXT + r')')
SKIP_DIRS = ('.godot', 'addons-unused', '.git')


def referenced(root, skip_presets=False):
    out = set()
    for dp, dn, fs in os.walk(root):
        if any(s in dp for s in SKIP_DIRS):
            continue
        for f in fs:
            if skip_presets and f == 'export_presets.cfg':
                continue
            if not f.endswith(('.gd', '.tscn', '.tres', '.godot', '.cfg')):
                continue
            try:
                txt = open(os.path.join(dp, f), encoding='utf-8', errors='ignore').read()
            except OSError:
                continue
            for m in PAT.finditer(txt):
                out.add(m.group(1))
    return out


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else '.'
    refs_all = referenced(root)
    refs = {p for p in refs_all if p.startswith('models/')}
    mdir = os.path.join(root, 'models')
    all_files = []
    if os.path.isdir(mdir):
        for dp, dn, fs in os.walk(mdir):
            for f in fs:
                rel = os.path.relpath(os.path.join(dp, f), root)
                all_files.append(rel)
    unused = sorted(set(all_files) - refs)
    rbytes = sum(os.path.getsize(os.path.join(root, p)) for p in refs if os.path.exists(os.path.join(root, p)))
    ubytes = sum(os.path.getsize(os.path.join(root, p)) for p in unused)
    missing = sorted(p for p in refs if not os.path.exists(os.path.join(root, p)))

    p = os.path.join(root, 'export_presets.cfg')
    s = open(p, encoding='utf-8').read()
    # ٢٩-١٢: assets/library/* برضه مستبعدة كـwildcard — والكود بيشاور على بنادق منها.
    # نفس المنطق: اللي مش مستخدم بالاسم في الفلتر، واللي مستخدم يدخل الـAPK.
    lib_wild = 'assets/library/*,assets/library/*/*,assets/library/*/*/*'
    # ٣٠-١٢: مراجع export_presets.cfg نفسها مش مراجع كود — بتتحسب لوحدها.
    # اللي الكود بيشاور عليه بس هو اللي يتشال من الاستبعاد.
    code_refs = referenced(root, skip_presets=True)
    lib_changed = False
    if lib_wild in s:
        lib_dir = os.path.join(root, 'assets/library')
        lib_all = []
        if os.path.isdir(lib_dir):
            for dp, dn, fs in os.walk(lib_dir):
                for f in fs:
                    lib_all.append(os.path.relpath(os.path.join(dp, f), root))
        lib_unused = sorted(set(lib_all) - code_refs)
        s = s.replace(lib_wild, ','.join(lib_unused) if lib_unused else 'assets/library/.keep')
        lib_changed = True
        lib_kept = sorted(set(lib_all) & code_refs)
        kb = sum(os.path.getsize(os.path.join(root, q)) for q in lib_kept)
        print(f"MODEL_FILTER library_rewritten=1 unused={len(lib_unused)} kept={len(lib_kept)} kept_bytes={kb}")
    if 'models/*' in s:
        # شيل `models/*` من كل فلتر واستبدلها بقايمة اللي مش مستخدم
        s = s.replace('models/*,', '')
        extra = ','.join(unused)
        def fix(m):
            inner = m.group(1)
            return 'exclude_filter="' + (inner + (',' + extra if inner else extra)) + '"'
        s = re.sub(r'exclude_filter="([^"]*)"', fix, s)
        open(p, 'w', encoding='utf-8').write(s)
        print(f"MODEL_FILTER preset_rewritten=1 unused_paths={len(unused)}")
    else:
        print("MODEL_FILTER preset_rewritten=0 (models/* not in filter)")
    if lib_changed:
        open(p, 'w', encoding='utf-8').write(s)
        print("MODEL_FILTER library_written=1")

    print(f"MODEL_FILTER referenced={len(refs)} unused={len(unused)} "
          f"referenced_bytes={rbytes} unused_bytes={ubytes} missing_refs={len(missing)}")
    for m in missing[:20]:
        print("MODEL_FILTER missing_ref", m)
    return 0


if __name__ == '__main__':
    sys.exit(main())
