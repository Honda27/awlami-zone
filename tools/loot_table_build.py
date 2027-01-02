#!/usr/bin/env python3
# loot_table_build.py — يبني data/loot/loot_table.json من نوايا مكتوبة هنا:
# حصة كل فئة في كل بركة (targets) وحصة كل صنف جوه فئته (shares).
# الجدول الناتج هو المصدر الوحيد في اللعبة؛ السكربت ده بس بيخلي الأرقام قابلة للتعديل بدقة.
# usage: python3 tools/loot_table_build.py [out.json]
import json
import sys

# ---------------- الفئات: حصتها من كل بركة (نسبة مئوية من كل ظهور) ----------------
TARGETS = {
    "ground": {"weapon": 16, "ammo": 30, "heal": 22, "armor": 9, "helmet": 8, "bag": 7, "scope": 8},
    "chest":  {"weapon": 30, "ammo": 16, "heal": 14, "armor": 14, "helmet": 11, "bag": 7, "scope": 8},
    "ammo":   {"ammo": 100},
    "supply": {"weapon": 40, "armor": 18, "helmet": 14, "heal": 14, "scope": 14},
}

# ---------------- الأصناف: حصة كل صنف جوه فئته، لكل بركة ----------------
# كل صنف: (key, kind, title, category, rarity, amount, levels, shares)
# shares: {pool: share inside its category} — مجموع حصص الفئة = 1 لكل بركة.
ITEMS = [
    # ---- أسلحة (13) ----
    ("pistol", "pistol", "مسدس", "weapon", "common", None, None,
     {"ground": .10, "chest": .12}),
    ("akm", "akm", "AKM", "weapon", "common", None, None,
     {"ground": .135, "chest": .12}),
    ("smg", "smg", "رشاش", "weapon", "common", None, None,
     {"ground": .11, "chest": .12}),
    ("ar", "ar", "بندقية هجومية", "weapon", "uncommon", None, None,
     {"ground": .10, "chest": .10}),
    ("scarl", "scarl", "SCAR-L", "weapon", "uncommon", None, None,
     {"ground": .09, "chest": .09}),
    ("qbz95", "qbz95", "QBZ95", "weapon", "uncommon", None, None,
     {"ground": .09, "chest": .09}),
    ("m416", "m416", "M416", "weapon", "rare", None, None,
     {"ground": .09, "chest": .09, "supply": .10}),
    ("g36c", "g36c", "G36C", "weapon", "rare", None, None,
     {"ground": .09, "chest": .09, "supply": .10}),
    ("ace32", "ace32", "بندقية ACE32", "weapon", "rare", None, None,
     {"ground": .07, "chest": .07, "supply": .12}),
    ("beryl", "beryl", "بندقية Beryl M762", "weapon", "rare", None, None,
     {"ground": .06, "chest": .06, "supply": .12}),
    ("mutant", "mutant", "بندقية Mk47 Mutant", "weapon", "epic", None, None,
     {"ground": .04, "chest": .08, "supply": .24}),
    ("sniper", "sniper", "قناصة", "weapon", "epic", None, None,
     {"ground": .025, "chest": .05, "supply": .25}),
    ("sniper_awm", "sniper", "قناصة AWM", "weapon", "legendary", None, None,
     {"chest": .01, "supply": .07}),

    # ---- ذخيرة (12) ----
    ("ammo_556", "ammo_556", "ذخيرة ٥٫٥٦", "ammo", "common", [20, 45], None,
     {"ground": .14, "chest": .14, "ammo": .14}),
    ("ammo_762", "ammo_762", "ذخيرة ٧٫٦٢", "ammo", "common", [20, 45], None,
     {"ground": .14, "chest": .14, "ammo": .14}),
    ("ammo_9mm", "ammo_9mm", "ذخيرة ٩ مم", "ammo", "common", [25, 60], None,
     {"ground": .12, "chest": .12, "ammo": .12}),
    ("ammo_45", "ammo_45", "ذخيرة ٠٫٤٥", "ammo", "common", [20, 40], None,
     {"ground": .11, "chest": .11, "ammo": .11}),
    ("ammo_12g", "ammo_12g", "ذخيرة شوزن", "ammo", "uncommon", [8, 20], None,
     {"ground": .09, "chest": .09, "ammo": .09}),
    ("ammo_4570", "ammo_4570", "ذخيرة ٠٫٤٥–٧٠", "ammo", "uncommon", [10, 25], None,
     {"ground": .08, "chest": .08, "ammo": .08}),
    ("ammo_300", "ammo_300", "ذخيرة ٠٫٣٠٠", "ammo", "uncommon", [8, 20], None,
     {"ground": .08, "chest": .08, "ammo": .08}),
    ("ammo_50", "ammo_50", "ذخيرة ٠٫٥٠", "ammo", "rare", [6, 15], None,
     {"ground": .07, "chest": .07, "ammo": .07}),
    ("ammo_40mm", "ammo_40mm", "قنبلة ٤٠", "ammo", "rare", [2, 6], None,
     {"ground": .06, "chest": .06, "ammo": .06}),
    ("ammo_arrow", "ammo_arrow", "سهم", "ammo", "rare", [8, 16], None,
     {"ground": .05, "chest": .05, "ammo": .05}),
    ("ammo_flare", "ammo_flare", "صاروخ إشارة", "ammo", "rare", [1, 3], None,
     {"ground": .04, "chest": .04, "ammo": .04}),
    ("ammo_60mm", "ammo_60mm", "قذيفة هاون", "ammo", "epic", [1, 3], None,
     {"ground": .02, "chest": .02, "ammo": .02}),

    # ---- دروع (3 صفوف × درجات) ----
    ("armor", "armor", "درع", "armor", "uncommon", None, {1: 70, 2: 25, 3: 5},
     {"ground": .70, "chest": .62, "supply": .50}),
    ("armor_t2", "armor", "درع ٢", "armor", "rare", None, {2: 80, 3: 20},
     {"ground": .23, "chest": .28, "supply": .35}),
    ("armor_t3", "armor", "درع ٣", "armor", "epic", None, {3: 100},
     {"ground": .07, "chest": .10, "supply": .15}),

    # ---- خوذ (3) ----
    ("helmet", "helmet", "خوذة", "helmet", "uncommon", None, {1: 70, 2: 25, 3: 5},
     {"ground": .70, "chest": .62, "supply": .50}),
    ("helmet_t2", "helmet", "خوذة ٢", "helmet", "rare", None, {2: 80, 3: 20},
     {"ground": .23, "chest": .28, "supply": .35}),
    ("helmet_t3", "helmet", "خوذة ٣", "helmet", "epic", None, {3: 100},
     {"ground": .07, "chest": .10, "supply": .15}),

    # ---- شنطة (2) ----
    ("bag", "bag", "شنطة", "bag", "common", None, {1: 80, 2: 18, 3: 2},
     {"ground": .85, "chest": .80}),
    ("bag_t2", "bag", "شنطة ٢", "bag", "uncommon", None, {2: 75, 3: 25},
     {"ground": .15, "chest": .20}),

    # ---- سكوب (2) ----
    ("scope", "scope", "سكوب", "scope", "common", None, {1: 80, 2: 18, 3: 2},
     {"ground": .85, "chest": .80, "supply": .70}),
    ("scope_t2", "scope", "سكوب ٢", "scope", "uncommon", None, {2: 70, 3: 30},
     {"ground": .15, "chest": .20, "supply": .30}),

    # ---- علاج (3) ----
    ("bandage", "bandage", "ضمادة", "heal", "common", [2, 4], None,
     {"ground": .50, "chest": .48, "supply": .35}),
    ("firstaid", "firstaid", "إسعاف", "heal", "uncommon", [1, 2], None,
     {"ground": .35, "chest": .36, "supply": .40}),
    ("medkit", "medkit", "علاج", "heal", "rare", [1, 1], None,
     {"ground": .15, "chest": .16, "supply": .25}),
]

RARITIES = [
    {"id": "common", "tier": 1, "title": "عادي", "color": "#b0b6bd"},
    {"id": "uncommon", "tier": 2, "title": "غير شائع", "color": "#4caf50"},
    {"id": "rare", "tier": 3, "title": "نادر", "color": "#2196f3"},
    {"id": "epic", "tier": 4, "title": "ملحمي", "color": "#9c27b0"},
    {"id": "legendary", "tier": 5, "title": "أسطوري", "color": "#ff9800"},
]

CONTAINERS = [
    {"id": "chest", "title": "صندوق", "kind": "chest", "pool": "chest", "rolls": [2, 3]},
    {"id": "ammo_box", "title": "صندوق ذخيرة", "kind": "ammo_box", "pool": "ammo", "rolls": [1, 2]},
    {"id": "supply_drop", "title": "إنزال جوي", "kind": "supply_drop", "pool": "supply", "rolls": [3, 4]},
]

SPAWN = {
    "seed": 20261229,
    # الخريطة فيها ~٢٧٩١ نقطة مبنى، فقاعدة «لكل مبنى» لوحدها بتطلع ٩٠٠٠+ غنيمة.
    # السقوف دي بتخلي الكثافة مضبوطة على الخريطة الكبيرة.
    "max_ground_items": 1200,
    "max_containers": 600,
    "per_building": {"ground_items": [1, 2], "containers": {"chest": 0.55, "ammo_box": 0.30}},
    "hot_container_every": 10,
    "ground_scatter": {"count": 45, "radius_m": 1240},
    "min_separation_m": 0.9,
}


def main() -> int:
    out = sys.argv[1] if len(sys.argv) > 1 else "data/loot/loot_table.json"

    # الحصص بتتطبّع: وزن الصنف = حصة الفئة × (حصته ÷ مجموع حصص فئته في البركة).
    # يعني تعديل حصة صنف واحد بيعيد توزيع فئته على نفس حصة الفئة بالظبط — حصة الفئة هي الشرط.
    norm = {}
    for pool, cats in TARGETS.items():
        for cat in cats:
            tot = sum(it[7].get(pool, 0.0) for it in ITEMS if it[3] == cat)
            if tot <= 0:
                raise SystemExit(f"no items for {cat} in {pool}")
            norm[(pool, cat)] = tot
            if abs(tot - 1.0) > 1e-6:
                print(f"LOOT_TABLE_NORM {cat}/{pool} shares_sum={tot:.4f} -> normalised")

    rows = []
    for key, kind, title, cat, rarity, amount, levels, shares in ITEMS:
        w = {}
        for pool, cat_target in TARGETS.items():
            if cat not in cat_target:
                continue
            share = shares.get(pool, 0.0)
            if share <= 0:
                continue
            w[pool] = round(cat_target[cat] * share / norm[(pool, cat)], 4)
        row = {"key": key, "kind": kind, "title": title,
               "category": cat, "rarity": rarity, "w": w}
        if amount:
            row["amount"] = amount
        if levels:
            row["levels"] = {str(k): v for k, v in levels.items()}
        rows.append(row)

    table = {
        "schema": "awlamy.loot/1",
        "version": 1,
        "note": ("جدول الغنائم الوحيد في زون. كل صنف له وزن لكل بركة (w)، ومجموع أوزان الفئة "
                 "في البركة = حصتها من targets. مفيش رقم غنائم مكتوب في الكود."),
        "rarities": RARITIES,
        "targets": TARGETS,
        "containers": CONTAINERS,
        "spawn": SPAWN,
        "items": rows,
    }
    import os
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        json.dump(table, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"LOOT_TABLE_BUILD out={out} items={len(rows)} containers={len(CONTAINERS)} "
          f"pools={len(TARGETS)} bytes={os.path.getsize(out)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
