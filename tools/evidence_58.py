#!/usr/bin/env python3
"""يقيس الـ٥٨ بند اللي «في الكود بس» على لوج تشغيل حقيقي.
الاستخدام: python3 tools/evidence_58.py <log.txt>
كل بند لازم يطلع له **سطر لوج صريح** بالوسم المذكور، وإلا يتحسب «بلا دليل».
مفيش تخمين: الوسم لازم يظهر في أول السطر بعد الـms، مش في نص رسالة تانية.
"""
import re, sys, json

# رقم البند في القايمة -> (الاسم، الوسوم المقبولة كدليل)
ITEMS = {
    4:  ("إعدادات الجودة", ["SETTINGS"]),
    5:  ("إعدادات الصوت", ["SFX", "MUSIC", "AUDIO"]),
    6:  ("حساسية اللمس", ["SETTINGS"]),
    8:  ("واجهة عربية RTL", ["RTL", "ARABIC_UI"]),
    34: ("زر بدء الماتش", ["MATCH_START", "MATCH"]),
    40: ("إنعاش الزميل", ["REVIVE"]),
    42: ("بوت يعبّي الفراغ", ["BOT", "BOT_FILL"]),
    48: ("نظام XP", ["XP", "PROGRESS"]),
    49: ("مستويات", ["PROGRESS", "LEVEL"]),
    53: ("إحصائيات", ["PROGRESS", "STATS"]),
    58: ("لوحة صدارة القتلات", ["LEADERBOARD", "KILL_BOARD"]),
    59: ("لوحة صدارة الانتصارات", ["LEADERBOARD", "WINS"]),
    68: ("شاشة الفوز", ["WIN_SCREEN", "MATCH_WIN"]),
    69: ("شاشة الخسارة", ["LOSE_SCREEN", "MATCH_LOSE"]),
    70: ("عدد القتلات في النهاية", ["KILLS"]),
    72: ("زر إعادة اللعب", ["REPLAY"]),
    78: ("إرسال النتيجة للسيرفر", ["SCORE_SENT", "SUBMIT_SCORE"]),
    79: ("spectate", ["SPECTATE"]),
    132:("خريطة كبيرة بمناطق", ["ZONEMAP", "ZONE_MAP", "ZONEPICK"]),
    141:("مبانٍ قابلة للدخول", ["BUILDING", "INTERIOR"]),
    142:("تلال/ارتفاعات", ["TERRAIN"]),
    144:("حدود الخريطة", ["BORDER"]),
    145:("ضباب/مدى الرؤية", ["FOG"]),
    146:("مركبة أرضية", ["VEHICLES", "VEHICLE"]),
    147:("ركوب/نزول", ["VEH_ENTER", "VEH_EXIT"]),
    148:("قيادة بتحكم لمس", ["VEH_DRIVE"]),
    151:("مقعد راكب", ["SEAT"]),
    156:("هبوط من الطائرة", ["PLANE_DROP"]),
    157:("باراشوت", ["PARACHUTE", "CHUTE"]),
    158:("عصا لمس + كيبورد", ["JOYSTICK", "TOUCH_STICK"]),
    159:("جري/قفز", ["JUMP", "SPRINT"]),
    160:("تصويب ADS", ["ADS"]),
    161:("إطلاق النار", ["FIRE", "SHOOT"]),
    162:("إعادة تذخير", ["RIFLE_CLIP", "RELOAD"]),
    163:("تبديل السلاح", ["WEAPON_SWAP"]),
    164:("٨ أسلحة", ["LOOTGUN"]),
    165:("قنابل يدوية", ["GRENADE"]),
    166:("ضرر وموت", ["DAMAGE", "DEATH"]),
    167:("دروع", ["ARMOR"]),
    168:("حقيبة وسعة", ["INVENTORY"]),
    169:("عُلب إسعاف", ["MEDKIT", "HEAL"]),
    170:("لوت على الأرض", ["LOOT", "PICKUP"]),
    171:("صندوق إمداد", ["SUPPLY_CRATE"]),
    172:("المنطقة المتقلصة", ["ZONE_SHRINK", "ZONE_DAMAGE"]),
    173:("الدائرة التالية", ["NEXT_CIRCLE"]),
    176:("هاپتك", ["HAPTIC"]),
    179:("زر إنعاش", ["REVIVE"]),
    182:("انحناء/زحف", ["CROUCH"]),
    184:("مؤشر اتجاه الضرر", ["DAMAGE_DIR"]),
    185:("أرقام الضرر", ["DAMAGE_NUMBER"]),
    186:("كيل فيد", ["KILLFEED"]),
    188:("لعب ضد بوتات", ["BOT"]),
    189:("لعب أونلاين", ["NAKAMA", "NET_ONLINE"]),
    193:("تجديد الجلسة", ["NAKAMA_REFRESH", "SESSION_REFRESH"]),
    194:("أوفلاين لما النت يقطع", ["NAKAMA offline", "OFFLINE"]),
    195:("اسم اللاعب من السيرفر", ["PLAYER_NAME"]),
    196:("حفظ التقدم محليًا", ["SAVE_PROGRESS", "PROGRESS saved"]),
    197:("LOD/أداء", ["RIG_BUILD", "LOD"]),
}

def main(path):
    lines = open(path, errors="ignore").read().split("\n")
    # الوسم لازم يكون أول توكن بعد الـms
    tags = []
    for l in lines:
        m = re.match(r"\s*(\d+)ms\s+(\S+)", l)
        if m: tags.append((int(m.group(1)), m.group(2), l.strip()))
    have, miss = [], []
    for n in sorted(ITEMS):
        name, want = ITEMS[n]
        hit = None
        for ms, tag, line in tags:
            for w in want:
                if " " in w:
                    if w in line: hit = (ms, tag, line); break
                elif tag == w or tag.startswith(w + "_") or tag == w.upper():
                    hit = (ms, tag, line); break
            if hit: break
        (have if hit else miss).append((n, name, hit))
    print("TOTAL=%d  WITH_EVIDENCE=%d  NO_EVIDENCE=%d" % (len(ITEMS), len(have), len(miss)))
    for n, name, h in have:
        print("OK   %3d %-26s %6dms %s" % (n, name, h[0], h[2][:80]))
    print("---- بلا دليل ----")
    print(", ".join("%d %s" % (n, nm) for n, nm, _ in miss))
    return 0 if not miss else 1

if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
