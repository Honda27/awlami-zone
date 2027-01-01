#!/usr/bin/env python3
"""U-INPUT-1 (Unity) · الواجهة بتستقبل لمس على أندرويد.
يفشل لو: Canvas فيه أزرار بدون GraphicRaycaster · مشهد فيه أزرار بدون EventSystem ·
activeInputHandler=1 (Input System بس) والـUI شغال بـStandaloneInputModule.
الاستخدام: python3 gate/u_input.py --root <unity_project>
"""
import sys, os, re, glob

def read(p):
    try:
        return open(p, encoding="utf-8", errors="replace").read()
    except OSError:
        return ""

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    ps = read(os.path.join(root, "ProjectSettings", "ProjectSettings.asset"))
    manifest = read(os.path.join(root, "Packages", "manifest.json"))
    m = re.search(r"activeInputHandler:\s*(\d+)", ps)
    handler = m.group(1) if m else None
    has_is = "com.unity.inputsystem" in manifest
    scenes = glob.glob(os.path.join(root, "Assets", "**", "*.unity"), recursive=True)
    canvases = ray = es = buttons = 0
    bad = []
    for sc in scenes:
        txt = read(sc); rel = os.path.relpath(sc, root)
        c = len(re.findall(r"m_Canvas:|Canvas:", txt)); g = len(re.findall(r"GraphicRaycaster", txt))
        e = len(re.findall(r"EventSystem", txt)); b = len(re.findall(r"m_OnClick:", txt))
        canvases += c; ray += g; es += e; buttons += b
        if b and c and g == 0: bad.append((rel, "canvas_without_graphicraycaster", b))
        if b and e == 0: bad.append((rel, "no_eventsystem", b))
        if b and handler == "1" and "StandaloneInputModule" in txt: bad.append((rel, "inputsystem_with_standalone_module", b))
    read_ok = bool(ps) and len(scenes) > 0
    ok = read_ok and not bad
    print("U_INPUT_GATE activeInputHandler=%s inputsystem_pkg=%s scenes=%d canvases=%d raycaster=%d eventsystems=%d buttons=%d bad=%d status=%s"
          % (handler or "?", str(has_is).lower(), len(scenes), canvases, ray, es, buttons, len(bad), "PASS" if ok else "FAIL"))
    if not read_ok:
        print("  note: read=0 — مفيش ProjectSettings.asset أو مفيش مشاهد (البوابة مش بتشهد)"); return 2
    for b in bad[:15]: print("  bad %s :: %s buttons=%d" % b)
    return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
