#!/usr/bin/env python3
"""unref_exclude.py — يولّد قايمة استثناء من الشحنة لكل ملف مش بيشاور عليه أي مشهد/سكربت.

٣١-١٢ (main): ٨١٥ ميجا من ١١٦٨ ميجا في الـAPK ملفات مش بيشاور عليها أي مشهد ولا
سكربت ولا json ولا glb (٦٩٫٨٪). إعداد التصدير `all_resources` بيشحن الشجرة كلها.
القاعدة: الملفات تفضل في الريبو زي ما هي — الاستثناء بيخص الشحنة بس، وبيتطبق على
نسخة الـCI من export_presets.cfg وقت البناء (مش على الشجرة المرفوعة).

الاستخدام:
  python3 tools/unref_exclude.py <project> [--out FILE]
يطبع: UNREF files= MB= dirs= loose=
وبيكتب القايمة سطر واحد مفصول بفواصل في FILE (أو stdout مع --out -).
"""
import argparse
import collections
import os
import re
import struct
import sys

REF_PAT = re.compile(r'res://([A-Za-z0-9_\-./ ]+\.[A-Za-z0-9]+)')
TEXT_EXT = ('.tscn', '.tres', '.gd', '.json', '.import', '.cfg', '.godot', '.gdshader', '.gdshaderinc')


def scan_refs(proj):
    refs = collections.defaultdict(set)
    for dp, dn, fs in os.walk(proj):
        if '/.git' in dp or '/.godot' in dp:
            continue
        for f in fs:
            low = f.lower()
            p = os.path.join(dp, f)
            txt = None
            if low.endswith(TEXT_EXT):
                try:
                    txt = open(p, encoding='utf-8', errors='ignore').read()
                except OSError:
                    continue
            elif low.endswith('.glb'):
                try:
                    d = open(p, 'rb').read(2_000_000)
                    clen, _ = struct.unpack('<II', d[12:20])
                    txt = d[20:20 + clen].decode('utf-8', 'ignore')
                except Exception:
                    continue
            if not txt:
                continue
            rel = os.path.relpath(p, proj).replace(os.sep, '/')
            for m in REF_PAT.finditer(txt):
                refs[m.group(1)].add(rel)
    return refs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("project")
    ap.add_argument("--out", default="-")
    a = ap.parse_args()
    proj = a.project
    refs = scan_refs(proj)

    # كل ملف في الشجرة ممكن يتشحن، عدا المستثنى أصلًا في الإعداد
    cfg = ""
    try:
        cfg = open(os.path.join(proj, "export_presets.cfg"), encoding="utf-8", errors="replace").read()
    except OSError:
        pass
    already = []
    m = re.search(r'^exclude_filter="(.*)"\s*$', cfg, re.M)
    if m:
        already = [p.strip() for p in m.group(1).split(",") if p.strip()]

    def pre_excluded(rel):
        for pat in already:
            if not pat or '*' in pat and pat.endswith('*') and rel.startswith(pat[:-1]):
                continue
            if pat == rel:
                return True
            if pat.endswith('*') and rel.startswith(pat[:-1]):
                return True
        return False

    shipped_dirs = collections.defaultdict(set)
    unref = []
    total_mb = 0.0
    for dp, dn, fs in os.walk(proj):
        if '/.git' in dp or '/.godot' in dp:
            continue
        for f in fs:
            if f.endswith('.uid'):
                continue
            rel = os.path.relpath(os.path.join(dp, f), proj).replace(os.sep, '/')
            if pre_excluded(rel):
                continue
            d = os.path.dirname(rel)
            shipped_dirs[d].add(f)
            if refs.get(rel):
                continue
            # .import بيخص ملف مصدر — لو المصدر نفسه مش مرجّع، الاتنين مش محتاجين
            unref.append(rel)
            try:
                total_mb += os.path.getsize(os.path.join(dp, f)) / 1048576.0
            except OSError:
                pass

    unref_set = set(unref)
    by_dir = collections.defaultdict(list)
    for rel in unref:
        by_dir[os.path.dirname(rel)].append(os.path.basename(rel))
    dir_globs, loose = [], []
    for d, files in by_dir.items():
        if len(files) == len(shipped_dirs[d]):
            dir_globs.append((d + '/*') if d else files[0])
        else:
            loose.extend(f"{d}/{f}" if d else f for f in files)

    out = ",".join(sorted(dir_globs) + sorted(loose))
    print(f"UNREF files={len(unref)} MB={total_mb:.1f} dirs={len(dir_globs)} loose={len(loose)}")
    if a.out == "-":
        print(out)
    else:
        with open(a.out, "w", encoding="utf-8") as fh:
            fh.write(out)
        print(f"UNREF written={a.out} bytes={len(out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
