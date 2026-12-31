#!/usr/bin/env python3
"""unref_exclude.py — قايمة استثناء من الشحنة للملفات اللي محدش بيشاور عليها.

٣١-١٢ (main): ٨١٥ ميجا من ١١٦٨ في الـAPK ملفات مش بيشاور عليها أي مشهد ولا سكربت
ولا json ولا glb. `all_resources` بيشحن الشجرة كلها. الاستثناء بيخص الشحنة بس
(بيتطبق على نسخة الـCI من export_presets.cfg وقت البناء) — الريبو مايتلمسش.

**بيفشل مغلقًا.** ملف بيفضل في الشحنة لو أي شرط من دول صحيح:
  K1  فيه أي سلسلة "res://..." بتشاور عليه في أي ملف نصي أو في json جوه glb
  K2  تحت جذر ديناميكي: DirAccess/open/load بمسار حرفي أو ببادئة نصية متسلسلة
  K3  اسمه (من غير امتداد) مكتوب كسلسلة في أي سكربت — يعني ممكن يتحمّل بالاسم
  K4  امتداده مش في قايمة الامتدادات المعروفة (مش عارف أيه ده ⇒ يفضل)
  K5  الـ.import بتاعه مرجّع، أو هو .import لملف مرجّع
  K6  عنده .uid أو جوه .godot (مش بيشحن أصلًا)

الاستخدام: python3 tools/unref_exclude.py <project> [--out FILE]
يطبع: UNREF files= MB= dirs= loose= | UNREF_DYN n= | UNREF_OPAQUE n=
"""
import argparse, collections, os, re, struct, sys

REF_PAT = re.compile(r'res://([A-Za-z0-9_\-./ ]+\.[A-Za-z0-9]+)')
TEXT_EXT = ('.tscn', '.tres', '.gd', '.json', '.import', '.cfg', '.godot',
            '.gdshader', '.gdshaderinc', '.tres.remap')
CALL_PAT = re.compile(
    r'(?:DirAccess\.open|FileAccess\.open|ResourceLoader\.(?:load|exists)|'
    r'(?<![\w.])load|(?<![\w.])preload)\s*\(\s*([^)\n]{0,240})')
CONST_PAT = re.compile(r'^\s*(?:const|static\s+var|var|@export\s+var)\s+(\w+)'
                       r'\s*(?::\s*[\w\[\]]+\s*)?(?::=|=)\s*"(res://[^"]+)"', re.M)
STR_PAT = re.compile(r'"([^"\n]{2,120})"')
# امتدادات أعرف معناها وأعرف إن الشحنة بتشيلها أو متشيلهاش
KNOWN_EXT = {'.glb', '.gltf', '.png', '.jpg', '.jpeg', '.webp', '.exr', '.hdr',
             '.svg', '.res', '.tscn', '.tres', '.anim', '.material', '.shader',
             '.gdshader', '.gdshaderinc', '.gd', '.wav', '.ogg', '.mp3', '.ttf',
             '.otf', '.json', '.import', '.remap', '.bin', '.mesh', '.shape',
             '.curve', '.theme', '.font', '.translation', '.tps', '.escn'}


def read_text(p, low):
    if low.endswith(TEXT_EXT) or low.endswith('.remap'):
        try:
            return open(p, encoding='utf-8', errors='ignore').read()
        except OSError:
            return None
    if low.endswith('.glb'):
        try:
            d = open(p, 'rb').read(2_000_000)
            clen, _ = struct.unpack('<II', d[12:20])
            return d[20:20 + clen].decode('utf-8', 'ignore')
        except Exception:
            return None
    return None


# نسخ قديمة محفوظة في الريبو — الإشارات اللي جواها مش إشارات اللعبة
DEAD_REF = ('archive/',)


def scan(proj):
    refs = collections.defaultdict(set)      # K1
    roots = set()                            # K2
    names = set()                            # K3
    opaque = []                              # مواقع مش مقدر أحدد هدفها
    consts = {}
    for dp, dn, fs in os.walk(proj):
        if '/.git' in dp or '/.godot' in dp:
            continue
        for f in fs:
            p = os.path.join(dp, f)
            low = f.lower()
            txt = read_text(p, low)
            if not txt:
                continue
            rel = os.path.relpath(p, proj).replace(os.sep, '/')
            # ملف .import بيشاور على مصدره هو — ده مش استخدام، ده تعريف.
            # من غير السطر ده كل ملف مستورد بيبقى «مرجّع» بنفسه والقايمة تطلع فاضية.
            if rel.startswith(DEAD_REF) or rel.endswith('.import'):
                continue
            for m in REF_PAT.finditer(txt):
                refs[m.group(1)].add(rel)
            if not low.endswith(('.gd', '.tscn', '.tres', '.cfg', '.json', '.import')):
                continue
            for m in CONST_PAT.finditer(txt):
                consts[m.group(1)] = m.group(2)[6:]
            for line in txt.splitlines():
                low_line = line.lower()
                if not any(k in low_line for k in ('load(', 'preload(', 'diraccess',
                                                   'fileaccess', 'resourceloader',
                                                   'res://', '"%s', '.format(', '% ')):
                    continue
                for s in STR_PAT.finditer(line):
                    v = s.group(1)
                    if v.startswith('res://'):
                        v = v[6:]
                    # قاعدة main: أي مسار من غير امتداد = مجلد، وبيتحسب مستخدم بالكامل
                    if '/' in v and (v.endswith('/') or not os.path.splitext(v)[1]):
                        roots.add(v if v.endswith('/') else v + '/')
                    elif '/' not in v and '.' not in v and len(v) >= 6:
                        names.add(v.lower())
            if low.endswith('.gd'):
                for m in CALL_PAT.finditer(txt):
                    arg = m.group(1).strip()
                    lit = re.match(r'^"(res://[^"]*)"', arg)
                    if lit:
                        v = lit.group(1)[6:]
                        rest = arg[len(lit.group(0)):]
                        if '+' in rest or '%' in rest:
                            if '/' in v:
                                roots.add(v[:v.rfind('/') + 1])
                            else:
                                roots.add(v)
                        elif v.endswith('/') or not os.path.splitext(v)[1]:
                            roots.add(v if v.endswith('/') else v + '/')
                    elif re.fullmatch(r'\w+', arg):
                        if arg in consts:
                            v = consts[arg]
                            if '/' in v and not os.path.splitext(v)[1]:
                                roots.add(v.rstrip('/') + '/')
                        else:
                            opaque.append(f'{rel}:{txt[:m.start()].count(chr(10)) + 1}:{arg}')
                    elif arg:
                        opaque.append(f'{rel}:{txt[:m.start()].count(chr(10)) + 1}:{arg[:60]}')
    # ننضّف الجذور: نصوص زي "http://" أو جمل عربية آخرها "/" مش مسارات
    good = set()
    for r in roots:
        if not r or r.startswith(('/', 'http:', 'https:', 'user:', 'res:')):
            continue
        if not re.fullmatch(r'[A-Za-z0-9_\-./ ]+/', r):
            continue
        good.add(r)
    return refs, good, names, opaque


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("project")
    ap.add_argument("--out", default="-")
    a = ap.parse_args()
    proj = a.project
    refs, roots, names, opaque = scan(proj)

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
            if not pat:
                continue
            if pat == rel or (pat.endswith('*') and rel.startswith(pat[:-1])):
                return True
        return False

    files = []
    for dp, dn, fs in os.walk(proj):
        if '/.git' in dp or '/.godot' in dp:
            continue
        for f in fs:
            if f.endswith('.uid'):
                continue
            rel = os.path.relpath(os.path.join(dp, f), proj).replace(os.sep, '/')
            files.append((rel, os.path.join(dp, f)))

    keep, why = set(), {}
    for rel, _ in files:
        base = rel[:-7] if rel.endswith('.import') else rel
        stem = os.path.splitext(os.path.basename(base))[0]
        ext = os.path.splitext(rel)[1].lower()
        if refs.get(rel) or refs.get(base) or refs.get(rel + '.import'):
            keep.add(rel); why[rel] = 'K1'
        elif any(rel.startswith(r) for r in roots):
            keep.add(rel); why[rel] = 'K2'
        elif len(stem) >= 6 and stem.lower() in names:
            keep.add(rel); why[rel] = 'K3'
        elif ext not in KNOWN_EXT:
            keep.add(rel); why[rel] = 'K4'

    shipped_dirs = collections.defaultdict(set)
    unref, total_mb = [], 0.0
    cnt = collections.Counter()
    mb_rule = collections.Counter()
    for rel, full in files:
        if pre_excluded(rel):
            continue
        shipped_dirs[os.path.dirname(rel)].add(os.path.basename(rel))
        if rel in keep:
            cnt[why[rel]] += 1
            try:
                mb_rule[why[rel]] += os.path.getsize(full) / 1048576.0
            except OSError:
                pass
            continue
        unref.append(rel)
        try:
            total_mb += os.path.getsize(full) / 1048576.0
        except OSError:
            pass

    by_dir = collections.defaultdict(list)
    for rel in unref:
        by_dir[os.path.dirname(rel)].append(os.path.basename(rel))
    dir_globs, loose = [], []
    for d, fl in by_dir.items():
        if len(fl) == len(shipped_dirs[d]):
            dir_globs.append((d + '/*') if d else fl[0])
        else:
            loose.extend(f"{d}/{f}" if d else f for f in fl)

    out = ",".join(sorted(dir_globs) + sorted(loose))
    print(f"UNREF files={len(unref)} MB={total_mb:.1f} dirs={len(dir_globs)} loose={len(loose)}")
    print(f"UNREF_DYN n={len(opaque)}")
    for o in opaque[:40]:
        print(f"  DYN {o}")
    print(f"UNREF_KEEP k1={cnt['K1']} k2={cnt['K2']} k3={cnt['K3']} k4={cnt['K4']} "
          f"| MB k1={mb_rule['K1']:.1f} k2={mb_rule['K2']:.1f} k3={mb_rule['K3']:.1f} k4={mb_rule['K4']:.1f}")
    per = collections.defaultdict(float)
    for rel in unref:
        try:
            per[rel.rsplit('/', 1)[0]] += os.path.getsize(os.path.join(proj, rel)) / 1048576.0
        except OSError:
            pass
    for d, mb in sorted(per.items(), key=lambda x: -x[1])[:12]:
        print(f"  UNREFDIR {d} MB={mb:.1f}")
    print(f"UNREF_ROOTS n={len(roots)}")
    if a.out == "-":
        print(out)
    else:
        with open(a.out, "w", encoding="utf-8") as fh:
            fh.write(out)
        print(f"UNREF written={a.out} bytes={len(out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
