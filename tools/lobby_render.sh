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
echo "RENDER head=$(cd "$PROJ" && git rev-parse --short HEAD) godot=$("$G" --version 2>&1 | tail -1)"
for SZ in 2400x1080 844x390; do
  rm -f /workspace/shots/lobby.png
  timeout 240 xvfb-run -a -s "-screen 0 ${SZ}x24" "$G" --path "$PROJ" \
      --rendering-driver opengl3 --resolution "$SZ" \
      --script tools/lobby_shot.gd -- --shotsize="$SZ" > "$OUT/shot-$SZ.log" 2>&1
  echo "SHOT $SZ exit=$?"
  grep -aE 'LOBBYSHOT|LOBBY_SCALE|HERO_RECT|HERO_BOX|MODE_CARDS|CHALLENGE_CARD|LOBBY_GEOM|FRIENDS_ROWS|IDLE_TRACKS' "$OUT/shot-$SZ.log" | head -14
  if [ -f /workspace/shots/lobby.png ]; then
    cp /workspace/shots/lobby.png "$OUT/lobby-$SZ.png"
    ls -l "$OUT/lobby-$SZ.png"
  else
    echo "MISSING $SZ — آخر ١٠ سطور:"
    tail -10 "$OUT/shot-$SZ.log"
  fi
done
