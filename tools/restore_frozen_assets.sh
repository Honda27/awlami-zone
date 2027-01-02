#!/usr/bin/env bash
# يسترجع أصول حقيقية موجودة في الشجرة المجمّدة إلى المكان اللي الكود بيطلبها منه.
# إضافة بس: بينسخ، مش بينقل ومش بيمسح — المصدر بيفضل زي ما هو في addons-unused/.
# شغّله مرة واحدة قبل التصدير (وبعدين جودو بيستورد الملفات الجديدة لوحده):
#   bash tools/restore_frozen_assets.sh
set -euo pipefail
cd "$(dirname "$0")/.."

pairs="addons-unused/characters/military/Military_Static.glb:models/char/military/Military_Static.glb
addons-unused/characters/military/Military_Walk.glb:models/char/military/Military_Walk.glb
addons-unused/dels/guns/AR_tac.glb:models/guns/AR_tac.glb
addons-unused/sky_day.hdr:textures/sky_day.hdr"

copied=0
while IFS=: read -r src dst; do
	[ -z "$src" ] && continue
	if [ ! -f "$src" ]; then
		echo "MISSING_SOURCE $src"
		exit 1
	fi
	if [ -f "$dst" ]; then
		echo "SKIP_EXISTS $dst"
		continue
	fi
	mkdir -p "$(dirname "$dst")"
	cp "$src" "$dst"
	echo "COPIED $src -> $dst"
	copied=$((copied + 1))
done <<< "$pairs"
echo "RESTORE copied=$copied"
