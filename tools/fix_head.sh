#!/bin/bash
# 24-12: عيب بيئة — بعد كل توقف، .git/refs (وأحيانًا .git/logs) بترجع للقطة قديمة،
# بينما الـcommits نفسها بتفضل كـobjects. السكربت بيرجّع الفرع لأحدث كوميت معروف،
# وبيستخدم نسخ /workspace/backups/git-<sha>.tar.gz كشبكة أمان لو الـreflog رجع كمان.
cd "$(dirname "$0")/.." || exit 1

# حماية (ملاحظة main، 24-12): git reset --hard بيمسح أي تعديل مش متعمله commit.
# السكربت بيرفض يشتغل لو الشجرة مش نظيفة. مع --force بيعمل stash تلقائي ويطبع اسمه.
if [ -n "$(git status --porcelain --untracked-files=no 2>/dev/null)" ]; then
  if [ "$1" = "--force" ]; then
    msg=$(git stash push -u -m "fix_head auto-stash $(date +%Y%m%d-%H%M%S)" 2>&1 | tail -1)
    echo "STASHED: $msg"
    echo "للرجوع: git stash list   ثم   git stash pop"
  else
    echo "STOP: فيه تعديلات مش متعمله commit — السكربت مش هيمسحها."
    git status --porcelain --untracked-files=no | head -20
    echo "اعمل commit أو stash الأول، أو شغّله بـ--force (بيعمل stash تلقائي)."
    exit 1
  fi
fi

cur=$(git rev-parse HEAD)
newest=$(git reflog --format='%H' 2>/dev/null | head -1)
[ -z "$newest" ] && newest="$cur"
# شبكة الأمان: أحدث نسخة احتياطية للـ.git
best="$newest"
for t in $(ls -t /workspace/backups/git-*.tar.gz 2>/dev/null | head -5); do
  bsha=$(basename "$t" | sed 's/^git-//; s/\.tar\.gz$//')
  if git cat-file -e "$bsha^{commit}" 2>/dev/null; then
    if [ "$bsha" != "$newest" ] && git merge-base --is-ancestor "$newest" "$bsha" 2>/dev/null; then
      best="$bsha"; break
    fi
  fi
done
echo "HEAD=$cur reflog_newest=$newest chosen=$best"
if [ "$cur" != "$best" ]; then
  git reset --hard "$best" && echo "RESET_OK -> $best"
else
  echo "ALREADY_LATEST"
fi
