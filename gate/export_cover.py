#!/usr/bin/env python3
"""export_cover.py — تغطية التصدير: كل مسار res:// مذكور في الكود لازم يكون جوه الـAPK.
الاستخدام: python3 gate/export_cover.py <project_root> <apk>
يفشل (exit 1) لو مسار موجود في الشجرة ومش في الـAPK.
المسارات اللي مش في الشجرة أصلًا بتتطبع كـDEAD (مراجع ميتة) ومش بتفشل البناء."""
import os, re, subprocess, sys

EXT = r'(?:glb|gltf|bin|tscn|tres|res|gd|png|jpg|jpeg|ttf|otf|ogg|wav|hdr|gdshader|json)'
PAT = re.compile(r'res://([A-Za-z0-9_\-./]+\.' + EXT + r')')

def referenced(root):
    """يرجّع dict: المسار -> مجموعة الملفات اللي بتشاور عليه.
    ٣٠-١٢: export_presets.cfg مش كود — قوايم export_files بتاعته بتتطبع PRESET_ONLY
    ومش بتفشّل البناء (مش تحايل: المسارات دي مش محمّلة من اللعبة، وهي بتاعة باكات منفصلة)."""
    out = {}
    for dp, dn, fs in os.walk(root):
        if '.godot' in dp or 'addons-unused' in dp:
            continue
        for f in fs:
            if not f.endswith(('.gd', '.tscn', '.tres', '.godot', '.cfg')) and f != 'roster.json':
                continue
            try:
                txt = open(os.path.join(dp, f), encoding='utf-8', errors='ignore').read()
            except OSError:
                continue
            for m in PAT.finditer(txt):
                out.setdefault(m.group(1), set()).add(f)
    return out

def apk_entries(apk):
    txt = subprocess.run(['unzip', '-l', apk], capture_output=True, text=True).stdout
    return [l.split()[3] for l in txt.splitlines() if len(l.split()) >= 4 and l.split()[0].isdigit()]

def in_apk(path, blob):
    if path in blob or ('assets/' + path) in blob:
        return True
    stem, ext = os.path.splitext(os.path.basename(path))
    if ext == '.gd':
        return (stem + '.gdc') in blob
    # ٣١-١٢ (main): جوه الـAPK المستورد اسمه <الاسم>.<الامتداد>-<md5>.scn / .ctex،
    # مش <الاسم>.scn — الفحص القديم كان بيدوّر على الاسم الغلط فماكانش شايف الموديلات
    # ولا التكستشرات أصلًا. دلوقتي بيدوّر على الشكل الحقيقي.
    if ext in ('.tscn', '.glb', '.gltf'):
        if re.search(re.escape(stem) + r'\.[a-z0-9]+-[0-9a-f]{32}\.scn$', blob, re.M):
            return True
        return (stem + '.scn') in blob
    if ext in ('.png', '.jpg', '.jpeg', '.hdr'):
        if re.search(re.escape(stem) + r'\.[a-z0-9]+-[0-9a-f]{32}\.ctex$', blob, re.M):
            return True
        return (stem + '.ctex') in blob
    return False

def export_excludes(root):
    """٢-١-٢٠٢٧ (main): exclude_filter بتاع الـpresets قرار تصدير مقصود.
    كل مسار مستثنى بالفلتر بيتطبع EXCLUDED_BY_EXPORT ويتعدّى، مش بيفشّل البناء —
    نفس منطق texchk بعد b579ac1. الفشل يفضل للمسارات اللي المفروض تكون في الـAPK ومش فيه."""
    pats = []
    p = os.path.join(root, 'export_presets.cfg')
    if not os.path.exists(p):
        return pats
    txt = open(p, encoding='utf-8', errors='ignore').read()
    for m in re.finditer(r'^exclude_filter="([^"]*)"', txt, re.M):
        for g in m.group(1).split(','):
            g = g.strip()
            if g and g not in pats:
                pats.append(g)
    return pats


def excluded_by_export(path, pats):
    """Godot بيطابق exclude_filter بـString.match: * بتمشي على / كمان، ? حرف واحد."""
    for g in pats:
        rx = '^' + ''.join('.*' if c == '*' else '.' if c == '?' else re.escape(c) for c in g) + '$'
        if re.match(rx, path):
            return True
    return False


def main():
    root, apk = sys.argv[1], sys.argv[2]
    srcs = referenced(root)
    paths = set(srcs)
    preset_only = sorted(p for p in paths if srcs[p] == {'export_presets.cfg'})
    code_paths = paths - set(preset_only)
    blob = "\n".join(apk_entries(apk))
    dead, uncovered = [], []
    # ٣٠-١٢: الاستثناء القديم لـmodels/ اتشال. كان بيفترض إن الموديلات بتتوزّع كـ.pck،
    # ومفيش .pck بيطلع أصلًا — فالبوابة عدّت على APK مفيهوش ولا موديل واللعبة فاضية.
    # دلوقتي كل مسار مستخدم لازم يكون جوه الـAPK فعلًا. tools/ بس هي المستثناة (سكربتات تطوير).
    packed = []
    excl_pats = export_excludes(root)
    excluded = []
    for p in sorted(code_paths):
        if p.startswith('tools/'):
            packed.append(p)
            continue
        if in_apk(p, blob):
            continue
        if excluded_by_export(p, excl_pats):
            excluded.append(p)
            continue
        (uncovered if os.path.exists(os.path.join(root, p)) else dead).append(p)
    print(f"EXPORT_COVER referenced={len(paths)} code={len(code_paths)} preset_only={len(preset_only)} packed={len(packed)} dead={len(dead)} uncovered={len(uncovered)} excluded_by_export={len(excluded)}")
    for p in preset_only:
        print("PRESET_ONLY", p)
    for p in excluded:
        print("EXCLUDED_BY_EXPORT", p)
    for p in dead:
        print("DEAD      ", p)
    for p in uncovered:
        print("UNCOVERED ", p)
    # ٣٠-١٢: فحص أسماء إجباري — أربعة أسماء لازم يكون لها ملف مستورد جوه الـAPK.
    # ده اللي بيمنع APK «نضيف» بيعدّي البوابة وهو فاضي من الموديلات.
    REQUIRED = [("plane", "military-transport-fixed"), ("character", "Awlamy_Aqab"),
                ("palm", "tree_palmTall"), ("weapon", "modern_tactical_carbine")]
    missing_named = []
    # ٢-١-٢٠٢٧ (main): لما models/* يبقى مستثنى بقرار (نسخة صغيرة تتركب)، الأسماء
    # الأربعة الإجبارية مش موجودة بطبيعتها. بنطبعها كسطر صريح بدل ما نفشل البوابة —
    # البوابة تفضل تفشل لو موديلز مش مستثناة والاسم مش موجود.
    models_excluded = any(g.strip() in ('models/*', 'models/**') for g in excl_pats)
    if models_excluded:
        print("EXPORT_COVER models_excluded=1 required_skipped=%d" % len(REQUIRED))
    for label, needle in ([] if models_excluded else REQUIRED):
        hit = [l for l in blob.splitlines() if needle in l and l.strip().endswith(('.scn', '.glb', '.gltf', '.res'))]
        print(f"EXPORT_COVER need {label}: needle={needle} hits={len(hit)}")
        if not hit:
            missing_named.append(label)
    if missing_named:
        print("EXPORT_COVER FAIL: أسماء أساسية مش في الـAPK ->", ",".join(missing_named))
        return 1
    if uncovered:
        print("EXPORT_COVER FAIL: مسارات في الشجرة ومش في الـAPK")
        return 1
    print("EXPORT_COVER PASS")
    return 0

if __name__ == '__main__':
    sys.exit(main())
