"""
Builds data/armor_catalog.json and data/armor_recipes.json from the 120 Set()
records, and validates every constraint in the brief before writing anything.

  python3 build_data.py <out_dir> <vortex_project_dir>
"""
import json, os, sys, collections

import sets_warrior, sets_mage, sets_ranger, sets_summoner      # noqa: F401
from core import ALL_SETS, SLOTS, SET_TOTALS, BAND_STOCK, BAND_STATION, CAT_NAMES, CAT_ACTIVE
import mechanics
from class_armor import assign_styles

OUT = sys.argv[1] if len(sys.argv) > 1 else "../out"
PROJ = sys.argv[2] if len(sys.argv) > 2 else "/home/claude/vortex"
os.makedirs(OUT, exist_ok=True)

CLASSES = ("warrior", "mage", "ranger", "summoner")

# How many class sigils each band's piece costs.
SIGILS = {"T0": 0, "T1": 1, "T2": 1, "T3": 2, "T4": 2, "T5": 3, "NG+": 4}

# ───────────────────────── new items the pack introduces ─────────────────────────

NEW_ITEMS = [
    {"id": "warrior_sigil", "name": "Warrior's Sigil", "category": "material",
     "desc": "A fist stamped into iron. The forges of Durn made these by the crate and never explained why.",
     "stack_size": 99, "tier": 3, "icon": "res://assets/items/warrior_sigil.png",
     "icon_color": "#8a8f9a"},
    {"id": "mage_sigil", "name": "Mage's Sigil", "category": "material",
     "desc": "An open eye cut into cold glass. It is warm on the side facing away from you.",
     "stack_size": 99, "tier": 3, "icon": "res://assets/items/mage_sigil.png",
     "icon_color": "#7a8aab"},
    {"id": "ranger_sigil", "name": "Ranger's Sigil", "category": "material",
     "desc": "Three notches and a feather. Every ranger who came back carved their own.",
     "stack_size": 99, "tier": 3, "icon": "res://assets/items/ranger_sigil.png",
     "icon_color": "#5a7a4a"},
    {"id": "summoner_sigil", "name": "Summoner's Sigil", "category": "material",
     "desc": "A knuckle bound in wire. Hold it long enough and it taps back.",
     "stack_size": 99, "tier": 3, "icon": "res://assets/items/summoner_sigil.png",
     "icon_color": "#8a9a6a"},
    {"id": "voidstone", "name": "Voidstone", "category": "material",
     "desc": "Quarried from the lip of the Mouth. It weighs less the deeper you carry it.",
     "stack_size": 99, "tier": 9, "icon": "res://assets/items/voidstone.png",
     "icon_color": "#2a1a3a"},
    {"id": "sigil_forge", "name": "Sigil Forge", "category": "station",
     "desc": "A cold forge that presses class sigils out of ore and intent. Nine cities had one each.",
     "stack_size": 99, "tier": 4, "icon": "res://assets/items/sigil_forge.png",
     "icon_color": "#6a5a7a"},
]

NEW_RECIPES = [
    {"id": "sigil_forge", "output": {"item_id": "sigil_forge", "count": 1},
     "inputs": [{"item_id": "stone_brick", "count": 20}, {"item_id": "iron_bar", "count": 8},
                {"item_id": "crystal_shard", "count": 4}],
     "station": "workbench", "unlocked_by_default": False},
    {"id": "warrior_sigil", "output": {"item_id": "warrior_sigil", "count": 1},
     "inputs": [{"item_id": "iron_bar", "count": 2}, {"item_id": "bone", "count": 2},
                {"item_id": "leather", "count": 2}],
     "station": "sigil_forge", "unlocked_by_default": True},
    {"id": "mage_sigil", "output": {"item_id": "mage_sigil", "count": 1},
     "inputs": [{"item_id": "iron_bar", "count": 2}, {"item_id": "crystal_shard", "count": 2},
                {"item_id": "cloth", "count": 2}],
     "station": "sigil_forge", "unlocked_by_default": True},
    {"id": "ranger_sigil", "output": {"item_id": "ranger_sigil", "count": 1},
     "inputs": [{"item_id": "iron_bar", "count": 2}, {"item_id": "feather", "count": 3},
                {"item_id": "silk", "count": 2}],
     "station": "sigil_forge", "unlocked_by_default": True},
    {"id": "summoner_sigil", "output": {"item_id": "summoner_sigil", "count": 1},
     "inputs": [{"item_id": "iron_bar", "count": 2}, {"item_id": "skull", "count": 1},
                {"item_id": "spore_pod", "count": 2}],
     "station": "sigil_forge", "unlocked_by_default": True},
    {"id": "voidstone", "output": {"item_id": "voidstone", "count": 2},
     "inputs": [{"item_id": "obsidian", "count": 4}, {"item_id": "voidpearl", "count": 1},
                {"item_id": "vortexium_bar", "count": 1}],
     "station": "sigil_forge", "unlocked_by_default": False},
]


def existing_ids():
    """Every item id already in the project, so nothing the pack adds can collide."""
    ids = set()
    for name in ("items.json", "items_catalog.json", "weapons_catalog.json"):
        path = os.path.join(PROJ, "data", name)
        if not os.path.exists(path):
            continue
        for rec in json.load(open(path)).get("items", []):
            ids.add(rec["id"])
    return ids


def existing_recipe_ids():
    path = os.path.join(PROJ, "data", "recipes.json")
    if not os.path.exists(path):
        return set()
    return {r["id"] for r in json.load(open(path)).get("recipes", [])}


def build_recipe(s, piece):
    inputs = [{"item_id": i, "count": c} for i, c in BAND_STOCK[s.band]]
    n = SIGILS[s.band]
    if n:
        inputs.append({"item_id": "%s_sigil" % s.cls, "count": n})
    inputs.append({"item_id": s.mat[0], "count": s.mat[1]})
    # The chestplate is the big piece, so it costs an extra unit of the band stock.
    if piece["slot"] == "body":
        inputs[0] = {"item_id": inputs[0]["item_id"], "count": inputs[0]["count"] + 1}
    return {
        "id": piece["id"],
        "output": {"item_id": piece["id"], "count": 1},
        "inputs": inputs,
        "station": BAND_STATION[s.band],
        "unlocked_by_default": s.band == "T0",
    }


def main():
    errs = []
    prior = existing_ids()
    prior_recipes = existing_recipe_ids()

    # ── shape ──
    if len(ALL_SETS) != 120:
        errs.append("expected 120 sets, got %d" % len(ALL_SETS))
    per_class = collections.Counter(s.cls for s in ALL_SETS)
    for c in CLASSES:
        if per_class[c] != 30:
            errs.append("%s has %d sets, expected 30" % (c, per_class[c]))
    want_bands = {"T0": 4, "T1": 5, "T2": 5, "T3": 5, "T4": 5, "T5": 5, "NG+": 1}
    for c in CLASSES:
        got = collections.Counter(s.band for s in ALL_SETS if s.cls == c)
        for b, n in want_bands.items():
            if got[b] != n:
                errs.append("%s %s has %d sets, expected %d" % (c, b, got[b], n))

    # ── pieces, ids, defense ──
    items, recipes = [], []
    seen_ids, seen_bonus, seen_names, seen_sids = set(), {}, set(), set()
    for s in ALL_SETS:
        if s.sid in seen_sids:
            errs.append("duplicate set id: %s" % s.sid)
        seen_sids.add(s.sid)
        if s.name in seen_names:
            errs.append("duplicate set name: %s" % s.name)
        seen_names.add(s.name)
        if s.bonus in seen_bonus:
            errs.append("duplicate set_bonus string: %r (%s and %s)"
                        % (s.bonus, seen_bonus[s.bonus], s.sid))
        seen_bonus[s.bonus] = s.sid
        if s.total_defense() != SET_TOTALS[s.band]:
            errs.append("%s total defense %d, expected %d"
                        % (s.sid, s.total_defense(), SET_TOTALS[s.band]))
        if len(s.descs) != 4:
            errs.append("%s has %d descs, expected 4" % (s.sid, len(s.descs)))

        ps = list(s.pieces())
        if [p["slot"] for p in ps] != list(SLOTS):
            errs.append("%s slots wrong: %s" % (s.sid, [p["slot"] for p in ps]))
        bonuses = {p["set_bonus"] for p in ps}
        if len(bonuses) != 1:
            errs.append("%s set_bonus differs across its pieces" % s.sid)
        for p in ps:
            if p["id"] in seen_ids:
                errs.append("duplicate piece id: %s" % p["id"])
            if p["id"] in prior:
                errs.append("piece id collides with an existing item: %s" % p["id"])
            seen_ids.add(p["id"])
            items.append(p)
            r = build_recipe(s, p)
            if r["id"] in prior_recipes:
                errs.append("recipe id collides with an existing recipe: %s" % r["id"])
            recipes.append(r)

    if len(items) != 480:
        errs.append("expected 480 pieces, got %d" % len(items))
    if len(recipes) != 480:
        errs.append("expected 480 recipes, got %d" % len(recipes))

    # ── new items must not collide either ──
    for rec in NEW_ITEMS:
        if rec["id"] in prior:
            errs.append("new item id collides: %s" % rec["id"])

    # ── signature abilities ──
    sigs = [s for s in ALL_SETS if s.band in ("T5", "NG+")]
    if len(sigs) != 24:
        errs.append("expected 24 signature sets, got %d" % len(sigs))
    for s in sigs:
        if not s.ability or not s.cooldown:
            errs.append("%s is T5/NG+ but has no ability or cooldown" % s.sid)
    ab = collections.Counter(s.ability for s in sigs)
    for a, n in ab.items():
        if n > 1:
            errs.append("ability %r used by %d sets" % (a, n))

    # ── every recipe ingredient must exist ──
    known = prior | {r["id"] for r in NEW_ITEMS} | seen_ids
    for r in recipes + NEW_RECIPES:
        for i in r["inputs"]:
            if i["item_id"] not in known:
                errs.append("recipe %s needs unknown item %s" % (r["id"], i["item_id"]))
    stations = {"hand", "workbench", "furnace", "anvil", "alchemy_table", "loom",
                "cauldron", "sawmill", "emberite_anvil", "sigil_forge"}
    for r in recipes + NEW_RECIPES:
        if r["station"] not in stations:
            errs.append("recipe %s uses unknown station %s" % (r["id"], r["station"]))

    # ── mechanics: every set executable, and consistent with its text ──
    for st in ALL_SETS:
        rec = mechanics.M.get(st.sid)
        if rec is None:
            errs.append("%s has no mechanics record" % st.sid)
            continue
        has_active = "active" in rec
        if has_active != (st.cat == CAT_ACTIVE):
            errs.append("%s: active ability present=%s but category=%d" % (st.sid, has_active, st.cat))
        if has_active:
            if rec["active"]["ability"] != st.ability:
                errs.append("%s: ability name %r vs %r" % (st.sid, rec["active"]["ability"], st.ability))
            if rec["active"]["cooldown"] != st.cooldown:
                errs.append("%s: cooldown %s vs %s" % (st.sid, rec["active"]["cooldown"], st.cooldown))
        if not (rec.get("mods") or rec.get("triggers") or rec.get("active") or rec.get("flags")):
            errs.append("%s: mechanics record is empty" % st.sid)
        if not mechanics.build_cases(rec):
            errs.append("%s: no probe steps could be built" % st.sid)
    extra = set(mechanics.M) - {st.sid for st in ALL_SETS}
    if extra:
        errs.append("mechanics for unknown sets: %s" % sorted(extra))

    if errs:
        print("VALIDATION FAILED (%d):" % len(errs))
        for e in errs[:60]:
            print("  -", e)
        sys.exit(1)

    all_items = items + NEW_ITEMS
    json.dump({"version": 1, "icon_size": 32,
               "_comment": "Task 36 class armor: 120 sets x 4 pieces, plus 5 reagents "
                           "and the Sigil Forge station.",
               "items": all_items},
              open(os.path.join(OUT, "armor_catalog.json"), "w"), indent=1)
    json.dump({"_comment": "Task 36 class armor recipes: 480 pieces + 6 reagent/station recipes.",
               "recipes": NEW_RECIPES + recipes},
              open(os.path.join(OUT, "armor_recipes.json"), "w"), indent=1)

    # Design dump: drives the preview, the task docs and the set_bonus probe.
    design = []
    for s in ALL_SETS:
        design.append({
            "set_id": s.sid, "name": s.name, "cls": s.cls, "band": s.band, "tier": s.tier,
            "total_defense": s.total_defense(), "color": s.color, "accent": s.accent,
            "bonus_name": s.bonus_name, "bonus": s.bonus,
            "category": s.cat, "category_name": CAT_NAMES[s.cat],
            "trigger": s.trigger, "effect": s.effect, "hook": s.hook, "test": s.test,
            "ability": s.ability, "cooldown": s.cooldown, "persist": s.persist,
            "custom_overlay": s.custom_overlay, "lore": s.lore,
            "station": BAND_STATION[s.band],
            "inputs": build_recipe(s, list(s.pieces())[0])["inputs"],
            "pieces": [{"id": p["id"], "name": p["name"], "slot": p["slot"],
                        "defense": p["defense"], "desc": p["desc"]} for p in s.pieces()],
        })
    assign_styles(design)
    json.dump(design, open(os.path.join(OUT, "design.json"), "w"), indent=1)

    # Runtime set table: mechanics for ArmorEffects + the probe's test steps.
    sets_out = []
    for d in design:
        rec = mechanics.M[d["set_id"]]
        sets_out.append({
            "id": d["set_id"], "name": d["name"], "class": d["cls"], "band": d["band"], "tier": d["tier"],
            "bonus_name": d["bonus_name"], "set_bonus": d["bonus"], "category": d["category"],
            "pieces": [p["id"] for p in d["pieces"]],
            "style": d["style"], "custom_overlay": d["custom_overlay"],
            "overlay": {p["slot"]: ("res://assets/armor/overlays/%s_%s.png" % (d["set_id"], part)
                                    if d["custom_overlay"] else
                                    "res://assets/armor/overlays/%s_%d_%s.png" % (d["cls"], d["style"], part))
                        for p, part in zip(d["pieces"], ("head", "body", "leg", "foot"))},
            "mechanics": rec,
            "probe": mechanics.build_cases(rec),
        })
        if d["persist"]:
            sets_out[-1]["persist"] = d["persist"]
    json.dump({"version": 1,
               "_comment": "Task 36/39 armor sets: mechanics read by ArmorEffects, probe steps read by "
                           "tests/set_bonus_probe.gd. Generated by build_data.py — do not hand-edit.",
               "sets": sets_out},
              open(os.path.join(OUT, "armor_sets.json"), "w"), indent=1)

    cats = collections.Counter(s.cat for s in ALL_SETS)
    print("VALIDATION PASSED")
    print("  sets            %d  (30 per class x 4)" % len(ALL_SETS))
    print("  pieces          %d" % len(items))
    print("  armor recipes   %d" % len(recipes))
    print("  new items       %d  (4 sigils, voidstone, sigil forge)" % len(NEW_ITEMS))
    print("  new recipes     %d" % len(NEW_RECIPES))
    print("  unique bonuses  %d" % len(seen_bonus))
    print("  signatures      %d  (20 T5 + 4 NG+)" % len(sigs))
    print("  custom overlays %d sets -> %d PNGs"
          % (sum(1 for s in ALL_SETS if s.custom_overlay),
             sum(4 for s in ALL_SETS if s.custom_overlay)))
    for c in sorted(cats):
        print("  category %d      %-18s %d sets" % (c, CAT_NAMES[c], cats[c]))


if __name__ == "__main__":
    main()
