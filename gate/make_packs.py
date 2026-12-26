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

def main():
    d = sys.argv[1]
    base = sys.argv[2].rstrip('/') + '/'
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
    total = sum(v['size'] for v in packs.values())
    print(f"manifest: {len(packs)} packs · {total} bytes · {out}")
    for k, v in packs.items():
        print(f"  {k}: {v['size']} b · {v['sha256'][:16]}…")

if __name__ == '__main__':
    main()
