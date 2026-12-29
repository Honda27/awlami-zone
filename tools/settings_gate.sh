#!/bin/bash
# settings_gate.sh — بوابة الإعدادات: كل إعداد في project.godot اتغيّر عن افتراضي جودوت الرسمي
# لازم يكون في tools/settings-allow.json ومعه سبب مكتوب. غير كده البناء يفشل.
#
#   tools/settings_gate.sh [project.godot] [settings-allow.json] [settings-defaults.json]
#
# الافتراضيات من ملف الوثائق الرسمي لجودوت ٤.٤ (doc/classes/ProjectSettings.xml) — مش مكتوبة بالإيد.
# السطر الأخير: SETTINGS total=.. changed=.. allowed=.. unexplained=..
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJ="${1:-$HERE/../project.godot}"
ALLOW="${2:-$HERE/settings-allow.json}"
DEFS="${3:-$HERE/settings-defaults.json}"
exec python3 - "$PROJ" "$ALLOW" "$DEFS" <<'PY'
import json, sys, os

proj, allow_p, defs_p = sys.argv[1], sys.argv[2], sys.argv[3]
if not os.path.exists(proj):
    print(f"SETTINGS total=0 changed=0 allowed=0 unexplained=1 why=no_project_godot path={proj}")
    sys.exit(1)
defs = json.load(open(defs_p, encoding='utf-8'))['defaults']
allow = json.load(open(allow_p, encoding='utf-8')) if os.path.exists(allow_p) else {}

cur, settings = None, {}
for line in open(proj, encoding='utf-8'):
    line = line.strip()
    if not line or line.startswith(';'):
        continue
    if line.startswith('[') and line.endswith(']'):
        cur = line[1:-1]
        continue
    if '=' in line and cur:
        k, v = line.split('=', 1)
        settings[f"{cur}/{k}"] = v.strip()

def norm(v):
    v = v.strip()
    if len(v) >= 2 and v[0] == '"' and v[-1] == '"':
        return v[1:-1]
    return v

# بيانات المشروع مش إعدادات محرك: مالهاش افتراضي رسمي في جودوت.
SKIP = ('autoload/', 'input/', 'layer_names/')
SKIP_EXACT = ('application/config/features',)

total = changed = allowed = 0
unexplained, notes = [], []
for k, v in sorted(settings.items()):
    total += 1
    if k.startswith(SKIP) or k in SKIP_EXACT:
        continue
    d = defs.get(k)
    if d is None:
        changed += 1
        notes.append(f"NO_DEFAULT  {k} = {v}")
        entry = allow.get(k)
        if entry:
            allowed += 1
        else:
            unexplained.append(f"UNEXPLAINED {k} = {v}  (مفيش افتراضي رسمي ومفيش سبب في settings-allow.json)")
        continue
    if norm(v) == norm(d['default']):
        continue
    changed += 1
    entry = allow.get(k)
    if entry is None:
        unexplained.append(f"UNEXPLAINED {k} = {v}  (الافتراضي {d['default']!r})")
        continue
    want = entry.get('value') if isinstance(entry, dict) else None
    if want is not None and norm(str(want)) != norm(v):
        unexplained.append(f"UNEXPLAINED {k} = {v}  (مسموح بس بقيمة {want!r})")
        continue
    if isinstance(entry, dict) and not str(entry.get('reason', '')).strip():
        unexplained.append(f"UNEXPLAINED {k} = {v}  (مسموح من غير سبب مكتوب)")
        continue
    allowed += 1

for n in notes:
    print(n)
for u in unexplained:
    print(u)
print(f"SETTINGS total={total} changed={changed} allowed={allowed} unexplained={len(unexplained)}")
sys.exit(1 if unexplained else 0)
PY
