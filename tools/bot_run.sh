#!/bin/bash
# bot_run.sh — استيراد على لفّات (نفس مسار build_apk) بعدين اللاعب، في رن واحد.
#
# ليه موجود: خطوة «Import (optional)» في run.yml بتعمل استيراد لفة واحدة، وده مقيس
# بـrss 15136 ميجا على رانر ١٦ جيجا ⇒ الهوست بيقتل الرامر (exit 143 + shutdown signal).
# فبنشغّل نفس اللفّات الأربعة اللي البناء بيعملها، وبعدها bot_play.sh مباشرة.
# الاستخدام من run.yml:  script=tools/bot_run.sh · import=false
set -uo pipefail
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

# ٣٠-١٢: قياسات الفريق والفيزيا بتتنفذ في نفس الرن قبل اللاعب — كل سطر رقم من الرد.
if [ -x "$G" ]; then
  echo "PROBES start godot=$($G --version 2>/dev/null | head -1)"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/party_unit.gd 2>&1 | grep -E "PARTY_UNIT|INVITE_DATA|SCRIPT ERROR" || echo "PROBES party_unit rc=$?"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/lobby_party_probe.gd 2>&1 | grep -E "LOBBY_PROBE|FRIEND_INVITE|RESERVE_UI|KICK_UI|FRIENDS_HIDE|SCRIPT ERROR" || echo "PROBES lobby rc=$?"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/ragdoll_build.gd -- res://models/char/roster/Awlamy_Aqab.glb 2>&1 | grep -E "RAGDOLL|SCRIPT ERROR" || echo "PROBES ragdoll rc=$?"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/vehicle_build.gd 2>&1 | grep -E "VEHICLE|SCRIPT ERROR" || echo "PROBES vehicle rc=$?"
  timeout 200 bash "$HERE/lobby_start_probe.sh" 2>&1 | grep -aE "STARTBTN|OVERLAY|FLAT_START|FACES|TOPBAR|LOBBY_RP|LOBBY_PROBE_WALL|DISPLAY_CHECK" || echo "PROBES lobby_start rc=$?"
  echo "PROBES done"
else
  echo "PROBES skipped godot_missing=$G"
fi

exec bash "$(dirname "$0")/build_apk.sh" bot
