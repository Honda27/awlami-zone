#!/usr/bin/env python3
"""Generate scripts/asset_catalog.gd from files that exist on disk but have no
code reference yet. Every path is checked to exist.
Usage: python3 tools/gen_asset_catalog.py [repo_root]
"""
import os, sys, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asset_meter as M

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else '.')
MODEL_EXT = {'.glb', '.gltf', '.tscn', '.res', '.escn'}
TEX_EXT = {'.png', '.jpg', '.jpeg', '.hdr', '.exr', '.webp', '.svg', '.tga'}
DATA_EXT = {'.bin', '.json'}

GROUPS = [
    ('characters_rocketbox', 'character', ['char/rocketbox/']),
    ('characters_kaykit',    'character', ['legacy/models/char/kaykit/']),
    ('weapons_polyy',        'weapon',    ['guns_polyy/']),
    ('weapons_quaternius',   'weapon',    ['models/guns/']),
    ('weapons_polyy_mirror', 'weapon',    ['models/guns_polyy/']),
    ('buildings_kit',        'building',  ['buildings/']),
    ('city_roads',           'building',  ['models/city/']),
    ('props_ph',             'prop',      ['ph/']),
    ('props_desert',         'prop',      ['models/desert/']),
    ('hud_kit',              'ui',        ['shooter_hud/']),
    ('character_textures',   'texture',   ['models/char/', 'models/soldier']),
    ('vehicle_plane',        'vehicle',   ['models/plane/']),
    ('textures_pbr',         'texture',   ['textures/pbr/']),
    ('textures_loose',       'texture',   ['textures/']),
]

def bucket(path):
    e = os.path.splitext(path)[1].lower()
    if e in MODEL_EXT: return 'models'
    if e in TEX_EXT:   return 'textures'
    return 'data'

def main():
    res, wired = M.wired_mode(ROOT, verbose=False, skip_catalog=True)
    un = sorted(p for p in res if not p.startswith('addons-unused/') and res[p][0] == 'none')
    groups = {name: {'role': role, 'models': [], 'textures': [], 'data': []} for name, role, _ in GROUPS}
    left = []
    for p in un:
        for name, role, prefixes in GROUPS:
            if any(p.startswith(x) for x in prefixes):
                groups[name][bucket(p)].append(p); break
        else:
            left.append(p)
    if left:
        print('UNGROUPED:', left); return 1
    for name, g in groups.items():
        for p in g['models'] + g['textures'] + g['data']:
            if not os.path.exists(os.path.join(ROOT, p)):
                print('MISSING ON DISK', p); return 1
    total = sum(len(g['models']) + len(g['textures']) + len(g['data']) for g in groups.values())
    head = os.environ.get('ASSET_CATALOG_BASE') or subprocess.run(
        ['git', '-C', ROOT, 'rev-parse', '--short', 'HEAD'],
        capture_output=True, text=True).stdout.strip()
    no_import = [p for p in un if os.path.splitext(p)[1] in MODEL_EXT | TEX_EXT
                 and not os.path.exists(os.path.join(ROOT, p + '.import'))]
    out = ['extends RefCounted', 'class_name AssetCatalog',
           '## سجل الأصول المربوط بالكود — مولَّد آليًا، ممنوع يتعدّل بالإيد.',
           '##',
           '## كل مسار هنا موجود على القرص ومتحقَّق وقت التوليد، ومربوط بمجموعة لها دور.',
           '## المستهلك: أي سكربت بياخد موديل/تكستشر من مجموعة بدل مسار ثابت.',
           '## القياس: tools/asset_audit.gd — يعدّ الموجود والناقص واللي من غير استيراد.',
           '## الأساس: %s · الملفات: %d · المجموعات: %d' % (head, total, len(groups)),
           '## المولّد: tools/gen_asset_catalog.py', '',
           'const BASE_COMMIT := "%s"' % head, '', 'const GROUPS := {']
    for name, g in groups.items():
        if not (g['models'] or g['textures'] or g['data']):
            continue
        out.append('\t"%s": {' % name)
        out.append('\t\t"role": "%s",' % g['role'])
        for k in ('models', 'textures', 'data'):
            if not g[k]:
                continue
            out.append('\t\t"%s": [' % k)
            for p in g[k]:
                out.append('\t\t\t"res://%s",' % p)
            out.append('\t\t],')
        out.append('\t},')
    out.append('}')
    out.append('''
static func group_names() -> PackedStringArray:
	var out := PackedStringArray()
	for k in GROUPS.keys():
		out.append(String(k))
	return out


static func has_group(name: String) -> bool:
	return GROUPS.has(name)


static func group(name: String) -> Dictionary:
	if not GROUPS.has(name):
		return {}
	return GROUPS[name]


static func role(name: String) -> String:
	return String(group(name).get("role", ""))


static func models(name: String) -> Array:
	return group(name).get("models", [])


static func textures(name: String) -> Array:
	return group(name).get("textures", [])


static func data(name: String) -> Array:
	return group(name).get("data", [])


static func groups_for_role(want: String) -> PackedStringArray:
	var out := PackedStringArray()
	for k in GROUPS.keys():
		if String(GROUPS[k].get("role", "")) == want:
			out.append(String(k))
	return out


static func all_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for k in GROUPS.keys():
		for key in ["models", "textures", "data"]:
			for p in GROUPS[k].get(key, []):
				out.append(String(p))
	return out


static func count() -> int:
	return all_paths().size()


## اختيار ثابت (نفس seed = نفس الموديل) عشان الماتش يتكرر بنفس الشكل.
static func pick(name: String, seed_value: int) -> String:
	var arr := models(name)
	if arr.is_empty():
		return ""
	return String(arr[absi(seed_value) % arr.size()])
''')
    path = os.path.join(ROOT, 'scripts/asset_catalog.gd')
    open(path, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
    ngrp = len([g for g in groups.values() if g['models'] or g['textures'] or g['data']])
    print('wrote scripts/asset_catalog.gd groups=%d files=%d base=%s no_import=%d' % (ngrp, total, head, len(no_import)))
    for p in no_import:
        print('  no .import:', p)
    return 0

sys.exit(main())
