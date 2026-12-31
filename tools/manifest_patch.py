#!/usr/bin/env python3
"""manifest_patch.py — قراءة/تغيير android:launchMode جوه AndroidManifest.xml الثنائي في APK.

٣١-١٢ (main): رن الجهاز على vc303-c3ecd436-arm64 وقع بـ
  Fatal signal 6 (SIGABRT) 'FORTIFY: pthread_mutex_lock called on a destroyed mutex'
بعد إطلاق تاني (MAIN/LAUNCHER) بـ٠٫١٥ ثانية على نفس العملية. والمانيفست جوه الـAPK فيه
android:launchMode=4 (singleInstancePerTask) — يعني كل إطلاق بيعمل Activity جديدة
ونسخة Godot تانية جوه نفس العملية. الحل: launchMode=2 (singleTask).

التعديل في مكانه: قيمة launchMode عدد صحيح ٣٢ بت، فحجم الملف ما بيتغيّرش.

الاستخدام:
  python3 tools/manifest_patch.py --apk X.apk --read
  python3 tools/manifest_patch.py --apk X.apk --set 2
rc=0 نجاح، rc=3 رفض، rc=4 مفيش تغيير مطلوب.
"""
import argparse
import os
import shutil
import struct
import sys
import tempfile
import zipfile

ATTR_LAUNCH_MODE = 0x0101001D
CHUNK_STRING_POOL = 0x0001
CHUNK_RESOURCE_MAP = 0x0180
CHUNK_START_ELEMENT = 0x0102
TYPE_INT_DEC = 0x10
TYPE_INT_HEX = 0x11

LAUNCH_NAMES = {0: "standard", 1: "singleTop", 2: "singleTask", 3: "singleInstance", 4: "singleInstancePerTask"}


def find_launch_mode(buf):
    """يرجّع list من (offset_of_data, value) لكل launchMode في المانيفست."""
    if len(buf) < 8 or struct.unpack_from("<H", buf, 0)[0] != 0x0003:
        raise ValueError("not_axml")
    total = struct.unpack_from("<I", buf, 4)[0]
    pos = struct.unpack_from("<H", buf, 2)[0]
    resmap = []
    hits = []
    while pos + 8 <= min(total, len(buf)):
        ctype, hsize, csize = struct.unpack_from("<HHI", buf, pos)
        if csize < 8:
            break
        if ctype == CHUNK_RESOURCE_MAP:
            n = (csize - hsize) // 4
            resmap = list(struct.unpack_from("<%dI" % n, buf, pos + hsize))
        elif ctype == CHUNK_START_ELEMENT:
            body = pos + hsize
            # lineNumber, comment, ns, name, attributeStart(u16), attributeSize(u16),
            # attributeCount(u16), idIndex, classIndex, styleIndex
            attr_start, attr_size, attr_count = struct.unpack_from("<HHH", buf, body + 8)
            base = body + attr_start
            for i in range(attr_count):
                a = base + i * attr_size
                if a + 20 > len(buf):
                    break
                ns_i, name_i, raw_i = struct.unpack_from("<III", buf, a)
                t_size, t_res0, t_type, t_data = struct.unpack_from("<HBBI", buf, a + 12)
                rid = resmap[name_i] if name_i < len(resmap) else 0
                if rid == ATTR_LAUNCH_MODE and t_type in (TYPE_INT_DEC, TYPE_INT_HEX):
                    hits.append((a + 16, t_data))
        pos += csize
    return hits


def rewrite_apk(apk, new_manifest):
    tmp = tempfile.mkdtemp(prefix="mpatch-")
    try:
        out = os.path.join(tmp, "out.apk")
        zin = zipfile.ZipFile(apk)
        zout = zipfile.ZipFile(out, "w")
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename == "AndroidManifest.xml":
                data = new_manifest
            zi = zipfile.ZipInfo(item.filename, date_time=item.date_time)
            zi.compress_type = item.compress_type
            zi.external_attr = item.external_attr
            zi.internal_attr = item.internal_attr
            zi.create_system = item.create_system
            zout.writestr(zi, data)
        zout.close()
        zin.close()
        shutil.move(out, apk)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--apk", required=True)
    ap.add_argument("--read", action="store_true")
    ap.add_argument("--set", type=int, default=None)
    a = ap.parse_args()

    if not os.path.isfile(a.apk):
        print("MANIFEST ok=false why=no_apk")
        return 3
    with zipfile.ZipFile(a.apk) as z:
        try:
            buf = z.read("AndroidManifest.xml")
        except KeyError:
            print("MANIFEST ok=false why=no_manifest")
            return 3

    hits = find_launch_mode(buf)
    cur = [v for _, v in hits]
    print("MANIFEST launchMode=" + (",".join(str(v) for v in cur) if cur else "absent")
          + " names=" + (",".join(LAUNCH_NAMES.get(v, "?") for v in cur) if cur else "-"))
    if a.set is None:
        return 0
    if not hits:
        print("MANIFEST ok=false why=launch_mode_absent")
        return 3
    if all(v == a.set for _, v in hits):
        print(f"MANIFEST ok=true changed=0 launchMode={a.set} ({LAUNCH_NAMES.get(a.set,'?')})")
        return 4

    b = bytearray(buf)
    for off, _ in hits:
        struct.pack_into("<I", b, off, a.set)
    rewrite_apk(a.apk, bytes(b))
    # تأكيد من الملف اللي اتكتب
    with zipfile.ZipFile(a.apk) as z:
        after = [v for _, v in find_launch_mode(z.read("AndroidManifest.xml"))]
    if after and all(v == a.set for v in after):
        print(f"MANIFEST ok=true changed={len(after)} launchMode={a.set} ({LAUNCH_NAMES.get(a.set,'?')})")
        return 0
    print(f"MANIFEST ok=false why=verify_failed after={after}")
    return 3


if __name__ == "__main__":
    sys.exit(main())
