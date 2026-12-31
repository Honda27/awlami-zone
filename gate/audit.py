#!/usr/bin/env python3
"""audit.py · مدخل واحد لكل الفحوص — بيحدد نوع المشروع ويشغّل البوابات المناسبة.

  project.godot موجود            → بوابات Godot (g_input? لا — جودو مالوش input gate) : g_tex · g_tex_import · g_perf · g_size · dump_pck (لو pck)
  ProjectSettings/ موجود         → بوابات Unity: u_input · u_quality · u_compile · u_scene · u_size · u_gradle · u_eos · u_perf
  دايماً                          → sec_secrets

الاستخدام: python3 gate/audit.py --root <project> [--apk X] [--pck Y] [--perf Z]
كود الخروج: 0 كله PASS · 1 فيه FAIL · 2 فيه UNCERTAIN/NO-READ بس
"""
import sys, os, subprocess, re

HERE = os.path.dirname(os.path.abspath(__file__))

GODOT = ["g_tex.py", "g_tex_import.py", "g_size.py", "g_perf.py"]
UNITY = ["u_input.py", "u_quality.py", "u_compile.py", "u_scene.py", "u_size.py", "u_gradle.py", "u_eos.py", "u_perf.py"]

def run(g, root, extra):
    cmd = [sys.executable, os.path.join(HERE, g), "--root", root] + extra.get(g, [])
    p = subprocess.run(cmd, capture_output=True, text=True)
    out = (p.stdout or "").strip().splitlines()
    # ٣١-١٢: الحكم من اللي البوابة قالته بنفسها (آخر status= في المخرج)، مش من كود الخروج.
    # كود الخروج 0 معناه "مفيش FAIL"، ومش معناه "قاس ونجح" — البوابة اللي بترجع SKIP
    # كانت بتتحسب PASS والعدّ بيكدب. لو مفيش status= خالص، ساعتها بس نرجع لكود الخروج.
    m = re.findall(r"status=([A-Z_]+)", "\n".join(out))
    if m:
        status = m[-1]
    elif p.returncode == 0:
        status = "PASS"
    elif p.returncode == 1:
        status = "FAIL"
    elif p.returncode == 3:
        status = "INCOMPLETE"
    else:
        status = "UNCERTAIN"
    return g, status, out

def main():
    a = sys.argv[1:]
    def opt(n, d=None):
        return a[a.index(n) + 1] if n in a else d
    root = opt("--root", ".")
    extra = {}
    if opt("--apk"): extra["u_size.py"] = ["--apk", opt("--apk")]; extra["g_size.py"] = ["--apk", opt("--apk")]
    if opt("--pck"): extra["g_size.py"] = extra.get("g_size.py", []) + ["--pck", opt("--pck")]
    if opt("--perf"):
        extra["u_perf.py"] = ["--file", opt("--perf")]
        extra["g_perf.py"] = ["--file", opt("--perf")]

    is_godot = os.path.exists(os.path.join(root, "project.godot"))
    is_unity = os.path.exists(os.path.join(root, "ProjectSettings", "ProjectSettings.asset"))
    gates = []
    if is_godot: gates += GODOT
    if is_unity: gates += UNITY
    gates += ["sec_secrets.py"]

    print("AUDIT root=%s kind=%s gates=%d" % (root, "godot" if is_godot else ("unity" if is_unity else "generic"), len(gates)))
    res = []
    for g in gates:
        if g in ("u_perf.py", "g_perf.py") and g not in extra:
            res.append((g, "SKIP")); print("GATE %-16s SKIP (محتاج --perf)" % g); continue
        name, status, out = run(g, root, extra)
        res.append((name, status))
        print("GATE %-16s %-10s %s" % (name, status, out[0] if out else "(no output)"))
        for line in out[1:6]:
            print("     %s" % line)
    bad = [r for r in res if r[1] == "FAIL"]
    soft = [r for r in res if r[1] in ("UNCERTAIN", "INCOMPLETE", "NO-READ")]
    print("AUDIT_SUMMARY gates=%d pass=%d fail=%d soft=%d skip=%d"
          % (len(res), sum(1 for r in res if r[1] == "PASS"), len(bad), len(soft),
             sum(1 for r in res if r[1] == "SKIP")))
    return 1 if bad else (2 if soft else 0)

if __name__ == "__main__":
    sys.exit(main())
