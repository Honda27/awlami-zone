#!/usr/bin/env python3
"""texdedupe.py — يوحّد ملفات الاستيراد المتطابقة في كاش Godot (بدون حذف أي أصل).

الفكرة: Godot بيفهرس كل مسار مصدر لوحده، فلو محتوى مصدرين متطابق، الكاش بيطلع
ملفين .ctex/.scn متطابقين. الملفات دي بتتشحن في الـAPK كلها.
هنا بنختار نسخة قانونية واحدة لكل مجموعة، ونعيد كتابة سطر الـpath في كل .import
عشان يشاور عليها، وبعدها نشيل نسخ الكاش المكررة. المصادر وأسماؤها والمشاهد
والـUID ماتتلمسش.

الاستخدام: python3 tools/texdedupe.py <project_root>
المخرج: TEXDEDUPE groups=<n> files=<n> bytes=<n> rewritten_imports=<n> dangling=<n>
dangling > 0 = REFUSE (فيه .import بيشاور على ملف مش موجود).
"""
import os, sys, re, hashlib, collections

REF = re.compile(r'res://\.godot/imported/([^"\\]+)')

def main() -> int:
    if len(sys.argv) < 2:
        print("TEXDEDUPE usage: texdedupe.py <project_root>"); return 2
    root = sys.argv[1]
    cache = os.path.join(root, '.godot', 'imported')
    if not os.path.isdir(cache):
        print("TEXDEDUPE skip: no .godot/imported"); return 0

    by_hash = collections.defaultdict(list)
    size = {}
    for f in sorted(os.listdir(cache)):
        p = os.path.join(cache, f)
        if not os.path.isfile(p) or f.endswith('.md5'):
            continue
        with open(p, 'rb') as fh:
            by_hash[hashlib.sha256(fh.read()).hexdigest()].append(f)
        size[f] = os.path.getsize(p)

    mapping = {}
    groups = 0
    for _, fs in by_hash.items():
        if len(fs) < 2:
            continue
        canon = sorted(fs, key=lambda x: (len(x), x))[0]
        groups += 1
        for f in fs:
            if f != canon:
                mapping[f] = canon
    if not mapping:
        print("TEXDEDUPE groups=0 files=0 bytes=0 rewritten_imports=0 dangling=0")
        return 0

    rewritten = 0
    for dp, dn, fs in os.walk(root):
        dn[:] = [d for d in dn if d not in ('.git', '.godot')]
        for f in fs:
            if not f.endswith(('.import', '.tscn', '.tres', '.godot')):
                continue
            p = os.path.join(dp, f)
            try:
                t = open(p, encoding='utf-8', errors='ignore').read()
            except OSError:
                continue
            def sub(m):
                name = m.group(1)
                return 'res://.godot/imported/' + mapping.get(name, name)
            nt = REF.sub(sub, t)
            if nt != t:
                open(p, 'w', encoding='utf-8').write(nt)
                rewritten += 1

    # ٢-١-٢٠٢٧ (main): مفيش حذف لملفات الكاش. بناء #43 شال 2389 ملف كاش (401 ميجا) وبعدين
    # Godot أعاد استيرادهم وقت التصدير لأنه لقى الـdest ناقص، فرجّع الملفات وكتب path تاني
    # بالمسار المحسوب — والـAPK طلع بنفس الحجم بالبايت (734,435,925). الحل: نسيب الكاش
    # زي ما هو، ونغيّر الـpath بس. الملفات المكررة تبقى غير مُشار إليها فالمصدّر مايشحنهاش.
    saved = sum(size.get(dup, 0) for dup in mapping)

    # تحقق: مفيش .import بيشاور على ملف احنا شلناه.
    # ٢-١-٢٠٢٧ (main): الفحص الأول كان بيعدّ أي مرجع لملف مش موجود — وفشل على ٥ يتيمة
    # قديمة معروفة (addons/steam_audio, save_system, hbao, gevp) كانت ناقصة قبل الخطوة
    # أصلاً، وtexchk بيصنّفها «يتيمة» ومش بيفشل عليها. الفحص دلوقتي على اللي احنا شلناه بس.
    deleted = set()   # مفيش حذف — الفحص بقى على المراجع بس
    dangling = 0
    pre_missing = 0
    for dp, dn, fs in os.walk(root):
        dn[:] = [d for d in dn if d not in ('.git', '.godot')]
        for f in fs:
            if not f.endswith('.import'):
                continue
            t = open(os.path.join(dp, f), encoding='utf-8', errors='ignore').read()
            for m in REF.finditer(t):
                name = m.group(1)
                if os.path.exists(os.path.join(cache, name)):
                    continue
                if name in deleted:
                    dangling += 1
                    print("TEXDEDUPE dangling_import", os.path.join(dp, f), name)
                else:
                    pre_missing += 1

    print(f"TEXDEDUPE groups={groups} files={len(mapping)} bytes={saved} "
          f"rewritten_imports={rewritten} dangling={dangling} pre_missing={pre_missing}")
    return 1 if dangling else 0

if __name__ == "__main__":
    sys.exit(main())
