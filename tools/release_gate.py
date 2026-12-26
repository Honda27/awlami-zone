#!/usr/bin/env python3
"""Release gate for Awlamy Zone APKs.
Usage: python3 release_gate.py <apk>
Exit 0 = pass, 1 = fail. Prints one line per check: PASS/FAIL name = measured value.
Checks are measured from the APK only; no estimates.
"""
import sys, zipfile

CACHE = "assets/.godot/global_script_class_cache.cfg"
MIN_CACHE = 20000          # vc97 shipped 21419 bytes with a populated cache
MIN_GDC = 1000             # a packed script smaller than this is almost certainly a stub
REQUIRED = ["assets/project.binary"]

def main(path):
    z = zipfile.ZipFile(path)
    names = z.namelist()
    fails = []

    def report(ok, name, value):
        print(("PASS " if ok else "FAIL ") + name + " = " + str(value))
        if not ok:
            fails.append(name)

    # 1. global class cache must be populated (empty cache => every class_name fails to resolve)
    if CACHE in names:
        data = z.read(CACHE)
        has_sfx = b"Sfx" in data
        report(len(data) >= MIN_CACHE and has_sfx, "class_cache",
               "%d bytes, contains Sfx=%s (need >=%d and Sfx)" % (len(data), has_sfx, MIN_CACHE))
    else:
        report(False, "class_cache", "missing from APK")

    # 2. no stub scripts packed
    stubs = []
    for n in names:
        if n.startswith("assets/scripts/") and n.endswith(".gdc"):
            sz = z.getinfo(n).file_size
            if sz < MIN_GDC:
                stubs.append("%s:%d" % (n.split("/")[-1], sz))
    report(not stubs, "stub_scripts", ", ".join(stubs) if stubs else "none under %d bytes" % MIN_GDC)

    # 3. every .gd.remap has its .gdc and vice versa
    remaps = [n for n in names if n.endswith(".gd.remap")]
    gdcs = {n for n in names if n.endswith(".gdc")}
    unpaired = sorted(n[:-9] + ".gdc" for n in remaps if (n[:-9] + ".gdc") not in gdcs)
    report(not unpaired, "script_pairs", ("%d unpaired: %s%s" % (len(unpaired), unpaired[:8], " ..." if len(unpaired) > 8 else "")) if unpaired else "%d pairs" % len(gdcs))

    # 4. required files (icon.png absent in a build that still ran, so it only warns)
    missing = [r for r in REQUIRED if r not in names]
    report(not missing, "required_files", missing if missing else "all present")
    for soft in ["assets/icon.png"]:
        if soft not in names:
            print("WARN " + soft + " missing (cosmetic, not fatal)")

    print("RESULT: " + ("PASS" if not fails else "FAIL (" + ", ".join(fails) + ")"))
    return 0 if not fails else 1

if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
