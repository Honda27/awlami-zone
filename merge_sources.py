import json, re, html
from collections import Counter

clean = lambda x: re.sub(r'\s+', ' ', html.unescape(re.sub('<[^>]+>', '', x))).strip()

# ---- 1) سجل المصادر (336 بند)
s = open('/downloads/sources-register-5d888c32.html', encoding='utf-8', errors='ignore').read()
blocks = re.split(r'<div class="it">', s)[1:]
BADGE = {'مستخدم': 'shipped', 'في الريبو': 'in_repo', 'موجود': 'in_repo', 'مستورد': 'in_repo',
         'متوقف': 'blocked', 'محتاج': 'blocked', 'محجوب': 'blocked', 'مرفوض': 'rejected',
         'أداة': 'used_in_work', 'أداة شغل': 'used_in_work'}
out = []
for b in blocks:
    nm = re.search(r'<div class="n">(.*?)</div>', b, re.S)
    metas = re.findall(r'<div class="m">(.*?)</div>', b, re.S)
    bg = re.search(r'<span class="b"[^>]*>(.*?)</span>', b, re.S)
    if not nm:
        continue
    raw = clean(nm.group(1))
    badge = clean(bg.group(1)) if bg else ''
    name = raw.replace(badge, '').strip() if badge else raw
    typ = clean(metas[0]) if metas else 'أصل'
    ev = [clean(m) for m in metas[1:]] or [clean(m) for m in metas]
    st = BADGE.get(badge, 'in_repo')
    out.append({'id': 'reg-' + re.sub(r'[^a-z0-9]+', '-', name.lower())[:40].strip('-'),
                'name': name, 'type': 'asset' if typ in ('أصل', '') else typ,
                'status': st, 'evidence': (ev[0] if ev else badge), 'size_mb': 0,
                'origin': 'sources-register.html'})

# ---- 2) الـ٦٧ بند الهندسي
s2 = open('/downloads/الـ٦٧-بند-الهندسي-35b90ccf.html', encoding='utf-8', errors='ignore').read()
rows = re.findall(r'<div class="row">(.*?)(?=<div class="row">|<h2)', s2, re.S)
STAT = {'موجود وشغال': 'shipped', 'موجود وناقص': 'blocked', 'مش موجود': 'blocked',
        'ناقص': 'blocked', 'مقيس': 'shipped'}
for r in rows:
    t = re.search(r'<div class="t">(.*?)</div>', r, re.S)
    meta = re.search(r'<div class="meta">(.*?)</div>', r, re.S)
    ev = re.findall(r'<div class="ev">(.*?)</div>', r, re.S)
    if not t:
        continue
    st_txt = clean(meta.group(1)) if meta else ''
    out.append({'id': 'eng-' + re.sub(r'[^a-z0-9]+', '-', clean(t.group(1)).lower())[:40].strip('-'),
                'name': clean(t.group(1)), 'type': 'reference',
                'status': STAT.get(st_txt, 'blocked'),
                'evidence': (clean(ev[0]) if ev else st_txt), 'size_mb': 0,
                'origin': '67-items.html'})

# ---- 3) سجلي (26)
base = json.load(open('/tmp/z220c/sources.json', encoding='utf-8'))['sources']
for b in base:
    b['origin'] = 'tree-scan'
all_s = out + base
seen = {}
final = []
for x in all_s:
    k = x['name'].strip()
    if k in seen:
        continue
    seen[k] = 1
    final.append(x)
c = Counter(x['status'] for x in final)
doc = {'generated': '2026-12-26', 'repo': 'Honda27/awlami-zone', 'branch': 'canonical',
       'note': 'مدمج من sources-register.html (336) + الـ67 بند الهندسي + عدّ الشجرة',
       'sources': final}
json.dump(doc, open('/tmp/z220c/sources.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print("total", len(final), dict(c))
print("register", sum(1 for x in final if x['origin'] == 'sources-register.html'),
      "| 67", sum(1 for x in final if x['origin'] == '67-items.html'),
      "| tree", sum(1 for x in final if x['origin'] == 'tree-scan'))
