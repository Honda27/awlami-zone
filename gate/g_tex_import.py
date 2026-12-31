#!/usr/bin/env python3
"""G-TEXIMPORT-1 (Godot) · بوابة إعداد استيراد التكستشر — بتمنع التلطيش والحجم.

المصدر: docs.godotengine.org/en/4.4/tutorials/assets_pipeline/importing_images.html
  · VRAM Compressed على الموبايل = ETC2 افتراضيًا (جودة أقل). ASTC بيحتاج High Quality + Forward+/Mobile.
  · Mipmaps بتزوّد النعومة/التلطيش؛ التخفيف بـ Rendering > Textures > Default Filters > Texture Mipmap Bias سالب.
  · Lossless/Lossy مش بيقللوا VRAM · 2048² RGBA8 بميپمابس = 21.33 MiB مقابل 5.33 MiB مضغوط.

الحكم:
  FAIL = تكستشر 3D (detect_3d) بـ compress/mode=2 (VRAM Compressed) و high_quality=false → ETC2 = تلطيش على الموبايل
  FAIL = مفيش mipmaps لتكستشر 3D (بيلمع/بيتحرك)
  UNCERTAIN = mode=0 (Lossless) على تكستشر ≥1024 (حجم VRAM كبير)
كود الخروج: 0 · 1 FAIL · 2 UNCERTAIN · 3 INCOMPLETE
الاستخدام: python3 gate/g_tex_import.py --root <godot_project> [--expect N]
"""
import sys, os, re, glob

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

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    expect = int(a[a.index("--expect") + 1]) if "--expect" in a else None

    files = glob.glob(os.path.join(root, "**", "*.import"), recursive=True)
    fails, uncertain, read = [], [], 0
    for p in files:
        rel = os.path.relpath(p, root)
        d = parse_import(p)
        if not any(k.startswith("compress/") for k in d):
            continue
        read += 1
        mode = d.get("compress/mode", "?")
        hq = d.get("compress/high_quality", "false").lower() == "true"
        det3d = d.get("detect_3d/compress_to", "0")
        mip = d.get("mipmaps/generate", "false").lower() == "true"
        size = d.get("size_limit", "")
        if mode == "2" and not hq:
            fails.append((rel, "vram_compressed_no_high_quality", "ETC2 على الموبايل = تلطيش — فعّل compress/high_quality=true (ASTC) أو ارفع الجودة"))
        if det3d != "0" and not mip:
            fails.append((rel, "no_mipmaps_3d", "تكستشر 3D بدون mipmaps — يلمع ويتحرك"))
        if mode == "0" and size not in ("", "0"):
            uncertain.append((rel, "lossless_large", "Lossless = VRAM كامل — راجع الحجم"))

    status = "PASS" if not fails else "FAIL"
    if expect is not None and read < expect:
        status = "INCOMPLETE"
    print("TEXIMPORT_GATE imports_read=%d/%s fails=%d uncertain=%d status=%s"
          % (read, expect if expect else "?", len(fails), len(uncertain), status))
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
