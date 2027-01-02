#!/usr/bin/env python3
"""apk_gate.py — بوابة على النسخة المصدَّرة نفسها، مش على الشجرة.

٣١-١٢ (main): الدرس اللي دفع تمنه رن الجهاز — كل قياساتنا كانت من الشجرة، والمحرر
بيقرا project.godot مباشرة. النسخة المصدَّرة فيها assets/project.binary، ولو الملف ده
مش بيتفك على المحرك اللي جواه، اللعبة بتفتح بإعدادات ناقصة.

اللي البوابة بتعمله، كله من جوه الـAPK:
  ١) تفك assets/project.binary بمحرك Godot (نفس الإصدار) في مجلد معزول.
  ٢) تتأكد إن مفيش "Error decoding property" في المخرَج.
  ٣) تتأكد إن application/config/name مش فاضي.
  ٤) تتأكد إن input/jump و input/fire اتفكّوا (مش MISSING).
  ٥) تتأكد إن كل autoload في الإعدادات المفكوكة موجود جوه الـAPK كـ.gdc (أو .gd).

الاستخدام:
  python3 tools/apk_gate.py --godot /path/to/godot --apk out.apk
rc=0 يعني عدّت، rc=3 يعني رفضت.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

CHECK_GD = '''extends SceneTree
func _init() -> void:
\tprint("APKGATE name=[", ProjectSettings.get_setting("application/config/name", ""), "]")
\tprint("APKGATE jump=", ProjectSettings.get_setting("input/jump", "MISSING"))
\tprint("APKGATE fire=", ProjectSettings.get_setting("input/fire", "MISSING"))
\tvar parts := []
\tfor pr in ProjectSettings.get_property_list():
\t\tvar n := str(pr.get("name", ""))
\t\tif n.begins_with("autoload/"):
\t\t\tparts.append(n.substr(9) + "=" + str(ProjectSettings.get_setting(n)))
\tprint("APKGATE autoload=", "|".join(parts))
\tprint("APKGATE main_scene=[", ProjectSettings.get_setting("application/run/main_scene", ""), "]")
\tquit()
'''


def fail(msg):
    print(f"APKGATE ok=false why={msg}")
    return 3


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--apk", required=True)
    ap.add_argument("--timeout", type=int, default=180)
    a = ap.parse_args()

    if not os.path.isfile(a.apk):
        return fail("no_apk")
    if not os.path.isfile(a.godot):
        return fail("no_godot")

    try:
        z = zipfile.ZipFile(a.apk)
    except zipfile.BadZipFile:
        return fail("bad_zip")
    entries = set(z.namelist())
    if "assets/project.binary" not in entries:
        return fail("no_project_binary")

    tmp = tempfile.mkdtemp(prefix="apkgate-")
    try:
        with open(os.path.join(tmp, "project.binary"), "wb") as f:
            f.write(z.read("assets/project.binary"))
        with open(os.path.join(tmp, "_apkgate.gd"), "w", encoding="utf-8") as f:
            f.write(CHECK_GD)

        env = dict(os.environ)
        env.setdefault("HOME", tmp)
        try:
            r = subprocess.run(
                [a.godot, "--headless", "--path", tmp, "--script", "res://_apkgate.gd"],
                capture_output=True, text=True, timeout=a.timeout, env=env,
            )
        except subprocess.TimeoutExpired:
            return fail("godot_timeout")
        out = (r.stdout or "") + (r.stderr or "")

        if "Error decoding property" in out:
            bad = re.findall(r"Error decoding property: '([^']+)'", out)
            print("APKGATE decode_errors=", ",".join(bad[:10]))
            return fail("project_binary_decode")

        name = ""
        m = re.search(r"^APKGATE name=\[(.*)\]$", out, re.M)
        if m:
            name = m.group(1).strip()
        jump_ok = "APKGATE jump=MISSING" not in out and "APKGATE jump=" in out
        fire_ok = "APKGATE fire=MISSING" not in out and "APKGATE fire=" in out
        al = {}
        m = re.search(r"^APKGATE autoload=(.*)$", out, re.M)
        if m and m.group(1).strip():
            for part in m.group(1).split("|"):
                if "=" in part:
                    k, v = part.split("=", 1)
                    al[k.strip()] = v.strip()
        main_scene = ""
        m = re.search(r"^APKGATE main_scene=\[(.*)\]$", out, re.M)
        if m:
            main_scene = m.group(1).strip()

        print(f"APKGATE binary_bytes={len(z.read('assets/project.binary'))} "
              f"name_len={len(name)} jump_ok={jump_ok} fire_ok={fire_ok} "
              f"autoloads={len(al)} main_scene={main_scene}")

        if not name:
            return fail("empty_project_name")
        if not jump_ok:
            return fail("input_jump_missing")
        if not fire_ok:
            return fail("input_fire_missing")

        # كل autoload لازم يكون جوه الـAPK — الكلاس اللي مش موجود بيتسجل null.
        missing = []
        for k, v in (al or {}).items():
            p = str(v).lstrip("*")
            if p.startswith("res://"):
                p = p[6:]
            cands = ["assets/" + p, "assets/" + p.replace(".gd", ".gdc")]
            if not any(c in entries for c in cands):
                missing.append(f"{k}:{p}")
        print(f"APKGATE autoload_missing={len(missing)}" + ((" -> " + ",".join(missing[:8])) if missing else ""))
        if missing:
            return fail("autoload_not_packed")

        print("APKGATE ok=true")
        return 0
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
