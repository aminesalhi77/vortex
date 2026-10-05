"""
Vortex — class armor pack (task 36) — design core.

One Set() per armor set. Everything else in the pack (items JSON, recipes,
icons, overlays, probes, preview) is generated from these records, so the
design lives in exactly one place.

Tier mapping (decided with the user): the project's own 1-9 tier scale is
canonical, because all 45 existing armor pieces and all 208 weapons use it.
The brief's T0-T5/NG+ grouping is kept alongside it as `armor_band`.

  band   tier   def/piece target   set total   head body legs feet
  T0      1            1               4        1    1    1    1
  T1      3            3              12        3    4    3    2
  T2      4            5              20        5    6    5    4
  T3      6            8              32        8   10    8    6
  T4      7           12              48       12   15   12    9
  T5      9           18              72       18   22   18   14
  NG+    10           22              88       22   27   22   17
"""

# band -> (project tier, {slot: defense})
BANDS = {
    "T0":  (1,  {"head": 1,  "body": 1,  "legs": 1,  "feet": 1}),
    "T1":  (3,  {"head": 3,  "body": 4,  "legs": 3,  "feet": 2}),
    "T2":  (4,  {"head": 5,  "body": 6,  "legs": 5,  "feet": 4}),
    "T3":  (6,  {"head": 8,  "body": 10, "legs": 8,  "feet": 6}),
    "T4":  (7,  {"head": 12, "body": 15, "legs": 12, "feet": 9}),
    "T5":  (9,  {"head": 18, "body": 22, "legs": 18, "feet": 14}),
    "NG+": (10, {"head": 22, "body": 27, "legs": 22, "feet": 17}),
}

SET_TOTALS = {"T0": 4, "T1": 12, "T2": 20, "T3": 32, "T4": 48, "T5": 72, "NG+": 88}

SLOTS = ("head", "body", "legs", "feet")

# Per-class piece nouns. The `slot` field stays head/body/legs/feet; these only
# shape the id suffix and the display name, so a mage wears a Hood and a Robe
# instead of a "Helmet" and a "Chestplate".
NOUNS = {
    "warrior":  {"head": ("helm", "Helm"),   "body": ("plate", "Plate"),
                 "legs": ("greaves", "Greaves"), "feet": ("boots", "Boots")},
    "mage":     {"head": ("hood", "Hood"),   "body": ("robe", "Robe"),
                 "legs": ("leggings", "Leggings"), "feet": ("slippers", "Slippers")},
    "ranger":   {"head": ("cowl", "Cowl"),   "body": ("jerkin", "Jerkin"),
                 "legs": ("breeches", "Breeches"), "feet": ("treads", "Treads")},
    "summoner": {"head": ("veil", "Veil"),   "body": ("vestment", "Vestment"),
                 "legs": ("wraps", "Wraps"), "feet": ("sandals", "Sandals")},
}

# Tier material spine for recipes. Every piece takes the band's bar (or raw
# stock at T0), the class sigil, and one thematic ingredient named per set.
BAND_STOCK = {
    "T0":  [("leather", 3), ("cloth", 2)],
    "T1":  [("iron_bar", 3)],
    "T2":  [("silver_bar", 3)],
    "T3":  [("sporesteel_bar", 3)],
    "T4":  [("obsidian_bar", 3)],
    "T5":  [("vortexium_bar", 3), ("voidstone", 2)],
    "NG+": [("vortexium_bar", 4), ("voidstone", 4)],
}

# Which station crafts each band.
BAND_STATION = {
    "T0": "loom", "T1": "anvil", "T2": "anvil", "T3": "anvil",
    "T4": "emberite_anvil", "T5": "sigil_forge", "NG+": "sigil_forge",
}

# Bonus categories, per the brief's four types.
CAT_STAT    = 1   # stat multiplier
CAT_TRIGGER = 2   # passive trigger
CAT_VISIBLE = 3   # visible effect
CAT_ACTIVE  = 4   # player-triggered active ability

CAT_NAMES = {
    CAT_STAT: "stat multiplier",
    CAT_TRIGGER: "passive trigger",
    CAT_VISIBLE: "visible effect",
    CAT_ACTIVE: "active ability",
}

# Per-piece stats from the brief's class identities. Always on while the piece is
# worn (no full set needed). f = band step: T0 1 ... T5 6, NG+ 7.
# Fractions are bonuses (0.04 = +4%); hp and mana are flat points;
# minion_count is fractional: the game adds floor(total) minion slots.
BAND_STEP = {"T0": 1, "T1": 2, "T2": 3, "T3": 4, "T4": 5, "T5": 6, "NG+": 7}
PIECE_STATS = {
    "warrior": {
        "head": {"melee_damage": 0.02, "knockback_resist": 0.03},
        "body": {"max_hp": 5, "melee_damage": 0.02},
        "legs": {"move_speed": 0.015, "knockback_resist": 0.03},
        "feet": {"move_speed": 0.015, "jump_height": 0.03},
    },
    "mage": {
        "head": {"max_mana": 5, "magic_damage": 0.02},
        "body": {"max_mana": 10, "cast_speed": 0.02},
        "legs": {"mana_regen": 0.03, "move_speed": 0.015},
        "feet": {"move_speed": 0.015, "max_mana": 4},
    },
    "ranger": {
        "head": {"crit_chance": 0.01, "ranged_damage": 0.015},
        "body": {"ranged_damage": 0.03, "crit_damage": 0.03},
        "legs": {"move_speed": 0.015, "crit_chance": 0.01},
        "feet": {"move_speed": 0.015, "jump_height": 0.03, "dash_distance": 0.04},
    },
    "summoner": {
        "head": {"minion_damage": 0.02, "minion_count": 0.2},
        "body": {"minion_hp": 0.04, "minion_damage": 0.02},
        "legs": {"minion_speed": 0.03, "move_speed": 0.015},
        "feet": {"move_speed": 0.015, "minion_lifesteal": 0.01},
    },
}


def piece_stats(cls, slot, band):
    f = BAND_STEP[band]
    out = {}
    for k, v in PIECE_STATS[cls][slot].items():
        out[k] = int(v * f) if isinstance(v, int) else round(v * f, 4)
    return out


ALL_SETS = []


class Set:
    """One armor set: 4 pieces, one shared set_bonus string, one recipe each."""

    def __init__(self, cls, band, sid, name, color, accent, bonus_name, bonus,
                 cat, trigger, effect, hook, test, mat, lore, descs,
                 ability=None, cooldown=None, custom_overlay=False, persist=None):
        self.cls = cls
        self.band = band
        self.sid = sid                  # snake_case set id
        self.name = name                # display set name
        self.color = color              # icon_color, drives the palette shader
        self.accent = accent            # second ramp colour for trim
        self.bonus_name = bonus_name    # short name shown in the HUD
        self.bonus = bonus              # the set_bonus string, on all 4 pieces
        self.cat = cat
        self.trigger = trigger          # exact trigger condition (Phase 5)
        self.effect = effect            # numeric / flag effect (Phase 5)
        self.hook = hook                # where it hooks (Phase 5)
        self.test = test                # probe check description (Phase 5)
        self.mat = mat                  # (item_id, count) thematic ingredient
        self.lore = lore                # one-sentence set premise
        self.descs = descs              # 4 piece descs, head/body/legs/feet
        self.ability = ability          # T5/NG+ signature ability name
        self.cooldown = cooldown        # seconds
        self.custom_overlay = custom_overlay
        self.persist = persist          # NG+ persistent cosmetic
        self.tier, self.defs = BANDS[band]
        ALL_SETS.append(self)

    def pieces(self):
        """Yield one dict per piece, matching the existing armor schema."""
        for slot in SLOTS:
            suffix, noun = NOUNS[self.cls][slot]
            yield {
                "id": "%s_%s" % (self.sid, suffix),
                "name": "%s %s" % (self.name, noun),
                "category": "armor",
                "desc": self.descs[SLOTS.index(slot)],
                "stack_size": 1,
                "slot": slot,
                "defense": self.defs[slot],
                "tier": self.tier,
                "icon": "res://assets/items/%s_%s.png" % (self.sid, suffix),
                "icon_color": self.color,
                "icon_accent": self.accent,
                "armor_set": self.name,
                "armor_set_id": self.sid,
                "armor_band": self.band,
                "set_bonus": self.bonus,
                "set_bonus_name": self.bonus_name,
                "set_bonus_category": self.cat,
                "class_affinity": self.cls,
                "stats": piece_stats(self.cls, slot, self.band),
                "source": "recipe",
            }

    def total_defense(self):
        return sum(self.defs[s] for s in SLOTS)


def S(*a, **kw):
    return Set(*a, **kw)
