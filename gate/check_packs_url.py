#!/usr/bin/env python3
"""check_packs_url.py — بوّابة: عنوان حزم الأصول لازم يرجّع JSON مش صفحة HTML.

السبب (2026-12-30): العنوان القديم كان بيرجع 200 بجسم HTML (شل اللعبة)،
فـ zone_packs.gd كان بيفشل في صمت ويرجع لملف مخزّن مش موجود = مفيش موديلات.

الاستخدام:
  python3 gate/check_packs_url.py <base_url> [--retries 5] [--wait 4]
<base_url> مثال: https://github.com/Honda27/awlami-zone/releases/download/packs
"""
import json, sys, time, urllib.request

def fetch(url, timeout=30):
    req = urllib.request.Request(url, headers={'user-agent': 'awlami-zone-pack-check'})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.status, r.headers.get('content-type', ''), r.read()

def main():
    if len(sys.argv) < 2:
        print('usage: check_packs_url.py <base_url> [--retries N] [--wait S]'); return 2
    base = sys.argv[1].rstrip('/')
    retries, wait = 5, 4
    args = sys.argv[2:]
    for i, a in enumerate(args):
        if a == '--retries' and i + 1 < len(args): retries = int(args[i + 1])
        if a == '--wait' and i + 1 < len(args): wait = int(args[i + 1])
    url = base + '/manifest.json'
    last = ''
    for attempt in range(1, retries + 1):
        try:
            status, ctype, body = fetch(url)
        except Exception as e:
            last = 'request failed: %s' % e
            print('attempt %d/%d: %s' % (attempt, retries, last))
            time.sleep(wait); continue
        head = body[:1]
        if status == 200 and head == b'{':
            try:
                data = json.loads(body.decode('utf-8'))
            except Exception as e:
                last = 'body starts with { but is not valid JSON: %s' % e
                print('attempt %d/%d: %s' % (attempt, retries, last)); time.sleep(wait); continue
            packs = data.get('packs', {})
            if not packs:
                print('::error::manifest has no packs: %s' % url); return 1
            bad = []
            for name, info in packs.items():
                u = info.get('url') or (base + '/' + info.get('file', name + '.pck'))
                try:
                    req = urllib.request.Request(u, method='HEAD', headers={'user-agent': 'awlami-zone-pack-check'})
                    with urllib.request.urlopen(req, timeout=30) as r:
                        size = int(r.headers.get('content-length') or 0)
                except Exception as e:
                    bad.append('%s: HEAD failed (%s)' % (name, e)); continue
                if info.get('size') and size and size != info['size']:
                    bad.append('%s: size %d != manifest %d' % (name, size, info['size']))
            if bad:
                for b in bad: print('::error::' + b)
                return 1
            print('manifest ok: %d packs · %s' % (len(packs), url))
            for name, info in sorted(packs.items()):
                print('  %-12s %10d bytes  %s' % (name, info.get('size', 0), info.get('file', '')))
            return 0
        last = 'http %d, content-type %r, body starts with %r' % (status, ctype, head[:1])
        print('attempt %d/%d: %s' % (attempt, retries, last))
        time.sleep(wait)
    print('::error::packs URL is not serving JSON after %d attempts: %s (%s)' % (retries, url, last))
    return 1

if __name__ == '__main__':
    sys.exit(main())
