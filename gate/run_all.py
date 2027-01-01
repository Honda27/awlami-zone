#!/usr/bin/env python3
"""مشغّل بوابات أولامي — سطر واحد لكل بوابة + ملخص.

الاستخدام:
  python3 gate/run_all.py --root . [--apk build/app.apk] [--pck build/app.pck] [--perf perf_report.txt]
كود الخروج: 0 لو كل البوابات PASS، 1 لو فيه FAIL، 2 لو فيه بوابة مش بتشهد (read=0).
"""
import sys, os, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
GATES = ["g_input.py", "g_shadow.py", "g_tex.py", "g_size.py", "g_perf.py"]

def main():
    a = sys.argv[1:]
    def opt(n, d=None):
        return a[a.index(n) + 1] if n in a else d
    root = opt("--root", ".")
    common = ["--root", root]
    results = []
    for g in GATES:
        cmd = [sys.executable, os.path.join(HERE, g)] + common
        if g == "g_size.py":
            if opt("--apk"): cmd += ["--apk", opt("--apk")]
            if opt("--pck"): cmd += ["--pck", opt("--pck")]
        if g == "g_perf.py":
            if opt("--perf"): cmd += ["--file", opt("--perf")]
            else:
                results.append((g, "SKIP", "no_perf_report"))
                print("GATE %-14s SKIP (محتاج --perf من مسبار الأداء)" % g)
                continue
        p = subprocess.run(cmd, capture_output=True, text=True)
        out = (p.stdout or "").strip().splitlines()
        first = out[0] if out else "(no output)"
        status = "PASS" if p.returncode == 0 else ("FAIL" if p.returncode == 1 else "NO-READ")
        results.append((g, status, first))
        print("GATE %-14s %-8s %s" % (g, status, first))
        for extra in out[1:]:
            print("     %s" % extra)
    bad = [r for r in results if r[1] == "FAIL"]
    noread = [r for r in results if r[1] == "NO-READ"]
    print("SUMMARY gates=%d pass=%d fail=%d no_read=%d"
          % (len(results), sum(1 for r in results if r[1] == "PASS"), len(bad), len(noread)))
    if bad: return 1
    if noread: return 2
    return 0

if __name__ == "__main__":
    sys.exit(main())
