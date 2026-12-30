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

# ٣٠-١٢ (build): مجلدات الكود بيقراها بتعداد DirAccess مش بمسار حرفي. أي موديل جواها
# «مستخدم» حتى لو اسمه مش مكتوب في الكود — استبعاده بيخلي البول ناقص في النسخة.
# المقيس: ٢٩ مبنى مصري (٣.٣ ميجا) كانوا مستبعدين وهم أساس شكل البلدة.
KEEP_ALWAYS = (
    'models/',              # ٣٠-١٢: كل مجلد models بيدخل — مفيش موديل بيتشال من النسخة
    'models/buildings/',   # scenery.gd EGY_DIR + demo_shadow
    'models/city/',        # city.gd kenney-city-commercial
    'models/char/',        # char_select SCAN_DIRS + LIBRARY_DIRS + lobby_flat + main
    'models/characters/',  # char_select CHAR_PRIMARY
    'models/guns/',        # rig.gd _rb_fix_materials base dir
    'models/street/',      # street props
    'models/sal/',         # zone_maps SAL_DIR + nature.gd
)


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
    # ٣٠-١٢ (build): مجلدات التعداد بتفضل كاملة — مش من شغل «اللي الكود بيشاور عليه».
    unused = sorted(x for x in (set(all_files) - refs) if not x.startswith(KEEP_ALWAYS))
    rbytes = sum(os.path.getsize(os.path.join(root, p)) for p in refs if os.path.exists(os.path.join(root, p)))
    ubytes = sum(os.path.getsize(os.path.join(root, p)) for p in unused)
    missing = sorted(p for p in refs if not os.path.exists(os.path.join(root, p)))

    p = os.path.join(root, 'export_presets.cfg')
    s = open(p, encoding='utf-8').read()
    # ٣٠-١٢: assets/library/* وaddons-unused/* برضه wildcards — والكود بيشاور على
    # ملفات جواهم. نفس المنطق: اللي الكود بيشاور عليه بالاسم يدخل، والباقي يفضل مستبعد.
    def _rewrite_wild(s_in, wild, prefix_dir, label):
        if wild not in s_in:
            print(f"MODEL_FILTER {label}_rewritten=0")
            return s_in, False
        all_files = []
        d = os.path.join(root, prefix_dir)
        if os.path.isdir(d):
            for dp, dn, fs in os.walk(d):
                for f in fs:
                    all_files.append(os.path.relpath(os.path.join(dp, f), root))
        unused_l = sorted(set(all_files) - code_refs)
        kept_l = sorted(set(all_files) & code_refs)
        kb = sum(os.path.getsize(os.path.join(root, q)) for q in kept_l)
        s_out = s_in.replace(wild, ','.join(unused_l) if unused_l else prefix_dir + '/.keep')
        print(f"MODEL_FILTER {label}_rewritten=1 unused={len(unused_l)} kept={len(kept_l)} kept_bytes={kb}")
        return s_out, True

    code_refs = referenced(root, skip_presets=True)
    s, lib_changed = _rewrite_wild(s, 'assets/library/*,assets/library/*/*,assets/library/*/*/*', 'assets/library', 'library')
    s, au_changed = _rewrite_wild(s, 'addons-unused/*', 'addons-unused', 'addons_unused')
    lib_changed = lib_changed or au_changed
    # ٣٠-١٢: قايمة models/ الصريحة بتتولّد من المراجع المستخدمة كل مرة.
    # قبل كده الفرع ده كان بيشتغل بس لو لقى `models/*` — والقايمة الصريحة اللي
    # وكيل تاني كتبها كانت بتفضل بتمنع ٣٠٢٨ موديل، فالـAPK طلع من غير ولا موديل.
    def _fix_excl(m):
        inner = m.group(1)
        items = [x for x in inner.split(',') if x and not x.startswith('models/')]
        items += unused
        return 'exclude_filter="' + ','.join(items) + '"'
    s2 = re.sub(r'exclude_filter="([^"]*)"', _fix_excl, s)
    models_changed = s2 != s
    s = s2
    print(f"MODEL_FILTER models_rewritten={1 if models_changed else 0} unused_paths={len(unused)} kept_paths={len(refs)}")
    if lib_changed or models_changed:
        open(p, 'w', encoding='utf-8').write(s)
        print("MODEL_FILTER preset_written=1")

    print(f"MODEL_FILTER referenced={len(refs)} unused={len(unused)} "
          f"referenced_bytes={rbytes} unused_bytes={ubytes} missing_refs={len(missing)}")
    for m in missing[:20]:
        print("MODEL_FILTER missing_ref", m)
    return 0


if __name__ == '__main__':
    sys.exit(main())
