#!/usr/bin/env python3
"""U-COMPILE-1 v4 (Unity) · CS0101 بمفتاح صحيح: أسمبلي + نيم سبيس + نوع عليا + مش partial.

تصحيح v3: كان بيقرا النيم سبيس والنوع المتداخل بس لو الـ`{` في نفس السطر (Allman style في TMP
وuGUI بيحط الـ`{` في سطر لوحده) — فكان بيرجع للاسم المجرد ويطلع ٢٦٦ ضجيج. v4 بيمشي على الأقواس
بالترتيب الحقيقي، فأي أسلوب كتابة بيتقرا صح.

الحكم:
  FAIL      = نفس (أسمبلي, نيم سبيس, سلسلة الأنواع العليا, الاسم) في ملفين، ولا واحد فيهم partial، ولا واحد جوه #if
  UNCERTAIN = نفس الاسم الكامل بس واحد منهم جوه #if (ممكن يكون حصري)
  PASS      = مفيش FAIL
كود الخروج: 0 PASS · 1 FAIL · 2 UNCERTAIN بس · 3 INCOMPLETE (القراءة أقل من المتوقع)
الاستخدام: python3 gate/u_compile.py --root <project> [--expect N] [--list-read]
"""
import sys, os, re, json, collections

TOK = re.compile(
    r"(?P<ns>\bnamespace\s+(?P<nsn>[A-Za-z_][\w.]*))"
    r"|(?P<type>\b(?:class|struct|enum|interface)\s+(?P<tn>[A-Za-z_]\w*))"
    r"|(?P<open>\{)|(?P<close>\})"
)

def asmdef_map(root):
    out = {}
    for dp, dn, fn in os.walk(os.path.join(root, "Assets")):
        for f in fn:
            if f.endswith(".asmdef"):
                name = os.path.splitext(f)[0]
                try:
                    name = json.load(open(os.path.join(dp, f), encoding="utf-8")).get("name", name)
                except Exception:
                    pass
                out[os.path.relpath(dp, root)] = name
    return out

def assembly_of(rel, amap):
    parts = os.path.dirname(rel).split(os.sep)
    for i in range(len(parts), -1, -1):
        d = os.sep.join(parts[:i]) if i else "."
        if d in amap:
            return amap[d]
    return "Assembly-CSharp"

def parse_file(path):
    """[(full_name, line, partial, conditional)] — الأقواس بالترتيب، أي أسلوب كتابة."""
    txt = open(path, encoding="utf-8", errors="replace").read()
    stack, pending, out = [], [], []
    cond = 0
    file_ns = ""
    for i, ln in enumerate(txt.splitlines(), 1):
        s = ln.strip()
        if s.startswith("#if"):
            cond += 1
            continue
        if s.startswith("#endif"):
            cond = max(0, cond - 1)
            continue
        if s.startswith("//"):
            continue
        m = re.match(r"namespace\s+([A-Za-z_][\w.]*)\s*;", s)
        if m:
            file_ns = m.group(1)
            continue
        for mt in TOK.finditer(ln):
            if mt.group("ns"):
                pending.append(("ns", mt.group("nsn"), False, cond > 0))
            elif mt.group("type"):
                tn = mt.group("tn")
                nss = [n for k, n, _, _ in stack if k == "ns"]
                outer = [n for k, n, _, _ in stack if k == "type"]
                base = ".".join(nss) if nss else file_ns
                full = (base + "." if base else "") + "".join(o + "+" for o in outer) + tn
                out.append((full, i, "partial" in ln, cond > 0))
                pending.append(("type", tn, "partial" in ln, cond > 0))
            elif mt.group("open"):
                if pending:
                    stack.append(pending.pop(0))
                else:
                    stack.append(("block", "", False, False))
            elif mt.group("close"):
                if stack:
                    stack.pop()
    return out

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    expect = int(a[a.index("--expect") + 1]) if "--expect" in a else None
    list_read = "--list-read" in a

    files = []
    for dp, dn, fn in os.walk(os.path.join(root, "Assets")):
        dn[:] = [d for d in dn if d not in (".git", "Library", "Temp", "obj")]
        for f in fn:
            if f.endswith(".cs"):
                files.append(os.path.relpath(os.path.join(dp, f), root))
    if not files:
        print("U_COMPILE_GATE FAIL reason=no_cs_files read=0")
        return 3

    amap = asmdef_map(root)
    decls = collections.defaultdict(list)
    read = 0
    for rel in files:
        try:
            for full, line, partial, cond in parse_file(os.path.join(root, rel)):
                decls[(assembly_of(rel, amap), full)].append((rel, line, partial, cond))
            read += 1
        except OSError:
            continue

    fails, uncertain = [], []
    for (asm, full), locs in decls.items():
        if len({l[0] for l in locs}) < 2:
            continue
        if any(l[2] for l in locs):
            continue
        if any(l[3] for l in locs):
            uncertain.append((locs[0][0], locs[0][1], "conditional_dup", full))
            continue
        for rel, line, _, _ in locs:
            fails.append((rel, line, "CS0101", full,
                          "معرّف %d مرات في أسمبلي %s" % (len(locs), asm)))

    ok = not fails
    status = "PASS" if ok else "FAIL"
    if expect is not None and read < expect:
        status = "INCOMPLETE"
    print("U_COMPILE_GATE files_read=%d/%s assemblies=%d types=%d fails=%d uncertain=%d status=%s"
          % (read, expect if expect else "?", len(set(amap.values())) or 1, len(decls),
             len(fails), len(uncertain), status))
    for f in fails[:30]:
        print("  FAIL %s:%d · %s · %s · %s" % f)
    for u in uncertain[:20]:
        print("  UNCERTAIN %s:%d · %s · %s" % u)
    if list_read:
        for rel in files:
            print("  read %s" % rel)
    if status == "INCOMPLETE":
        return 3
    if not fails and uncertain:
        return 2
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
