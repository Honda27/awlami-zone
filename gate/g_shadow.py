#!/usr/bin/env python3
"""G-SHADOW-1 · إعداد الظل مكتوب صريح ومقيس.

القاعدة: أي إعداد افتراضي غير مكتوب = ٠ قياس (الافتراضي بيتغيّر مع نسخة المحرك).
المراجع: rendering_server.cpp:3689-3692 (size=4096 · size.mobile=2048 · soft_shadow_filter_quality=2 · .mobile=0)
         render_forward_mobile.cpp:1288 (٤ شقوق = ربع الأطلس لكل شق)

الاستخدام: python3 gate/g_shadow.py [--root .]
"""
import sys, os, re, glob

REQUIRED = [
    "rendering/lights_and_shadows/directional_shadow/size",
    "rendering/lights_and_shadows/directional_shadow/size.mobile",
    "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality",
    "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile",
]

def parse(root):
    p = os.path.join(root, "project.godot")
    if not os.path.exists(p):
        return None
    txt = open(p, encoding="utf-8", errors="replace").read()
    sec, cfg = "", {}
    for line in txt.splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            sec = line[1:-1]
        elif "=" in line and not line.startswith(";"):
            k, v = line.split("=", 1)
            cfg["%s/%s" % (sec, k.strip())] = v.strip()
    return cfg

def lights(root):
    out = []
    for path in glob.glob(os.path.join(root, "**", "*.tscn"), recursive=True):
        try:
            txt = open(path, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        for m in re.finditer(r'\[node name="([^"]+)"[^\]]*type="DirectionalLight3D"[^\]]*\]', txt):
            block = txt[m.start():m.start() + 2000]
            mode = re.search(r"directional_shadow_mode\s*=\s*(\d+)", block)
            dist = re.search(r"directional_shadow_max_distance\s*=\s*([0-9.]+)", block)
            out.append((os.path.relpath(path, root), m.group(1),
                        mode.group(1) if mode else None,
                        dist.group(1) if dist else None))
    return out

def main():
    root = sys.argv[sys.argv.index("--root") + 1] if "--root" in sys.argv else "."
    cfg = parse(root)
    if cfg is None:
        print("SHADOW_GATE FAIL reason=no_project_godot")
        return 2
    missing = [k for k in REQUIRED if k not in cfg]
    size_mobile = cfg.get(REQUIRED[1])
    bad_size = False
    if size_mobile is not None:
        try:
            bad_size = int(size_mobile) > 2048
        except ValueError:
            bad_size = True
    ls = lights(root)
    implicit = [l for l in ls if l[2] is None or l[3] is None]
    ok = not missing and not bad_size and not implicit
    print("SHADOW_GATE explicit=%d/%d missing=%d size=%s size_mobile=%s bad_size=%s lights=%d implicit_lights=%d status=%s"
          % (len(REQUIRED) - len(missing), len(REQUIRED), len(missing),
             cfg.get(REQUIRED[0], "-"), size_mobile or "-", str(bad_size).lower(),
             len(ls), len(implicit), "PASS" if ok else "FAIL"))
    for k in missing:
        print("  missing %s" % k)
    for l in implicit[:10]:
        print("  implicit %s :: %s mode=%s max_distance=%s" % l)
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
