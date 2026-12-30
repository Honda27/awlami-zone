#!/bin/bash
# build_apk.sh — بناء APK أرم٦٤ من جوه run.yml.
#
# السبب: build.yml بيموت عند خطوة الاستيراد بعد ~١٨ دقيقة، مرتين، والرسالة
# «The runner has received a shutdown signal» — يعني إلغاء من برّه، مش timeout.
# وrun.yml أثبت إنه بيكمّل: نفس الاستيراد خلص فيه ٣٢ دقيقة بنجاح.
#
# المخرجات في $OUT_DIR (اللي run.yml بيرفعه كـartifact):
#   out.apk · import.log · export.log · apk_contents.txt
set -uo pipefail

OUT="${OUT_DIR:-/tmp/run-out}"
mkdir -p "$OUT"
G=/workspace/godot44/Godot_v4.4-stable_linux.x86_64
PROJ="${ZONE_PROJ:-$PWD}"
APK="$OUT/out.apk"

SHA=$(git -C "$PROJ" rev-parse --short HEAD 2>/dev/null || echo none)
# ٣٠-١٢ (main): قدرة الرانر نفسه من أول سطر، والرام/الديسك كل ٦٠ ثانية — عشان
# آخر ٣ سطور قبل الموت تقول السبب بالرقم مش بالتخمين.
mem_mb() { awk '/MemTotal/{print int($2/1024)}' /proc/meminfo 2>/dev/null || echo 0; }
rss_mb() { awk '/VmRSS/{print int($2/1024)}' "/proc/$1/status" 2>/dev/null || echo 0; }
disk_free_mb() { df -m "$PROJ" 2>/dev/null | awk 'NR==2{print $4}'; }
disk_used_mb() { df -m "$PROJ" 2>/dev/null | awk 'NR==2{print $3}'; }
echo "RUNNER nproc=$(nproc) mem_mb=$(mem_mb) disk_mb=$(disk_free_mb)"
echo "BUILDAPK begin sha=$SHA proj=$PROJ t=$(date -u +%H:%M:%S)"
grep -nE '^architectures/(arm64-v8a|x86_64)=' "$PROJ/export_presets.cfg" | head -4

# ---------- ١) الاستيراد ----------
T0=$(date +%s)
"$G" --headless --path "$PROJ" --import > "$OUT/import.log" 2>&1 &
PID=$!
while kill -0 "$PID" 2>/dev/null; do
  sleep 60
  kill -0 "$PID" 2>/dev/null || break
  echo "IMPORT t=$(( $(date +%s) - T0 ))s files=$(ls "$PROJ/.godot/imported" 2>/dev/null | wc -l) rss_mb=$(rss_mb "$PID") disk_free_mb=$(disk_free_mb) disk_used_mb=$(disk_used_mb)"
done
wait "$PID"
IRC=$?
ITOT=$(( $(date +%s) - T0 ))
echo "IMPORT_END rc=$IRC total_s=$ITOT files=$(ls "$PROJ/.godot/imported" 2>/dev/null | wc -l)"
if [ "$IRC" -ne 0 ]; then
  echo "BUILDAPK ok=false why=import_failed rc=$IRC"
  tail -10 "$OUT/import.log"
  exit 1
fi

# ---------- ٢) التصدير ----------
E0=$(date +%s)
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

# ---------- ٣) إيه اللي جوه الـAPK بالظبط ----------
unzip -l "$APK" > "$OUT/apk_contents.txt" 2>/dev/null || true
echo "--- APK by top folder (bytes) ---"
awk 'NR>3 && NF>=4 && $1 ~ /^[0-9]+$/ {n=$4; split(n,a,"/"); k=a[1]; if (k=="") k="(root)"; s[k]+=$1} END {for (k in s) printf "%12d  %s\n", s[k], k}' "$OUT/apk_contents.txt" | sort -rn | head -20
echo "--- biggest 10 entries ---"
awk 'NR>3 && NF>=4 && $1 ~ /^[0-9]+$/ {print $1, $4}' "$OUT/apk_contents.txt" | sort -rn | head -10

echo "BUILDAPK ok=true apk_bytes=$SZ import_s=$ITOT export_s=$ETOT sha=$SHA path=$APK"
