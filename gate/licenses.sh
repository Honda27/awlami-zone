#!/bin/bash
# gate/licenses.sh — every asset family must have a recorded source + license in ASSET-LICENSES.md
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
L="$ROOT/ASSET-LICENSES.md"; fail=0
[ -f "$L" ] || { echo "FAIL: ASSET-LICENSES.md missing"; exit 1; }
for fam in char rocketbox quaternius kaykit buildings city nature vehicles weapons sounds vfx water sky; do
  grep -qi "| *$fam" "$L" && echo "ok: license row $fam" || { echo "FAIL: no license row for $fam"; fail=1; }
done
echo "== licenses gate: $([ $fail -eq 0 ] && echo PASS || echo FAIL)"
exit $fail
