#!/bin/bash
# AWLAMY LIVING WORLD — تركيب الإضافات المثبّتة (نسخ ثابتة بالكوميت)
# كل إضافة بتتحط في addons/ بنفس المسار اللي الكود بينده عليه.
# الباتش مابيحمّلش بايناري، فالخطوة دي لازمة مرة واحدة على أي شجرة جديدة.
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="${TMPDIR:-/tmp}/lw-addons"
mkdir -p "$TMP"
cd "$TMP"

fetch() { # repo commit name
  local repo="$1" sha="$2" name="$3"
  if [ -d "$ROOT/addons/$name" ]; then
    echo "SKIP $name (موجودة)"
    return 0
  fi
  echo "FETCH $name @ ${sha:0:7}"
  curl -sSL -o "$name.zip" "https://codeload.github.com/$repo/zip/$sha"
  rm -rf "$name-src" && mkdir -p "$name-src"
  unzip -q -o "$name.zip" -d "$name-src"
  local inner
  # 28-12: حزمة GitHub بتحط جذر باسم <Repo>-<sha>، والإضافة جواه في addons/<name>.
  # البحث القديم كان maxdepth 2 فمكانش بيلاقيها. بندوّر على المسار الكامل الأول.
  inner="$(find "$name-src" -type d -path "*/addons/$name" | head -1)"
  [ -z "$inner" ] && inner="$(find "$name-src" -type d -name "$name" | head -1)"
  # 28-12: بعض الحزم بتسمّي مجلد الإضافة باسم مختلف (مثال: addons/weather).
  # بناخد أول مجلد جوه addons/ وبنركّبه باسمه الحقيقي.
  [ -z "$inner" ] && inner="$(find "$name-src" -type d -path "*/addons/*" -not -path "*/addons" | head -1)"
  if [ -z "$inner" ]; then
    echo "FAIL $name: مفيش مجلد $name جوه الحزمة"; exit 1
  fi
  local dest
  dest="$(basename "$inner")"
  cp -a "$inner" "$ROOT/addons/$dest"
  echo "OK $name -> addons/$dest ($(du -sh "$ROOT/addons/$dest" | cut -f1))"
}

fetch TokisanGames/Sky3D 6924a09043b021814f96e0e98b63fe4012c7fe59 sky_3d
fetch kai777123/godot-4-free-rain-vfx ffc25f53da43e8069bd3a6a5710888c0e462f374 nimblux_fx
fetch seloc0des/godot-weather-lite f674b26f21d2989c98cacd8e1e51846c483583cf godot-weather-lite

# ---- حيوانات Quaternius (CC0) — glTF ببافر مدمج، مفيش import مطلوب ----
ANIM_DIR="$ROOT/models/living/animals"
mkdir -p "$ANIM_DIR"
for a in Husky ShibaInu Donkey Cow; do
  if [ -f "$ANIM_DIR/$a.gltf" ]; then echo "SKIP animal $a"; continue; fi
  curl -sSL -o "$ANIM_DIR/$a.gltf" "https://raw.githubusercontent.com/Tekh-ops/Ultimate-Animated-Animals-July-2021/HEAD/glTF/$a.gltf" || exit 1
  echo "OK animal $a $(stat -c%s "$ANIM_DIR/$a.gltf") B"
done

echo "DONE — التراخيص: addons/sky_3d/LICENSE.txt (MIT) · addons/nimblux_fx/LICENSE (MIT) · addons/godot-weather-lite/LICENSE"
