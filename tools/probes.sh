#!/bin/bash
# probes.sh — قياسات الفريق/الفيزيا/الراجدول. ٣١-١٢ (main): اتشالت من أول bot_run.sh
# لأنها كانت بتشتغل **قبل** الاستيراد: مفيش .godot، فـload("res://…glb") بيرجّع null
# وبيطلع RAGDOLL FAIL كدب. القياس المضبوط على نفس الملف: قبل --import → FAIL، بعده →
# RAGDOLL_BUILD bones=65 bodies=64. فمكانها بعد الاستيراد وبس.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PROJ="$(cd "$HERE/.." && pwd)"
G="${G:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}"
cd "$PROJ"
# ٣٠-١٢: قياسات الفريق والفيزيا بتتنفذ في نفس الرن قبل اللاعب — كل سطر رقم من الرد.
if [ -x "$G" ]; then
  echo "PROBES start godot=$($G --version 2>/dev/null | head -1)"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/party_unit.gd 2>&1 | grep -E "PARTY_UNIT|INVITE_DATA|SCRIPT ERROR" || echo "PROBES party_unit rc=$?"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/lobby_party_probe.gd 2>&1 | grep -E "LOBBY_PROBE|FRIEND_INVITE|RESERVE_UI|KICK_UI|FRIENDS_HIDE|SCRIPT ERROR" || echo "PROBES lobby rc=$?"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/ragdoll_build.gd -- res://models/char/roster/Awlamy_Aqab.glb 2>&1 | grep -E "RAGDOLL|SCRIPT ERROR" || echo "PROBES ragdoll rc=$?"
  timeout 300 "$G" --headless --path "$PROJ" --script res://tools/vehicle_build.gd 2>&1 | grep -E "VEHICLE|SCRIPT ERROR" || echo "PROBES vehicle rc=$?"
  timeout 200 bash "$PROJ/tools/lobby_start_probe.sh" 2>&1 | grep -aE "STARTBTN|OVERLAY|FLAT_START|FACES|TOPBAR|LOBBY_RP|LOBBY_PROBE_WALL|DISPLAY_CHECK" || echo "PROBES lobby_start rc=$?"
  echo "PROBES done"
else
  echo "PROBES skipped godot_missing=$G"
fi

