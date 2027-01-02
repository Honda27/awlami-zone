#!/usr/bin/env python3
"""make_packs.py — يبني manifest.json لحزم الأصول (اسم · حجم · sha256 · url).
الاستخدام: python3 gate/make_packs.py <packs_dir> <base_url> [out.json]"""
import hashlib, json, os, sys

def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()

def base_from_client(root):
    """العنوان بيتقرا من scripts/zone_packs.gd — مصدر واحد. قبل كده build.yml كان
    بيبعت https://example.invalid/packs والعميل بيقرا GitHub releases/packs، فالمانيفست
    كان بيطلع بعنوان مش موجود."""
    p = os.path.join(root, 'scripts', 'zone_packs.gd')
    if not os.path.exists(p):
        return ''
    import re
    m = re.search(r'const PACKS_BASE_URL\s*:=\s*"([^"]+)"', open(p, encoding='utf-8').read())
    return m.group(1) if m else ''


def main():
    d = sys.argv[1]
    root = os.path.dirname(os.path.dirname(os.path.abspath(d))) if False else os.getcwd()
    want = base_from_client(root)
    given = sys.argv[2] if len(sys.argv) > 2 else ''
    if want:
        base = want.rstrip('/') + '/'
        if given and given.rstrip('/') + '/' != base:
            print(f"PACKS_BASE source=scripts/zone_packs.gd url={base} ignored_arg={given}")
        else:
            print(f"PACKS_BASE source=scripts/zone_packs.gd url={base}")
    else:
        base = given.rstrip('/') + '/'
        print(f"PACKS_BASE source=arg url={base}")
    if 'example.invalid' in base:
        print("PACKS_BASE FAIL: العنوان مثال ومش حقيقي — مش هيتكتب في المانيفست")
        return 1
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(d, 'manifest.json')
    packs = {}
    for name in sorted(os.listdir(d)):
        if not name.endswith('.pck'):
            continue
        p = os.path.join(d, name)
        key = os.path.splitext(name)[0]
        packs[key] = {
            'file': name,
            'size': os.path.getsize(p),
            'sha256': sha256(p),
            'url': base + name,
        }
    with open(out, 'w', encoding='utf-8') as f:
        json.dump({'version': 1, 'packs': packs}, f, ensure_ascii=False, indent=2)
    if not packs:
        print("manifest FAIL: صفر حزم — التصدير مطلعش أي .pck")
        return 1
    total = sum(v['size'] for v in packs.values())
    print(f"manifest: {len(packs)} packs · {total} bytes · {out}")
    for k, v in packs.items():
        print(f"  {k}: {v['size']} b · {v['sha256'][:16]}…")

if __name__ == '__main__':
    sys.exit(main())
