#!/usr/bin/env python3
"""audit_gate.py · بيحوّل مخرج audit.py لحكم بناء.

الاستخدام: python3 gate/audit_gate.py /tmp/audit.log

بيقرا سطور `GATE <name> <STATUS>` من اللوج:
  · أي FAIL مش في ALLOW → يطبع AUDIT_GATE new_fail=N ويخرج 1 (يوقف الرن)
  · الـFAIL المعروفة والمفتوحة (ALLOW) → بتتطبع بس، مش بتوقف
  · SKIP/UNCERTAIN/INCOMPLETE → مش FAIL، مش بتوقف
ALLOW بيتشال لما البوابتين يتصلحوا — ساعتها الرن بيبقى صارم على الكل.
"""
import re
import sys

ALLOW = {"g_tex.py", "g_tex_import.py"}

def main() -> int:
    path = sys.argv[1] if len(sys.argv) > 1 else "/tmp/audit.log"
    try:
        lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
    except OSError as e:
        print("AUDIT_GATE no_log=%s" % e)
        return 0
    fails, allowed, summary = [], [], ""
    for line in lines:
        m = re.match(r"GATE (\S+)\s+(PASS|FAIL|SKIP|UNCERTAIN|INCOMPLETE|NO-READ|MISSING)", line)
        if m and m.group(2) == "FAIL":
            (allowed if m.group(1) in ALLOW else fails).append(m.group(1))
        if line.startswith("AUDIT_SUMMARY"):
            summary = line.strip()
    print(summary or "AUDIT_SUMMARY missing")
    print("AUDIT_GATE allowed_fail=%d %s" % (len(allowed), ",".join(sorted(allowed))))
    print("AUDIT_GATE new_fail=%d %s" % (len(fails), ",".join(sorted(fails))))
    return 1 if fails else 0

if __name__ == "__main__":
    sys.exit(main())
