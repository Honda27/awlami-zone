#!/bin/bash
# gate/platforms.sh — export presets for android + web must exist and be runnable.
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
P="$ROOT/export_presets.cfg"; fail=0
[ -f "$P" ] || { echo "FAIL: export_presets.cfg missing"; exit 1; }
grep -q 'platform="Android"' "$P" && echo "ok: Android preset" || { echo "FAIL: no Android preset"; fail=1; }
grep -q 'platform="Web"' "$P" && echo "ok: Web preset" || { echo "FAIL: no Web preset"; fail=1; }
grep -q 'texture_format/etc2_astc=true' "$P" && echo "ok: etc2_astc for android" || { echo "FAIL: android needs texture_format/etc2_astc=true"; fail=1; }
grep -q 'export_filter="all_resources"' "$P" && echo "ok: all_resources export filter" || { echo "FAIL: export_filter must be all_resources (a resources-only filter drops dynamically loaded scripts)"; fail=1; }
echo "== platforms gate: $([ $fail -eq 0 ] && echo PASS || echo FAIL)"
exit $fail
