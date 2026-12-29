#!/bin/bash
# tools/fetch_audio.sh — ينزّل حزمة الصوت (٥٢١ ملف، CC0 · Juhani Junkala) على الرَنر.
# المصدر: data/audio_catalog.json — كل صف فيه download_url و archive_path (أو رابط مباشر للبيئة).
set -uo pipefail
CAT="${1:-data/audio_catalog.json}"
PACK=/tmp/audio_pack
ZIP=/tmp/audio.zip

python3 - "$CAT" > /tmp/audio_plan.txt <<'PY'
import json,sys
d=json.load(open(sys.argv[1]))
zipurl=None
for f in d["files"]:
    if f.get("archive_path"):
        zipurl=zipurl or f["download_url"]
        print("FILE\t%s\t%s" % (f["file"], f["archive_path"]))
    else:
        print("URL\t%s\t%s" % (f["file"], f["download_url"]))
print("ZIP\t%s" % (zipurl or ""))
PY

ZIPURL=$(awk -F'\t' '$1=="ZIP"{print $2}' /tmp/audio_plan.txt)
echo "== pack zip"
curl -fsSL -o "$ZIP" "$ZIPURL" || { echo "AUDIO FAIL zip download"; exit 1; }
rm -rf "$PACK" && mkdir -p "$PACK"
unzip -q -o "$ZIP" -d "$PACK" || { echo "AUDIO FAIL unzip"; exit 1; }
echo "AUDIO zip_bytes=$(stat -c%s "$ZIP") unpacked=$(find "$PACK" -type f | wc -l)"

n=0; miss=0
while IFS=$'\t' read -r kind dest src; do
  case "$kind" in
    FILE)
      mkdir -p "$(dirname "$dest")"
      if [ -f "$PACK/$src" ]; then cp "$PACK/$src" "$dest"; n=$((n+1)); else miss=$((miss+1)); echo "MISSING $dest <- $src"; fi
      ;;
    URL)
      mkdir -p "$(dirname "$dest")"
      if curl -fsSL -o "$dest" "$src"; then n=$((n+1)); else miss=$((miss+1)); echo "MISSING $dest <- $src"; fi
      ;;
  esac
done < /tmp/audio_plan.txt

python3 - "$CAT" <<'PY'
import json,sys,os
d=json.load(open(sys.argv[1]))
want={f["file"]:f["bytes"] for f in d["files"]}
have={}
for root,_,files in os.walk("assets/audio"):
    for fn in files:
        p=os.path.join(root,fn).replace("\\","/")
        have[p]=os.path.getsize(p)
missing=[p for p in want if p not in have]
extra=[p for p in have if p not in want]
tb=sum(have[p] for p in have if p in want)
print("AUDIO catalog=%d on_disk=%d missing=%d extra=%d bytes=%d want_bytes=%d" % (len(want),len(have),len(missing),len(extra),tb,d["total_bytes"]))
for p in missing[:10]: print("AUDIO missing", p)
PY

# الدفع من جوه السكربت (الـcheckout فيه توكن) — الرَنر مؤقت والملفات لازم ترجع للريبو
git config user.name "instinct-runner" || true
git config user.email "runner@instinct.local" || true
git add assets/audio 2>/dev/null || true
if git diff --cached --quiet; then
  echo "AUDIO commitback nothing-to-commit"
else
  git commit -q -m "assets: restore 521 audio files from catalog"
  # الريموت بيتحرك أثناء الرَن — لازم rebase قبل الدفع
  for attempt in 1 2 3 4 5; do
    git fetch -q origin canonical || true
    git rebase -q origin/canonical || { git rebase --abort || true; }
    if git push origin HEAD:canonical; then echo "AUDIO pushed $(git rev-parse --short HEAD)"; break; fi
    echo "AUDIO push retry $attempt"
    sleep 5
  done
fi
