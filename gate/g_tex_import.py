#!/usr/bin/env python3
"""G-TEXIMPORT-1 v2 (Godot) · إعداد استيراد التكستشر — بيفرّق بين «قيمة افتراضية» و«استخدام فعلي».

تصحيح v1: `detect_3d/compress_to` حقل افتراضي في كل PNG معناها «لو استُخدمت في 3D أعد استيرادها
بضغط VRAM» — مش إنها 3D. v1 كان بيحسب أي أيقونة «3D بدون mipmaps» وطلع ٣٠٧ فشل من ٨٢٠.

v2 بيحدد «مستخدمة في 3D» من الاستخدام الفعلي:
  (أ) مسارها مربوط كمادة على ميش في .tscn/.tres (StandardMaterial3D/ORMMaterial3D + *_texture = ExtResource)
  (ب) أو مسارها تحت مجلد موديلات/بيئات (models/ · textures/ · hdri/ · env*)
والأيقونات بتخرج صراحةً: icon*.png · أي مسار في project.godot كأيقونة · export_presets.cfg.

الحكم:
  FAIL      = تكستشر 3D فعلية + (VRAM Compressed بدون high_quality → ETC2) أو (بدون mipmaps)
  UNCERTAIN = 2D بـVRAM Compressed (التوثيق بينصح ضدها للـ2D)
كود الخروج: 0 · 1 FAIL · 2 UNCERTAIN · 3 INCOMPLETE
الاستخدام: python3 gate/g_tex_import.py --root <godot_project> [--expect N]
"""
import sys, os, re, glob

EXT_RX = re.compile(r'\[ext_resource[^\]]*type="Texture2D"[^\]]*path="res://([^"]+)"[^\]]*id="([^"]+)"')
MAT_TEXTURE_RX = re.compile(r'\b\w*texture\w*\s*=\s*ExtResource\("([^"]+)"\)')
THREE_D_MARKERS = ("StandardMaterial3D", "ORMMaterial3D", "BaseMaterial3D")
MODEL_DIRS = ("models/", "textures/", "hdri/", "environment", "env/")

def parse_import(path):
    d = {}
    try:
        txt = open(path, encoding="utf-8", errors="replace").read()
    except OSError:
        return d
    for ln in txt.splitlines():
        if "=" in ln and not ln.startswith("["):
            k, v = ln.split("=", 1)
            d[k.strip()] = v.strip()
    return d

def used_in_3d(root):
    """مسار الصورة → مصدر الدليل ('material:<file>' أو 'dir')."""
    used = {}
    for pat in ("**/*.tscn", "**/*.tres"):
        for p in glob.glob(os.path.join(root, pat), recursive=True):
            try:
                txt = open(p, encoding="utf-8", errors="replace").read()
            except OSError:
                continue
            if not any(m in txt for m in THREE_D_MARKERS):
                continue
            ids = {m.group(2): m.group(1) for m in EXT_RX.finditer(txt)}
            for m in MAT_TEXTURE_RX.finditer(txt):
                path = ids.get(m.group(1))
                if path:
                    used[path] = "material:%s" % os.path.relpath(p, root)
    return used

def icon_paths(root):
    icons = set()
    for p in glob.glob(os.path.join(root, "**", "icon*.png"), recursive=True):
        icons.add(os.path.relpath(p, root))
    pg = os.path.join(root, "project.godot")
    try:
        txt = open(pg, encoding="utf-8", errors="replace").read()
        for m in re.finditer(r'"(res://[^"]+\.png)"', txt):
            icons.add(m.group(1)[len("res://"):])
    except OSError:
        pass
    return icons

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    expect = int(a[a.index("--expect") + 1]) if "--expect" in a else None

    mat_used = used_in_3d(root)
    icons = icon_paths(root)
    files = glob.glob(os.path.join(root, "**", "*.import"), recursive=True)

    fails, uncertain, read = [], [], 0
    for p in files:
        rel = os.path.relpath(p, root)
        src = rel[:-len(".import")]
        if not any(k.startswith("compress/") for k in parse_import(p)):
            continue
        read += 1
        if src in icons or os.path.basename(src).startswith("icon"):
            continue
        d = parse_import(p)
        mode = d.get("compress/mode", "?")
        hq = d.get("compress/high_quality", "false").lower() == "true"
        mip = d.get("mipmaps/generate", "false").lower() == "true"

        is3d = src in mat_used or any(src.startswith(x) or ("/" + x) in src for x in MODEL_DIRS)
        if is3d:
            if mode == "2" and not hq:
                fails.append((src, "vram_compressed_no_high_quality",
                              "ETC2 على الموبايل = تلطيش — compress/high_quality=true (ASTC) [%s]"
                              % mat_used.get(src, "dir")))
            if not mip:
                fails.append((src, "no_mipmaps_3d",
                              "تكستشر 3D بدون mipmaps — تلمع وتتحرك [%s]" % mat_used.get(src, "dir")))
        elif mode == "2":
            uncertain.append((src, "vram_compressed_2d", "VRAM Compressed على 2D — التوثيق بينصح ضدها"))

    status = "PASS" if not fails else "FAIL"
    if expect is not None and read < expect:
        status = "INCOMPLETE"
    print("TEXIMPORT_GATE imports_read=%d/%s three_d_used=%d icons=%d fails=%d uncertain=%d status=%s"
          % (read, expect if expect else "?", len(mat_used), len(icons), len(fails), len(uncertain), status))
    for f in fails[:25]:
        print("  FAIL %s · %s · %s" % f)
    for u in uncertain[:10]:
        print("  UNCERTAIN %s · %s · %s" % u)
    if status == "INCOMPLETE":
        return 3
    if not fails and uncertain:
        return 2
    return 0 if not fails else 1

if __name__ == "__main__":
    sys.exit(main())
