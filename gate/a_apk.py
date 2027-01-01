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
    """يرجّع set من معرّفات كتل التوقيع الموجودة (v2/v3) — بتقرا إزاحة الـcentral directory من EOCD."""
    ids = set()
    size = os.path.getsize(apk_path)
    with open(apk_path, "rb") as f:
        f.seek(max(0, size - 65557))
        tail = f.read()
        eocd = tail.rfind(b"PK\x05\x06")
        if eocd < 0 or eocd + 22 > len(tail):
            return ids
        cd_size, cd_off = struct.unpack("<II", tail[eocd + 12:eocd + 20])
        # الكتلة بتقعد قبل الـcentral directory مباشرة
        if cd_off < 32:
            return ids
        f.seek(cd_off - 24)
        head = f.read(24)
    if len(head) < 24 or head[-16:] != SIG_MAGIC:
        return ids
    block_size = struct.unpack("<Q", head[0:8])[0]
    start_off = cd_off - block_size - 8
    if start_off < 0:
        return ids
    with open(apk_path, "rb") as f:
        f.seek(start_off)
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

def axml_attrs(data):
    """قارئ AXML: بيرجّع dict بالسمات + عدّاد exported الناقص. فشل = None."""
    if len(data) < 8 or struct.unpack("<H", data[0:2])[0] != 0x0003:
        return None
    try:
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
        pos = pos + csize
        out = {}
        stack = []
        missing_exported = 0
        while pos + 8 <= len(data):
            typ, hsize, csize = struct.unpack("<HHI", data[pos:pos + 8])
            if csize < 8:
                break
            if typ == 0x0102:
                ns_i, name_i, attr_start, attr_size, attr_count = struct.unpack("<IIHHH", data[pos + hsize:pos + hsize + 14])
                tag = strings[name_i] if name_i < len(strings) else "?"
                attrs = {}
                apos = pos + hsize + attr_start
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
            elif typ == 0x0103:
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

def _int(v):
    """المانيفست النصي بيرجّع نصوص — نحوّل بأمان."""
    try:
        return int(str(v))
    except (TypeError, ValueError):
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

    fails, uncertain, notes = [], [], []
    with zipfile.ZipFile(apk) as z:
        infos = z.infolist()
        by_name = {i.filename: i for i in infos}
        deep_bad = z.testzip() if "--deep" in a else None   # داخل الـwith: الملف مقفول بره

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
        # ملاحظة: الحكم على المكتبات بيتأجل لبعد قراءة المانيفست — لأن extractNativeLibs=true
        # بيخلي النظام يفك الضغط وقت التثبيت، والمضغوط/غير المتحاذي يبقى قانوني (مش عيب تركيب).
        lib_findings = []
        for i in libs:
            if i.compress_type != zipfile.ZIP_STORED:
                lib_findings.append((i.filename, "compressed_so", "مكتبة أصلية مضغوطة"))
            else:
                off = align_of(apk, i)
                if off is not None and off % 4096 != 0:
                    lib_findings.append((i.filename, "so_unaligned", "إزاحة %d مش من مضاعفات ٤٠٩٦" % off))
        lib_16k = [(i.filename, "page_16k", "إزاحة %d مش متحاذية ١٦ كيلوبايت" % (align_of(apk, i) or 0))
                   for i in libs if (align_of(apk, i) or 0) % 16384 != 0][:1]

        # مداخل مكررة: نفس الاسم مرتين في الـzip — المُثبِّت بيرفض أو بيقرا نسخة عشوائية
        seen, dups = set(), []
        for i in infos:
            if i.filename in seen:
                dups.append(i.filename)
            seen.add(i.filename)
        if dups:
            fails.append(("zip", "duplicate_entries", "%d مدخل مكرر: %s" % (len(dups), ",".join(dups[:5]))))
        if require_abi and abis and require_abi not in abis:
            fails.append(("abi", "missing_abi", "مفيش %s — الموجود: %s" % (require_abi, ",".join(abis))))

        v1 = [i.filename for i in infos if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".DSA", ".EC"))]
        dexes = [i for i in infos if i.filename.startswith("classes") and i.filename.endswith(".dex")]
        dex_bytes = sum(i.file_size for i in dexes)

    sigs = signing_block(apk)
    if V2_ID not in sigs:
        fails.append(("signature", "no_v2", "مفيش توقيع v2 — أندرويد ١١+ بيرفض"))
    if V3_ID not in sigs:
        uncertain.append(("signature", "no_v3", "مفيش v3 (اختياري بس مستحسن على targetSdk حديث)"))

    man = None
    with zipfile.ZipFile(apk) as z:
        if "AndroidManifest.xml" in z.namelist():
            man = axml_attrs(z.read("AndroidManifest.xml"))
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
        if len(dexes) > 1 and str(man.get("minSdkVersion", "")).isdigit() and int(man.get("minSdkVersion")) < 21:
            fails.append(("dex", "multidex_below_21", "%d ملفات dex وminSdk<21 — محتاج multidex" % len(dexes)))
        if man.get("_missing_exported"):
            fails.append(("manifest", "exported_missing",
                          "%d عنصر فيه intent-filter بدون android:exported — أندرويد ١٢+ يرفض التركيب" % man["_missing_exported"]))
        if man.get("testOnly") in (True, 1):
            fails.append(("manifest", "test_only", "testOnly=true — adb install بيرفضه بدون -t"))
        if man.get("extractNativeLibs") is False and not libs:
            uncertain.append(("manifest", "extract_false_no_libs", "extractNativeLibs=false ومفيش libs"))

        # minSdk مقابل جهاز معروف: minSdk أعلى من إصدار الجهاز = INSTALL_FAILED_OLDER_SDK
        if "--device-api" in a:
            try:
                api = int(a[a.index("--device-api") + 1])
                ms = _int(man.get("minSdkVersion"))
                if ms is not None and ms > api:
                    fails.append(("manifest", "min_sdk_above_device", "minSdk=%d والجهاز API %d" % (ms, api)))
            except (ValueError, IndexError):
                uncertain.append(("args", "bad_device_api", "--device-api مش رقم"))

        # versionCode متوقع (من التاج/اسم النسخة): يمسك النسخة القديمة اللي بتتبعت بالغلط
        if "--expect-version-code" in a:
            try:
                exp = int(a[a.index("--expect-version-code") + 1])
                if vc is not None and int(vc) != exp:
                    fails.append(("manifest", "versionCode_mismatch", "versionCode=%s والمتوقع %d — الملف مش النسخة اللي مسمّاة" % (vc, exp)))
            except (ValueError, IndexError):
                uncertain.append(("args", "bad_expect_vc", "--expect-version-code مش رقم"))

    # === v1: إلزامي لأندرويد < ٧ (API < 24) — الحكم بعد قراءة المانيفست ===
    if not v1:
        ms = _int(man.get("minSdkVersion")) if man else None
        if ms is not None and ms < 24:
            fails.append(("signature", "no_v1", "minSdk=%d ومفيش توقيع v1 — أندرويد < ٧ بيرفض التركيب" % ms))
        elif ms is not None:
            notes.append(("signature", "no_v1", "مفيش v1 — مقبول: minSdk=%d ≥ 24" % ms))
        else:
            uncertain.append(("signature", "no_v1", "مفيش v1 وminSdk مش معروف — مش حكم"))

    # === الحكم على المكتبات الأصلية، مربوط بـextractNativeLibs ===
    ext = man.get("extractNativeLibs") if man else None
    for (fn, code, msg) in lib_findings:
        if ext is False:
            fails.append((fn, code, msg + " — وextractNativeLibs=false بيرفضها"))
        elif ext is True:
            notes.append((fn, code, msg + " — قانوني: extractNativeLibs=true والنظام بيفك الضغط وقت التثبيت (بدء أبطأ)"))
        else:
            # المانيفست مش مقروء أو الحقل غايب: مش عارف — والحكم هنا مش جائز
            uncertain.append((fn, code, msg + " — وextractNativeLibs مش معروف، فمش حكم"))
    # شرط ١٦ كيلوبايت: بيفرق مع targetSdk 35+ (أندرويد ١٥+ ومتجر Play)
    ts = _int(man.get("targetSdkVersion")) if man else None
    if lib_16k:
        if isinstance(ts, int) and ts >= 35:
            fails.append((lib_16k[0][0], "page_16k", "targetSdk=%d ومكتبة مش متحاذية ١٦ كيلوبايت — أندرويد ١٥+ بيقفل التطبيق" % ts))
        else:
            notes.append((lib_16k[0][0], "page_16k", "مش متحاذي ١٦ كيلوبايت — مطلوب لما targetSdk يبقى ٣٥+ (دلوقتي %s)" % ts))

    # ٦٤ بت: Play بيرفض APK فيه armeabi-v7a من غير arm64
    if "armeabi-v7a" in abis and "arm64-v8a" not in abis:
        notes.append(("abi", "no_64bit", "فيه armeabi-v7a من غير arm64-v8a — Play بيرفض، التركيب الجانبي بيمشي"))

    # سلامة الـzip (--deep): مدخل تالف = INSTALL_FAILED_INVALID_APK
    if deep_bad:
        fails.append((deep_bad, "crc_bad", "مدخل تالف (CRC) — التركيب هيفشل"))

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
