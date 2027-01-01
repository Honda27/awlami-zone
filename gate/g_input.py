#!/usr/bin/env python3
"""G-INPUT-1 · كل زرار واجهة بيستقبل لمس على أندرويد.

السبب (من كود Godot 4.4):
  core/input/input.cpp:768-780      التحويل لمسة→ضغطة ماوس بيحصل بس لو emulate_mouse_from_touch مفعّل
  scene/gui/base_button.cpp:55-62   BaseButton بيعالج InputEventMouseButton بس
  scene/main/viewport.cpp:2079      اللمسة بتوصل للControl كـScreenTouch ومش بتتحول
يعني: emulate مقفول + أي Button = زرار ميت على الجهاز.

الاستخدام: python3 gate/g_input.py [--root .]
"""
import sys, os, re, glob

BASE_TYPES = ("Button", "TextureButton", "CheckBox", "CheckButton", "OptionButton",
              "MenuButton", "LinkButton", "BaseButton")

def read_project(root):
    p = os.path.join(root, "project.godot")
    if not os.path.exists(p):
        return None, {}
    txt = open(p, encoding="utf-8", errors="replace").read()
    sec, cfg = "", {}
    for line in txt.splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            sec = line[1:-1]
        elif "=" in line and not line.startswith(";"):
            k, v = line.split("=", 1)
            cfg[f"{sec}/{k.strip()}"] = v.strip()
    return txt, cfg

def boolval(cfg, key, default):
    v = cfg.get(key)
    if v is None:
        return default
    return v.strip().lower() in ("true", "1")

def scan(root):
    buttons, touch_safe, scenes = [], [], 0
    for path in glob.glob(os.path.join(root, "**", "*.tscn"), recursive=True):
        scenes += 1
        rel = os.path.relpath(path, root)
        try:
            txt = open(path, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        for m in re.finditer(r'\[node name="([^"]+)"[^\]]*type="([^"]+)"', txt):
            if m.group(2) in BASE_TYPES:
                buttons.append((rel, m.group(1), m.group(2)))
    for path in glob.glob(os.path.join(root, "**", "*.gd"), recursive=True):
        try:
            txt = open(path, encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        if "InputEventScreenTouch" in txt:
            touch_safe.append(os.path.relpath(path, root))
    return buttons, touch_safe, scenes

def main():
    root = "."
    if "--root" in sys.argv:
        root = sys.argv[sys.argv.index("--root") + 1]
    txt, cfg = read_project(root)
    if txt is None:
        print("INPUT_GATE FAIL reason=no_project_godot root=%s" % root)
        return 2
    emulate = boolval(cfg, "input_devices/pointing/emulate_mouse_from_touch", True)
    buttons, touch_safe, scenes = scan(root)
    unsafe = [] if emulate else [b for b in buttons]
    ok = (not unsafe) or bool(touch_safe)
    print("INPUT_GATE emulate=%s buttons=%d touch_safe_files=%d scenes=%d unsafe=%d status=%s"
          % (str(emulate).lower(), len(buttons), len(touch_safe), scenes, len(unsafe),
             "PASS" if ok else "FAIL"))
    # R0.2: البوابة لازم تثبت إنها قرأت مدخلات
    if scenes == 0 and not buttons:
        print("INPUT_GATE NOTE read=0 (مفيش مشاهد — البوابة مش بتشهد)")
        return 2
    for rel, name, typ in unsafe[:20]:
        print("  unsafe %s :: %s (%s)" % (rel, name, typ))
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
