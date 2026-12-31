#!/usr/bin/env python3
# touch_gate.py — بوابة استجابة اللمس (TOUCHGATE).
#
# ٣٠-١٢ (main): البوابة القديمة كانت بتقيس إن الملفات موجودة، والدوسة جوه المستطيل.
# الاتنين عدّوا والزرار ميت. البوابة دي مبتقبلش غير تغيّر حالة: بعد الدوسة على مركز
# زرار «ابدأ» لازم اللعبة نفسها تطبع سطر بداية الماتش. مفيش سطر = مفيش استجابة.
#
# اللي بتعمله بالترتيب:
#   ١) تصدير APK x86_64 من نفس الكوميت (زي apk_shot.sh) — البريسِت في الريبو أرم٦٤.
#   ٢) تشغيل المحاكي، تركيب، فتح التطبيق.
#   ٣) قراءة مستطيل الزرار من سطر اللعبة نفسه: STARTBTN_SCREEN rect=(x, y, w, h)
#      (بالإحداثيات اللي الشاشة شايفاها، بعد الـletterbox).
#   ٤) logcat -c، بعدها دوسة واحدة على مركز المستطيل. دوسة واحدة بس — مش سلسلة دوسات.
#   ٥) استنى سطر الحالة MATCH start … من اللوج. اللي بيطلع بعد الدوسة بس هو اللي بيتحسب.
#   ٦) سطر واحد في الآخر: TOUCHGATE PASS / FAIL / NOMEASURE.
#
# مفيش قياس ≠ فشل: لو مستطيل الزرار مش مطبوع أو مش على الشاشة، السطر بيطلع NOMEASURE
# وبيرجع كود ١ برضه، بس الاسم بيقول الحقيقة: إحنا مش شايفين، مش اللعبة غلط.
#
# الاستخدام:
#   python3 tools/touch_gate.py                       # تصدير + محاكي + قياس
#   python3 tools/touch_gate.py --apk /path/x.apk     # استخدم APK متصدّر خالص
#   TOUCHGATE_WAIT_S=240 TOUCHGATE_LOBBY_S=300        # المهل
import os
import re
import shutil
import subprocess
import sys
import time

PKG = "com.awlami.zone"
ACT = PKG + "/com.godot.game.GodotApp"
IMG = "system-images;android-33;google_apis;x86_64"
AVD = "touchgate"
GODOT = os.environ.get("GODOT_BIN", "/workspace/godot44/Godot_v4.4-stable_linux.x86_64")
SDK = os.environ.get("ANDROID_SDK_ROOT", "/tmp/androidsdk")
ADB = os.path.join(SDK, "platform-tools", "adb")
SDKM = os.path.join(SDK, "cmdline-tools", "latest", "bin", "sdkmanager")
AVDM = os.path.join(SDK, "cmdline-tools", "latest", "bin", "avdmanager")
EMU = os.path.join(SDK, "emulator", "emulator")
PROJ = os.environ.get("ZONE_PROJ", os.getcwd())
OUT = os.environ.get("OUT_DIR", "/tmp/run-out")

WAIT_S = int(os.environ.get("TOUCHGATE_WAIT_S", "240"))     # بعد الدوسة، استنى سطر الحالة
LOBBY_S = int(os.environ.get("TOUCHGATE_LOBBY_S", "300"))   # استنى سطر مستطيل الزرار
BOOT_S = int(os.environ.get("TOUCHGATE_BOOT_S", "600"))     # استنى المحاكي يقوم

RE_RECT = re.compile(
    r"STARTBTN_SCREEN rect=\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\)"
)
RE_MATCH = re.compile(r"MATCH start\b[^\n]*")
RE_REJECT = re.compile(r"MATCH_START rejected\b[^\n]*")
RE_PRESSED = re.compile(r"FLAT_START pressed")
RE_CRASH = re.compile(
    r"FATAL EXCEPTION|ANR in com\.awlami\.zone|Process com\.awlami\.zone.*has died"
    r"|signal 11|SIGSEGV|SIGABRT"
)

LOG = os.path.join(OUT, "touchgate.log")


def step(msg):
    print("TOUCHGATE_STEP " + msg, flush=True)


def sha():
    try:
        return subprocess.check_output(
            ["git", "-C", PROJ, "rev-parse", "--short", "HEAD"], text=True
        ).strip()
    except Exception:
        return "none"


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def finish(verdict, why, extra=""):
    """السطر الوحيد اللي بيتقرأ. PASS بس هو اللي بيرجع ٠."""
    print(
        "TOUCHGATE %s why=%s %ssha=%s"
        % (verdict, why, (extra + " ") if extra else "", sha()),
        flush=True,
    )
    sys.exit(0 if verdict == "PASS" else 1)


def export_apk(path):
    presets = os.path.join(PROJ, "export_presets.cfg")
    bak = "/tmp/presets.touchgate.bak"
    shutil.copyfile(presets, bak)

    def restore():
        try:
            shutil.copyfile(bak, presets)
        except Exception:
            pass

    import atexit

    atexit.register(restore)
    txt = open(presets, encoding="utf-8").read()
    txt = txt.replace("architectures/arm64-v8a=true", "architectures/arm64-v8a=false")
    txt = txt.replace("architectures/x86_64=false", "architectures/x86_64=true")
    open(presets, "w", encoding="utf-8").write(txt)
    if os.path.exists(path):
        os.remove(path)
    r = run([GODOT, "--headless", "--path", PROJ, "--export-release", "Android", path])
    restore()
    if not os.path.exists(path):
        tail = "\n".join((r.stdout or "").splitlines()[-5:])
        step("export_failed " + tail.replace("\n", " | "))
        return None
    step("exported bytes=%d" % os.path.getsize(path))
    return path


def sign_if_needed(apk):
    listing = run(["unzip", "-l", apk]).stdout or ""
    if re.search(r"META-INF/[^ ]+\.(RSA|DSA|EC)$", listing, re.M):
        return apk
    ks = os.path.join(OUT, "debug.keystore")
    if not os.path.exists(ks):
        run([
            "keytool", "-genkeypair", "-keystore", ks, "-storepass", "android",
            "-keypass", "android", "-alias", "androiddebugkey", "-keyalg", "RSA",
            "-keysize", "2048", "-validity", "10000",
            "-dname", "CN=Android Debug,O=Android,C=US",
        ])
    signer = shutil.which("apksigner")
    if not signer:
        for root, _dirs, files in os.walk(os.path.join(SDK, "build-tools")):
            if "apksigner" in files:
                signer = os.path.join(root, "apksigner")
                break
    if not signer:
        step("apksigner_not_found")
        return apk
    out = apk[:-4] + "-signed.apk"
    r = run([signer, "sign", "--ks", ks, "--ks-pass", "pass:android",
             "--key-pass", "pass:android", "--out", out, apk])
    if os.path.exists(out):
        step("signed=" + os.path.basename(out))
        return out
    step("sign_failed " + (r.stderr or "").strip()[:200])
    return apk


def screen_size():
    out = run([ADB, "shell", "wm", "size"]).stdout or ""
    m = re.search(r"(\d+)x(\d+)", out)
    if not m:
        return None
    return int(m.group(1)), int(m.group(2))


def logcat():
    return run([ADB, "logcat", "-d", "-v", "brief"]).stdout or ""


def main():
    os.makedirs(OUT, exist_ok=True)
    apk = None
    if "--apk" in sys.argv:
        apk = sys.argv[sys.argv.index("--apk") + 1]
        if not os.path.exists(apk):
            finish("NOMEASURE", "apk_missing", "apk=%s" % apk)
    else:
        step("export_x86_64")
        apk = export_apk(os.path.join(OUT, "zone-x86_64.apk"))
        if not apk:
            finish("NOMEASURE", "export_failed")
    apk = sign_if_needed(apk)

    # المحاكي
    env = dict(os.environ)
    env.setdefault("ANDROID_SDK_ROOT", SDK)
    if os.path.exists(EMU):
        run([SDKM, "--sdk_root=" + SDK, "emulator", IMG], env=env, timeout=1800)
        run([AVDM, "create", "avd", "-n", AVD, "-k", IMG, "-d", "pixel_5", "--force"],
            env=env, timeout=300)
        emu = subprocess.Popen(
            [EMU, "-avd", AVD, "-no-window", "-no-audio", "-no-boot-anim",
             "-no-snapshot", "-gpu", "swiftshader_indirect", "-accel", "on",
             "-memory", "3072"],
            stdout=open(os.path.join(OUT, "emulator.log"), "w"),
            stderr=subprocess.STDOUT, env=env,
        )
    else:
        step("emulator_binary_missing — بستخدم جهاز موصول بـadb")
        emu = None
    run([ADB, "wait-for-device"], timeout=BOOT_S)
    booted = 0
    t0 = time.time()
    while time.time() - t0 < BOOT_S:
        if (run([ADB, "shell", "getprop", "sys.boot_completed"]).stdout or "").strip() == "1":
            booted = int(time.time() - t0)
            break
        time.sleep(5)
    if not booted and emu is not None:
        finish("NOMEASURE", "emulator_boot_timeout", "waited_s=%d" % BOOT_S)
    step("boot_done_s=%d" % booted)

    r = run([ADB, "install", "-r", apk], timeout=1800)
    if "Success" not in (r.stdout or "") + (r.stderr or ""):
        finish("NOMEASURE", "install_failed", "out=%s" % ((r.stdout or r.stderr or "").strip().replace("\n", "|")[:160]))
    step("install=ok")

    run([ADB, "logcat", "-c"])
    run([ADB, "shell", "am", "start", "-n", ACT])
    step("app_started")

    # ١) مستطيل الزرار من سطر اللعبة
    t0 = time.time()
    rect = None
    while time.time() - t0 < LOBBY_S:
        time.sleep(5)
        m = RE_RECT.search(logcat())
        if m:
            rect = tuple(float(m.group(i)) for i in range(1, 5))
            break
    if rect is None:
        finish("NOMEASURE", "no_startbtn_line", "waited_s=%d" % LOBBY_S)

    size = screen_size()
    cx = int(rect[0] + rect[2] / 2.0)
    cy = int(rect[1] + rect[3] / 2.0)
    rect_s = "(%.1f, %.1f, %.1f, %.1f)" % rect
    if size is None:
        finish("NOMEASURE", "no_screen_size", "startbtn=%s" % rect_s)
    if not (0 <= cx < size[0] and 0 <= cy < size[1]):
        finish("NOMEASURE", "startbtn_offscreen",
               "startbtn=%s tap=%d,%d screen=%dx%d" % (rect_s, cx, cy, size[0], size[1]))
    step("startbtn=%s tap=%d,%d screen=%dx%d" % (rect_s, cx, cy, size[0], size[1]))

    # ٢) دوسة واحدة، واللوج بيتفضى قبلها عشان اللي يطلع بعدها بس يتحسب
    run([ADB, "logcat", "-c"])
    t_tap = time.time()
    run([ADB, "shell", "input", "tap", str(cx), str(cy)])
    step("tapped")

    # ٣) استنى تغيّر الحالة
    evidence = None
    rejected = ""
    pressed = 0
    crash = False
    while time.time() - t_tap < WAIT_S:
        time.sleep(5)
        lg = logcat()
        if RE_PRESSED.search(lg):
            pressed = 1
        m = RE_MATCH.search(lg)
        if m:
            evidence = m.group(0).strip()
            break
        rj = RE_REJECT.search(lg)
        if rj:
            rejected = rj.group(0).strip()
        if RE_CRASH.search(lg):
            crash = True
            break
    after_ms = int((time.time() - t_tap) * 1000)
    try:
        open(LOG, "w", encoding="utf-8").write(logcat())
    except Exception:
        pass

    if evidence:
        finish("PASS", "lobby_left",
               'tap=%d,%d startbtn=%s evidence="%s" after_tap_ms=%d'
               % (cx, cy, rect_s, evidence, after_ms))
    if crash:
        finish("FAIL", "crash_after_tap",
               'tap=%d,%d startbtn=%s pressed=%d waited_ms=%d'
               % (cx, cy, rect_s, pressed, after_ms))
    finish("FAIL", "no_state_change_after_tap",
           'tap=%d,%d startbtn=%s pressed=%d rejected="%s" waited_ms=%d'
           % (cx, cy, rect_s, pressed, rejected, after_ms))


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception as exc:  # أي انفجار = مفيش قياس، بكود ١
        print("TOUCHGATE NOMEASURE why=exception err=%s sha=%s" % (type(exc).__name__, sha()), flush=True)
        sys.exit(1)
