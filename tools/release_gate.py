#!/usr/bin/env python3
# release_gate.py — RELEASEGATE: بوابة النشر. أربع خطوات على **ملف الـAPK نفسه**.
#
# ٣٠-١٢ (main): اللي حصل النهاردة مرتين — ملف اترفع ومحدش جرّبه، وملف تاني اترفض على
# تليفون المستخدم. القاعدة الجديدة: مفيش نشر غير لما الأربعة يعدّوا على نفس البايتات:
#   1) INSTALL : adb install -r بكود ٠ + الحزمة تظهر في pm list packages
#   2) LAUNCH  : التطبيق يفتح ويوصل اللوبي — بدليل سطر اللعبة نفسه STARTBTN visible=
#   3) TOUCH   : دوسة على مركز زرار ابدأ تطلّع تغيّر حالة — MATCH start
#   4) MATCH   : الماتش يوصل لآخره — MATCH_END victory=… rank=… t=…
#
# أي خطوة ماجاتش بتتكتب nomeasure، والنتيجة النهائية nomeasure مش pass.
# السطر الواحد اللي بيتقرأ:
#   RELEASEGATE RESULT pass|fail|nomeasure install=… launch=… touch=… match=… apk=… bytes=… sha256=…
#
# الاستخدام:
#   python3 tools/release_gate.py --apk /path/app.apk [--out /tmp/run-out]
import hashlib
import os
import re
import shutil
import subprocess
import sys
import time

PKG = "com.awlami.zone"
ACT = PKG + "/com.godot.game.GodotApp"
IMG = "system-images;android-33;google_apis;x86_64"
AVD = "releasegate"
SDK = os.environ.get("ANDROID_SDK_ROOT", "/tmp/androidsdk")
ADB = os.path.join(SDK, "platform-tools", "adb")
SDKM = os.path.join(SDK, "cmdline-tools", "latest", "bin", "sdkmanager")
AVDM = os.path.join(SDK, "cmdline-tools", "latest", "bin", "avdmanager")
EMU = os.path.join(SDK, "emulator", "emulator")
OUT = os.environ.get("OUT_DIR", "/tmp/run-out")

BOOT_S = int(os.environ.get("RG_BOOT_S", "600"))
LOBBY_S = int(os.environ.get("RG_LOBBY_S", "300"))
MATCH_START_S = int(os.environ.get("RG_MATCH_START_S", "240"))
MATCH_END_S = int(os.environ.get("RG_MATCH_END_S", "1800"))

RE_RECT = re.compile(r"STARTBTN_SCREEN rect=\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\)")
RE_LOBBY = re.compile(r"STARTBTN visible=")
RE_MSTART = re.compile(r"MATCH start\b[^\n]*")
RE_MEND = re.compile(r"MATCH_END\b[^\n]*")
RE_CRASH = re.compile(r"FATAL EXCEPTION|ANR in com\.awlami\.zone|Process com\.awlami\.zone.*has died|signal 11|SIGSEGV")


def step(name, status, evidence=""):
    ev = (' evidence="%s"' % evidence.replace('"', "'")[:180]) if evidence else ""
    print("RELEASEGATE STEP %s status=%s%s" % (name, status, ev), flush=True)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def adb(*args, **kw):
    return subprocess.run([ADB] + list(args), capture_output=True, text=True, **kw)


def logcat():
    return adb("logcat", "-d", "-v", "brief").stdout or ""


def screen_size():
    out = adb("shell", "wm", "size").stdout or ""
    m = re.search(r"(\d+)x(\d+)", out)
    return (int(m.group(1)), int(m.group(2))) if m else None


def main():
    if "--apk" not in sys.argv:
        print("RELEASEGATE RESULT nomeasure install=nomeasure launch=nomeasure touch=nomeasure match=nomeasure apk=none reason=no_apk")
        return 1
    apk = sys.argv[sys.argv.index("--apk") + 1]
    if not os.path.exists(apk):
        print("RELEASEGATE RESULT nomeasure install=nomeasure launch=nomeasure touch=nomeasure match=nomeasure apk=%s reason=apk_missing" % os.path.basename(apk))
        return 1
    os.makedirs(OUT, exist_ok=True)
    apk_sha = sha256(apk)
    apk_bytes = os.path.getsize(apk)
    base = "apk=%s bytes=%d sha256=%s" % (os.path.basename(apk), apk_bytes, apk_sha)

    # ---------- المحاكي ----------
    emu = None
    if os.path.exists(EMU):
        env = dict(os.environ)
        env.setdefault("ANDROID_SDK_ROOT", SDK)
        subprocess.run([SDKM, "--sdk_root=" + SDK, "emulator", IMG], env=env, capture_output=True, timeout=1800)
        subprocess.run([AVDM, "create", "avd", "-n", AVD, "-k", IMG, "-d", "pixel_5", "--force"], env=env, capture_output=True, timeout=300)
        emu = subprocess.Popen(
            [EMU, "-avd", AVD, "-no-window", "-no-audio", "-no-boot-anim", "-no-snapshot",
             "-gpu", "swiftshader_indirect", "-accel", "on", "-memory", "3072"],
            stdout=open(os.path.join(OUT, "rg_emulator.log"), "w"), stderr=subprocess.STDOUT, env=env)
    adb("wait-for-device", timeout=BOOT_S)
    t0 = time.time()
    booted = False
    while time.time() - t0 < BOOT_S:
        if (adb("shell", "getprop", "sys.boot_completed").stdout or "").strip() == "1":
            booted = True
            break
        time.sleep(5)
    if not booted:
        step("install", "nomeasure", "emulator_boot_timeout")
        print("RELEASEGATE RESULT nomeasure install=nomeasure launch=nomeasure touch=nomeasure match=nomeasure %s" % base)
        return 1

    # ---------- ١) INSTALL ----------
    adb("uninstall", PKG)
    r = adb("install", "-r", apk, timeout=1800)
    installed = ("Success" in (r.stdout or "") + (r.stderr or "")) and r.returncode == 0
    listed = PKG in (adb("shell", "pm", "list", "packages").stdout or "")
    if installed and listed:
        step("install", "pass", "pm:" + PKG)
        install_status = "pass"
    elif installed:
        step("install", "fail", "install_ok_but_not_in_pm_list")
        install_status = "fail"
    else:
        step("install", "fail", ((r.stdout or r.stderr or "").strip().splitlines() or ["install_failed"])[-1])
        print("RELEASEGATE RESULT fail install=fail launch=nomeasure touch=nomeasure match=nomeasure %s" % base)
        return 1

    # ---------- ٢) LAUNCH ----------
    adb("logcat", "-c")
    adb("shell", "am", "start", "-n", ACT)
    t0 = time.time()
    lobby = None
    while time.time() - t0 < LOBBY_S:
        time.sleep(5)
        m = RE_LOBBY.search(logcat())
        if m:
            lobby = m.group(0)
            break
        if RE_CRASH.search(logcat()):
            break
    if not lobby:
        step("launch", "fail", "no lobby line in %ds" % LOBBY_S)
        print("RELEASEGATE RESULT fail install=pass launch=fail touch=nomeasure match=nomeasure %s" % base)
        return 1
    step("launch", "pass", lobby)
    launch_status = "pass"

    # ---------- ٣) TOUCH ----------
    rect = RE_RECT.search(logcat())
    size = screen_size()
    if not rect or not size:
        step("touch", "nomeasure", "no_startbtn_rect" if not rect else "no_screen_size")
        print("RELEASEGATE RESULT nomeasure install=pass launch=pass touch=nomeasure match=nomeasure %s" % base)
        return 1
    x, y, w, h = (float(rect.group(i)) for i in range(1, 5))
    cx, cy = int(x + w / 2), int(y + h / 2)
    if not (0 <= cx < size[0] and 0 <= cy < size[1]):
        step("touch", "nomeasure", "startbtn_offscreen %d,%d screen=%dx%d" % (cx, cy, size[0], size[1]))
        print("RELEASEGATE RESULT nomeasure install=pass launch=pass touch=nomeasure match=nomeasure %s" % base)
        return 1
    adb("logcat", "-c")
    t_tap = time.time()
    adb("shell", "input", "tap", str(cx), str(cy))
    mstart = None
    while time.time() - t_tap < MATCH_START_S:
        time.sleep(5)
        m = RE_MSTART.search(logcat())
        if m:
            mstart = m.group(0)
            break
        if RE_CRASH.search(logcat()):
            break
    if not mstart:
        step("touch", "fail", "no MATCH start after tap %d,%d in %ds" % (cx, cy, MATCH_START_S))
        print("RELEASEGATE RESULT fail install=pass launch=pass touch=fail match=nomeasure %s" % base)
        return 1
    step("touch", "pass", "tap=%d,%d %s" % (cx, cy, mstart))
    touch_status = "pass"

    # ---------- ٤) MATCH ----------
    t0 = time.time()
    mend = None
    while time.time() - t0 < MATCH_END_S:
        time.sleep(10)
        m = RE_MEND.search(logcat())
        if m:
            mend = m.group(0)
            break
        if RE_CRASH.search(logcat()):
            break
    if not mend:
        step("match", "fail", "no MATCH_END in %ds" % MATCH_END_S)
        print("RELEASEGATE RESULT fail install=pass launch=pass touch=pass match=fail %s" % base)
        return 1
    step("match", "pass", mend)
    try:
        open(os.path.join(OUT, "release_gate_logcat.txt"), "w", encoding="utf-8").write(logcat())
    except OSError:
        pass
    print("RELEASEGATE RESULT pass install=pass launch=pass touch=pass match=pass %s" % base)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except Exception as exc:
        print("RELEASEGATE RESULT nomeasure install=nomeasure launch=nomeasure touch=nomeasure match=nomeasure apk=none reason=exception_%s" % type(exc).__name__)
        sys.exit(1)
