#!/usr/bin/env python3
"""align_check.py — بوابة المحاذاة: أندرويد ١١+ بيرفض الـAPK كله لو
`resources.arsc` مش Stored ومتحاذي على ٤ بايت.

الخطأ المقيس (رن الجهاز 53055402551):
  Failure [-124: Failed parse during installPackageLI: Targeting R+ (version 30
  and above) requires the resources.arsc of installed APKs to be stored
  uncompressed and aligned on a 4-byte boundary]

السكربت بيقرا الـcentral directory بنفسه (مش بيثق في zipalign) ويطبع:
  ALIGN_CHECK ok=<bool> arsc_method=<0|8> dataoff=<n> mod4=<0..3> size=<n>

كود الخروج: 0 = متحاذي، 1 = مرفوض، 2 = مفيش resources.arsc.
"""
import os
import struct
import sys

EOCD = b"PK\x05\x06"
CDH = "<IHHHHHHIIIHHHHHII"


def arsc(path):
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        f.seek(max(0, size - 70000))
        tail = f.read()
        i = tail.rfind(EOCD)
        if i < 0:
            return None
        _, _, _, _, _tot, cdsize, cdoff, _ = struct.unpack("<IHHHHIIH", tail[i:i + 22])
        f.seek(cdoff)
        cd = f.read(cdsize)
        p = 0
        while p < len(cd) - 46:
            (sig, _vm, _vn, _flag, meth, _t, _d, _crc, _csz, usz,
             nl, el, cl, _disk, _ia, _ea, off) = struct.unpack(CDH, cd[p:p + 46])
            name = cd[p + 46:p + 46 + nl].decode("utf-8", "replace")
            if name == "resources.arsc":
                f.seek(off)
                lh = f.read(30)
                lnl, lel = struct.unpack("<HH", lh[26:30])
                dataoff = off + 30 + lnl + lel
                return {"method": meth, "off": off, "dataoff": dataoff,
                        "mod4": dataoff % 4, "size": usz}
            p += 46 + nl + el + cl
    return None


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    if not args:
        print("ALIGN_CHECK ok=false why=no_path")
        return 1
    path = args[0]
    if not os.path.exists(path):
        print("ALIGN_CHECK ok=false why=no_file path=%s" % path)
        return 2
    r = arsc(path)
    if r is None:
        print("ALIGN_CHECK ok=false why=no_arsc path=%s" % path)
        return 2
    ok = (r["method"] == 0) and (r["mod4"] == 0)
    print("ALIGN_CHECK ok=%s arsc_method=%d dataoff=%d mod4=%d size=%d"
          % ("true" if ok else "false", r["method"], r["dataoff"], r["mod4"], r["size"]))
    if not ok:
        print("ALIGN_CHECK_REJECT stored=%s aligned4=%s"
              % (r["method"] == 0, r["mod4"] == 0))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
