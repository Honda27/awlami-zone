#!/usr/bin/env python3
"""SEC-SECRETS-1 · أسرار مكتوبة في الكود (أي ريبو، أي لغة).

بيدور على الأنماط اللي بتتسرّب فعلًا:
  · مفاتيح Google/Firebase  AIza[0-9A-Za-z_-]{35}
  · AWS                     AKIA[0-9A-Z]{16}
  · مفاتيح خاصة             -----BEGIN (RSA|EC|OPENSSH|PGP) PRIVATE KEY-----
  · service account JSON     "private_key": "-----BEGIN
  · Bearer/Basic tokens طويلة في الكود
  · توكنات Telegram          \\d{8,10}:[A-Za-z0-9_-]{35}
  · أسرار بأسماء صريحة       (api_key|secret|password|token)\\s*[:=]\\s*["'][^"']{16,}

ممنوع يطبع السر نفسه — بيطبع أول ٤ حروف + ***** فقط.
كود الخروج: 0 نضيف · 1 فيه سر مؤكد · 2 مشكوك فيه بس · 3 قراءة ناقصة
الاستخدام: python3 gate/sec_secrets.py --root <repo> [--expect-files N] [--list-read]
"""
import sys, os, re, json

PATTERNS = [
    ("google_api_key", re.compile(r"AIza[0-9A-Za-z_\-]{35}"), "FAIL"),
    ("aws_access_key", re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "FAIL"),
    ("private_key_block", re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |PGP )?PRIVATE KEY-----"), "FAIL"),
    ("service_account", re.compile(r'"private_key"\s*:\s*"-----BEGIN'), "FAIL"),
    ("telegram_bot_token", re.compile(r"\b\d{8,10}:[A-Za-z0-9_\-]{35}\b"), "FAIL"),
    ("named_secret", re.compile(r"(?i)\b(api[_-]?key|secret|password|passwd|token)\b\s*[:=]\s*[\"'][^\"'\s]{16,}[\"']"), "UNCERTAIN"),
    ("bearer_token", re.compile(r"(?i)\bbearer\s+[A-Za-z0-9\-\._~\+/]{24,}"), "UNCERTAIN"),
]

SKIP_DIRS = {".git", "node_modules", "Library", "Temp", "obj", "build", "dist", ".godot", "venv", "__pycache__"}
SKIP_EXT = {".png", ".jpg", ".jpeg", ".webp", ".exr", ".hdr", ".fbx", ".glb", ".gltf", ".bin", ".apk", ".pck",
            ".dll", ".so", ".a", ".jar", ".zip", ".7z", ".mp4", ".wav", ".ogg", ".ttf", ".otf", ".asset", ".unity"}
MAX_BYTES = 2 * 1024 * 1024
SELF = os.path.basename(__file__)

def mask(s):
    s = s.strip()
    return (s[:4] + "*****") if len(s) > 4 else "*****"

def main():
    a = sys.argv[1:]
    root = a[a.index("--root") + 1] if "--root" in a else "."
    expect = int(a[a.index("--expect-files") + 1]) if "--expect-files" in a else None
    list_read = "--list-read" in a

    files, read, fails, uncertain = [], 0, [], []
    for dp, dn, fn in os.walk(root):
        dn[:] = [d for d in dn if d not in SKIP_DIRS]
        for f in fn:
            if os.path.splitext(f)[1].lower() in SKIP_EXT:
                continue
            if f == SELF:
                continue
            files.append(os.path.relpath(os.path.join(dp, f), root))

    for rel in files:
        p = os.path.join(root, rel)
        try:
            if os.path.getsize(p) > MAX_BYTES:
                continue
            txt = open(p, encoding="utf-8", errors="ignore").read()
            read += 1
        except OSError:
            continue
        for i, ln in enumerate(txt.splitlines(), 1):
            if len(ln) > 4000:
                continue
            for name, rx, sev in PATTERNS:
                m = rx.search(ln)
                if not m:
                    continue
                sample = mask(m.group(0))
                item = (rel, i, name, sample)
                if sev == "FAIL":
                    fails.append(item)
                else:
                    uncertain.append(item)

    status = "PASS" if not fails else "FAIL"
    if expect is not None and read < expect:
        status = "INCOMPLETE"
    print("SEC_GATE files_read=%d/%s fails=%d uncertain=%d status=%s"
          % (read, expect if expect else "?", len(fails), len(uncertain), status))
    for f in fails[:30]:
        print("  FAIL %s:%d · %s · %s" % f)
    for u in uncertain[:20]:
        print("  UNCERTAIN %s:%d · %s · %s" % u)
    if list_read:
        for rel in files:
            print("  read %s" % rel)
    if status == "INCOMPLETE":
        return 3
    if not fails and uncertain:
        return 2
    return 0 if not fails else 1

if __name__ == "__main__":
    sys.exit(main())
