#!/usr/bin/env python3
# texchk.py — بوابة التكستشرات: كل .import بيرفض لو الـremap بتاعه مش موجود في الكاش.
# ٣٠-١٢: السبب الجذري للألوان الفلات — .import بيطلب path.s3tc والكاش فيه ctex العادي بس،
# فـload() بترجع null و albedo_texture بيفضل فاضي والمادة بتترسم لون فلات.
# عدّادين منفصلين: live (اللي في اللعبة) و unused (addons-unused/* — مجلد ميت).
# live_null بس هو اللي بيفشل. unused_null بيظهر برقمه عشان محدش يخفيه.
#
# الاستخدام: texchk.py <project> [--warn] [--apk PATH]
#
# ٣١-١٢ (main): الشجرة كلها فيها مسارات مستثناة من التصدير (legacy/vc15-imports/* ·
# addons/* مش شحنة) فعدّها بيخلي الرقم مش عن اللعبة اللي مهند بيشوفها. مع --apk بنعدّ
# **اللي بيتحمل فعلًا** بس: التكستشر محسوبة «في الشحنة» لو واحد من مسارات الـremap
# بتاعها (بالاسم الكامل `name.ext-<md5>.ctex`) موجود جوه `assets/.godot/imported/`.
# المطابقة بالاسم الكامل مش بالاسم المجرد — الاسم المجرد بيتكرر بين مسارات مختلفة.
# والقايمة بتتطبع كاملة في وضع --apk، عشان الرقم من غير الأسماء مش قابل للتصرف.
import os
import re
import sys
import zipfile


def main():
    args = sys.argv[1:]
    apk_path = None
    if "--apk" in args:
        i = args.index("--apk")
        apk_path = args[i + 1] if i + 1 < len(args) else None
        del args[i:i + 2]
    proj = args[0] if args else "."
    strict = "--warn" not in args[1:]

    def _key(base):
        m = re.match(r"^(.*-[0-9a-f]{32})\.", base)
        return m.group(1) if m else base

    apk_imported = None
    if apk_path:
        try:
            with zipfile.ZipFile(apk_path) as z:
                apk_imported = set()
                for n in z.namelist():
                    if "/.godot/imported/" in n:
                        # المفتاح هو <الاسم>.<الامتداد>-<md5> بدون لاحقة المنصة:
                        # نفس الملف بيتحول s3tc ← etc2 عند تصدير أندرويد، فالاسم
                        # الكامل بيختلف والـmd5 بيفضل هو هو.
                        apk_imported.add(_key(n.rsplit("/", 1)[-1]))
        except (OSError, zipfile.BadZipFile) as e:
            print("TEXCHK FAIL — مقدرتش أقرا الـAPK: %s" % e)
            return 1

    # مسارات مستثناة من التصدير: ملهاش لازمة في عدّاد الشحنة، وأسوأ من كده إن نسخة
    # منها بنفس المحتوى (نفس الاسم ونفس md5) بتطابق مفتاح نسخة متشحنة، فبتطلع
    # «ناقصة في الشحنة» وهي مش في الشحنة أصلًا.
    excluded = []
    try:
        cfg = open(os.path.join(proj, "export_presets.cfg"), encoding="utf-8", errors="replace").read()
        m = re.search(r'^exclude_filter="(.*)"\s*$', cfg, re.M)
        if m:
            for pat in m.group(1).split(","):
                pat = pat.strip()
                if not pat:
                    continue
                excluded.append(pat.split("*")[0])
    except OSError:
        pass

    def _excluded(rel):
        return any(pre and rel.startswith(pre) for pre in excluded)

    def _resolve(r):
        if r.startswith("res://"):
            r = r[6:]
        return os.path.join(proj, r.lstrip("/"))

    records = []
    for root, dirs, files in os.walk(proj):
        parts = root.split(os.sep)
        if ".git" in parts or ".godot" in parts:
            continue
        for fn in files:
            if not fn.endswith(".import"):
                continue
            p = os.path.join(root, fn)
            rel = os.path.relpath(p, proj).replace(os.sep, "/")
            unused = rel.startswith("addons-unused/")
            remaps = []
            err = None
            try:
                txt = open(p, encoding="utf-8", errors="replace").read()
            except OSError:
                err = "unreadable"
                txt = ""
            if not err:
                m = re.search(r'^\[remap\]\s*$(.*?)(?=^\[|\Z)', txt, re.S | re.M)
                if m:
                    for line in m.group(1).splitlines():
                        mm = re.match(r'\s*path(?:\.\w+)?\s*=\s*"([^"]+)"', line)
                        if mm:
                            remaps.append(mm.group(1))
                if not remaps:
                    err = "no_remap"
            imp = None
            src_ok = None
            if not err or err == "no_remap":
                mi = re.search(r'^importer="([^"]*)"', txt, re.M)
                imp = mi.group(1) if mi else None
                ms = re.search(r'^source_file="res://([^"]*)"', txt, re.M)
                # ٢-١-٢٧: .import من غير source_file خالص = مصدره مش معروف/مش موجود
                # (بقايا صور اتشالت). مش تكستشر في اللعبة، فبيتسجل يتيم.
                src_ok = os.path.exists(_resolve(ms.group(1))) if ms else False
            records.append((rel, unused, remaps, err, imp, src_ok))

    # ٢-١-٢٧ (main): البوابة كانت بتعد كل .import كأنه تكستشر — .csv و.drawio.png
    # وملفات التوثيق كانت بتتحسب «هترسم لون فلات» وهي مش تكستشرات أصلًا.
    # البوابة بقت على importer="texture" بس، وصارمة زي ما هي على اللي يتبقى.
    live_total = live_ok = unused_total = unused_ok = 0
    live_null, unused_null = [], []
    other_null = []
    excluded_tex = 0
    orphans = []
    for rel, unused, remaps, err, imp, src_ok in records:
        is_tex = (imp == "texture")
        # ٢-١-٢٧: اللي مستثنى من التصدير مش في اللعبة، فمش ممكن يرسم لون فلات فيها.
        if not unused and _excluded(rel):
            if is_tex:
                excluded_tex += 1
            continue
        if unused:
            unused_total += 1
        elif is_tex:
            live_total += 1
        ok = (err is None) and any(os.path.exists(_resolve(r)) for r in remaps)
        if ok:
            if unused:
                unused_ok += 1
            elif is_tex:
                live_ok += 1
            continue
        if unused:
            unused_null.append(rel + (":" + err if err else ""))
        elif is_tex and src_ok is False:
            # ٢-١-٢٧ (main): مصدرها مش موجود في الريبو = يتيمة، مش عيب لعبة.
            # بتتسجل في docs/texchk-orphans.md بالاسم والمسار والتاريخ، ومش بتفشل البوابة.
            orphans.append(rel)
        elif is_tex:
            live_null.append(rel + (":" + err if err else ""))
        else:
            other_null.append(rel + (":" + err if err else "") + ":importer=" + str(imp))

    def short(lst, n=30):
        s = ", ".join(lst[:n])
        return s + (" ...(+%d)" % (len(lst) - n) if len(lst) > n else "")

    print("TEXCHK textures total=%d ok=%d fail=%d [%s]" % (
        live_total, live_ok, len(live_null), short(live_null, len(live_null) or 1)))
    print("TEXCHK non_texture_imports=%d (مش تكستشرات: مش بتفشل البوابة) [%s]" % (
        len(other_null), short(other_null, 15)))
    print("TEXCHK excluded_by_export=%d (مستثنى من التصدير، مش في اللعبة)" % excluded_tex)
    print("TEXCHK orphan=%d (مصدرها مش موجود في الريبو — مش بتفشل) [%s]" % (
        len(orphans), short(orphans, len(orphans) or 1)))
    # سجل اليتيمة: بيتكتب مع كل رن، والقديم بيتحفظ تحت «رصد سابق»
    try:
        orph_path = os.path.join(proj, "docs", "texchk-orphans.md")
        import datetime
        today = datetime.date.today().isoformat()
        prev = ""
        if os.path.exists(orph_path):
            prev = open(orph_path, encoding="utf-8").read()
        body = ["# .import يتيمة — مصدرها مش موجود في الريبو",
                "",
                "دي ملفات .import لصور/أصول مش موجودة في الشجرة. مش عيب لعبة (مفيش حاجة بتقراها)،",
                "بس بتفضل مسجّلة هنا لحد ما مصدرها يرجع أو تتحول لأصل حقيقي. مفيش مسح.",
                "",
                "## رصد %s — %d" % (today, len(orphans)),
                ""]
        for r in orphans:
            body.append("- `%s`" % r)
        body.append("")
        if prev and ("## رصد" in prev):
            hist = prev.split("## رصد", 1)[1]
            body.append("## رصد سابق")
            body.append("## رصد" + hist)
        open(orph_path, "w", encoding="utf-8").write("\n".join(body) + "\n")
    except OSError:
        pass
    print("TEXCHK unused_null=%d of=%d [%s]" % (
        len(unused_null), unused_total, short(unused_null, 10)))

    if apk_imported is not None:
        sh_total = sh_ok = 0
        sh_null = []
        sh_unmatched = 0
        for rel, unused, remaps, err, imp, src_ok in records:
            if unused or _excluded(rel):
                continue
            bases = [_key(r.rsplit("/", 1)[-1]) for r in remaps]
            if not any(b in apk_imported for b in bases):
                sh_unmatched += 1
                continue
            sh_total += 1
            if (err is None) and any(os.path.exists(_resolve(r)) for r in remaps):
                sh_ok += 1
            else:
                sh_null.append(rel + (":" + err if err else ""))
        # unmatched = مسارات مش لاقية ولا remap بالاسم الكامل في الـAPK. لو الرقم ده كبير
        # يبقى ملفات .import في الشجرة قديمة والـmd5 مختلف عن اللي في الشحنة، وساعتها
        # البوابة بتبقى عمياء — الرقم بيظهر عشان محدش يخدع نفسه.
        print("TEXCHK apk total=%d ok=%d null=%d unmatched=%d [%s]" % (
            sh_total, sh_ok, len(sh_null), sh_unmatched, ", ".join(sh_null)))
        if sh_null and strict:
            print("TEXCHK FAIL — %d تكستشر في الشحنة مش هتتحمّل، هتترسم لون فلات" % len(sh_null))
            return 1
        if sh_null:
            print("TEXCHK_WARN — %d تكستشر في الشحنة مش هتتحمل" % len(sh_null))
        return 0

    if live_null and strict:
        print("TEXCHK FAIL — %d تكستشر في اللعبة مش هتتحمّل، هتترسم لون فلات" % len(live_null))
        return 1
    if live_null:
        print("TEXCHK_WARN — %d تكستشر في اللعبة مش هتتحمل (وضع قياس، مش بوابة بناء)" % len(live_null))
    return 0


if __name__ == "__main__":
    sys.exit(main())
