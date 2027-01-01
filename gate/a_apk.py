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
    # ١-١-٢٧: نافذة ٦٤ كيلو بتفوّت الكتلة لما الـcentral directory أكبر منها (عندنا
    # ١٬٠٨٧٬٩٨٨ بايت) ⇒ «no_v2» كاذبة على ملف موقّع. الصح: EOCD → cd_offset.
    with open(apk_path, "rb") as f:
        f.seek(max(0, size - 70000))
        et = f.read()
        i = et.rfind(b"PK\x05\x06")
        if i >= 0:
            cd_off = struct.unpack("<I", et[i + 16:i + 20])[0]
            if 24 <= cd_off <= size:
                f.seek(cd_off - 24)
                head = f.read(24)
                if head[8:24] == SIG_MAGIC:
                    bsz = struct.unpack("<Q", head[0:8])[0]
                    start = cd_off - 8 - bsz
                    if start >= 0:
                        f.seek(start)
                        blk = f.read(bsz + 8)
                        pos = 8
                        while pos + 12 <= len(blk):
                            plen = struct.unpack("<Q", blk[pos:pos + 8])[0]
                            pid = struct.unpack("<I", blk[pos + 8:pos + 12])[0]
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
    """بديل لما قارئ AXML المحلي يفشل: aapt2 dump badging + xmltree."""
    import glob, shutil, subprocess
    tool = shutil.which("aapt2")
    if not tool:
        cands = []
        for pat in ("/tmp/bt/*/aapt2",
                    os.environ.get("ANDROID_HOME", "") + "/build-tools/*/aapt2",
                    os.environ.get("ANDROID_SDK_ROOT", "") + "/build-tools/*/aapt2"):
            cands += glob.glob(pat)
        if cands:
            tool = sorted(cands)[-1]
    if not tool:
        return None
    try:
        out = subprocess.run([tool, "dump", "badging", apk], capture_output=True, text=True, timeout=180).stdout
        tree = subprocess.run([tool, "dump", "xmltree", "--file", "AndroidManifest.xml", apk],
                              capture_output=True, text=True, timeout=180).stdout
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
    miss, acts, cur = 0, 0, None
    for line in tree.splitlines():
        st = line.strip()
        if st.startswith("E: activity"):
            if cur is not None:
                acts += 1
                if cur["filter"] and not cur["exported"]:
                    miss += 1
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
            miss += 1
    if miss:
        man["_missing_exported"] = miss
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
        # ٢) البحث عن start/end tags مع تتبّع الشجرة (للـexported)
        pos = pos + csize
        out = {}
        stack = []          # [{"tag":..,"attrs":{..},"has_if":bool}]
        missing_exported = 0
        while pos + 8 <= len(data):
            typ, hsize, csize = struct.unpack("<HHI", data[pos:pos + 8])
            if csize < 8:
                break
            if typ == 0x0102:  # START_TAG
                ns_i, name_i, attr_start, attr_size, attr_count = struct.unpack("<IIHHH", data[pos + 8:pos + 22])
                tag = strings[name_i] if name_i < len(strings) else "?"
                attrs = {}
                apos = pos + 8 + attr_start
                for _ in range(attr_count):
                    ns, nm, raw, _sz, _res0, vtype, vdata = struct.unpack("<IIIHBBI", data[apos:apos + 20])
                    apos += 20
                    aname = strings[nm] if nm < len(strings) else "?"
                    if vtype == 0x03:
                        val = strings[vdata] if vdata < len(strings) else ""
                    elif vtype == 0x12:
                        val = bool(vdata)
                    else:
                        val = vdata
                    attrs[aname] = val
                    out["%s:%s" % (tag, aname)] = val
                    out.setdefault(aname, val)
                stack.append({"tag": tag, "attrs": attrs, "has_if": False})
                if tag == "intent-filter" and len(stack) >= 2:
                    stack[-2]["has_if"] = True
            elif typ == 0x0103:  # END_TAG
                if stack:
                    e = stack.pop()
                    if e["tag"] in ("activity", "activity-alias", "service", "receiver") \
                       and e["has_if"] and "exported" not in e["attrs"]:
                        missing_exported += 1
            pos += csize
        out["_missing_exported"] = missing_exported
        return out
    except Exception:
        return None


def _text_manifest(data):
    """احتياطي للاختبار/الأدوات: مانيفست نصي — بيرجّع نفس شكل القاموس."""
    try:
        txt = data.decode("utf-8", "replace")
    except Exception:
        return None
    out = {}
    import re as _re
    m = _re.search(r'package\s*=\s*"([^"]+)"', txt)
    if m:
        out["package"] = m.group(1)
    for attr in ("versionCode", "versionName", "minSdkVersion", "targetSdkVersion"):
        m = _re.search(r'%s\s*=\s*"([^"]+)"' % attr, txt)
        if m:
            out[attr] = m.group(1)
    m = _re.search(r'debuggable\s*=\s*"([^"]+)"', txt)
    if m:
        out["debuggable"] = m.group(1).lower() == "true"
    m = _re.search(r'extractNativeLibs\s*=\s*"([^"]+)"', txt)
    if m:
        out["extractNativeLibs"] = m.group(1).lower() == "true"
    # exported: كل activity فيها intent-filter لازم يكون فيها exported
    bad = 0
    for blk in _re.findall(r"<(?:activity|activity-alias|service|receiver)[^>]*>(.*?)</(?:activity|activity-alias|service|receiver)>", txt, _re.S):
        if "intent-filter" in blk:
            head = txt[txt.find(blk) - 300: txt.find(blk)]
            if "exported" not in head:
                bad += 1
    out["_missing_exported"] = bad
    return out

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

    fails, uncertain, notes = [], [], []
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
        for i in libs:
            off = align_of(apk, i)
            if off is not None and off % 16384 != 0:
                notes.append((i.filename, "page_16k", "مش متحاذي ١٦ كيلوبايت — شرط أندرويد ١٥+ لـtargetSdk 35 (معلومة مش حكم)"))
                break
        if require_abi and abis and require_abi not in abis:
            fails.append(("abi", "missing_abi", "مفيش %s — الموجود: %s" % (require_abi, ",".join(abis))))

        v1 = [i.filename for i in infos if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".DSA", ".EC"))]
        dexes = [i for i in infos if i.filename.startswith("classes") and i.filename.endswith(".dex")]
        dex_bytes = sum(i.file_size for i in dexes)

    if len(dexes) > 1 and man is not None and str(man.get("minSdkVersion", "")).isdigit() and int(man.get("minSdkVersion")) < 21:
        fails.append(("dex", "multidex_below_21", "%d ملفات dex وminSdk<21 — محتاج multidex" % len(dexes)))

    sigs = signing_block(apk)
    if V2_ID not in sigs:
        fails.append(("signature", "no_v2", "مفيش توقيع v2 — أندرويد ١١+ بيرفض"))
    if not v1:
        minsdk = None
        try:
            minsdk = int(str(man.get("minSdkVersion"))) if man and str(man.get("minSdkVersion", "")).isdigit() else None
        except Exception:
            minsdk = None
        if minsdk is not None and minsdk < 24:
            uncertain.append(("signature", "no_v1", "minSdk=%d ومفيش توقيع v1 — أندرويد < ٧ محتاجه" % minsdk))
        else:
            notes.append(("signature", "no_v1", "مفيش v1 — مقبول لو minSdk ≥ 24"))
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
        elif enl is None:
            uncertain.append(("lib", "compressed_so",
                              "%d مكتبة مضغوطة وextractNativeLibs مش مقروء" % len(compressed_libs)))
    if man is None:
        with zipfile.ZipFile(apk) as z:
            if "AndroidManifest.xml" in z.namelist():
                man = _text_manifest(z.read("AndroidManifest.xml"))
    if man is None:
        uncertain.append(("manifest", "unparsed", "المانيفست مش مقروء — شروط minSdk/exported/debuggable مش متحققة"))
    else:
        if man.get("debuggable") in (True, 1):
            fails.append(("manifest", "debuggable", "نسخة إصدار بـdebuggable=true"))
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
        if man.get("_missing_exported"):
            fails.append(("manifest", "exported_missing",
                          "%d عنصر فيه intent-filter بدون android:exported — أندرويد ١٢+ يرفض التركيب" % man["_missing_exported"]))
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
    for i in notes[:5]:
        print("  INFO %s · %s · %s" % i)
    return 1 if fails else (2 if uncertain else 0)

if __name__ == "__main__":
    sys.exit(main())
