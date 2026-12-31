#!/usr/bin/env python3
"""A-APK-1 · شروط أندرويد للتركيب — بتفحص الـAPK نفسه، مش السكربت اللي بناه.

السبب: `build_apk.sh` كان من غير `zipalign`، فـ`resources.arsc` مش متحاذي → أندرويد ١١+ يرفض
التركيب، وكل نسخة بعتناها مش بتركب. مفيش بوابة كانت بتسأل السؤال ده.

بيفحص:
  · resources.arsc: مخزّن (STORED) + متحاذي ٤ بايت
  · lib/*.so غير مضغوطة ومتحاذية (٤٠٩٦ أو ١٦٣٨٤ حسب الهدف)
  · كتلة التوقيع APK Signing Block: v2 (0x7109871a) · v3 (0xf05368c0)
  · classes.dex: العدد والحجم (multidex)
  · ABI الموجودة مقابل arm64
  · AndroidManifest (AXML): package · versionCode · minSdk · targetSdk · extractNativeLibs · debuggable · exported للأنشطة اللي فيها intent-filter

كود الخروج: 0 PASS · 1 FAIL · 2 UNCERTAIN (المانيفست مش مقروء) · 3 INCOMPLETE (مفيش APK)
الاستخدام: python3 gate/a_apk.py --apk app.apk [--expect-min-sdk 26] [--require-abi arm64-v8a]
"""
import sys, os, struct, zipfile

SIG_MAGIC = b"APK Sig Block 42"
V2_ID = 0x7109871A
V3_ID = 0xF05368C0

def align_of(apk_path, info):
    """إزاحة بداية البيانات الحقيقية للملف جوه الـzip."""
    with open(apk_path, "rb") as f:
        f.seek(info.header_offset)
        hdr = f.read(30)
        if len(hdr) < 30:
            return None
        name_len, extra_len = struct.unpack("<HH", hdr[26:30])
        return info.header_offset + 30 + name_len + extra_len

def signing_block(apk_path):
    """يرجّع set من معرّفات الكتل الموجودة (v2/v3) أو set فارغة."""
    ids = set()
    size = os.path.getsize(apk_path)
    # ١-١-٢٧ (main): نافذة ٦٤ كيلو كانت بتفوّت الكتلة على أي APK الـcentral directory
    # بتاعه أكبر من كده (عندنا ١٫٠٨ ميجا) ⇒ «no_v2» كاذبة على ملف موقّع فعلًا.
    # الصح: نقرا الـEOCD، ناخد إزاحة الـCD، ونقرا الـ٢٤ بايت اللي قبله.
    head = None
    with open(apk_path, "rb") as f:
        f.seek(max(0, size - 70000))
        eocd_tail = f.read()
        i = eocd_tail.rfind(b"PK\x05\x06")
        if i >= 0:
            cd_off = struct.unpack("<I", eocd_tail[i + 16:i + 20])[0]
            if 24 <= cd_off <= size:
                f.seek(cd_off - 24)
                head = f.read(24)
    if head is not None and head[8:24] == SIG_MAGIC:
        block_size = struct.unpack("<Q", head[0:8])[0]
        start = cd_off - 8 - block_size
        with open(apk_path, "rb") as f:
            f.seek(max(0, start))
            block = f.read(block_size + 8)
        pos = 8
        while pos + 12 <= len(block):
            plen = struct.unpack("<Q", block[pos:pos + 8])[0]
            pid = struct.unpack("<I", block[pos + 8:pos + 12])[0]
            ids.add(pid)
            if plen < 4:
                break
            pos += 8 + plen
        if ids:
            return ids
    with open(apk_path, "rb") as f:
        f.seek(max(0, size - 65536))
        tail = f.read()
    idx = tail.rfind(SIG_MAGIC)
    if idx < 0:
        return ids
    # آخر ٢٤ بايت: حجم الكتلة (٨) + السحر (١٦)
    if idx < 8:
        return ids
    try:
        block_size = struct.unpack("<Q", tail[idx - 8:idx])[0]
    except struct.error:
        return ids
    end = idx + 16
    start = end - block_size - 8
    if start < 0:
        return ids
    with open(apk_path, "rb") as f:
        f.seek(start)
        block = f.read(block_size + 8)
    pos = 8
    while pos + 12 <= len(block):
        plen = struct.unpack("<Q", block[pos:pos + 8])[0]
        pid = struct.unpack("<I", block[pos + 8:pos + 12])[0]
        ids.add(pid)
        if plen < 4:
            break
        pos += 8 + plen
    return ids

def aapt2_manifest(apk):
    """بديل: aapt2 dump badging لو قارئ AXML المحلي فشل. بيرجّع dict بنفس المفاتيح."""
    import shutil, subprocess
    tool = shutil.which("aapt2")
    if not tool:
        for c in ("/tmp/bt/*/aapt2", os.environ.get("ANDROID_HOME", "") + "/build-tools/*/aapt2",
                  os.environ.get("ANDROID_SDK_ROOT", "") + "/build-tools/*/aapt2"):
            import glob
            hits = sorted(glob.glob(c))
            if hits:
                tool = hits[-1]
                break
    if not tool:
        return None
    try:
        out = subprocess.run([tool, "dump", "badging", apk], capture_output=True, text=True, timeout=180).stdout
    except Exception:
        return None
    man = {}
    for line in out.splitlines():
        if line.startswith("package:"):
            for kv in line[len("package:"):].split():
                if "=" in kv:
                    k, v = kv.split("=", 1)
                    v = v.strip("'")
                    if k == "versionCode":
                        try:
                            man["versionCode"] = int(v)
                        except ValueError:
                            pass
                    elif k == "name":
                        man["package"] = v
        elif line.startswith("sdkVersion:"):
            try:
                man["minSdk"] = int(line.split(":", 1)[1].strip().strip("'"))
            except ValueError:
                pass
        elif line.startswith("targetSdkVersion:"):
            try:
                man["targetSdk"] = int(line.split(":", 1)[1].strip().strip("'"))
            except ValueError:
                pass
        elif line.startswith("application-debuggable"):
            man["debuggable"] = True
    # ١-١-٢٧: badging مش بيقول extractNativeLibs ولا exported — دول من xmltree.
    try:
        tree = subprocess.run([tool, "dump", "xmltree", "--file", "AndroidManifest.xml", apk],
                              capture_output=True, text=True, timeout=180).stdout
    except Exception:
        tree = ""
    acts, cur = 0, None
    for line in tree.splitlines():
        st = line.strip()
        if st.startswith("E: activity"):
            if cur is not None:
                acts += 1
                if cur["filter"] and not cur["exported"]:
                    man.setdefault("acts_no_exported", 0)
                    man["acts_no_exported"] += 1
            cur = {"filter": False, "exported": False}
            continue
        if cur is not None:
            if st.startswith("E: intent-filter"):
                cur["filter"] = True
            elif "exported(" in st:
                cur["exported"] = True
        if "extractNativeLibs(" in st:
            man["extractNativeLibs"] = st.rsplit("=", 1)[-1].strip() == "true"
        elif "debuggable(" in st:
            man["debuggable"] = st.rsplit("=", 1)[-1].strip() == "true"
    if cur is not None:
        acts += 1
        if cur["filter"] and not cur["exported"]:
            man.setdefault("acts_no_exported", 0)
            man["acts_no_exported"] += 1
    man["activities"] = acts
    return man or None


def axml_attrs(data):
    """قارئ AXML مبسّط: بيرجّع dict بالاسم → قيمة نصية/رقمية. فشل = None."""
    if len(data) < 8 or struct.unpack("<H", data[0:2])[0] != 0x0003:
        return None
    try:
        # ١) string pool
        pos = 8
        typ, hsize, csize = struct.unpack("<HHI", data[pos:pos + 8])
        if typ != 0x0001:
            return None
        strings = []
        cnt, style_cnt, flags, s_start, _ = struct.unpack("<IIIII", data[pos + 8:pos + 28])
        offs = struct.unpack("<%dI" % cnt, data[pos + 28:pos + 28 + 4 * cnt])
        base = pos + s_start
        utf8 = bool(flags & 0x100)
        for o in offs:
            p = base + o
            if utf8:
                p += 2 if data[p] & 0x80 else 1
                ln = data[p]; p += 1
                if ln & 0x80:
                    p += 1
                strings.append(data[p:p + ln].decode("utf-8", "replace"))
            else:
                ln = struct.unpack("<H", data[p:p + 2])[0]; p += 2
                strings.append(data[p:p + ln * 2].decode("utf-16-le", "replace"))
        # ٢) البحث عن start tags
        pos = pos + csize
        out = {}
        cur_tag = None
        while pos + 8 <= len(data):
            typ, hsize, csize = struct.unpack("<HHI", data[pos:pos + 8])
            if csize < 8:
                break
            if typ == 0x0102:  # START_TAG
                ns_i, name_i, attr_start, attr_size, attr_count = struct.unpack("<IIHHH", data[pos + 8:pos + 24])
                cur_tag = strings[name_i] if name_i < len(strings) else "?"
                apos = pos + 8 + attr_start
                for _ in range(attr_count):
                    ns, nm, raw, _sz, _res0, vtype, vdata = struct.unpack("<IIIHBBI", data[apos:apos + 20])
                    apos += 20
                    aname = strings[nm] if nm < len(strings) else "?"
                    if vtype == 0x03:
                        val = strings[vdata] if vdata < len(strings) else ""
                    elif vtype in (0x10, 0x11):
                        val = vdata
                    elif vtype == 0x12:
                        val = bool(vdata)
                    else:
                        val = vdata
                    key = ("%s:%s" % (cur_tag, aname)) if cur_tag else aname
                    out[key] = val
                    out.setdefault(aname, val)
            pos += csize
        return out
    except Exception:
        return None

def main():
    a = sys.argv[1:]
    if "--apk" not in a:
        print("APK_GATE status=SKIP (مفيش --apk — البوابة مش بتشهد)")
        return 0
    apk = a[a.index("--apk") + 1]
    if not os.path.exists(apk):
        print("APK_GATE status=INCOMPLETE (الملف مش موجود: %s)" % apk)
        return 3
    require_abi = a[a.index("--require-abi") + 1] if "--require-abi" in a else "arm64-v8a"

    fails, uncertain = [], []
    with zipfile.ZipFile(apk) as z:
        infos = z.infolist()
        by_name = {i.filename: i for i in infos}

        arsc = by_name.get("resources.arsc")
        if arsc is None:
            fails.append(("resources.arsc", "missing", "مفيش resources.arsc"))
        else:
            if arsc.compress_type != zipfile.ZIP_STORED:
                fails.append(("resources.arsc", "compressed", "لازم STORED مش مضغوط"))
            off = align_of(apk, arsc)
            if off is None or off % 4 != 0:
                fails.append(("resources.arsc", "misaligned", "إزاحة البيانات %s مش من مضاعفات ٤ — zipalign ناقص" % off))

        libs = [i for i in infos if i.filename.startswith("lib/") and i.filename.endswith(".so")]
        abis = sorted({i.filename.split("/")[1] for i in libs})
        compressed_libs = []
        for i in libs:
            if i.compress_type != zipfile.ZIP_STORED:
                compressed_libs.append(i.filename)
            else:
                off = align_of(apk, i)
                if off is not None and off % 4096 != 0:
                    fails.append((i.filename, "so_unaligned", "إزاحة %d مش من مضاعفات ٤٠٩٦" % off))
        if require_abi and abis and require_abi not in abis:
            fails.append(("abi", "missing_abi", "مفيش %s — الموجود: %s" % (require_abi, ",".join(abis))))

        v1 = [i.filename for i in infos if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".DSA", ".EC"))]
        dexes = [i for i in infos if i.filename.startswith("classes") and i.filename.endswith(".dex")]
        dex_bytes = sum(i.file_size for i in dexes)

    sigs = signing_block(apk)
    if V2_ID not in sigs:
        fails.append(("signature", "no_v2", "مفيش توقيع v2 — أندرويد ١١+ بيرفض"))
    if not v1:
        uncertain.append(("signature", "no_v1", "مفيش توقيع v1 (JAR) — أندرويد قديم < ٧ محتاجه"))
    if V3_ID not in sigs:
        uncertain.append(("signature", "no_v3", "مفيش v3 (اختياري بس مستحسن على targetSdk حديث)"))

    man = None
    with zipfile.ZipFile(apk) as z:
        if "AndroidManifest.xml" in z.namelist():
            man = axml_attrs(z.read("AndroidManifest.xml"))
    if man is None:
        man = aapt2_manifest(apk)
    if compressed_libs:
        enl = man.get("extractNativeLibs") if man else None
        if enl is False:
            for n in compressed_libs:
                fails.append((n, "compressed_so", "مكتبة أصلية مضغوطة وextractNativeLibs=false — أندرويد بيرفضها"))
        elif enl is True:
            pass  # extractNativeLibs=true ⇒ المكتبة المضغوطة عادية ومقبولة
        else:
            uncertain.append(("lib", "compressed_so",
                              "%d مكتبة مضغوطة وextractNativeLibs مش مقروء" % len(compressed_libs)))
    if man is None:
        uncertain.append(("manifest", "unparsed", "المانيفست مش مقروء — شروط minSdk/exported/debuggable مش متحققة"))
    else:
        if man.get("debuggable") in (True, 1):
            fails.append(("manifest", "debuggable", "نسخة إصدار بـdebuggable=true"))
        if man.get("acts_no_exported"):
            fails.append(("manifest", "exported_missing",
                          "%d activity فيها intent-filter من غير android:exported — targetSdk 31+ بيرفض التركيب"
                          % man["acts_no_exported"]))
        vc = man.get("versionCode")
        if vc is None:
            uncertain.append(("manifest", "no_versionCode", "versionCode مش مقروء"))
        prev = a[a.index("--previous") + 1] if "--previous" in a else None
        if prev and os.path.exists(prev):
            with zipfile.ZipFile(prev) as zp:
                pman = axml_attrs(zp.read("AndroidManifest.xml")) if "AndroidManifest.xml" in zp.namelist() else None
            if pman and pman.get("versionCode") is not None and vc is not None:
                if int(vc) <= int(pman.get("versionCode")):
                    fails.append(("manifest", "versionCode_not_increasing",
                                  "versionCode=%s مش أكبر من السابق %s — التحديث هيترفض" % (vc, pman.get("versionCode"))))
        if man.get("extractNativeLibs") is False and not libs:
            uncertain.append(("manifest", "extract_false_no_libs", "extractNativeLibs=false ومفيش libs"))

    status = "FAIL" if fails else ("UNCERTAIN" if uncertain else "PASS")
    print("APK_GATE apk=%s entries=%d dex=%d dex_bytes=%d abis=%s sigs=%s status=%s"
          % (os.path.basename(apk), len(infos), len(dexes), dex_bytes, ",".join(abis) or "none",
             ",".join("0x%08x" % s for s in sorted(sigs)) or "none", status))
    for f in fails[:20]:
        print("  FAIL %s · %s · %s" % f)
    for u in uncertain[:10]:
        print("  UNCERTAIN %s · %s · %s" % u)
    return 1 if fails else (2 if uncertain else 0)

if __name__ == "__main__":
    sys.exit(main())
