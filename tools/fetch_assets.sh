#!/bin/bash
# tools/fetch_assets.sh — ينزّل الأصول الباينري على الرنر (Kenney Survival + Quaternius Buildings).
set -e
echo "== kenney survival"
curl -L -o /tmp/kk.zip "https://opengameart.org/sites/default/files/kenney_survival-kit.zip"
unzip -o /tmp/kk.zip "Models/GLB format/*" -d /tmp/kk
mkdir -p addons-unused/kenney-survival && cp -r "/tmp/kk/Models/GLB format/." addons-unused/kenney-survival/
echo "KENNEY files=$(find addons-unused/kenney-survival -type f | wc -l) glb=$(find addons-unused/kenney-survival -name '*.glb' | wc -l) size=$(du -sh addons-unused/kenney-survival | cut -f1)"

echo "== quaternius buildings"
curl -L -o /tmp/qq.zip "https://opengameart.org/sites/default/files/Buildings%20pack%20by%20%40Quaternius_0.zip"
unzip -o /tmp/qq.zip -d /tmp/qq
mkdir -p models/buildings/quaternius/Textures
cp "/tmp/qq/Buildings pack by @Quaternius/Textures/"*.png models/buildings/quaternius/Textures/
ok=0; fail=0
for f in "/tmp/qq/Buildings pack by @Quaternius/OBJ"/*.obj; do
  if python3 tools/obj2glb.py "$f" "models/buildings/quaternius/$(basename "${f%.obj}").glb"; then ok=$((ok+1)); else fail=$((fail+1)); echo "FAIL $(basename "$f")"; fi
done
echo "QUATERNIUS converted=$ok failed=$fail glb=$(find models/buildings/quaternius -name '*.glb' | wc -l) size=$(du -sh models/buildings/quaternius | cut -f1)"

echo "== medieval village megakit (J-Ponzo, CC0)"
if [ ! -d /tmp/megakit/.git ]; then
  git clone --depth 1 https://github.com/J-Ponzo/gltf-medieval-village-megakit.git /tmp/megakit || exit 1
fi
mkdir -p models/buildings/medieval-megakit
find /tmp/megakit -name '*.gltf' -o -name '*.glb' -o -name '*.bin' -o -name '*.png' | while read -r f; do cp "$f" models/buildings/medieval-megakit/ 2>/dev/null; done
echo "MEDIEVAL gltf=$(find models/buildings/medieval-megakit -name '*.gltf' -o -name '*.glb' | wc -l) files=$(find models/buildings/medieval-megakit -type f | wc -l) size=$(du -sh models/buildings/medieval-megakit | cut -f1)"

echo "== stylized nature (walterpalladino mirror, MIT + Quaternius CC0)"
if [ ! -d /tmp/nature/.git ]; then
  git clone --depth 1 https://github.com/walterpalladino/godot-quaternius-ultimate-stylized-nature.git /tmp/nature || exit 1
fi
mkdir -p models/nature/quaternius
find /tmp/nature -name '*.glb' -o -name '*.gltf' -o -name '*.bin' -o -name '*.png' | while read -r f; do cp "$f" models/nature/quaternius/ 2>/dev/null; done
echo "NATURE glb=$(find models/nature/quaternius -name '*.glb' -o -name '*.gltf' | wc -l) files=$(find models/nature/quaternius -type f | wc -l) size=$(du -sh models/nature/quaternius | cut -f1)"
