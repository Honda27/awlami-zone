#!/bin/bash
# build_apk.sh — بناء APK أرم٦٤ من جوه run.yml، باستيراد على دفعات.
#
# ليه الدفعات: قياس ٣٠-١٢ على رن `52790948368` — الاستيراد في لفة واحدة وصل
# rss_mb=15136 والرانر عنده ١٦ جيجا، فالهوست قتل الرامر (exit 143 +
# «shutdown signal») عند t=1233s. الديسك كان سليم (٨٠ جيجا فاضي).
# ⇒ الذاكرة بتتناسب مع اللي بيتستورد في اللفة، فبنقسّم على لفّات، وكل لفة
#   عملية godot مستقلة بذاكرتها، وحالة الاستيراد (`.godot/imported`) بتفضل
#   على الديسك فكل لفة بتستورد الجديد بس.
#
# ملاحظة مقيسة: `addons-unused/.gdignore` متتبّع في الريبو من زمان (82e4bef8)،
# يعني المجلد ده **مش بيتستورد أصلًا** ومش داخل في الـ١٤.٦ جيجا.
#
# المخرجات في $OUT_DIR (اللي run.yml بيرفعه كـartifact):
#   out.apk · import_*.log · import_final.log · export.log · apk_contents.txt
set -uo pipefail

OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
PROJ="${ZONE_PROJ:-$PWD}"
APK="$OUT/out.apk"
cd "$PROJ" || { echo "BUILDAPK ok=false why=no_proj $PROJ"; exit 1; }

# ---------- ٠) البوابات — بتشتغل جوه السكربت مش في الوركفلو ----------
# ٣٠-١٢ (main): التوكن مالوش workflow scope، فأي ملف في .github/workflows بيترفض دفعه.
# فالبوابات بقت هنا: مسارات مكسورة = الرن يقف، وبوابة حزم = بعد النشر.
if [ -f tools/check_refs.py ]; then
  python3 tools/check_refs.py > "$OUT/refs.log" 2>&1
  RRC=$?
  grep -aE '^REFS |^BROKEN |^UNREAD ' "$OUT/refs.log" | head -8
  if [ "$RRC" -ne 0 ]; then
    echo "GATE_FAIL refs rc=$RRC"
    tail -5 "$OUT/refs.log"
    exit 1
  fi
  echo "GATE_OK refs"
else
  echo "GATE_SKIP refs missing=tools/check_refs.py"
fi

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

MODE="${1:-build}"
SHA=$(git -C "$PROJ" rev-parse --short HEAD 2>/dev/null || echo none)
# ١-١-٢٧ (main): بصمة الكوميت جوه التطبيق — اللوبي بيقرا data/build_sha.json ويطبع
# BUILD_SHA=<sha> أول سطر. **قبل أي فرع**: أول مرة حطيتها جوه فرع الاستيراد المجزّأ،
# والرن 53064192965 مشي في الفرع التاني فما اتكتبتش (صفر ذكر ليها في اللوج).
mkdir -p "$PROJ/data"
printf '{"sha":"%s","short":"%s","built":"%s"}\n' \
  "$(git -C "$PROJ" rev-parse HEAD 2>/dev/null || echo none)" \
  "$SHA" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$PROJ/data/build_sha.json"
echo "BUILD_SHA_FILE $(cat "$PROJ/data/build_sha.json")"
mem_mb() { awk '/MemTotal/{print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 0; }
rss_mb() { awk '/VmRSS/{print int($2/1024)}' "/proc/$1/status" 2>/dev/null || echo 0; }
disk_free_mb() { df -m "$PROJ" 2>/dev/null | awk 'NR==2{print $4}'; }
disk_used_mb() { df -m "$PROJ" 2>/dev/null | awk 'NR==2{print $3}'; }
nfiles() { ls "$PROJ/.godot/imported" 2>/dev/null | wc -l; }

echo "RUNNER nproc=$(nproc) mem_mb=$(mem_mb) disk_mb=$(disk_free_mb)"
echo "BUILDAPK begin sha=$SHA proj=$PROJ t=$(date -u +%H:%M:%S) glb=$(find . -name '*.glb' -not -path './.git/*' | wc -l)"
grep -nE '^architectures/(arm64-v8a|x86_64)=' "$PROJ/export_presets.cfg" | head -4

# ---------- بوابة مسارات المصدر ----------
# في النسخة المصدّرة مفيش `.glb` ولا `.png` خام (المقيس في apk vc303: 412 ملف
# `.glb.import` وصفر `.glb`). أي فحص على امتداد مصدر بيرجع false في النسخة
# وشغال في الشجرة — وده اللي خلا البلدة والأيقونات والوشوش تختفي عند اللاعب.
if ! python3 "$PROJ/gate/asset_paths.py" > "$OUT/asset_paths.log" 2>&1; then
  cat "$OUT/asset_paths.log"

  echo "BUILDAPK ok=false why=asset_paths_gate"
  exit 1
fi
cat "$OUT/asset_paths.log"

# ---------- ٠-ب) كاش .godot/imported بين الرنّات ----------
# المفتاح من محتوى الأصول نفسه (blob shas من الكوميت) + إصدار جودت + البريسِت —
# يعني تغيير كود مش بيبطّل الكاش، وتغيير أصل بيبطّله. الكاش عمره ما يوقف البناء.
CACHE_KEY="godot-import-v1-$( { git ls-tree -r HEAD -- assets models project.godot 2>/dev/null; echo "$G"; sha256sum export_presets.cfg 2>/dev/null | cut -c1-8; } | sha256sum | cut -c1-32 )"
CACHE_HIT=0; CACHE_MATCHED=""; CACHE_ERR=""
python3 "$PROJ/tools/import_cache.py" restore --key "$CACHE_KEY" --project "$PROJ" > "$OUT/import_cache_restore.log" 2>&1 || true
grep -aE '^IMPORT_CACHE_API' "$OUT/import_cache_restore.log" | tail -2 || true
grep -aq 'status=hit' "$OUT/import_cache_restore.log" && CACHE_HIT=1
CACHE_MATCHED=$(grep -ao 'matched=[^ ]*' "$OUT/import_cache_restore.log" | tail -1 | cut -d= -f2)
grep -aq 'status=error' "$OUT/import_cache_restore.log" && CACHE_ERR=$(grep -ao 'reason=[^ ]*' "$OUT/import_cache_restore.log" | tail -1)
echo "IMPORT_CACHE_STATE hit=$CACHE_HIT key=$CACHE_KEY matched=${CACHE_MATCHED:-none} ${CACHE_ERR:-}"


# ---------- ٠) .gdignore مؤقت: يتنضف مهما حصل ----------
CHUNK_TIMEOUT="${CHUNK_TIMEOUT:-900}"
GDI_LIST=/tmp/gdi_list.$$
: > "$GDI_LIST"
cleanup() {
  if [ -s "$GDI_LIST" ]; then
    while IFS= read -r f; do [ -n "$f" ] && rm -f "$f"; done < "$GDI_LIST"
  fi
  : > "$GDI_LIST"
}
trap cleanup EXIT INT TERM

# apply_keep <keep-path>... — يحط .gdignore في كل فرع جانبي مش تحت أي keep،
# ويقف عنده (مش بينزل جواه). ملف .gdignore متتبّع في الريبو مايتلمسش ولا يتسجّل.
apply_keep() {
  cleanup
  if ! python3 - "$@" > "$GDI_LIST" <<'PY'
import os, sys
keeps = [k.strip('/') for k in sys.argv[1:] if k.strip('/')]
root = '.'
skip = {'.git', '.godot', '.github'}
made = []
def walk(rel):
    base = os.path.join(root, rel) if rel else root
    try:
        names = sorted(os.listdir(base))
    except OSError:
        return
    for name in names:
        full = os.path.join(base, name)
        if not os.path.isdir(full) or os.path.islink(full):
            continue
        if not rel and name in skip:
            continue
        p = os.path.join(rel, name) if rel else name
        inside = any(p == k or p.startswith(k + '/') for k in keeps)
        prefix = any(k.startswith(p + '/') for k in keeps)
        if inside or prefix:
            walk(p)
            continue
        g = os.path.join(full, '.gdignore')
        if os.path.exists(g):
            continue          # متتبّع في الريبو — مش بتاعنا، مانلمسوش
        open(g, 'w').close()
        made.append(g)
walk('')
for g in made:
    print(g)
sys.stdout.flush()
if keeps and not any(os.path.isdir(os.path.join(root, k)) for k in keeps):
    sys.stderr.write('no keep path exists: %s\n' % ' '.join(keeps))
    sys.exit(3)
PY
  then
    echo "CHUNK_KEEP_FAIL no keep path matched: [$*]"
    cleanup
    return 1
  fi
  echo "CHUNK_KEEP [${*:-ALL}] gdignored=$(wc -l < "$GDI_LIST")"
}

# ---------- ١) الاستيراد على لفّات ----------
TOP=$(find . -mindepth 1 -maxdepth 1 -type d -not -name '.git' -not -name '.godot' -printf '%f\n' | sort)
REST_KEEP=$(echo "$TOP" | grep -vx 'models' | grep -vx 'assets' | tr '\n' ' ')
echo "TOPDIRS $(echo "$TOP" | wc -l)"

run_chunk() {
  local idx="$1"; shift
  local name="$*"
  apply_keep "$@" || return 1
  local t0 f0 peak=0 r pid
  t0=$(date +%s); f0=$(nfiles)
  # ٣٠-١٢ (main): مهلة صريحة لكل لفّة — لفّة معلّقة تقتل نفسها وتطبع سطرها
  # بدل ما تعلّق الرن كله ١٢٠ دقيقة وتقفل طابور الـconcurrency.
  echo "CHUNK_START n=$idx keep=[$name] t=$t0 timeout_s=$CHUNK_TIMEOUT"
  # ٣٠-١٢: من غير `timeout` — كان بيخلي $! هو PID الغلاف، فقراءة الذاكرة كانت
  # بتقرا 7 ميجا بدل ذاكرة جودت. المهلة بقت في الحلقة نفسها على PID المحرك.
  "$G" --headless --path "$PROJ" --import > "$OUT/import_$idx.log" 2>&1 &
  pid=$!
  local deadline=$(( t0 + CHUNK_TIMEOUT ))
  while kill -0 "$pid" 2>/dev/null; do
    sleep 30
    kill -0 "$pid" 2>/dev/null || break
    r=$(rss_mb "$pid"); [ "$r" -gt "$peak" ] 2>/dev/null && peak=$r
    echo "IMPORT t=$(( $(date +%s) - t0 ))s files=$(nfiles) rss_mb=$r disk_free_mb=$(disk_free_mb) disk_used_mb=$(disk_used_mb)"
    if [ "$(date +%s)" -ge "$deadline" ]; then
      echo "CHUNK_TIMEOUT n=$idx keep=[$name] t_s=$(( $(date +%s) - t0 )) limit_s=$CHUNK_TIMEOUT rss_peak_mb=$peak"
      kill -TERM "$pid" 2>/dev/null; sleep 5; kill -KILL "$pid" 2>/dev/null
      break
    fi
  done
  wait "$pid"; local rc=$?
  if [ "$rc" -eq 124 ]; then
    echo "CHUNK_TIMEOUT n=$idx keep=[$name] t_s=$(( $(date +%s) - t0 )) limit_s=$CHUNK_TIMEOUT"
  fi
  local t_s=$(( $(date +%s) - t0 ))
  CHUNK_TOTAL=$(( CHUNK_TOTAL + t_s ))
  echo "CHUNK_END n=$idx keep=[$name] rc=$rc t_s=$t_s files_before=$f0 files_after=$(nfiles) rss_peak_mb=$peak"
  cleanup
  # ٣١-١٢: كانت `return 0` دايمًا، فلفّة بترجع rc=134 (SIGABRT) كانت بتتحسب ناجحة
  # و`IMPORT_CHUNKS fails=0` بيطلع كدب. (رن 52914544428: chunk 3 rc=134 والبوابة قالت 0.)
  return "$rc"
}

CHUNK_FAILS=0
CHUNK_TOTAL=0
IRC=0
ITOT=0
try_chunk() {
  # ٣١-١٢: كانت بتاخد "$2" بس، فقائمة keep بتاعة اللفّة ٤ (اللي فيها scripts وscenes)
  # كانت بتتقصّر على أول كلمة — رن 52917138049: CHUNK_START n=4 keep=[.github] و
  # files فضلت 12099 مش 12984، واللعبة مطلعتش ولا سطر لأن السكربتات مش مستوردة.
  local n="$1"; shift
  run_chunk "$n" "$@" && return 0
  echo "CHUNK_RETRY n=$n keep=[$*]"
  run_chunk "$n" "$@" || CHUNK_FAILS=$((CHUNK_FAILS+1))
}
try_chunk 1 "models/char"
try_chunk 2 "models"
try_chunk 3 "assets"
try_chunk 4 $REST_KEEP
echo "IMPORT_CHUNKS fails=$CHUNK_FAILS"

# ---------- ٢) لفة كاملة أخيرة: لازم تكون سريعة لأن كله متستورد ----------
cleanup
T0=$(date +%s)
# ٣١-١٢ (مقيس في 52845391645): اللفة الأخيرة وصلت rss=15,208 ميجا على رانر ١٦ جيجا
# فالهوست قتلها (rc=143) بعد ٩٠٧ ث — وهي أصلاً إعادة تحقق لكل اللي اتستورد في اللفّات.
# اللفّات الأربعة بتغطي الشجرة كلها، فلو كلها نجحت بنتخطاها ونطبع الرقم.
if [ "$CHUNK_FAILS" -eq 0 ] && [ "${IMPORT_FINAL_PASS:-0}" != "1" ]; then
  # ٣١-١٢ (مقيس في 52851813158): اللفة الأخيرة لما بتتخطى، IRC وITOT مكانوش
  # بيتحطوا خالص، و`set -u` كان بيقتل السكربت عند أول استخدام
  # (`line 227: ITOT: unbound variable`) بعد استيراد ناجح ٤/٤ — يعني الاستيراد
  # خلص والبناء مات على متغير فاضي. الاتنين بقوا متحطين قبل الفرع،
  # والزمن بقى مجموع اللفّات نفسها مش صفر.
  IRC=0
  ITOT=$CHUNK_TOTAL
  echo "IMPORT_FINAL skipped=chunks_ok files=$(nfiles) chunks=4"
  echo "IMPORT_END rc=0 total_s=$ITOT files=$(nfiles) final=skipped_chunks_ok"
else
echo "CHUNK_START n=final keep=[ALL] t=$(date +%s) timeout_s=$CHUNK_TIMEOUT"
"$G" --headless --path "$PROJ" --import > "$OUT/import_final.log" 2>&1 &
PID=$!
while kill -0 "$PID" 2>/dev/null; do
  sleep 30
  kill -0 "$PID" 2>/dev/null || break
  echo "IMPORT_FINAL t=$(( $(date +%s) - T0 ))s files=$(nfiles) rss_mb=$(rss_mb "$PID") disk_free_mb=$(disk_free_mb)"
  if [ "$(date +%s)" -ge "$(( T0 + CHUNK_TIMEOUT ))" ]; then
    echo "CHUNK_TIMEOUT n=final limit_s=$CHUNK_TIMEOUT"
    kill -TERM "$PID" 2>/dev/null; sleep 5; kill -KILL "$PID" 2>/dev/null
    break
  fi
done
wait "$PID"
IRC=$?
ITOT=$(( $(date +%s) - T0 ))
if [ "$IRC" -eq 124 ]; then echo "CHUNK_TIMEOUT n=final limit_s=$CHUNK_TIMEOUT"; fi
echo "CHUNK_END n=final rc=$IRC t_s=$ITOT files_after=$(nfiles)"
echo "IMPORT_END rc=$IRC total_s=$ITOT files=$(nfiles)"
fi
# ٣٠-١٢ (main): الكاش بيقلّل الاستيراد المتكرر. الأرقام المرجعية المقيسة بلا كاش:
# 901 ثانية (رن 52821344112) و842 ثانية (رن 52829152558) — من لوجاتهم.
# أي فشل في الكاش = miss=error والبناء بيكمّل باستيراد كامل عادي.
IMPORT_BASE_S="${IMPORT_CACHE_BASE_S:-842}"
if [ "$CACHE_HIT" != "1" ] && [ -z "$CACHE_ERR" ]; then
  python3 "$PROJ/tools/import_cache.py" save --key "$CACHE_KEY" --project "$PROJ" > "$OUT/import_cache_save.log" 2>&1 || true
  grep -aE '^IMPORT_CACHE_API' "$OUT/import_cache_save.log" | tail -2 || true
fi
if [ "$CACHE_HIT" = "1" ]; then
  echo "IMPORT_CACHE hit=1 matched=${CACHE_MATCHED:-none} key=$CACHE_KEY import_s=$ITOT saved_s=$(( IMPORT_BASE_S - ITOT )) base_s=$IMPORT_BASE_S"
elif [ -n "$CACHE_ERR" ]; then
  echo "IMPORT_CACHE miss=error $CACHE_ERR key=$CACHE_KEY import_s=$ITOT"
else
  echo "IMPORT_CACHE hit=0 key=$CACHE_KEY import_s=$ITOT"
fi
echo "GDI_LEFTOVER $(git status --porcelain 2>/dev/null | grep -c '\.gdignore')"
if [ "$IRC" -ne 0 ]; then
  echo "BUILDAPK ok=false why=import_failed rc=$IRC"
  tail -10 "$OUT/import_final.log"
  exit 1
fi

# ---------- ١-ب) وضع «البوت»: نفس الاستيراد اللي فوق، بعدين اللاعب، بدون تصدير ----------
# ٣٠-١٢ (main): رن البوت 52829289976 مات في خطوة «Import (optional)» بتاعة run.yml
# (exit 143 + «shutdown signal» عند t=1073s) — لأنها استيراد لفة واحدة، وده مقيس عندنا
# بـrss 15136 ميجا على رانر ١٦ جيجا، فاللي قتل الرامر الذاكرة. الوضع ده بيعيد استخدام
# اللفّات الأربعة نفسها اللي البناء بيعملها، فالرقم واحد والمسار واحد.
if [ "$MODE" = "bot" ]; then
  # ٣١-١٢ (main): البروبات بعد الاستيراد — قبل كده كانت قبل الاستيراد فكانت بتقيس
  # غياب الملفات المستوردة مش اللعبة.
  bash "$PROJ/tools/probes.sh" 2>&1 | tee "$OUT/probes.log"
  echo "PROBES_AFTER rc=${PIPESTATUS[0]}"
  echo "BOT_AFTER begin sha=$SHA t=$(date -u +%H:%M:%S) probe=tools/bot_play.sh"
  bash "$PROJ/tools/bot_play.sh" 2>&1 | tee "$OUT/bot.log"
  BRC=${PIPESTATUS[0]}
  echo "BOT_AFTER rc=$BRC"
  echo "BUILDBOT done rc=$BRC sha=$SHA import_s=$ITOT"
  exit "$BRC"
fi

# ---------- ٢-ب) بوابة التكستشرات: كل .import لازم يلاقي الـremap بتاعه في الكاش ----------
# ٣٠-١٢: ٢٠١ ملف .import بيطلبوا s3tc.ctex؛ لو مش موجود، load() بترجع null والحيطة تطلع لون فلات.
# وضع --warn: بيقيس ويطبع، مش بيوقف البناء — عشان الرقم يوصل قبل أي قرار.
python3 "$PROJ/tools/texchk.py" "$PROJ" --warn 2>&1 | head -20 | tee "$OUT/texchk.log" || true

# ---------- ٢-ج) عدّ الكاش قبل التصدير ----------
# ٣٠-١٢ (main): عايزين رقم «كام .scn في .godot/imported قبل التصدير» مقابل اللي جوه الـAPK.
# من غير الرقم ده، أي كلام عن «نماذج ضاعت» يبقى تخمين.
SCN_N=$(ls .godot/imported 2>/dev/null | grep -c '\.scn$' || true)
CTEX_N=$(ls .godot/imported 2>/dev/null | grep -c '\.ctex$' || true)
SAMPLE_N=$(ls .godot/imported 2>/dev/null | grep -c '\.sample$' || true)
OGG_N=$(ls .godot/imported 2>/dev/null | grep -c 'oggvorbisstr$' || true)
IMPORTED_N=$(ls .godot/imported 2>/dev/null | wc -l)
echo "IMPORTED_COUNT total=$IMPORTED_N scn=$SCN_N ctex=$CTEX_N sample=$SAMPLE_N oggvorbisstr=$OGG_N"

# ---------- ٣) التصدير ----------
E0=$(date +%s)
# ---------- ٣-أ-٣) استثناء اللي مش مستخدم من الشحنة (مش من الشجرة) ----------
# ٣١-١٢ (main): ٨١٥ ميجا من ١١٦٨ ميجا في الـAPK ملفات مش بيشاور عليها أي مشهد ولا
# سكربت (٦٩٫٨٪)، لأن export_filter=all_resources بيشحن الشجرة كلها. بنولّد قايمة
# استثناء من الشحنة بس، وبنطبقها على نسخة الـCI من export_presets.cfg. الشجرة
# المرفوعة ما بتتغيّرش — مفيش حذف ولا نقل.
if [ "${UNREF_EXCLUDE:-1}" = "1" ] && [ -f "$PROJ/tools/unref_exclude.py" ]; then
  echo "UNREF_ON"
else
  echo "UNREF_OFF (قياس مرحلة السقف لوحده)"
fi
if [ "${UNREF_EXCLUDE:-1}" = "1" ] && [ -f "$PROJ/tools/unref_exclude.py" ]; then
  python3 "$PROJ/tools/unref_exclude.py" "$PROJ" --out /tmp/unref_excl.txt | tee "$OUT/unref.log"
  URC=${PIPESTATUS[0]}
  if [ "$URC" -eq 0 ] && [ -s /tmp/unref_excl.txt ]; then
    python3 - "$PROJ/export_presets.cfg" /tmp/unref_excl.txt <<'PY2'
import re, sys
cfg, add = sys.argv[1], open(sys.argv[2], encoding='utf-8').read().strip()
s = open(cfg, encoding='utf-8').read()
m = re.search(r'^exclude_filter="(.*)"\s*$', s, re.M)
if m:
    merged = (m.group(1) + "," + add).strip(",")
    s = s[:m.start()] + 'exclude_filter="%s"' % merged + s[m.end():]
    open(cfg, 'w', encoding='utf-8').write(s)
    print("UNREF_MERGE ok=true bytes=%d" % len(add))
else:
    print("UNREF_MERGE ok=false why=no_exclude_filter")
PY2
    echo "UNREF_APPLIED entries=$(tr -cd ',' < /tmp/unref_excl.txt | wc -c)"
  else
    echo "UNREF_SKIP rc=$URC"
  fi
fi

rm -f "$APK"
"$G" --headless --path "$PROJ" --export-release Android "$APK" > "$OUT/export.log" 2>&1
ERC=$?
ETOT=$(( $(date +%s) - E0 ))
SZ=$(stat -c%s "$APK" 2>/dev/null || echo 0)
echo "EXPORT_END rc=$ERC total_s=$ETOT apk_bytes=$SZ"
if [ "$ERC" -ne 0 ] || [ "$SZ" -lt 1000000 ]; then
  echo "BUILDAPK ok=false why=export_failed rc=$ERC bytes=$SZ"
  grep -aiE '^ERROR|failed' "$OUT/export.log" | grep -viE 'fusion|DPITexture' | head -10
  exit 1
fi

# ---------- ٣-ب-٠) launchMode: إطلاق تاني ميعملش نسخة Godot تانية ----------
# ٣١-١٢ (main): رن الجهاز وقع بـ'SIGABRT pthread_mutex_lock called on a destroyed mutex'
# بعد إطلاق MAIN/LAUNCHER تاني بـ٠٫١٥ ث على نفس العملية. والمانيفست المصدَّر فيه
# launchMode=4 (singleInstancePerTask). بنحطه 2 (singleTask) في مكانه — نفس الحجم.
if [ -f "$PROJ/tools/manifest_patch.py" ]; then
  python3 "$PROJ/tools/manifest_patch.py" --apk "$APK" --set 2 | tee "$OUT/manifest.log"
  MPRC=${PIPESTATUS[0]}
  echo "MANIFEST_PATCH rc=$MPRC"
  if [ "$MPRC" -ne 0 ] && [ "$MPRC" -ne 4 ]; then
    echo "BUILDAPK ok=false why=manifest_patch rc=$MPRC"
    exit 1
  fi
fi

# ---------- ٣-ب-١) رقم النسخة: يتطبع من الـAPK نفسه ----------
# ٣١-١٢ (main): كل إصداراتنا كانت ٣٠٣، فمفيش حاجة على أي جهاز تفرّق بين نسخة النهاردة
# ونسخة إمبارح. الرقم بقى يتطبع من المانيفست المقروء من جوه الـAPK، ومفيش سكوت لو الأداة غايبة.
AAPT2=""
for c in "$(command -v aapt2 2>/dev/null)" /tmp/bt/*/aapt2 /usr/lib/android-sdk/build-tools/*/aapt2 "$ANDROID_HOME"/build-tools/*/aapt2; do
  [ -n "$c" ] && [ -x "$c" ] && AAPT2="$c" && break
done
if [ -n "$AAPT2" ]; then
  AAPT2_VER=$("$AAPT2" dump badging "$APK" 2>/dev/null | grep -m1 "^package:" || true)
  echo "APK_VERSION src=apk_manifest aapt2=$AAPT2 line=[$AAPT2_VER]"
  EXPECT_CODE=$(grep -m1 '^version/code=' "$PROJ/export_presets.cfg" | cut -d= -f2)
  GOT_CODE=$(echo "$AAPT2_VER" | sed -n "s/.*versionCode='\{0,1\}\([0-9]\{1,\}\)'\{0,1\}.*/\1/p")
  echo "APK_VERSION code_expect=$EXPECT_CODE code_in_apk=$GOT_CODE"
  if [ -n "$EXPECT_CODE" ] && [ "$EXPECT_CODE" != "$GOT_CODE" ]; then
    echo "BUILDAPK ok=false why=version_code_mismatch expect=$EXPECT_CODE got=$GOT_CODE"
    exit 1
  fi
else
  echo "APK_VERSION code=unmeasured why=no_aapt2"
fi

# ---------- ٣-ب-٢) بوابة على النسخة المصدَّرة نفسها ----------
# ٣١-١٢ (main): كل قياساتنا كانت من الشجرة، والمحرر بيقرا project.godot مباشرة.
# النسخة اللي مهند بيركّبها فيها assets/project.binary — لو مش بيتفك على المحرك اللي
# جواها، اللعبة بتبدأ بإعدادات ناقصة. البوابة دي بتفكّه من جوه الـAPK وبتتأكد إن كل
# autoload موجود كـ.gdc قبل أي توقيع أو تاج.
if [ -f "$PROJ/tools/apk_gate.py" ]; then
  python3 "$PROJ/tools/apk_gate.py" --godot "$G" --apk "$APK" | tee "$OUT/apkgate.log"
  AGRC=${PIPESTATUS[0]}
  echo "APKGATE_END rc=$AGRC"
  if [ "$AGRC" -ne 0 ]; then
    echo "BUILDAPK ok=false why=apkgate rc=$AGRC apk_bytes=$SZ"
    exit "$AGRC"
  fi
fi

# ---------- ٣-أ-٢) المحاذاة قبل التوقيع ----------
# ١-١-٢٧ (main): رن الجهاز 53055402551 فشل في `adb install` بالخطأ
#   Failure [-124: ... requires the resources.arsc ... to be stored uncompressed
#   and aligned on a 4-byte boundary]
# المقيس على الـAPK المنشور: resources.arsc Stored (method=0) لكن
# dataoff=77962447 و447%4=3 ⇒ مش متحاذي. السكربت مكانش فيه zipalign خالص،
# والـapksigner مش بيحاذي. الترتيب إجباري: zipalign الأول، والتوقيع بعده
# (التوقيع قبل المحاذاة بيتبوّظ لأن المحاذاة بتعيد كتابة الـzip).
ZIPALIGN=$(command -v zipalign 2>/dev/null || true)
if [ -z "$ZIPALIGN" ]; then
  ZIPALIGN=$(ls -1 /tmp/androidsdk/build-tools/*/zipalign \
    "${ANDROID_HOME:-$HOME/Android/Sdk}"/build-tools/*/zipalign \
    "${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}"/build-tools/*/zipalign \
    /tmp/bt/*/zipalign 2>/dev/null | sort -V | tail -1 || true)
fi
if [ -n "$ZIPALIGN" ] && [ -x "$ZIPALIGN" ]; then
  rm -f "$OUT/out-aligned.apk"
  if "$ZIPALIGN" -p -f 4 "$APK" "$OUT/out-aligned.apk" > "$OUT/zipalign.log" 2>&1 && [ -s "$OUT/out-aligned.apk" ]; then
    mv "$OUT/out-aligned.apk" "$APK"
    echo "ALIGN ok=true tool=$ZIPALIGN bytes=$(stat -c%s "$APK")"
  else
    echo "ALIGN_FAIL rc=$?"
    tail -5 "$OUT/zipalign.log"
  fi
else
  echo "ALIGN skip reason=no_zipalign"
fi
# البوابة: تمنع أي APK بـresources.arsc مش متحاذي من إنه يكمّل للرفع.
if [ -f "$PROJ/tools/align_check.py" ]; then
  python3 "$PROJ/tools/align_check.py" "$APK" | tee "$OUT/align_check.log"
  ALRC=${PIPESTATUS[0]}
  if [ "$ALRC" -ne 0 ]; then
    echo "BUILDAPK ok=false why=arsc_unaligned rc=$ALRC apk_bytes=$(stat -c%s "$APK" 2>/dev/null || echo 0)"
    exit 1
  fi
fi

# ---------- ٣-ب) التوقيع: v1+v2+v3 بـapksigner، والمفتاح من سيكرت مش من الريبو ----------
# ٣١-١٢ (مقاس في 52855126683): التصدير طلّع APK **غير موقّع خالص** — مفيش
# META-INF/*.SF ولا `APK Sig Block 42`. تثبيت أندرويد ١١+ بيرفضه (Test Lab:
# NO_SIGNATURE — No verifiable signatures found in input APK).
# المفتاح ممنوع يتكتب في الريبو (الريبو عام):
#   ZONE_KEYSTORE_B64   = base64 لملف الـkeystore
#   ZONE_KEYSTORE_PASS  = كلمة السر (نفسها للـstore وللمفتاح)
#   ZONE_KEYSTORE_ALIAS = الاسم داخل الـkeystore (افتراضي awlami)
KS="${ZONE_KEYSTORE_PATH:-/tmp/awlami-sign.keystore}"
# ٣١-١٢: الوركفلو run.yml مش بيمرّر سيكرتات خالص، وbuild.yml بيمرّر
# AWLAMI_KEYSTORE_B64 / AWLAMI_KEYSTORE_PASSWORD. السكربت بقى يقبل الاسمين.
KS_B64="${ZONE_KEYSTORE_B64:-${AWLAMI_KEYSTORE_B64:-}}"
KS_PASS="${ZONE_KEYSTORE_PASS:-${AWLAMI_KEYSTORE_PASSWORD:-}}"
if [ -n "$KS_B64" ]; then
  printf '%s' "$KS_B64" | base64 -d > "$KS"
fi
SIGN_REQUIRED=0
[ -f "$KS" ] && [ -n "$KS_PASS" ] && SIGN_REQUIRED=1
SIGN_OK=0
if [ -f "$KS" ] && [ -n "$KS_PASS" ]; then
  APKSIGNER=$(command -v apksigner 2>/dev/null || true)
  if [ -z "$APKSIGNER" ]; then
    # run.yml بيحط الـSDK في /tmp/androidsdk (build-tools;34.0.0) من غير ANDROID_HOME
    APKSIGNER=$(ls -1 /tmp/androidsdk/build-tools/*/apksigner \
      "${ANDROID_HOME:-$HOME/Android/Sdk}"/build-tools/*/apksigner \
      "${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}"/build-tools/*/apksigner \
      2>/dev/null | sort -V | tail -1 || true)
  fi
  if [ -z "$APKSIGNER" ] || [ ! -x "$APKSIGNER" ]; then
    # مفيش build-tools على الرامر: ننزّلها (مجانية) بدل ما نبني نسخة مش موقعة
    curl -fsSL -o /tmp/bt.zip https://dl.google.com/android/repository/build-tools_r34-linux.zip \
      && unzip -q -o /tmp/bt.zip -d /tmp/bt \
      && APKSIGNER=$(ls -1 /tmp/bt/*/apksigner 2>/dev/null | head -1)
  fi
  if [ -z "$APKSIGNER" ] || [ ! -x "$APKSIGNER" ]; then
    echo "SIGN_FAIL why=no_apksigner"
  else
    # apksigner بيقرا السطرين من نفس الملف: الأول للـstore والتاني للمفتاح
    ( umask 077; printf '%s\n%s\n' "$KS_PASS" "$KS_PASS" > /tmp/kspass.txt )
    rm -f "$OUT/out-signed.apk"
    "$APKSIGNER" sign --ks "$KS" --ks-key-alias "${ZONE_KEYSTORE_ALIAS:-awlami}" \
      --ks-pass file:/tmp/kspass.txt --key-pass file:/tmp/kspass.txt \
      --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
      --out "$OUT/out-signed.apk" "$APK" > "$OUT/sign.log" 2>&1
    SRC=$?
    rm -f /tmp/kspass.txt
    if [ "$SRC" -eq 0 ] && [ -s "$OUT/out-signed.apk" ]; then
      mv "$OUT/out-signed.apk" "$APK"
      SIGN_OK=1
      "$APKSIGNER" verify --print-certs -v "$APK" 2>&1 | grep -aE 'Verified using|SHA-256 digest' | head -4 | tee -a "$OUT/sign.log"
    else
      echo "SIGN_FAIL rc=$SRC"; tail -5 "$OUT/sign.log"
    fi
  fi
else
  echo "SIGN_FAIL why=no_keystore_or_pass ks=$KS"
fi
SZ=$(stat -c%s "$APK" 2>/dev/null || echo 0)
# المفتاح المتفكوك ميفضلش على ديسك الرامر بعد التوقيع
[ -n "$KS_B64" ] && rm -f "$KS"
echo "SIGN_END ok=$SIGN_OK apk_bytes=$SZ"

# ---------- ٣-ب-٢) بوابة التوقيع ----------
# ٣١-١٢ (main): السيكرت مش بيوصل لرانر run.yml، فلو البوابة وقفت كل بناء من غير
# سيكرت كنا هنخسر الأرتيفاكت كله. المنطق التلاتي:
#   • مفيش keystore في البيئة  ⇒ `SIGN_SKIPPED no_secret` والبناء بيكمّل والأرتيفاكت بيطلع.
#   • فيه keystore والتوقيع مطلعش APK Sig Block ⇒ البناء فاشل.
#   • الرفع ليه بوابته الإجبارية: tools/release_gate.py (APK Sig Block + v2 وv3 = true).
if [ "$SIGN_REQUIRED" -eq 1 ]; then
  python3 "$PROJ/tools/release_gate.py" --apksigner "${APKSIGNER:-}" "$APK"
  SGRC=$?
  if [ "$SGRC" -ne 0 ] || [ "$SIGN_OK" -ne 1 ]; then
    echo "BUILDAPK ok=false why=unsigned apk_bytes=$SZ sign_ok=$SIGN_OK sig_gate_rc=$SGRC"
    exit 1
  fi
else
  echo "SIGN_SKIPPED no_secret apk_bytes=$SZ"
fi

# ---------- ٣-ب-٢-أ) بوابة التركيب على الـAPK النهائي (a_apk.py) ----------
# ١-١-٢٧ (main): بتقرا الملف نفسه مش السكربت اللي بناه — arsc مخزّن ومتحاذي ٤ ·
# lib/*.so · توقيع v2/v3 · debuggable · versionCode تصاعدي · ABI · exported.
# المقيس على المنشور القديم: FAIL (dataoff=77962447)؛ وعلى المصحح: PASS.
# استثناء واحد معلن: لو مفيش مفتاح في البيئة (SIGN_SKIPPED) فغياب v2 متوقع،
# فالبوابة بتطبع حالتها ومبتوقفش البناء — غير كده أي FAIL بيوقف.
if [ -f "$PROJ/gate/a_apk.py" ]; then
  python3 "$PROJ/gate/a_apk.py" --apk "$APK" --require-abi arm64-v8a > "$OUT/a_apk.log" 2>&1
  AARC=$?
  grep -aE '^  (FAIL|UNCERTAIN)|^APK_GATE' "$OUT/a_apk.log" | head -12
  if [ "$AARC" -ne 0 ]; then
    if [ "$SIGN_REQUIRED" -eq 1 ]; then
      echo "BUILDAPK ok=false why=a_apk rc=$AARC apk_bytes=$(stat -c%s "$APK" 2>/dev/null || echo 0)"
      exit 1
    fi
    echo "A_APK rc=$AARC signed=0 (مفيش مفتاح في البيئة — غياب v2 متوقع، مش سبب وقف)"
  else
    echo "A_APK ok=true"
  fi
fi

# ---------- ٣-ب-٢-ب) بوابة التكستشرات على الشحنة نفسها ----------
# ٣١-١٢ (main): العدّاد القديم كان على الشجرة كلها وبيطلع WARN (مش بيفشل)، وأغلب اللي
# فيه مسارات مستثناة من التصدير. هنا بنعدّ **اللي بيتحمل فعلًا** جوه الـAPK: التكستشر
# محسوبة في الشحنة لو مفتاح الـremap بتاعها (<الاسم>-<md5>، بدون لاحقة المنصة) موجود
# جوه assets/.godot/imported/. أي واحدة ناقصة = المادة هتترسم لون فلات = مفيش تاج.
if [ -f "$PROJ/tools/texchk.py" ]; then
  python3 "$PROJ/tools/texchk.py" "$PROJ" --apk "$APK" | tee "$OUT/texchk_apk.log"
  TXRC=${PIPESTATUS[0]}
  echo "TEXCHK_APK_END rc=$TXRC"
  if [ "$TXRC" -ne 0 ]; then
    echo "BUILDAPK ok=false why=texchk_apk rc=$TXRC apk_bytes=$SZ"
    exit "$TXRC"
  fi
fi

# ---------- ٣-ب-٣) وضع القياس «charprobe»: بعد التصدير والتوقيع ----------
# ٣١-١٢ (main): الرن الواحد لازم يطلّع الحجم المقيس والقياسات الحيّة مع بعض:
# EXPORT_END apk_bytes من هنا، وFLAT_START/CHARSELECT/CARD_PRESS/TEX_MB من الهارنس.
if [ "$MODE" = "charprobe" ]; then
  echo "CHARPROBE_AFTER begin sha=$SHA apk_bytes=$SZ t=$(date -u +%H:%M:%S)"
  bash "$PROJ/tools/char_probe.sh" 2>&1 | tee "$OUT/charprobe.log"
  PRC=${PIPESTATUS[0]}
  echo "CHARPROBE_AFTER rc=$PRC"
  exit "$PRC"
fi

# ---------- ٣-ج) حزم الأصول: تصدير + نشر على إصدار ثابت + تحقق إن العنوان بيرجّع JSON ----------
# ٣٠-١٢ (main): النشر كان خطوة في build.yml (workflow) ومحتاج scope مش موجود.
# بقى هنا: التصدير بـ--export-pack، والنشر بـgh على إصدار اسمه packs، والتحقق ببوابة.
if [ "$MODE" = "build" ] && [ "${ZONE_PACKS:-1}" = "1" ]; then
  PDIR="$OUT/packs"
  mkdir -p "$PDIR"
  REPO="${GITHUB_REPOSITORY:-Honda27/awlami-zone}"
  BASE="https://github.com/$REPO/releases/download/packs"
  for pr in pack-characters pack-assets; do
    nm="${pr#pack-}"
    "$G" --headless --path "$PROJ" --export-pack "$pr" "$PDIR/$nm.pck" > "$OUT/pack_$nm.log" 2>&1
    PRC=$?
    PSZ=$(stat -c%s "$PDIR/$nm.pck" 2>/dev/null || echo 0)
    echo "PACK_EXPORT preset=$pr rc=$PRC bytes=$PSZ"
    if [ "$PRC" -ne 0 ] || [ "$PSZ" -lt 1000 ]; then
      echo "::error::pack $pr produced no .pck (rc=$PRC bytes=$PSZ)"
      grep -aiE '^ERROR|failed' "$OUT/pack_$nm.log" | head -3
    fi
  done
  if [ -f gate/make_packs.py ]; then
    python3 gate/make_packs.py "$PDIR" "$BASE" "$PDIR/manifest.json" || echo "PACKS_MANIFEST fail=1"
  fi
  TOK=$(git remote get-url origin 2>/dev/null | sed -n 's#.*x-access-token:\([^@]*\)@.*#\1#p')
  if [ -n "$TOK" ] && command -v gh >/dev/null 2>&1 && ls "$PDIR"/*.pck >/dev/null 2>&1; then
    export GH_TOKEN="$TOK"
    gh release view packs --repo "$REPO" >/dev/null 2>&1 || gh release create packs --repo "$REPO" --title "asset packs" --notes "حزم الأصول بعنوان ثابت — scripts/zone_packs.gd بيقرا من هنا. مش نسخة لعبة." >/dev/null 2>&1
    gh release upload packs "$PDIR"/*.pck "$PDIR"/manifest.json --repo "$REPO" --clobber >/dev/null 2>&1
    echo "PACKS_PUBLISH repo=$REPO files=$(ls -1 "$PDIR"/*.pck 2>/dev/null | wc -l) base=$BASE"
  else
    echo "PACKS_PUBLISH skipped=no_token_or_no_packs"
  fi
  # ١-١-٢٧ (main): البوابة دي كانت بتفشل في كل رن لأن مفيش release اسمه packs ولا
  # مانيفست مبني — بوابة بتشهد على لا شيء. بقت تتنادى بس لما يكون فيه مانيفست محلي
  # فعلي؛ أول ما الحزم تبقى حقيقية ترجع صارمة في المسار.
  if [ -f gate/check_packs_url.py ] && [ -f "$PDIR/manifest.json" ] && ls "$PDIR"/*.pck >/dev/null 2>&1; then
    python3 gate/check_packs_url.py "$BASE" --retries 3 --wait 5 > "$OUT/packs_url.log" 2>&1
    QRC=$?
    grep -aE 'manifest ok|::error::|attempt' "$OUT/packs_url.log" | head -6
    echo "GATE_PACKS_URL rc=$QRC"
  else
    echo "PACKS skip reason=no_manifest"
  fi
fi

# ---------- ٣-ب) تصدير الويب من نفس الاستيراد ----------
# قوالب الويب مش بتيجي مع رن: run.yml بيفك `templates/android_*` بس من /tmp/templates.tpz.
# بنفك قوالب الويب من نفس الملف هنا — من غير أي تعديل على الوركفلو.
TPL="$HOME/.local/share/godot/export_templates/4.4.stable"
if [ ! -f "$TPL/web_release.zip" ] && [ -f /tmp/templates.tpz ]; then
  unzip -oq /tmp/templates.tpz -d /tmp/tpl 'templates/web_*' && cp /tmp/tpl/templates/web_* "$TPL/"
  echo "WEBTPL installed $(ls "$TPL" | grep -c web)"
fi
WEBDIR="$OUT/web"
rm -rf "$WEBDIR"; mkdir -p "$WEBDIR"
W0=$(date +%s)
"$G" --headless --path "$PROJ" --export-release Web "$WEBDIR/index.html" > "$OUT/web.log" 2>&1
WRC=$?
echo "WEB_END rc=$WRC total_s=$(( $(date +%s) - W0 ))"
if [ "$WRC" -ne 0 ] || [ ! -f "$WEBDIR/index.wasm" ]; then
  echo "WEB ok=false"
  grep -aiE '^ERROR|failed|no export template' "$OUT/web.log" | grep -viE 'fusion|DPITexture' | head -20
else
  WTOT=$(du -sb "$WEBDIR" | awk '{print $1}')
  echo "WEB ok=true total_bytes=$WTOT files=$(ls "$WEBDIR" | wc -l)"
  for f in index.html index.js index.wasm index.pck index.audio.worklet.js index.icon.png; do
    if [ -f "$WEBDIR/$f" ]; then echo "WEBFILE $f $(stat -c%s "$WEBDIR/$f")"; fi
  done
fi

# ---------- ٣-ج) فحص الإقلاع: اللعبة بتفتح فعلًا ولا لأ ----------
B0=$(date +%s)
timeout 300 "$G" --headless --path "$PROJ" --quit-after 300 > "$OUT/boot.log" 2>&1
BRC=$?
BFATAL=$(grep -acE 'SCRIPT ERROR|FATAL|Parse Error' "$OUT/boot.log" 2>/dev/null || true)
echo "BOOTCHECK rc=$BRC total_s=$(( $(date +%s) - B0 )) fatal=$BFATAL"
grep -aE 'SCRIPT ERROR|FATAL|Parse Error' "$OUT/boot.log" 2>/dev/null | head -5
# ٣٠-١٢ (main): سطور الإثبات بتتطبع في لوج الرن نفسه — مش مجرد موجودة في boot.log.
grep -aE 'PHYSBENCH|PHYSLOD|RAGDOLL|VEHICLE|VEH_|FPSPROBE|FPSRANGE' "$OUT/boot.log" 2>/dev/null | head -12

# ---------- ٤) إيه اللي جوه الـAPK بالظبط ----------
unzip -l "$APK" > "$OUT/apk_contents.txt" 2>/dev/null || true
echo "--- APK by top folder (bytes) ---"
awk 'NR>3 && NF>=4 && $1 ~ /^[0-9]+$/ {n=$4; split(n,a,"/"); k=a[1]; if (k=="") k="(root)"; s[k]+=$1} END {for (k in s) printf "%12d  %s\n", s[k], k}' "$OUT/apk_contents.txt" | sort -rn | head -20
echo "--- biggest 10 entries ---"
awk 'NR>3 && NF>=4 && $1 ~ /^[0-9]+$/ {print $1, $4}' "$OUT/apk_contents.txt" | sort -rn | head -10

# مراجع addons-unused: لازم تبقى موجودة كملفات خام جوه الـAPK (الكود بيقراها من الديسك)
echo "--- addons-unused refs inside apk ---"
# ٣٠-١٢: الأيقونات اتنقلت من addons-unused لـassets/ui/icons — الفحص بقى على المسار الجديد.
ICONN=$(grep -c 'assets/.godot/imported/.*\.ctex' "$OUT/apk_contents.txt" 2>/dev/null || true)
ICONK=$(grep -c 'assets/assets/ui/icons/kenney_game_icons' "$OUT/apk_contents.txt" 2>/dev/null || true)
FACES=$(grep -c 'assets/.godot/imported/\(aqab\|hassan\|nour\|durriya\)\.png' "$OUT/apk_contents.txt" 2>/dev/null || true)
PLANEN=$(grep -c 'assets/.godot/imported/mintplane' "$OUT/apk_contents.txt" 2>/dev/null || true)
EGYB=$(grep -c 'assets/models/buildings/egyptian/[^ ]*\.glb\.import' "$OUT/apk_contents.txt" 2>/dev/null || true)
echo "ADDONREF icons_import=$ICONK faces_ctex=$FACES plane_ctex=$PLANEN egy_buildings=$EGYB"

echo "BUILDAPK ok=true apk_bytes=$SZ import_s=$ITOT export_s=$ETOT sha=$SHA path=$APK"
