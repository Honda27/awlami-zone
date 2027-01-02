#!/bin/bash
# bot_run.sh — استيراد على لفّات (نفس مسار build_apk) بعدين اللاعب، في رن واحد.
#
# ليه موجود: خطوة «Import (optional)» في run.yml بتعمل استيراد لفة واحدة، وده مقيس
# بـrss 15136 ميجا على رانر ١٦ جيجا ⇒ الهوست بيقتل الرامر (exit 143 + shutdown signal).
# فبنشغّل نفس اللفّات الأربعة اللي البناء بيعملها، وبعدها bot_play.sh مباشرة.
# الاستخدام من run.yml:  script=tools/bot_run.sh · import=false
set -uo pipefail
# ٣١-١٢: args بصيغة K=V بتتفسّر كمتغيرات بيئة (UNREF_EXCLUDE=0 لقياس مرحلة السقف لوحدها)
for _a in "$@"; do case "$_a" in *=*) export "$_a" ;; esac; done
HERE="$(cd "$(dirname "$0")" && pwd)"
# ٣٠-١٢: نفس بوابة المسارات قبل أي حاجة — أي مسار مكسور يوقف الرن هنا كمان.
if [ -f tools/check_refs.py ]; then
  python3 tools/check_refs.py > /tmp/refs_bot.log 2>&1
  RRC=$?
  grep -aE '^REFS |^BROKEN ' /tmp/refs_bot.log | head -5
  if [ "$RRC" -ne 0 ]; then echo "GATE_FAIL refs rc=$RRC"; tail -5 /tmp/refs_bot.log; exit 1; fi
  echo "GATE_OK refs"
fi
PROJ="$(cd "$HERE/.." && pwd)"
G="${G:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"

# ٣١-١٢ (main): البروبات اتنقلت لـtools/probes.sh وبتتنفذ بعد الاستيراد من build_apk.sh.
exec bash "$(dirname "$0")/build_apk.sh" bot
