#!/usr/bin/env python3
"""selftest.py · اختبار ذاتي للبوابات — يبني مشاريع وهمية ويتأكد إن كل بوابة بتحكم صح.

كل حالة: (اسم, بوابة, مجلد وهمي, الوسائط, الحالة المتوقعة).
لو بوابة رجعت FAIL على مشروع سليم أو PASS على مشروع فيه عيب → الحالة تفشل.
التشغيل: python3 gate/selftest.py
كود الخروج: 0 كل التوقعات صح · 1 فيه بوابة بتحكم غلط
"""
import os, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
TMP = tempfile.mkdtemp(prefix="gateselftest-")

def w(path, text, mode="w"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, mode) as f:
        f.write(text)

def godot(root, texture_mode=2, hq=False, mip=False, used3d=False, apk_mb=0, only_icon=False):
    w(os.path.join(root, "project.godot"), '[application]\nconfig/name="t"\nconfig/icon="res://icon.png"\n')
    pairs = (("icon", ""),) if only_icon else (("icon", ""), ("bark", "textures/"))
    for name, sub in pairs:
        w(os.path.join(root, sub + name + ".png.import"),
          '[params]\ncompress/mode=%d\ncompress/high_quality=%s\nmipmaps/generate=%s\ndetect_3d/compress_to=1\n'
          % (texture_mode, str(hq).lower(), str(mip).lower()))
    if used3d:
        w(os.path.join(root, "main.tscn"),
          '[gd_scene load_steps=2 format=3]\n[ext_resource type="Texture2D" uid="u" path="res://textures/bark.png" id="1"]\n'
          '[sub_resource type="StandardMaterial3D" id="m"]\nalbedo_texture = ExtResource("1")\n')
    if apk_mb:
        p = os.path.join(root, "app.apk")
        with open(p, "wb") as f:
            f.write(b"\0" * (apk_mb * 1024 * 1024))
        return p
    return None

def unity(root, emulate=True, agp="7.4.2", compile_sdk=35, purchasing="5.3.1", eos_define=False, eos_config=False):
    w(os.path.join(root, "ProjectSettings", "ProjectSettings.asset"),
      "PlayerSettings:\n  scriptingDefineSymbols:\n    Android: %s\n" % ("EOS_DISABLE" if eos_define else "NONE"))
    w(os.path.join(root, "ProjectSettings", "ProjectVersion.txt"), "m_EditorVersion: 2022.3.62f3\n")
    w(os.path.join(root, "Packages", "manifest.json"), '{"dependencies":{"com.unity.purchasing":"%s"}}' % purchasing)
    w(os.path.join(root, "ProjectSettings", "QualitySettings.asset"),
      "QualitySettings:\n  m_QualitySettings:\n  - serializedVersion: 2\n    name: Mobile\n    shadowDistance: 45\n    shadowCascades: 1\n    msaaSampleCount: 2\n    vSyncCount: 0\n")
    w(os.path.join(root, "Assets", "Plugins", "Android", "baseProjectTemplate.gradle"),
      "buildscript { dependencies { classpath 'com.android.tools.build:gradle:%s' } }\n" % agp)
    w(os.path.join(root, "Assets", "Plugins", "Android", "gradleTemplate.properties"),
      "android.compileSdkVersion=%d\n" % compile_sdk)
    w(os.path.join(root, "Assets", "Scenes", "Main.unity"),
      "Canvas:\nGraphicRaycaster:\nEventSystem:\nm_OnClick:\n")
    w(os.path.join(root, "Assets", "Scripts", "A.cs"), "public class A { void F(){ var x = new System.Random(); } }\n")
    if eos_config:
        w(os.path.join(root, "Assets", "EOS", "eos.asset"),
          "EOSConfig:\n  ProductName: x\n  ProductId: 1\n  SandboxId: 2\n  ClientId: 3\n  ClientSecret: 4\n  DeploymentId: 5\n")


# ---------- بانى APK مصغّر للاختبار (تحكم كامل في المحاذاة والتوقيع) ----------
import struct as _st, zlib as _zl, binascii as _bx

def _local(name, data, method, extra_len):
    n = name.encode()
    comp = data if method == 0 else _zl.compress(data)[2:-4]
    crc = _bx.crc32(data) & 0xffffffff
    hdr = _st.pack("<IHHHHHIIIHH", 0x04034b50, 20, 0, method, 0, 0x21, crc,
                   len(comp), len(data), len(n), extra_len)
    return hdr + n + (b"\0" * extra_len) + comp

def make_apk(path, aligned=True, sign=True, arsc_stored=True, manifest=None, so_compressed=False):
    entries = [
        ("resources.arsc", b"A" * 64, 0 if arsc_stored else 8, 4),
        ("classes.dex", b"D" * 256, 8, 1),
        ("lib/arm64-v8a/libx.so", b"S" * 128, 8 if so_compressed else 0, 4096),
    ]
    if manifest is not None:
        entries.append(("AndroidManifest.xml", manifest if isinstance(manifest, bytes) else manifest.encode(), 0, 4))
    locals_blob = b""
    central = []
    for name, data, method, align in entries:
        n = name.encode()
        base = len(locals_blob) + 30 + len(n)
        pad = 0
        if aligned:
            need = (align - (base % align)) % align
            pad = need if need >= 4 else need + align
        lho = len(locals_blob)
        locals_blob += _local(name, data, method, pad)
        central.append((name, data, method, lho))
    cd = b""
    for name, data, method, lho in central:
        n = name.encode()
        comp = data if method == 0 else _zl.compress(data)[2:-4]
        crc = _bx.crc32(data) & 0xffffffff
        cd += _st.pack("<IHHHHHHIIIHHHHHII", 0x02014b50, 20, 20, 0, method, 0, 0x21, crc,
                       len(comp), len(data), len(n), 0, 0, 0, 0, 0, lho) + n
    block = b""
    if sign:
        pairs = b""
        for bid in (0x7109871A, 0xF05368C0):
            val = b"\0" * 8
            pairs += _st.pack("<Q", 4 + len(val)) + _st.pack("<I", bid) + val
        total = len(pairs) + 8 + 16
        block = _st.pack("<Q", total) + pairs + _st.pack("<Q", total) + b"APK Sig Block 42"
    cd_start = len(locals_blob) + len(block)
    eocd = _st.pack("<IHHHHIIH", 0x06054b50, 0, 0, len(central), len(central), len(cd), cd_start, 0)
    with open(path, "wb") as f:
        f.write(locals_blob + block + cd + eocd)
    return path


# ---------- بانى AXML بسيط (مانيفست ثنائي حقيقي للاختبار) ----------
def make_axml(tree):
    """tree = [(tag, [(attr, value), ...], [children...]), ...] — متداخل حقيقي."""
    strings, idx = [], {}
    def sid(x):
        if x not in idx:
            idx[x] = len(strings); strings.append(x)
        return idx[x]
    sid("android"); sid("")
    def walk(nodes):
        for tag, attrs, kids in nodes:
            sid(tag)
            for a, v in attrs:
                sid(a); sid(str(v))
            walk(kids)
    walk(tree)
    def enc16(x):
        raw = x.encode("utf-16-le")
        return _st.pack("<H", len(x)) + raw + b"\0\0"
    data = b"".join(enc16(x) for x in strings)
    offs, cur = [], 0
    for x in strings:
        offs.append(cur); cur += len(enc16(x))
    pool_hdr = 28 + 4 * len(strings)
    pool = _st.pack("<HHI", 0x0001, 28, pool_hdr + len(data))
    pool += _st.pack("<IIIII", len(strings), 0, 0, pool_hdr, 0)
    pool += b"".join(_st.pack("<I", o) for o in offs) + data
    body = b""
    def emit(nodes):
        nonlocal body
        for tag, attrs, kids in nodes:
            attrblob = b""
            for a, v in attrs:
                if isinstance(v, bool):
                    attrblob += _st.pack("<IIIHBBI", 0xFFFFFFFF, sid(a), 0xFFFFFFFF, 8, 0, 0x12, 1 if v else 0)
                elif isinstance(v, int):
                    attrblob += _st.pack("<IIIHBBI", 0xFFFFFFFF, sid(a), 0xFFFFFFFF, 8, 0, 0x10, v)
                else:
                    attrblob += _st.pack("<IIIHBBI", 0xFFFFFFFF, sid(a), sid(str(v)), 8, 0, 0x03, sid(str(v)))
            ext = _st.pack("<IIHHHHHH", 0xFFFFFFFF, sid(tag), 20, 20, len(attrs), 0, 0, 0)
            chunk = ext + attrblob
            body += _st.pack("<HHI", 0x0102, 16, 16 + len(chunk)) + _st.pack("<II", 0, 0) + chunk
            emit(kids)
            end = _st.pack("<II", 0xFFFFFFFF, sid(tag))
            body += _st.pack("<HHI", 0x0103, 16, 16 + len(end)) + _st.pack("<II", 0, 0) + end
    emit(tree)
    total = 8 + len(pool) + len(body)
    return _st.pack("<HHI", 0x0003, 8, total) + pool + body

CASES = []
def case(name, gate, args, expect, code=None):
    """code: كود الشرط اللي لازم يظهر في المخرجات — بيثبت إن البوابة فشلت على العيب الصح مش على أي عيب."""
    CASES.append((name, gate, args, expect, code))

def build():
    # Godot
    r = os.path.join(TMP, "g_clean"); apk = godot(r, texture_mode=2, hq=True, mip=True, used3d=True, apk_mb=10)
    case("godot سليم (تكستشر 3D بـASTC+ميپمابس، APK ١٠م)", "g_tex_import.py", ["--root", r], "PASS")
    case("godot سليم — الحجم", "g_size.py", ["--root", r, "--apk", apk], "PASS")
    r = os.path.join(TMP, "g_dirty"); godot(r, texture_mode=2, hq=False, mip=False, used3d=True)
    case("godot تكستشر 3D بـETC2 بدون ميپمابس", "g_tex_import.py", ["--root", r], "FAIL")
    r = os.path.join(TMP, "g_icon"); godot(r, texture_mode=2, hq=False, mip=False, used3d=False, only_icon=True)
    case("أيقونة بس (مش 3D) — ممنوع تفشل", "g_tex_import.py", ["--root", r], "PASS")
    r = os.path.join(TMP, "g_size_nofile"); godot(r)
    case("بدون apk — لازم SKIP مش FAIL", "g_size.py", ["--root", r], "SKIP")
    r = os.path.join(TMP, "g_big"); big = godot(r, apk_mb=300)
    case("APK ٣٠٠ ميجا بسقف صريح ٢٥٠", "g_size.py", ["--root", r, "--apk", big, "--max-apk-mb", "250"], "FAIL")
    case("APK ٣٠٠ ميجا بدون سقف صريح — ملاحظة مش فشل (حد جوجل بلاي ٥٠٠)", "g_size.py", ["--root", r, "--apk", big], "PASS")
    # Unity
    r = os.path.join(TMP, "u_clean"); unity(r)
    case("unity سليم", "u_input.py", ["--root", r], "PASS")
    case("unity سليم — الجودة", "u_quality.py", ["--root", r], "PASS")
    case("unity سليم — الكومبايل", "u_compile.py", ["--root", r], "PASS")
    case("unity سليم — Gradle (purchasing 5.3.1)", "u_gradle.py", ["--root", r], "PASS")
    case("unity بدون EOS — لازم SKIP", "u_eos.py", ["--root", r], "SKIP")
    r = os.path.join(TMP, "u_gradle_bad"); unity(r, purchasing="5.6.2")
    case("unity purchasing 5.6.2 بدون pin", "u_gradle.py", ["--root", r], "FAIL")
    r = os.path.join(TMP, "u_eos_off"); unity(r, eos_define=True, eos_config=True)
    case("unity EOS مقفول بالـdefine", "u_eos.py", ["--root", r], "PASS")
    r = os.path.join(TMP, "u_eos_bad"); unity(r, eos_define=False, eos_config=True)
    case("unity EOS مفتوح والإعداد كامل", "u_eos.py", ["--root", r], "UNCERTAIN")
    r = os.path.join(TMP, "u_dup"); unity(r)
    w(os.path.join(r, "Assets", "Scripts", "B.cs"), "namespace N { public class Dup {} }\n")
    w(os.path.join(r, "Assets", "Scripts", "C.cs"), "namespace N { public class Dup {} }\n")
    case("unity نوع مكرر حقيقي (CS0101)", "u_compile.py", ["--root", r], "FAIL")
    # أمان
    r = os.path.join(TMP, "s_clean"); w(os.path.join(r, "a.js"), "const a = 1;\n")
    case("أسرار — مجلد نضيف", "sec_secrets.py", ["--root", r], "PASS")
    r = os.path.join(TMP, "s_key")
    fake = "AIza" + "SyD-" + "1234567890abcdefghijklmnopqrstu"
    w(os.path.join(r, "a.js"), 'const k="%s";\n' % fake)
    case("أسرار — مفتاح Google حقيقي", "sec_secrets.py", ["--root", r], "FAIL")
    case("أسرار — البوابة ما تلقطش نفسها", "sec_secrets.py", ["--root", HERE], "PASS")
    # APK
    _man_noext = make_axml([("manifest", [("versionCode", 304)],
                             [("uses-sdk", [("minSdkVersion", 26), ("targetSdkVersion", 34)], []),
                              ("application", [("extractNativeLibs", False)], [])])])
    apk_bad = make_apk(os.path.join(TMP, "bad.apk"), aligned=False, manifest=_man_noext)
    case("APK مش متحاذي + extractNativeLibs=false", "a_apk.py", ["--apk", apk_bad], "FAIL", "so_unaligned")
    apk_unk = make_apk(os.path.join(TMP, "unk.apk"), aligned=False)
    case("APK مش متحاذي والمانيفست مش مقروء → UNCERTAIN مش PASS", "a_apk.py", ["--apk", apk_unk], "UNCERTAIN", "so_unaligned")
    apk_nosig = make_apk(os.path.join(TMP, "nosig.apk"), aligned=True, sign=False)
    case("APK متحاذي بدون توقيع v2", "a_apk.py", ["--apk", apk_nosig], "FAIL")
    apk_ok = make_apk(os.path.join(TMP, "ok.apk"), aligned=True, sign=True)
    man_bad = '<manifest package="x"><application><activity><intent-filter><action/></intent-filter></activity></application></manifest>'
    apk_exp = make_apk(os.path.join(TMP, "exp.apk"), aligned=True, sign=True, manifest=man_bad)
    case("APK فيه activity بدون exported", "a_apk.py", ["--apk", apk_exp], "FAIL")
    man_ok = '<manifest package="x" versionCode="1" minSdkVersion="26"><application><activity exported="true"><intent-filter><action/></intent-filter></activity></application></manifest>'
    apk_expok = make_apk(os.path.join(TMP, "expok.apk"), aligned=True, sign=True, manifest=man_ok)
    case("APK فيه exported صريح", "a_apk.py", ["--apk", apk_expok], "PASS")
    # مانيفست ثنائي حقيقي (AXML) — بدون exported
    axml_bad = make_axml([("manifest", [("versionCode", 7), ("minSdkVersion", 26)],
                           [("activity", [], [("intent-filter", [], [("action", [], [])])])])])
    apk_bin = make_apk(os.path.join(TMP, "bin.apk"), aligned=True, sign=True)
    import zipfile as _zf
    with _zf.ZipFile(apk_bin, "a") as z:
        z.writestr("AndroidManifest.xml", axml_bad)
    case("AXML ثنائي: activity بدون exported", "a_apk.py", ["--apk", apk_bin], "FAIL")
    case("APK متحاذي وموقّع (مانيفست مش مقروء → UNCERTAIN)", "a_apk.py", ["--apk", apk_ok], "UNCERTAIN")

    # ---- extractNativeLibs: المضغوط قانوني لما true (إيجابية كاذبة اتصلحت ١ يناير على APK حقيقي) ----
    def axml_man(vc=304, min_sdk=26, target_sdk=34, ext=None):
        app = [] if ext is None else [("extractNativeLibs", ext)]
        return make_axml([("manifest", [("versionCode", vc), ("package", "x.y")],
                           [("uses-sdk", [("minSdkVersion", min_sdk), ("targetSdkVersion", target_sdk)], []),
                            ("application", app, [])])])
    a1 = make_apk(os.path.join(TMP, "ext_true.apk"), aligned=True, sign=True,
                  manifest=axml_man(ext=True), so_compressed=True)
    case(".so مضغوط + extractNativeLibs=true — قانوني (ممنوع FAIL)", "a_apk.py", ["--apk", a1], "PASS")
    a2 = make_apk(os.path.join(TMP, "ext_false.apk"), aligned=True, sign=True,
                  manifest=axml_man(ext=False), so_compressed=True)
    case(".so مضغوط + extractNativeLibs=false", "a_apk.py", ["--apk", a2], "FAIL", "compressed_so")
    a3 = make_apk(os.path.join(TMP, "vc.apk"), aligned=True, sign=True, manifest=axml_man(vc=304))
    case("versionCode=304 والتاج بيقول 306", "a_apk.py",
         ["--apk", a3, "--expect-version-code", "306"], "FAIL", "versionCode_mismatch")
    case("versionCode مطابق للمتوقع", "a_apk.py",
         ["--apk", a3, "--expect-version-code", "304"], "PASS")
    case("minSdk=26 والجهاز API 24", "a_apk.py",
         ["--apk", a3, "--device-api", "24"], "FAIL", "min_sdk_above_device")
    a4 = make_apk(os.path.join(TMP, "p16.apk"), aligned=True, sign=True, manifest=axml_man(target_sdk=35))
    case("targetSdk 35 ومكتبة مش متحاذية ١٦ك", "a_apk.py", ["--apk", a4], "FAIL", "page_16k")
    a5 = make_apk(os.path.join(TMP, "dup.apk"), aligned=True, sign=True)
    with _zf.ZipFile(a5, "a") as z:
        z.writestr("classes.dex", b"D" * 256)
    case("مدخل مكرر في الـzip", "a_apk.py", ["--apk", a5], "FAIL", "duplicate_entries")
    a6 = make_apk(os.path.join(TMP, "tonly.apk"), aligned=True, sign=True,
                  manifest=make_axml([("manifest", [("versionCode", 304)],
                                       [("uses-sdk", [("minSdkVersion", 26)], []),
                                        ("application", [("testOnly", True)], [])])]))
    case("testOnly=true — adb install بيرفضه", "a_apk.py", ["--apk", a6], "FAIL", "test_only")
    a7 = make_apk(os.path.join(TMP, "ms21.apk"), aligned=True, sign=True,
                  manifest=axml_man(min_sdk=21))
    case("minSdk=21 بدون توقيع v1", "a_apk.py", ["--apk", a7], "FAIL", "no_v1")

def status_of(gate, args):
    p = subprocess.run([sys.executable, os.path.join(HERE, gate)] + args, capture_output=True, text=True)
    full = p.stdout or ""
    out = full.strip().splitlines()
    first = out[0] if out else ""
    for s in ("SKIP", "INCOMPLETE", "UNCERTAIN", "FAIL", "PASS-OFF", "PASS"):
        if "status=%s" % s in first or first.endswith(s):
            return "PASS" if s == "PASS-OFF" else s, first, full
    return {0: "PASS", 1: "FAIL", 2: "UNCERTAIN", 3: "INCOMPLETE"}.get(p.returncode, "FAIL"), first, full

def main():
    build()
    bad = 0
    for name, gate, args, expect, code in CASES:
        got, first, full = status_of(gate, args)
        ok = (got == expect) and (code is None or code in full)
        bad += 0 if ok else 1
        print("%s %-50s %-16s متوقع=%-6s جاب=%-6s%s"
              % ("OK  " if ok else "FAIL", name, gate, expect, got, "" if code is None else " code=" + code))
        if not ok:
            print("     %s" % first)
    print("SELFTEST cases=%d ok=%d bad=%d" % (len(CASES), len(CASES) - bad, bad))
    shutil.rmtree(TMP, ignore_errors=True)
    return 0 if bad == 0 else 1

if __name__ == "__main__":
    sys.exit(main())
