#!/usr/bin/env python3
"""release_gate.py — بوابة الرفع: مفيش نشر لملف APK مش موقّع v1+v2+v3.

٣١-١٢-٢٠٢٦ (main): البناء في CI بيطلع من غير سيكرت، فالتوقيع بيحصل عندنا قبل الرفع.
عشان كده البوابة الإجبارية بقت عند الرفع مش عند البناء:
  • لازم `APK Sig Block 42` موجود في الملف.
  • ولو apksigner متاح: v2=true و v3=true (v1 مش كفاية — أندرويد ١١+ بيرفض v1 بس).

الاستخدام:
  python3 tools/release_gate.py out.apk
  python3 tools/release_gate.py --apksigner /path/to/apksigner out.apk
  python3 tools/release_gate.py --json out.apk

كود الخروج: 0 = يعدّي، 3 = مرفوض، 2 = الملف مش موجود.
"""
import json
import os
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from align_check import arsc as _arsc
except Exception:  # noqa: BLE001 — البوابة تفضل شغالة حتى لو الملف مش موجود
    _arsc = None

TAIL = 2 * 1024 * 1024
SIG_MAGIC = b"APK Sig Block 42"


def sig_block_count(path):
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        if size > TAIL:
            f.seek(-TAIL, 2)
        data = f.read()
    return data.count(SIG_MAGIC)


def find_apksigner(explicit=None):
    if explicit:
        return explicit if os.access(explicit, os.X_OK) else None
    found = shutil.which("apksigner")
    if found:
        return found
    import glob
    pats = [
        "/tmp/androidsdk/build-tools/*/apksigner",
        os.path.expanduser("~/Android/Sdk/build-tools/*/apksigner"),
        "/usr/local/lib/android/sdk/build-tools/*/apksigner",
        "/tmp/bt/*/apksigner",
    ]
    hits = []
    for p in pats:
        hits.extend(glob.glob(p))
    if not hits:
        return None
    hits.sort()
    return hits[-1] if os.access(hits[-1], os.X_OK) else None


def verify_schemes(path, apksigner):
    """يرجّع dict فيه v1/v2/v3 أو None لو apksigner مش متاح."""
    if not apksigner:
        return None
    try:
        out = subprocess.run(
            [apksigner, "verify", "--print-certs", "-v", path],
            capture_output=True, text=True, timeout=900,
        )
    except Exception as e:  # noqa: BLE001
        return {"error": str(e)}
    text = out.stdout + out.stderr
    res = {"verified": "Verifies" in text, "raw_rc": out.returncode}
    for tag, key in (
        ("Verified using v1 scheme (JAR signing)", "v1"),
        ("Verified using v2 scheme (APK Signature Scheme v2)", "v2"),
        ("Verified using v3 scheme (APK Signature Scheme v3)", "v3"),
    ):
        val = None
        for line in text.splitlines():
            if line.strip().startswith(tag):
                val = line.strip().endswith("true")
                break
        res[key] = val
    for line in text.splitlines():
        if "certificate SHA-256 digest" in line:
            res["cert_sha256"] = line.split(":", 1)[1].strip()
            break
    return res


def main(argv):
    as_json = "--json" in argv
    argv = [a for a in argv if a != "--json"]
    apksigner_arg = None
    if "--apksigner" in argv:
        i = argv.index("--apksigner")
        apksigner_arg = argv[i + 1]
        del argv[i:i + 2]
    if len(argv) != 2:
        print("usage: release_gate.py [--json] [--apksigner PATH] <apk>", file=sys.stderr)
        return 2
    path = argv[1]
    if not os.path.isfile(path):
        print(f"RELEASE_GATE REFUSE missing file: {path}", file=sys.stderr)
        return 2

    apksigner = find_apksigner(apksigner_arg)
    blocks = sig_block_count(path)
    schemes = verify_schemes(path, apksigner)
    size = os.path.getsize(path)

    reasons = []
    if blocks < 1:
        reasons.append(f"no_apk_sig_block(count={blocks})")
    if schemes is None:
        reasons.append("no_apksigner_v2v3_unverified")
    elif "error" in schemes:
        reasons.append(f"apksigner_error:{schemes['error']}")
    else:
        if schemes.get("v2") is not True:
            reasons.append(f"v2={schemes.get('v2')}")
        if schemes.get("v3") is not True:
            reasons.append(f"v3={schemes.get('v3')}")

    # ١-١-٢٧ (main): أندرويد ١١+ بيرفض الـAPK كله لو resources.arsc مش Stored
    # ومتحاذي ٤ بايت (Failure -124). المقيس على vc306: dataoff=77962447 ⇒ 447%4=3.
    arsc = _arsc(path) if _arsc else None
    if arsc is None:
        reasons.append("no_resources_arsc")
    else:
        if arsc["method"] != 0:
            reasons.append(f"arsc_compressed(method={arsc['method']})")
        if arsc["mod4"] != 0:
            reasons.append(f"arsc_unaligned(dataoff={arsc['dataoff']},mod4={arsc['mod4']})")

    ok = not reasons
    report = {
        "ok": ok,
        "path": path,
        "bytes": size,
        "apk_sig_block": blocks,
        "apksigner": apksigner,
        "schemes": schemes,
        "arsc": arsc,
        "reasons": reasons,
    }
    if as_json:
        print(json.dumps(report, indent=2))
    else:
        print(
            "RELEASE_GATE ok=%s bytes=%d apk_sig_block=%d apksigner=%s "
            "v1=%s v2=%s v3=%s arsc_method=%s arsc_dataoff=%s arsc_mod4=%s%s"
            % (
                str(ok).lower(),
                size,
                blocks,
                apksigner or "none",
                (schemes or {}).get("v1"),
                (schemes or {}).get("v2"),
                (schemes or {}).get("v3"),
                (arsc or {}).get("method"),
                (arsc or {}).get("dataoff"),
                (arsc or {}).get("mod4"),
                (" reasons=" + ",".join(reasons)) if reasons else "",
            )
        )
    return 0 if ok else 3


if __name__ == "__main__":
    sys.exit(main(sys.argv))
