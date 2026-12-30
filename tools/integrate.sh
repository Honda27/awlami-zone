#!/usr/bin/env bash
# نظام تركيب متفوق — أي خطوة تفشل ⇒ مفيش دفع ومفيش بناء، وcanonical يفضل زي ما هو.
set -uo pipefail
MAN="$(realpath "${1:?usage: integrate.sh <manifest> [--push]}")"
PUSH=0; [ "${2:-}" = "--push" ] && PUSH=1
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
fail() { echo "INTEGRATE REFUSED at=$1 reason=$2"; exit 1; }
BASE=$(grep '^base|' "$MAN" | cut -d'|' -f2)
WT="/tmp/integrate-$(date +%s)"
REMOTE="$(git remote get-url origin 2>/dev/null || echo "")"
if [ -z "$REMOTE" ]; then
  TOK="$(cat /tmp/ghtok2 2>/dev/null)"
  REMOTE="https://x-access-token:${TOK}@github.com/Honda27/awlami-zone.git"
fi
git fetch -q "$REMOTE" canonical 2>/dev/null || fail "fetch" "cannot fetch canonical"
git worktree add -q --detach "$WT" "$BASE" || fail "worktree" "cannot create worktree from $BASE"
cleanup() { git worktree remove --force "$WT" >/dev/null 2>&1; }
cd "$WT" || fail "worktree" "cd failed"
n=0; touched_expect=""
while IFS='|' read -r order kind name src owner sha touches flag; do
  case "$order" in ""|\#*|base*) continue;; esac
  n=$((n+1))
  case "$kind" in
    patch)
      [ -f "$src" ] || fail "$name" "patch file missing"
      [ "$sha" = "-" ] || { got=$(sha256sum "$src" | cut -d' ' -f1); [ "$got" = "$sha" ] || fail "$name" "sha256 mismatch got=$got"; }
      if [ "${flag:-}" = "reject_ok" ]; then
        git apply --reject "$src" >/dev/null 2>&1; rc=$?
        find . -name '*.rej' -delete
        [ $rc -eq 0 ] || [ -n "$(git status --porcelain)" ] || fail "$name" "apply produced nothing"
      else
        out=$(git apply --check "$src" 2>&1) || fail "$name" "$(echo "$out" | head -2 | tr '\n' ' ')"
        git apply "$src" || fail "$name" "apply failed after check"
      fi
      ;;
    zip)
      [ -f "$src" ] || fail "$name" "zip missing"
      inside="${touches%%>>*}"; dest="${touches##*>>}"
      mkdir -p "$dest"
      unzip -qo "$src" "$inside/*" -d /tmp/zipx.$$ || fail "$name" "unzip failed"
      cp -a "/tmp/zipx.$$/$inside/." "$dest/" || fail "$name" "copy failed"
      rm -rf /tmp/zipx.$$
      ;;
    mv)
      from="${touches%%>*}"; to="${touches##*>}"
      mkdir -p "$(dirname "$to")"
      git mv "$from" "$to" || fail "$name" "git mv failed"
      ;;
    blob)
      git show "$src" > "$touches" || fail "$name" "blob extract failed"
      ;;
    *) fail "$name" "unknown step type $kind";;
  esac
  touched_expect="$touched_expect $(echo "$touches" | tr "," " ")"
done < "$MAN"
# الملفات اللي اتلمست لازم تكون هي المتوقعة
changed=$(git status --porcelain | awk '{print $2}' | sort)
extra=""
for f in $changed; do
  ok=0
  for t in $touched_expect; do
    case "$f" in "$t"|"$t"/*) ok=1;; esac
    case "$t" in *">"*) p="${t%%>*}"; q="${t##*>}"; case "$f" in "$p"|"$p"/*|"$q"|"$q"/*) ok=1;; esac;; esac
  done
  [ $ok -eq 1 ] || extra="$extra $f"
done
[ -z "$extra" ] || fail "touched-files" "unexpected:$extra"
# خطوة ثابتة: أصول كانت مجمّدة لازم ترجع قبل التصدير (main ٩:٥٣)
if [ -f tools/restore_frozen_assets.sh ]; then
  R=$(bash tools/restore_frozen_assets.sh 2>&1 | tail -1)
  echo "INTEGRATE restore: $R"
  case "$R" in *"copied="*) : ;; *) fail "restore_frozen_assets" "$R";; esac
fi
# البوابات
MG=$(stat -c%s scripts/main.gd); [ "$MG" -ge 134660 ] || fail "gate-main.gd" "size=$MG"
GLB=$(find . -name '*.glb' | wc -l); [ "$GLB" -gt 0 ] || fail "gate-models" "glb=$GLB"
[ -d textures/pbr ] || fail "gate-textures" "textures/pbr missing"
[ -f docs/audio-hooks.md ] || fail "gate-audiodoc" "docs/audio-hooks.md missing"
# ٣٠-١٢: نفس العيب — /tmp/path_gate.py مش موجود، والخطأ كان بيتكتم بـ2>/dev/null.
if [ ! -f "$WT/tools/check_refs.py" ]; then
  fail "gate-res-paths" "tools/check_refs.py missing"
fi
python3 "$WT/tools/check_refs.py" "$WT" > /tmp/refs_integrate.log 2>&1 || fail "gate-res-paths" "$(grep -aE '^BROKEN ' /tmp/refs_integrate.log | head -5 | tr '\n' ' ')"
[ -x gate/export_cover.py ] || [ -f gate/export_cover.py ] || fail "gate-cover" "gate/export_cover.py missing"
git add -A
git -c user.email=build@awlami -c user.name=awlami-build commit -q -m "integrate: $(grep -c '^[0-9]' "$MAN") steps from manifest (base ${BASE:0:7})"
NEW=$(git rev-parse --short HEAD)
if [ $PUSH -eq 1 ]; then
  git push -q "$REMOTE" HEAD:canonical || fail "push" "push to canonical failed"
fi
echo "INTEGRATE ok=$n commit=$NEW files=$(git show --stat --oneline HEAD | tail -1) pushed=$PUSH"
cleanup
