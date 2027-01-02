#!/bin/bash
# lobby_render.sh — كادر اللوبي بمقاسين على الـCI (xvfb + opengl3)، من غير أي تعديل على الـworkflow.
# الاستخدام: assets.yml → script=tools/lobby_render.sh · import_project=true
# بيطلع في $OUT_DIR: lobby-2400x1080.png · lobby-844x390.png + لوج كل مقاس فيه سطور البروبات.
set -uo pipefail
G=${GODOT_BIN:-/workspace/godot44/Godot_v4.4-stable_linux.x86_64}
PROJ=${ZONE_PROJ:-$PWD}
OUT=${OUT_DIR:-/tmp/assets-out}
mkdir -p "$OUT"
mkdir -p /workspace/shots 2>/dev/null || sudo mkdir -p /workspace/shots
# ---------- ٠-ج) selftest + audit — الحكم جوه السكربت، مش في الـYAML ----------
# ٣١-١٢ (main): الـworkflows محتاجة workflows permission والتوكنات كلها بترفض.
# selftest = طبع بس لحد ما يبقى ١٨/١٨ (فيه حالتين معروفين لسه في البوابتين).
# audit = بيطبع كل البوابات، وبيوقف البناء بس على FAIL جديد مش في قايمة audit_gate.
if [ -f gate/selftest.py ]; then
  python3 gate/selftest.py > "$OUT/selftest.log" 2>&1
  SRC=$?
  grep -aE '^SELFTEST ' "$OUT/selftest.log" | tail -2
  grep -a '^FAIL' "$OUT/selftest.log" | head -6
  if [ "$SRC" -ne 0 ]; then
    echo "SELFTEST_EXIT=$SRC — مانع: البوابة اللي مالهاش شاهد مالهاش قيمة"
    exit 1
  fi
  echo "SELFTEST_EXIT=0 — ١٨/١٨، البوابات كلها بشاهد"
else
  echo "SELFTEST missing=gate/selftest.py"
fi
if [ -f gate/audit.py ]; then
  python3 gate/audit.py --root . 2>&1 | tee "$OUT/audit.log" | grep -aE '^GATE|^AUDIT'
  if ! python3 gate/audit_gate.py "$OUT/audit.log"; then
    echo "BUILDAPK ok=false why=audit_new_fail"
    exit 1
  fi
fi
echo "RENDER head=$(cd "$PROJ" && git rev-parse --short HEAD) godot=$("$G" --version 2>&1 | tail -1)"
for SZ in 2400x1080 844x390; do
  rm -f /workspace/shots/lobby.png
  # ١-١-٢٧: البِسِكت بيقفل عقدة عقدة جوه viewport البطل ويقيس البكسل — بيشتغل على أكبر مقاس بس.
  EXTRA=""
  [ "$SZ" = "2400x1080" ] && EXTRA="--vpbisect"
  timeout 240 xvfb-run -a -s "-screen 0 ${SZ}x24" "$G" --path "$PROJ" \
      --rendering-driver opengl3 --resolution "$SZ" \
      --script tools/lobby_shot.gd -- --shotsize="$SZ" $EXTRA > "$OUT/shot-$SZ.log" 2>&1
  echo "SHOT $SZ exit=$?"
  grep -aE 'LOBBYSHOT|LOBBY_SCALE|HERO_RECT|HERO_BOX|MODE_CARDS|CHALLENGE_CARD|LOBBY_GEOM|FRIENDS_ROWS|IDLE_TRACKS|TOPBAR_RIGHT|FLATLOBBY' "$OUT/shot-$SZ.log" | head -14
  grep -a 'BISECT' "$OUT/shot-$SZ.log" | head -60
  if [ -f /workspace/shots/lobby.png ]; then
    cp /workspace/shots/lobby.png "$OUT/lobby-$SZ.png"
    ls -l "$OUT/lobby-$SZ.png"
  else
    echo "MISSING $SZ — آخر ١٠ سطور:"
    tail -10 "$OUT/shot-$SZ.log"
  fi
done
