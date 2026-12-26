#!/bin/bash
# gate/release.sh — run every gate, write release-report.md, exit non-zero if any gate fails.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/.." && pwd)"
R="$ROOT/release-report.md"
SHA=$(cd "$ROOT" && git rev-parse HEAD 2>/dev/null || echo unknown)
VER=$(grep -m1 'version/name=' "$ROOT/export_presets.cfg" 2>/dev/null | cut -d'"' -f2)
CODE=$(grep -m1 'version/code=' "$ROOT/export_presets.cfg" 2>/dev/null | cut -d= -f2)
{
  echo "# release-report"
  echo
  echo "- commit: \`$SHA\`"
  echo "- version: \`$VER\` (code \`$CODE\`)"
  echo "- date: $(date -Iseconds)"
  echo "- files: $(cd "$ROOT" && git ls-files | wc -l)"
  echo "- glb: $(find "$ROOT/models" -name '*.glb' 2>/dev/null | wc -l)"
  echo
  echo "## gates"
} > "$R"
fail=0
for g in assets platforms licenses p0-landing; do
  if [ "${SKIP_P0:-0}" = "1" ] && [ "$g" = "p0-landing" ]; then echo "- $g: SKIPPED" >> "$R"; continue; fi
  out=$(bash "$HERE/$g.sh" "$ROOT" 2>&1); rc=$?
  echo "- $g: $([ $rc -eq 0 ] && echo PASS || echo FAIL)" >> "$R"
  echo "---- $g (exit $rc)"; echo "$out" | tail -8
  [ $rc -ne 0 ] && fail=1
done
{
  echo
  echo "## result"
  echo "$([ $fail -eq 0 ] && echo 'ALL GATES PASS' || echo 'BLOCKED — a gate failed')"
} >> "$R"
echo "report: $R"
exit $fail
