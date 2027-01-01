#!/usr/bin/env python3
"""G-PERF-1 · قراءة PERF_REPORT من مسبار الأداء وفرض الحدود.

المصدر: scripts/perf_probe.gd بيطبع `PERF_REPORT {json}` في اللوج و user://perf_report.txt.
الحدود: draws <= 800 · objects <= 30000 · avg_fps >= 30 · slow_pct <= 5.
ملاحظة: على Compatibility عدادات Performance.RENDER_* صفر — لو draws=0 والـfps>0، البوابة تفشل (قراءة فاشلة ≠ نجاح).

الاستخدام: python3 gate/g_perf.py --file perf_report.txt | --stdin
"""
import sys, json, re

LIMITS = {"draws": 800, "objects": 30000, "min_avg_fps": 30.0, "max_slow_pct": 5.0}
KEYS = {"draws": ("draw_calls", "draws", "draw_calls_max"),
        "objects": ("objects", "objects_max"),
        "fps": ("fps_avg", "avg_fps", "fps_mean"),
        "slow": ("frames_under_30", "slow_frames"),
        "frames": ("frames", "frames_total")}

def pick(d, names):
    for n in names:
        if n in d:
            return d[n]
    return None

def main():
    a = sys.argv[1:]
    raw = ""
    if "--file" in a:
        raw = open(a[a.index("--file") + 1], encoding="utf-8", errors="replace").read()
    else:
        raw = sys.stdin.read()
    m = re.search(r"PERF_REPORT\s*(\{.*\})", raw, re.S)
    if not m:
        print("PERF_GATE FAIL reason=no_PERF_REPORT_line read_bytes=%d" % len(raw))
        return 2
    try:
        d = json.loads(m.group(1))
    except json.JSONDecodeError as e:
        print("PERF_GATE FAIL reason=bad_json %s" % e)
        return 2

    draws = pick(d, KEYS["draws"])
    objects = pick(d, KEYS["objects"])
    fps = pick(d, KEYS["fps"])
    slow = pick(d, KEYS["slow"])
    frames = pick(d, KEYS["frames"])
    slow_pct = (float(slow) / float(frames) * 100.0) if (slow is not None and frames) else None

    fails = []
    if draws is None:
        fails.append("draws_missing")
    elif float(draws) > LIMITS["draws"]:
        fails.append("draws>%d" % LIMITS["draws"])
    elif float(draws) == 0 and fps and float(fps) > 0:
        fails.append("draws=0_but_rendering")
    if objects is not None and float(objects) > LIMITS["objects"]:
        fails.append("objects>%d" % LIMITS["objects"])
    if fps is not None and float(fps) < LIMITS["min_avg_fps"]:
        fails.append("fps<%.0f" % LIMITS["min_avg_fps"])
    if slow_pct is not None and slow_pct > LIMITS["max_slow_pct"]:
        fails.append("slow_pct>%.0f" % LIMITS["max_slow_pct"])

    print("PERF_GATE draws=%s objects=%s fps_avg=%s slow_pct=%s keys=%d status=%s fails=%s"
          % (draws, objects, fps, ("%.1f" % slow_pct) if slow_pct is not None else "n/a",
             len(d), "PASS" if not fails else "FAIL", ",".join(fails) or "-"))
    return 0 if not fails else 1

if __name__ == "__main__":
    sys.exit(main())
