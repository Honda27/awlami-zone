#!/usr/bin/env python3
"""مشغّل بوابات يونيتي. الاستخدام:
  python3 gate/run_all_unity.py --root <project> [--apk app.apk] [--perf report.json]
كود الخروج: 0 الكل PASS · 1 فيه FAIL · 2 فيه بوابة مش بتشهد.
"""
import sys, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
GATES = ["u_input.py", "u_quality.py", "u_compile.py", "u_size.py", "u_perf.py"]

def main():
    a = sys.argv[1:]
    def opt(n, d=None): return a[a.index(n) + 1] if n in a else d
    root = opt("--root", ".")
    res = []
    for g in GATES:
        cmd = [sys.executable, os.path.join(HERE, g), "--root", root]
        if g == "u_size.py" and opt("--apk"): cmd += ["--apk", opt("--apk")]
        if g == "u_perf.py":
            if opt("--perf"): cmd += ["--file", opt("--perf")]
            else:
                res.append((g, "SKIP")); print("GATE %-14s SKIP (محتاج --perf من ProfilerRecorder)" % g); continue
        p = subprocess.run(cmd, capture_output=True, text=True)
        out = (p.stdout or "").strip().splitlines()
        st = "PASS" if p.returncode == 0 else ("FAIL" if p.returncode == 1 else "NO-READ")
        res.append((g, st))
        print("GATE %-14s %-8s %s" % (g, st, out[0] if out else "(no output)"))
        for e in out[1:]: print("     %s" % e)
    bad = [r for r in res if r[1] == "FAIL"]; nr = [r for r in res if r[1] == "NO-READ"]
    print("SUMMARY gates=%d pass=%d fail=%d no_read=%d" % (len(res), sum(1 for r in res if r[1]=="PASS"), len(bad), len(nr)))
    return 1 if bad else (2 if nr else 0)

if __name__ == "__main__":
    sys.exit(main())
