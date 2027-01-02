#!/usr/bin/env python3
"""pack_files.py — كل حزمة معرّفة بـinclude_filter لازم يكون لها .pck على القرص.

القاعدة (أمر main ٢ يناير): سطر make_packs ما يبقاش فيه || true. الملف ده بيقوم بنفس
الدور من غير تعديل workflow: بيقرا أسماء حزم pack-* من export_presets.cfg، وكل حزمة
ليها include_filter مش فاضي لازم يكون /tmp/packs/<name>.pck موجود وحجمه > 0.
أي حزمة ناقصة = REFUSE (تصديرها فشل بصمت).

الاستخدام: python3 gate/pack_files.py <project_root> [packs_dir]
المخرج: PACKFILES expected=<n> missing=<m> [أسماء]
"""
import os, re, sys


def main() -> int:
    root = sys.argv[1]
    packs_dir = sys.argv[2] if len(sys.argv) > 2 else '/tmp/packs'
    t = open(os.path.join(root, 'export_presets.cfg'), encoding='utf-8', errors='ignore').read()
    names = []
    for b in re.split(r'(?=\[preset\.\d+\])', t):
        nm = re.search(r'^name="([^"]+)"', b, re.M)
        inc = re.search(r'^include_filter="([^"]*)"', b, re.M)
        if nm and nm.group(1).startswith('pack') and inc and inc.group(1).strip():
            names.append(nm.group(1))
    missing = []
    for n in names:
        f = os.path.join(packs_dir, n[len('pack-'):] + '.pck')
        if not os.path.exists(f) or os.path.getsize(f) == 0:
            missing.append(n)
    print("PACKFILES expected=%d missing=%d %s" % (len(names), len(missing), ",".join(missing) if missing else "-"))
    for n in names:
        f = os.path.join(packs_dir, n[len('pack-'):] + '.pck')
        sz = os.path.getsize(f) if os.path.exists(f) else 0
        print("  %-16s %12d bytes  %s" % (n, sz, f))
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main())
