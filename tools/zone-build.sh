#!/bin/bash
# zone-build.sh — Awlamy Zone build pipeline. Source of truth: Honda27/awlami-zone-src (branch art-v2).
# RULES baked in (learned the hard way, 26 Dec 2026):
#  1. Output dir MUST be outside the project. A build/ folder inside the project lands inside the .pck.
#  2. Every web export ships sw.js + index.wasm.gz and MUST run patch_index.py on index.html.
#     Godot's web export does not register the service worker, so /index.wasm falls through to the
#     server and comes back as index.html (text/html) -> the engine never boots. Measured: before the
#     patch /index.wasm = text/html 5395 (magic 3c21444f), after = application/wasm 43682606 (0061736d).
#  3. Pages rejects any file over 25 MiB, so index.wasm must never be uploaded (sw.js serves it from the .gz).
#  4. Deploy to a preview branch first, verify 200 + SW + wasm magic, then promote to main.
#  5. Android: export -> zipalign -> apksigner (b6ae, password twice in --ks-pass file) -> APK_GUARD.
#  6. Android export REQUIRES textures/vram_compression/import_etc2_astc=true in project.godot
#     (the Android preset sets texture_format/etc2_astc). Without it Godot 4.4 fails with
#     "Cannot export project ... configuration errors:" and an EMPTY list. The apk branch adds it
#     automatically. Measured 26 Dec 2026: clean project FAIL -> +this one line = OK 25,949,808 B.
# usage:
#   zone-build.sh web  [outdir]        # export web (wasm gzipped, index.wasm removed)
#   zone-build.sh deploy <dir> <branch># wrangler pages deploy (branch=preview|main|...)
#   zone-build.sh apk  <vc> [out.apk]  # export android, zipalign, sign b6ae, guard
set -u
# ---- the ONE path variable ----
PROJ="${ZONE_PROJ:-/tmp/zone-git/zone}"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
WR=/tmp/wr/node_modules/.bin/wrangler
CF_ACCT=efaaa9eadededb334977d1d47eab2315
CF_PROJ=awlami-zone

# ---- GATE (26 Dec 2026): refuse any tree whose scripts/main.gd is smaller than the canonical tree.
# The studio shipped bundles built from an older tree (main.gd 24,784 B) while the real game is 134,660 B.
MAIN_GD_MIN=${MAIN_GD_MIN:-134660}
if [ -f "$PROJ/scripts/main.gd" ]; then
  mg=$(stat -c%s "$PROJ/scripts/main.gd")
  if [ "$mg" -lt "$MAIN_GD_MIN" ]; then
    echo "REFUSE: scripts/main.gd = $mg B < $MAIN_GD_MIN B — this bundle is from the OLD tree (no bots/vehicles/zone/loot/parachute). Do not build."
    exit 3
  else
    echo "gate ok: scripts/main.gd = $mg B"
  fi
else
  echo "REFUSE: $PROJ/scripts/main.gd missing"
  exit 3
fi
# ---- SETTINGS_GATE (29 Dec 2026): every setting in project.godot that differs from the official
# Godot 4.4 default must be listed with a reason in tools/settings-allow.json, or the build stops here.
# Why: pointing/emulate_mouse_from_touch was flipped to false and every on-screen button died on
# touch devices while the desktop build looked fine. The gate reads the real file, not a copy.
if [ "${SKIP_SETTINGS_GATE:-0}" != "1" ]; then
  if ! bash "$(dirname "$0")/settings_gate.sh" "$PROJ/project.godot"; then
    echo "REFUSE: settings gate failed — a project.godot setting changed without a reason in tools/settings-allow.json. Do not build."
    exit 5
  fi
fi
# ---- MODELS_GATE (26 Dec 2026): a build without the character/plane models is a broken build.
# Measured: the canonical tree shipped 8 .glb while the code loads 41 model paths -> blank/primitive game.
if [ "${SKIP_MODELS_GATE:-0}" != "1" ]; then
  MISS=""
  for m in models/soldier.glb models/char/Male_LongSleeve.glb models/char/Male_Casual.glb \
           models/char/military/Military_Rig.glb models/char/quaternius/animated_human.glb \
           models/char/soldier_anim.glb models/plane/military-transport-lod0.glb; do
    [ -f "$PROJ/$m" ] || MISS="$MISS $m"
  done
  [ -d "$PROJ/models/char/rocketbox" ] || MISS="$MISS models/char/rocketbox/"
  if [ -n "$MISS" ]; then
    echo "REFUSE: missing models:$MISS — build would ship a game without its characters/plane. Do not build."
    exit 4
  else
    echo "models gate ok: $(find "$PROJ/models" -name '*.glb' | wc -l) glb"
  fi
fi
# ---- REPO_GATE (26 Dec 2026): build only a commit that is really on GitHub, from a tree that
# contains every res:// file path the code names.
if [ "${SKIP_REPO_GATE:-0}" != "1" ]; then
  if [ -d "$PROJ/.git" ]; then
    SHA=$(cd "$PROJ" && git rev-parse HEAD)
    CODE=$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${GITHUB_TOKEN:-}" \
      "https://api.github.com/repos/Honda27/awlami-zone/commits/$SHA")
    if [ "$CODE" != "200" ]; then
      echo "REPO_GATE REFUSE: commit $SHA is not on Honda27/awlami-zone (HTTP $CODE). Push it first. Do not build."
      exit 5
    fi
    echo "repo gate ok: commit $SHA is on GitHub"
  else
    echo "REPO_GATE REFUSE: $PROJ is not a git checkout - cannot prove the commit is on GitHub"
    exit 5
  fi
  # ٣٠-١٢: كان بينادي /tmp/path_gate.py — ملف مش في الشجرة، فبايثون يفشل، الليستة تطلع
  # فاضية، والسكربت يقول «ok». بوابة بتشهد على لا شيء. بقت بوابة الشجرة الحقيقية.
  REFS_GATE="$PROJ/tools/check_refs.py"
  if [ ! -f "$REFS_GATE" ]; then
    echo "REPO_GATE REFUSE: tools/check_refs.py missing — cannot verify res:// paths"
    exit 5
  fi
  if ! python3 "$REFS_GATE" "$PROJ" > /tmp/refs_gate.log 2>&1; then
    echo "REPO_GATE REFUSE: broken res:// paths:"
    grep -aE '^BROKEN |^REFS ' /tmp/refs_gate.log | head -30
    echo "Do not build."
    exit 5
  fi
  grep -aE '^REFS ' /tmp/refs_gate.log | head -1
  echo "repo gate ok: every res:// file path named in scripts/ exists"
fi
mode="${1:-}"; shift || true
case "$mode" in
web)
  OUT="${1:-/tmp/zone-web}"; rm -rf "$OUT"; mkdir -p "$OUT"
  # RULE: output dir must be OUTSIDE the project (a build/ inside the project lands in the pck)
  case "$OUT" in "$PROJ"/*|"$PROJ") echo "REFUSE: outdir inside project ($OUT)"; exit 2;; esac
  t0=$(date +%s)
  timeout 900 $G --headless --path "$PROJ" --export-release Web "$OUT/index.html" 2>&1 | grep -aiE '^ERROR' | grep -viE 'fusion|DPITexture' | head -8
  t1=$(date +%s)
  [ -f "$OUT/index.pck" ] || { echo "FAIL: no index.pck"; exit 1; }
  gzip -9 -c "$OUT/index.wasm" > "$OUT/index.wasm.gz"; rm -f "$OUT/index.wasm"
  # Pages rejects files over 25 MiB: split the pck if needed and generate sw.js accordingly.
  LIMIT=25000000
  PCK=$(stat -c%s "$OUT/index.pck")
  if [ "$PCK" -gt "$LIMIT" ]; then
    # ٢٦-١٢: `-a 1` بيخلّي عدد الأجزاء محدود بالحروف؛ أي جزء زيادة بيتكتب فوق جزء موجود
    # فالـpck يوصل للمتصفح مقصوص (project.binary طلع عند 261MB وحجم الحزمة 250MB).
    split -b "$LIMIT" -d -a 3 "$OUT/index.pck" "$OUT/index.pck."
    PARTS=$(ls "$OUT"/index.pck.* | wc -l)
    SUM=$(stat -c%s "$OUT"/index.pck.* | awk '{s+=$1} END {print s}')
    rm -f "$OUT/index.pck"
    [ "$SUM" = "$PCK" ] || { echo "FAIL: pck split lost bytes ($SUM of $PCK)"; exit 1; }
    echo "pck split: $PCK bytes -> $PARTS parts (sum ok)"
  else
    PARTS=0
  fi
  sed "s/__PARTS__/$PARTS/" /downloads/tools/zone_sw_template.js > "$OUT/sw.js" || { echo "FAIL: sw.js"; exit 1; }
  python3 /downloads/tools/patch_index.py "$OUT/index.html" || exit 1
  echo "WEB ok export_wall=$((t1-t0))s pck=$(stat -c%s "$OUT/index.pck") wasm_gz=$(stat -c%s "$OUT/index.wasm.gz") files=$(ls "$OUT" | wc -l)"
  ;;
deploy)
  DIR="$1"; BRANCH="${2:-preview}"
  [ -f "$DIR/index.wasm" ] && { echo "REFUSE: index.wasm present (>25MiB Pages limit) — gzip it and drop it"; exit 2; }
  [ -f "$DIR/sw.js" ] || { echo "REFUSE: no sw.js in $DIR"; exit 2; }
  [ -n "${CLOUDFLARE_API_TOKEN:-}" ] || { echo "REFUSE: export CLOUDFLARE_API_TOKEN first (vault: awlami-pages-deploy-instinct)"; exit 2; }
  export CLOUDFLARE_ACCOUNT_ID=$CF_ACCT
  timeout 300 $WR pages deploy "$DIR" --project-name "$CF_PROJ" --branch "$BRANCH" --commit-dirty=true 2>&1 | grep -E 'Deployment complete|alias URL|ERROR' | tail -3
  ;;
apk)
  VC="$1"; OUTAPK="${2:-/tmp/zone-vc$VC.apk}"
  # ٢-١-٢٠٢٧ (main): البصمة كانت ثابتة — scripts/build_tag.gd كان مكتوب بإيد على "vc300-7eea132"
  # ومفيش SHA فيه أصلًا، ومحدش بينادي tools/make_build_tag.sh. أي لوج بقى مجهول النسخة
  # (BUILD_SHA=unknown في r38). بنولّد الملف هنا قبل أول استيراد، فالـimport والتصدير واللوج
  # كلهم بيشوفوا نفس البصمة: vc<versionCode>-<sha7> + الـsha الكامل.
  bash "$PROJ/tools/make_build_tag.sh" "$VC" || { echo "REFUSE: build tag (البصمة ما اتكتبتش)"; exit 1; }
  export JAVA_HOME=/downloads/jdk17 PATH=/downloads/jdk17/bin:/tmp/androidsdk/build-tools/34.0.0:$PATH
  # Android export requires ETC2/ASTC texture import (the Android preset sets texture_format/etc2_astc).
  # Without it Godot 4.4 fails with "configuration errors:" and an EMPTY error list. Measured 26 Dec 2026.
  # ٢٦-١٢ (main ١٠:٢٥): استيراد قبل التصدير — من غيره بنك الصوت بيطلع clips=0 missing=21
  timeout 300 $G --headless --path "$PROJ" --import 2>&1 | grep -aiE 'SFX_BANK|ERROR: Failed' | head -3 || true
  # ٢-١-٢٠٢٧ (main): توحيد ملفات الاستيراد المتطابقة. Godot بيفهرس كل مسار لوحده،
  # فالمحتوى المتطابق بيطلع .ctex/.scn متطابقين وكلهم بيتشحنوا في الـAPK (175 مجموعة /
  # 1217 ملف / 190.5 ميجا مقاسة على build-40). بنختار نسخة قانونية ونعيد كتابة path
  # في كل .import، وبعدها نشيل نسخ الكاش المكررة. مفيش أصل بيتحذف ومفيش مشهد بيتلمس.
  # ٢-١-٢٠٢٧ (main): تصدير الحزم بقى هنا — الأسماء بتتقرا من export_presets.cfg بدل لوب ثابت
  # في build.yml. اللوب هناك كان بيعدّد pack-characters اللي اتقسمت لـchar-a/char-b/char-c،
  # والـPAT مالوش workflow scope لتعديله. المانيفست بيتكتب هنا كمان بعد ما كل الحزم توجد.
  echo "== PACKEXPORT"
  mkdir -p /tmp/packs
  _PN=$(python3 - "$PROJ/export_presets.cfg" <<'PYN'
import re, sys
t = open(sys.argv[1], encoding='utf-8', errors='ignore').read()
for b in re.split(r'(?=\[preset\.\d+\])', t):
    nm = re.search(r'^name="(pack-[^"]+)"', b, re.M)
    inc = re.search(r'^include_filter="([^"]*)"', b, re.M)
    if nm and inc and inc.group(1).strip():
        print(nm.group(1))
PYN
)
  for p in $_PN; do
    out="/tmp/packs/${p#pack-}.pck"
    echo "== export-pack $p -> $out"
    timeout 900 $G --headless --path "$PROJ" --export-pack "$p" "$out" 2>&1 | grep -aiE '^ERROR|failed' | grep -viE 'fusion|DPITexture' | head -3 || true
  done
  ls -l /tmp/packs || true
  echo "PACKS TOTAL: $(du -cb /tmp/packs/*.pck 2>/dev/null | tail -1)"
  ( cd "$PROJ" && python3 gate/make_packs.py /tmp/packs "" ) || { echo "REFUSE: packs manifest"; exit 1; }
  [ -f /tmp/packs/manifest.json ] || { echo "REFUSE: no manifest.json"; exit 1; }
  # ٢-١-٢٠٢٧ (main): بوابة تغطية الحزم — كل مجلد تحت models/ لازم يكون في حزمة أو استثناء مسمّى.
  echo "== PACKCOVER"
  python3 "$PROJ/gate/pack_cover.py" "$PROJ" || { echo "REFUSE: pack coverage (مجلد موديلات بره الحزم)"; exit 1; }
  # ٢-١-٢٠٢٧ (main): سطر make_packs في build.yml فيه || true ففشل تصدير حزمة بيعدّي بصمت.
  # البوابة دي بتتأكد إن كل حزمة ليها include_filter طلع لها .pck على القرص.
  echo "== PACKFILES"
  python3 "$PROJ/gate/pack_files.py" "$PROJ" || { echo "REFUSE: pack files missing (تصدير حزمة فشل بصمت)"; exit 1; }
  echo "== TEXDEDUPE"
  python3 "$PROJ/tools/texdedupe.py" "$PROJ" || { echo "REFUSE: texdedupe (import بيشاور على ملف مش موجود)"; exit 1; }
  # ٣٠-١٢ (main): بوابة التكستشرات — ٢٠١ ملف .import بيطلب s3tc.ctex والكاش كان ناقصه،
  # فالمادة كانت بتترسم لون فلات. أي null في اللعبة = الرن فاشل (مش تحذير).
  echo "== TEXCHK"
  python3 "$PROJ/tools/texchk.py" "$PROJ" || exit 1
  # ٢٦-١٢: الـgltf المستورد مش بيتولد headless — بنبنيه بGLTFDocument قبل التصدير
  if [ -f "$PROJ/tools/import_gltf.gd" ]; then
    timeout 120 $G --headless --path "$PROJ" --script tools/import_gltf.gd 2>&1 | grep -aE 'MOONROCK'
  fi
  python3 - "$PROJ/project.godot" <<'PY2'
import sys
p=sys.argv[1]; s=open(p).read()
if 'textures/vram_compression/import_etc2_astc' not in s:
    if '[rendering]' in s:
        s=s.replace('[rendering]','[rendering]\n\ntextures/vram_compression/import_etc2_astc=true',1)
    else:
        s=s.rstrip()+'\n\n[rendering]\n\ntextures/vram_compression/import_etc2_astc=true\n'
    open(p,'w').write(s); print('project.godot: added textures/vram_compression/import_etc2_astc=true')
else: print('project.godot: import_etc2_astc already set')
PY2
  # version/code is set from $VC in the project's export preset
  python3 - "$PROJ/export_presets.cfg" "$VC" <<'PY'
import re,sys
p,vc=sys.argv[1],sys.argv[2]
s=open(p).read()
s2=re.sub(r'version/code=\d+','version/code=%s'%vc,s)
open(p,'w').write(s2); print("version/code=%s"%vc)
PY
  # ٢٩-١٢: الموديلات اللي الكود بيشاور عليها تدخل الـAPK، والباقي يتستبعد بقايمة صريحة.
  python3 "$PROJ/tools/model_filter.py" "$PROJ" 2>&1 | head -25 || true
  t0=$(date +%s)
  timeout 1200 $G --headless --path "$PROJ" --export-release Android "$OUTAPK" 2>&1 | grep -aiE '^ERROR' | grep -viE 'fusion|DPITexture' | head -8
  t1=$(date +%s)
  [ -f "$OUTAPK" ] || { echo "FAIL: no apk"; exit 1; }
  zipalign -f 4 "$OUTAPK" "${OUTAPK%.apk}-aligned.apk" || exit 1
  KS=/home/sandbox/.vault/awlami-keystore-b6ae-new-store-password-2026-12-05-7e3983/password
  [ -f "$KS" ] || { echo "REFUSE: keystore password not materialized — run first (tools box):"; echo "  tools vault write-file --name \"Awlami keystore b6ae — new store password (2026-12-05)\" --key password --return-channel app_chat"; exit 2; }
  _PW=$(tr -d "\r\n" < "$KS")
  printf "%s\n%s\n" "$_PW" "$_PW" > /tmp/ks2.txt
  apksigner sign --ks /downloads/1giZKp-awlami-b6ae.keystore --ks-key-alias awlami --ks-pass file:/tmp/ks2.txt --key-pass file:/tmp/ks2.txt --out "${OUTAPK%.apk}-signed.apk" "${OUTAPK%.apk}-aligned.apk" || exit 1
  shred -u /tmp/ks2.txt "$KS"
  echo "APK ok export_wall=$((t1-t0))s size=$(stat -c%s "${OUTAPK%.apk}-signed.apk")"
  # ٢-١-٢٠٢٧ (main): الـpipe على tail كان بيبلع exit code الحارس — بناء فشل APK_GUARD كمّل ونشر APK 734MB.
  _GUARD_OUT=$(bash "$PROJ/gate/apk_guard.sh" "${OUTAPK%.apk}-signed.apk"); _GUARD_RC=$?
  printf '%s\n' "$_GUARD_OUT" | tail -2
  [ "$_GUARD_RC" -eq 0 ] || { echo "REFUSE: apk guard"; exit 1; }
  # ٢٩-١٢: الـrelease بينشر $OUTAPK — فبنسيبه هو الملف الموقّع نفسه، مش غير موقّع.
  cp -f "${OUTAPK%.apk}-signed.apk" "$OUTAPK"
  # 26-12 (طلب main): البوابة تتأكد إن شغل الفريقين وصل فعلًا مش بس الكوميت موجود
  for need in textures/pbr docs/audio-hooks.md; do
    [ -e "$PROJ/$need" ] || { echo "REFUSE: missing $need in the tree"; exit 1; }
  done
  # 26-12: تغطية التصدير — كل مسار res:// في الكود لازم يكون جوه الـAPK
  python3 "$PROJ/gate/export_cover.py" "$PROJ" "${OUTAPK%.apk}-signed.apk" | tail -3
  python3 "$PROJ/gate/export_cover.py" "$PROJ" "${OUTAPK%.apk}-signed.apk" >/dev/null || { echo "REFUSE: export coverage"; exit 1; }
  ;;
*) sed -n '2,8p' "$0"; exit 2;;
esac
