#!/usr/bin/env python3
"""G-TEX-1 · تكرار التكستشرات بالـmd5.

الوضع الحالي (٣١ ديسمبر): ٤٨٧٫٨ ميجا في ١٨٥ مجموعة / ١٤٢٧ ملف ≈ ٣٨٪ من البناء.
الشرط: المكرر ≤ ٥٪ من حجم الأصول.

الاستخدام: python3 gate/g_tex.py [--root .] [--max-pct 5]
"""
import sys, os, hashlib, collections

EXT = (".png", ".jpg", ".jpeg", ".webp", ".exr", ".hdr", ".ktx", ".ktx2", ".svg", ".tga", ".bmp")
SKIP = (".git", ".godot", "android", "build")


def shipped_excludes(root):
    """31-12 (owner): البوابة كانت بتعد كل ملفات الريبو — بما فيها اللي مش بيتشحن.
    addons-unused/ (450MB) و archive/ (185MB) مستثنيين من الـAPK في export_presets.cfg،
    فكانوا بيمثلوا 46% تكرار مش موجود في البناء. البوابة بقت تحترم exclude_filter."""
    path = os.path.join(root, "export_presets.cfg")
    pats = []
    if not os.path.exists(path):
        return pats
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.strip()
        if line.startswith("exclude_filter="):
            val = line.split("=", 1)[1].strip().strip('"')
            for raw in val.split(","):
                raw = raw.strip()
                if not raw:
                    continue
                # *.uid وأمثالها: امتداد بس. dir/* و dir/*/* : مجلد كامل.
                if raw.startswith("*."):
                    pats.append(("ext", raw[1:]))
                elif "/*" in raw:
                    pats.append(("dir", raw.split("/*")[0].rstrip("/")))
                else:
                    pats.append(("exact", raw))
    return pats


def excluded(rel, pats):
    rel = rel.replace(os.sep, "/")
    for kind, val in pats:
        if kind == "ext" and rel.endswith(val):
            return True
        if kind == "dir" and (rel == val or rel.startswith(val + "/")):
            return True
        if kind == "exact" and rel == val:
            return True
    return False

def main():
    root = "."
    max_pct = 5.0
    args = sys.argv[1:]
    if "--root" in args:
        root = args[args.index("--root") + 1]
    if "--max-pct" in args:
        max_pct = float(args[args.index("--max-pct") + 1])

    pats = shipped_excludes(root)
    groups = collections.defaultdict(list)
    total = 0
    n = 0
    skipped = 0
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP]
        for f in filenames:
            if not f.lower().endswith(EXT):
                continue
            p = os.path.join(dirpath, f)
            rel0 = os.path.relpath(p, root)
            if excluded(rel0, pats):
                skipped += 1
                continue
            try:
                st = os.stat(p)
                h = hashlib.md5()
                with open(p, "rb") as fh:
                    for chunk in iter(lambda: fh.read(1 << 20), b""):
                        h.update(chunk)
            except OSError:
                continue
            total += st.st_size
            n += 1
            groups[h.hexdigest()].append((os.path.relpath(p, root), st.st_size))

    dup_groups = {k: v for k, v in groups.items() if len(v) > 1}
    dup_bytes = sum(sum(s for _, s in v[1:]) for v in dup_groups.values())
    pct = (dup_bytes / total * 100.0) if total else 0.0
    ok = pct <= max_pct and n > 0
    print("TEX_GATE files=%d unique=%d groups=%d dup_bytes=%d total_bytes=%d dup_pct=%.1f max_pct=%.1f status=%s"
          % (n, len(groups), len(dup_groups), dup_bytes, total, pct, max_pct,
             "PASS" if ok else "FAIL"))
    if n == 0:
        print("TEX_GATE NOTE read=0 (مفيش تكستشرات — البوابة مش بتشهد)")
        return 2
    worst = sorted(dup_groups.values(), key=lambda v: -sum(s for _, s in v[1:]))[:10]
    for v in worst:
        print("  dup x%d %s (%d KB each)" % (len(v), v[0][0], v[0][1] // 1024))
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
