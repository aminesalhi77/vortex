"""Writes the six task documents from the generated data, so every table matches the files.

  python3 make_docs.py <out_dir_with_json> <tasks_dir>
"""
import collections, json, os, sys

OUT, TASKS = sys.argv[1], sys.argv[2]
design = json.load(open(os.path.join(OUT, "design.json")))
sets = {s["id"]: s for s in json.load(open(os.path.join(OUT, "armor_sets.json")))["sets"]}
recipes = {r["id"]: r for r in json.load(open(os.path.join(OUT, "armor_recipes.json")))["recipes"]}
catalog = {i["id"]: i for i in json.load(open(os.path.join(OUT, "armor_catalog.json")))["items"]}

CLASSES = ["warrior", "mage", "ranger", "summoner"]
BANDS = ["T0", "T1", "T2", "T3", "T4", "T5", "NG+"]
TIER = {"T0": 1, "T1": 3, "T2": 4, "T3": 6, "T4": 7, "T5": 9, "NG+": 10}
CATN = {1: "Stat multiplier", 2: "Passive trigger", 3: "Visible effect", 4: "Active ability"}

BASELINE = [
    ("cave_probe", "161", "161", "01/02"), ("gameplay_probe", "27", "27", "02/04"),
    ("ui_probe", "26", "26", "02b"), ("tiles_probe", "7", "7", "02c"),
    ("weapons_probe", "13", "13", "10A"), ("smooth_probe", "4981", "4981", "13"),
    ("perf_walk", "PASS 6.93 ms", "PASS 6.90 ms", "01"), ("boot 400 frames", "0 SCRIPT ERROR", "0 SCRIPT ERROR", "-"),
    ("armor_probe", "-", "90", "36 (+40)"), ("rig_probe", "-", "53", "37 (+38, 39)"),
    ("set_bonus_probe", "-", "136", "39"),
]


def w(name, text):
    with open(os.path.join(TASKS, name), "w") as f:
        f.write(text.strip() + "\n")


def esc(s):
    return str(s).replace("|", "\\|")


def ingredients(st):
    r = recipes[st["pieces"][0]["id"]]
    return ", ".join("%s x%d" % (i["item_id"], i["count"]) for i in r["inputs"])


def baseline_table():
    rows = ["| Probe | Task | Before (zip, assets restored) | After (pack applied) |", "|---|---|---|---|"]
    for n, b, a, t in BASELINE:
        rows.append("| %s | %s | %s | %s |" % (n, t, b, a))
    return "\n".join(rows)


# ════════════════════════════════════ INDEX ════════════════════════════════════

counts = collections.Counter((d["cls"], d["band"]) for d in design)
grid = ["| Class | " + " | ".join(BANDS) + " | Sets | Pieces |", "|---|" + "---|" * (len(BANDS) + 2)]
for c in CLASSES:
    n = sum(counts[(c, b)] for b in BANDS)
    grid.append("| %s | %s | **%d** | %d |" % (c, " | ".join(str(counts[(c, b)]) for b in BANDS), n, n * 4))
grid.append("| **total** | %s | **120** | **480** |" % " | ".join(str(sum(counts[(c, b)] for c in CLASSES)) for b in BANDS))

bonus_lines = []
for c in CLASSES:
    bonus_lines.append("\n**%s**\n" % c.capitalize())
    for d in design:
        if d["cls"] == c:
            bonus_lines.append("- `%s` %s (%s) — %s" % (d["band"], d["name"], CATN[d["category"]].lower(), d["bonus"]))

abil = ["| Class | Band | Set | Ability (F) | Cooldown | Effect |", "|---|---|---|---|---|---|"]
for d in design:
    if d["ability"]:
        a = sets[d["set_id"]]["mechanics"]["active"]
        params = ", ".join("%s %s" % (k, v) for k, v in a["params"].items())
        abil.append("| %s | %s | %s | **%s** | %d s | `%s` %s |" % (d["cls"], d["band"], d["name"], d["ability"],
                                                                 d["cooldown"], a["do"], esc(params)))

catc = collections.Counter(d["category"] for d in design)

w("36_INDEX.md", """
# Task 36 pack — Class armor: 120 sets, 480 pieces, worn on the player

**This page is the index. The work is in the five task files below; each one is one Cline chat, applied in this order.**

## Apply order

| # | Chat | Task file | What it does | Needs | Cline time (est.) |
|---|---|---|---|---|---|
| 1 | Data | `36_armor_data.md` | 480 pieces, 480 recipes, 4 class sigils, voidstone, Sigil Forge, 3 stations, 486 icons | 01-13 | 10-15 min |
| 2 | Equip | `40_equip_system.md` | 4 working armor slots, set detection, HUD line, save hook | 36 | 15-20 min |
| 3 | Rig | `37_player_rig.md` | CharacterRig (48x72, 9 bones, 6 layers, 13 animations), PlayerArmor | 36, 40 | 15 min |
| 4 | Overlays | `38_armor_overlays.md` | 176 worn overlays + palette shader, armor visible on the player | 37 | 10 min |
| 5 | Bonuses | `39_set_bonuses.md` | ArmorEffects runs all 120 bonuses and 24 F-key abilities; combat hooks | 38 + your combat (11A-C) | 30-60 min |

The 16 that the brief mentions (armor equip) was not in the project zip, so task 40 is included and goes second, as the brief's order asks.

**Fast path.** Every file copy and every anchored edit is scripted:

```bash
python3 cline_tasks/tools/apply_step36.py --step all --check   # dry run: reports each anchor
python3 cline_tasks/tools/apply_step36.py --step all           # or --step 36, 40, 37, 38, 39 one at a time
GODOT=godot bash cline_tasks/tools/run_tests.sh
```

The script never guesses: if one of your files has changed since this pack was made and an anchor is missing, it prints the exact lines to add and exits non-zero. Two things stay manual by design, because they live in code this zip does not contain: **wiring ArmorEffects into your combat** (`39_set_bonuses.md`, "Hooking into combat") and **adding equipment to your save file** (`40_equip_system.md`, "Saving").

## What the pack adds

%s

- **480 new armor pieces**, every one class-specific, tiered, with a lore line, a recipe and its own icon.
- **480 piece recipes** + 6 for the new items (4 class sigils, voidstone, Sigil Forge).
- **120 set bonuses**, all different, all executable: %d stat multipliers, %d passive triggers, %d visible effects, %d active abilities.
- **24 signature abilities** on F (20 at T5, 4 at NG+).
- **486 icons** (32x32) and **176 worn overlays**, drawn with the project's own `pixr` renderer.

## Baselines

Measured with Godot 4.7.2 on the project zip, after restoring `assets/` from `cline_tasks/files/*/assets` (the zip ships without it) and a stand-in for the missing `assets/shaders/blur_bg.gdshader`.

%s

Every baseline is unchanged. Each task was also applied alone, in order, on a fresh copy: no SCRIPT ERROR after any step, and the new probes grow as the tasks land (armor 72 -> 90, rig 38 -> 51 -> 53, set bonus 136). Re-running the script is a no-op.

## The 120 set bonuses
%s

## The 24 signature abilities

%s

## Icons and overlays — how they were made

Option B from the brief: a Python generator, fully automatable. Both use **the project's own renderer** (`cline_tasks/art_tools/pixr.py`, the engine that drew the 415 existing items), so the new armor matches the base armor: lit 3D primitives, specular shine, 6-step ramps with cool shadows and warm highlights, the same `#1a1a2e` outline.

- **Icons:** 16 item families (4 classes x 4 slots), each with **5 designs**, so the five sets of a tier never share a silhouette (warrior: kettle helm, plumed helm, horned great helm, winged helm, spiked helm; summoner: skull, horned skull, crowned skull, plague-bird skull, veiled cyclops...). Richness grows with tier (trim at T2, gems at T4, glowing eyes and gems at T5/NG+). All 480 are verified different images.
- **Overlays:** drawn in profile (the game is side-on), as 4 parts that ride the rig's bones, in the palette-index format the shader tints. 80 shared (4 classes x 5 designs x 4 parts) + 96 custom for the 24 signature sets.
- Regenerate everything: `cline_tasks/tools/armor_art/README.md`.

## Decisions that differ from the brief

1. **Tier numbers.** The project's armor and all 208 weapons use tier 1-9. The bands are kept as a new `armor_band` field (`"T0"` ... `"NG+"`) and `tier` stays on the project scale: T0=1, T1=3, T2=4, T3=6, T4=7, T5=9, NG+=10. Agreed before Phase 2.
2. **30 sets per class, 5 at T5.** The brief's name lists have 6 T5 entries per class but its own table says 5 (and 30 per class, 480 total). One T5 name per class was dropped: Throne-Bound Ender, Aether Scholar, Bog-Stalker's Hide, Hollow-Choir Robes. Every T5 set has a signature ability — the brief asks for 5 per class.
3. **Bonus categories: %d / %d / %d / %d, not 60 / 40 / 20.** The brief's own tier shape gives 56 sets at T0-T2 and 24 at T5+NG+, so 60/40/20 cannot both hold. The split follows the tier guidance instead, and uses all four categories.
4. **Fungal Lord Vestments moved T2 -> T3** and Chitterlord's Mantle T3 -> T2, so the brief's own Fungal Lord example (a T3 visible effect) fits.
5. **Overlays: 176, not 100.** One shared shape per slot cannot give a broad warrior, a robed mage, a cloaked ranger and a layered summoner as the brief also asks, so the shared set is per class and design (80) + 96 signature customs. Still nowhere near 1920.
6. **Overlays ride bones** instead of 13 animation strips: one sprite per part follows all 13 animations automatically.
7. **`15_character_creation.md` was not in the upload or the zip.** Task 37 uses the geometry the brief quotes from it (48x72 on a 50x74 stride, feet pivot, layer order) and names the bones and API so its body sheet can plug in. If the doc says otherwise, task 37 lists exactly what to adjust.
8. **Base ore armor shows on the player too**, drawn with the plain warrior design in its own colour.
9. **New stations.** `loom` already existed as an item, but `Stations` only knew hand/workbench/furnace/anvil/alchemy_table; task 36 registers loom, emberite_anvil and sigil_forge, or 240 recipes would be rejected.
10. **Combat in this zip.** The zip has no combat scripts (`scripts/combat/` is empty), so set bonuses are tested at the engine level (136 checks). Your combat calls them through 10 documented hooks.

## File map

```
cline_tasks/
  tasks/36_INDEX.md  36_armor_data.md  40_equip_system.md  37_player_rig.md  38_armor_overlays.md  39_set_bonuses.md
  tools/apply_step36.py               the scripted apply (all five tasks)
  tools/armor_art/                    generators: data, icons, overlays, docs
  files/step36/  data/armor_catalog.json  data/armor_recipes.json  data/armor_sets.json
                 assets/items/*.png (486)  scripts/items/armor_sets.gd  tests/armor_probe.gd
  files/step40/  scripts/entities/player_equipment.gd
  files/step37/  scripts/entities/character_rig.gd  scripts/entities/player_armor.gd  tests/rig_probe.gd
  files/step38/  assets/armor/overlays/*.png (176)  assets/shaders/armor_palette.gdshader  scripts/entities/armor_layer.gd
  files/step39/  scripts/combat/armor_effects.gd  scripts/entities/armor_fx.gd  tests/set_bonus_probe.gd
```
""" % ("\n".join(grid), catc[1], catc[2], catc[3], catc[4], baseline_table(), "\n".join(bonus_lines),
       "\n".join(abil), catc[1], catc[2], catc[3], catc[4]))


# ════════════════════════════════════ 36 ════════════════════════════════════

set_tables = []
for c in CLASSES:
    rows = ["| Band | Tier | Set | Def | Pieces (head / body / legs / feet) | Thematic ingredient | Lore |",
            "|---|---|---|---|---|---|---|"]
    for d in design:
        if d["cls"] != c:
            continue
        r = recipes[d["pieces"][0]["id"]]
        them = r["inputs"][-1]
        rows.append("| %s | %d | **%s** | %d | %s | %s x%d | %s |" % (
            d["band"], d["tier"], d["name"], d["total_defense"],
            " / ".join("`%s` %d" % (p["id"], p["defense"]) for p in d["pieces"]),
            them["item_id"], them["count"], esc(d["lore"])))
    set_tables.append("### %s\n\n%s" % (c.capitalize(), "\n".join(rows)))

sample = dict(catalog[design[0]["pieces"][0]["id"]])

w("36_armor_data.md", """
# Task 36 — Class armor data: 480 pieces, 480 recipes, 486 icons

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 01-13 must already be applied. Read `36_INDEX.md` first for the apply order.

## What the user wants (read this before anything else)
120 new armor sets — 30 for each class (warrior, mage, ranger, summoner) — spread across seven bands from starter to NG+. Every set is 4 pieces (head, body, legs, feet), every piece is craftable, every set has a different set bonus and a lore line pulled from Vael's history. This task adds the **data, recipes and icons** only. Wearing them is task 40, seeing them on the player is 37-38, the bonuses doing things is 39.

**Do NOT change:** existing items, existing recipes, the 45 base armor pieces, weapons, blocks.

## Schema

Every piece matches the existing armor schema and adds the class fields:

```json
%s
```

| Field | Meaning |
|---|---|
| `slot` | `head`, `body`, `legs` or `feet` (class armor has no shield) |
| `tier` | the project's 1-10 scale (see below) |
| `armor_band` | `T0` ... `T5`, `NG+` — the brief's grouping |
| `armor_set` / `armor_set_id` | display name / snake_case id, the same on all 4 pieces |
| `set_bonus` | the bonus text, **identical on all 4 pieces** |
| `set_bonus_name`, `set_bonus_category` | HUD name; 1 stat, 2 trigger, 3 visible, 4 active |
| `class_affinity` | `warrior` / `mage` / `ranger` / `summoner` |
| `stats` | the piece's own class stats, always on while worn (no full set needed) |
| `icon_accent` | second colour: trim on the icon, accent ramp in the overlay shader |
| `source` | always `recipe` |

## Tiers and defense

The project's tier field runs 1-9 for armor and weapons, so it stays on that scale and the band is its own field.

| Band | Tier | Sets per class | Defense head / body / legs / feet | Set total | Material spine | Station |
|---|---|---|---|---|---|---|
| T0 | 1 | 4 | 1 / 1 / 1 / 1 | 4 | leather x3, cloth x2 | loom |
| T1 | 3 | 5 | 3 / 4 / 3 / 2 | 12 | iron_bar x3 + sigil x1 | anvil |
| T2 | 4 | 5 | 5 / 6 / 5 / 4 | 20 | silver_bar x3 + sigil x1 | anvil |
| T3 | 6 | 5 | 8 / 10 / 8 / 6 | 32 | sporesteel_bar x3 + sigil x2 | anvil |
| T4 | 7 | 5 | 12 / 15 / 12 / 9 | 48 | obsidian_bar x3 + sigil x2 | emberite_anvil |
| T5 | 9 | 5 | 18 / 22 / 18 / 14 | 72 | vortexium_bar x3, voidstone x2 + sigil x3 | sigil_forge |
| NG+ | 10 | 1 | 22 / 27 / 22 / 17 | 88 | vortexium_bar x4, voidstone x4 + sigil x4 | sigil_forge |

Every recipe = the band's spine + the class sigil + one thematic ingredient (listed per set below). The body piece costs one extra of the first spine item. T0 recipes are unlocked from the start; the rest unlock the usual way.

From T3 up a full class set out-defends base ore armor of the same tier (sporesteel 4 pieces = 27, a T3 class set = 32), which is the reason to commit to a class.

## Per-piece class stats

From the brief's class identities. `f` = 1 at T0, 2 at T1 ... 6 at T5, 7 at NG+.

| Class | Head | Body | Legs | Feet |
|---|---|---|---|---|
| Warrior | melee_damage 0.02f, knockback_resist 0.03f | max_hp 5f, melee_damage 0.02f | move_speed 0.015f, knockback_resist 0.03f | move_speed 0.015f, jump_height 0.03f |
| Mage | max_mana 5f, magic_damage 0.02f | max_mana 10f, cast_speed 0.02f | mana_regen 0.03f, move_speed 0.015f | move_speed 0.015f, max_mana 4f |
| Ranger | crit_chance 0.01f, ranged_damage 0.015f | ranged_damage 0.03f, crit_damage 0.03f | move_speed 0.015f, crit_chance 0.01f | move_speed 0.015f, jump_height 0.03f, dash_distance 0.04f |
| Summoner | minion_damage 0.02f, minion_count 0.2f | minion_hp 0.04f, minion_damage 0.02f | minion_speed 0.03f, move_speed 0.015f | move_speed 0.015f, minion_lifesteal 0.01f |

`minion_count` is fractional; the player gets `floor(total)` extra slots (`PlayerEquipment.minion_slots_bonus()`).

## New items and stations

| Id | Category | Recipe | Station |
|---|---|---|---|
| `warrior_sigil` | material | iron_bar x2, bone x2, leather x2 | sigil_forge |
| `mage_sigil` | material | iron_bar x2, crystal_shard x2, cloth x2 | sigil_forge |
| `ranger_sigil` | material | iron_bar x2, feather x3, silk x2 | sigil_forge |
| `summoner_sigil` | material | iron_bar x2, skull x1, spore_pod x2 | sigil_forge |
| `voidstone` | material | obsidian x4, voidpearl x1, vortexium_bar x1 (makes 2) | sigil_forge |
| `sigil_forge` | station | stone_brick x20, iron_bar x8, crystal_shard x4 | workbench |

`Stations` gains `loom`, `emberite_anvil` and `sigil_forge`. (The loom already existed as an item but was not a registered crafting station.) The NG+ sets each take one of the nine city sigils that already exist (`sigil_of_aldren`, `sigil_of_esmer`, `sigil_of_ister`, `sigil_of_durn`).

## The 120 sets

%s

The full per-piece record (name, desc, stats, colours) is `files/step36/data/armor_catalog.json`; recipes are `data/armor_recipes.json`.

## Files created
- `data/armor_catalog.json` — 480 pieces + 6 new items (loaded after `weapons_catalog.json`)
- `data/armor_recipes.json` — 486 recipes (loaded after `recipes.json`)
- `data/armor_sets.json` — one record per set: pieces, bonus, mechanics (task 39), overlay paths (task 38), probe steps
- `assets/items/*.png` — 486 icons, 32x32
- `scripts/items/armor_sets.gd` — `ArmorSets`, static lookup over `armor_sets.json`
- `tests/armor_probe.gd`

## Files edited
- `scripts/items/item_registry.gd` — `const ARMOR_PATH`, and `ARMOR_PATH` added to the catalog list `_ensure_loaded()` merges.
- `scripts/crafting/recipe_registry.gd` — `const ARMOR_RECIPES_PATH`; `_ensure_loaded()` appends that file's recipes; new `_extra_recipe_entries()`.
- `scripts/crafting/stations.gd` — `LOOM`, `EMBERITE_ANVIL`, `SIGIL_FORGE` in the consts, `ALL` and `DISPLAY_NAMES`.
- `cline_tasks/tools/run_tests.sh` — `armor_probe:72:36`.

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 36 --check`, then without `--check`.
2. If it reports a missing anchor, make that one edit by hand exactly as printed (the three edits above), then re-run: it skips what is already done.
3. `godot --headless --path . --import`
4. `godot --headless -s res://tests/armor_probe.gd` and then `GODOT=godot bash cline_tasks/tools/run_tests.sh`.

## Done when
- `armor_probe` PASS >= 72, FAIL = 0 (it reaches 90 once task 40 is in).
- Every existing baseline is unchanged (`36_INDEX.md`, "Baselines"), boot has 0 SCRIPT ERROR.
- In game: the crafting list at a loom shows the 16 T0 pieces; a Sigil Forge can be built at a workbench.

## Commit message
```
Task 36: class armor data — 120 sets, 480 pieces, 480 recipes, 486 icons

Adds data/armor_catalog.json, armor_recipes.json and armor_sets.json, the
ArmorSets lookup, 4 class sigils, voidstone and the Sigil Forge, and registers
the loom, emberite anvil and sigil forge as stations. Icons are drawn with the
project's pixr renderer. New probe: armor_probe.
```
""" % (json.dumps(sample, indent=2), "\n\n".join(set_tables)))


# ════════════════════════════════════ 40 ════════════════════════════════════

w("40_equip_system.md", """
# Task 40 — Equip system: four working armor slots and the active set

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Task 36 must already be applied. Apply this before 37.

## What the user wants (read this before anything else)
The four equipment slots beside the portrait (head, body, legs, feet) are decorative today. Make them real:
- right-click armor in the bag to wear it; left/right-click a worn piece to take it off; drop a piece from the cursor onto its slot;
- defense of the worn pieces sums into the player's defense;
- when all four slots hold pieces of the **same** set, that set's bonus switches on — mixed sets give no bonus;
- the HUD shows the active bonus's name;
- the save keeps what is worn.

If your project already has task 16 (armor equip), keep its UI and make it call `PlayerEquipment` — the rest of the pack only talks to `player.equipment`.

## How it works
`PlayerEquipment` (`scripts/entities/player_equipment.gd`) is a RefCounted owned by the player as `player.equipment`.

| Call | Does |
|---|---|
| `slot_of(item_id)` (static) | `head`/`body`/`legs`/`feet` for any armor piece, `""` otherwise (shields are `offhand`, refused) |
| `equip(item_id)` | wears it; returns the id it replaced (`""` if none), or `null` if it cannot be worn |
| `unequip(slot)` | returns the removed id |
| `equip_from_inventory(inv, area, index)` | moves one piece from a bag cell onto the body; the old piece goes back to that cell. Refuses if it would lose anything |
| `unequip_to_inventory(inv, slot)` | moves the worn piece into the bag; refuses if the bag is full |
| `total_defense(ctx)` | worn defense + set bonus flat defense, x set bonus defense multiplier |
| `piece_stat(name)` | sum of a per-piece class stat over the worn pieces (e.g. `melee_damage`) |
| `minion_slots_bonus()` | whole minion slots from the summoner pieces' fractional `minion_count` |
| `active_set`, `bonus_name()`, `bonus_text()` | the complete set, if any |
| `effects` | the `ArmorEffects` engine once task 39 is in (loaded by path, so this task works alone) |
| `to_dict()` / `from_dict(d)` | save / load |

Signals: `changed` on any change, `set_changed(set_id)` when the active set changes.

Base ore armor (iron helmet etc.) can be worn too; it simply has no set bonus.

## Inventory sheet
`scripts/ui/inventory_ui.gd` gets four edits (all made by the apply script):
1. the four `_make_deco_slot(TIN_EQUIP, ghost)` slots become `_make_equip_slot(slot, ghost)`: the ghost art still shows while the slot is empty, the worn piece's icon shows otherwise;
2. `on_slot_right_pressed()`: right-click on armor in the bag (with nothing on the cursor) wears it;
3. `refresh()` also refreshes the equipment slots; `setup()` listens to `player.equipment.changed`;
4. new functions at the end of the file: `_make_equip_slot`, `_on_equip_input`, `on_equip_pressed`, `_try_equip_from`, `_refresh_equip`.

## HUD
`PlayerArmor` (task 37) draws one line, top-left under the HUD: `Set bonus: First Blood`, and for signature sets `   [F] ready` / `[F] 42s`. Move it into your HUD scene when you like; read `player.equipment.bonus_name()` and `player.equipment.effects.cooldown_left()`.

## Saving
This zip has no save system, so this step is manual. In your task 07 save code:

```gdscript
# when saving
data["equipment"] = player.equipment.to_dict()
# when loading, after the inventory is restored
player.equipment.from_dict(data.get("equipment", {}))
```

`to_dict()` is `{"version": 1, "equipped": {"head": id, ...}, "active_set": id}`. `from_dict()` re-checks every id: an unknown item or one in the wrong slot is dropped with a warning, the rest load, and the active set is recomputed from what was actually loaded — a hand-edited save cannot fake a bonus. If your save has its own probe (`save 86` in your baselines), add one check: save with a full set worn, load, compare `equipped` and `active_set`.

## Files created
- `scripts/entities/player_equipment.gd`

## Files edited
- `scripts/entities/player.gd` — one line after `var inventory`: `var equipment: PlayerEquipment = PlayerEquipment.new()`
- `scripts/ui/inventory_ui.gd` — the four edits above
- `cline_tasks/tools/run_tests.sh` — `armor_probe` minimum raised to 90

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 40` (use `--check` first).
2. Add the two save lines above to your save code.
3. Import, then `run_tests.sh`.

## Done when
- `armor_probe` PASS >= 90 (its equipment checks switch on): empty start, defense sum, set detection, mixed sets off, shields refused, bag round trip, save round trip through JSON, bad save entries dropped.
- In game: right-click a T0 piece in the bag and it appears in its slot; wear all four Berserker's Harness pieces and the HUD reads `Set bonus: First Blood`; swap one for another set's piece and the line disappears.
- Every existing baseline unchanged.

## Commit message
```
Task 40: equip system — four live armor slots, set detection, save hook

PlayerEquipment owns head/body/legs/feet, sums defense, detects a full class
set and exposes it to the HUD and the set-bonus engine. The inventory sheet's
equipment slots now wear and remove armor; right-click wears from the bag.
```
""")


# ════════════════════════════════════ 37 ════════════════════════════════════

w("37_player_rig.md", """
# Task 37 — Player rig: layered, boned character with 13 animations

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 36 and 40 must already be applied. **Read `15_character_creation.md` (§2.3) first** — it is the authority for the rig. This task implements the parts of it the armor needs.

## What the user wants (read this before anything else)
Armor has to be visible on the player during every animation. Today the player is one `Sprite2D` with 8 baked frames. This task adds `CharacterRig`: the player as a stack of layers on a set of bones, so anything attached to a bone — body, hair, clothes, armor, held item, effects — follows every animation without drawing it 13 times.

**Do NOT change:** player physics, collision, mining, the camera, the held item, the existing player sprite. Until 15's body art is in, the old sprite keeps drawing the body and the rig draws only what is worn (it is hidden when nothing is worn).

## Geometry (from 15_character_creation.md)
- Frames 48x72 on a 50x74 stride; origin at the **feet, bottom-centre**; drawn facing right, mirrored for left (`set_facing`).
- Layers, back to front: **body -> hair -> clothing -> armor -> held -> effects**. Each layer is a z band of 10, so parts interleave inside a layer: back leg behind the torso, front leg in front.

## Bones
Positions are relative to the feet, facing right.

| Bone | Rest position | Drawn |
|---|---|---|
| `arm_back` | (-3, -46) | first (back) |
| `leg_back` | (-2, -31) | |
| `foot_back` | (-2, -10) | |
| `torso` | (0, -38) | |
| `leg_front` | (1, -30) | |
| `foot_front` | (2, -9) | |
| `head` | (0, -52) | |
| `arm_front` | (3, -46) | |
| `hand` | (7, -36) | last (front) |

`rig.part(layer, bone)` returns the `Sprite2D` for one layer on one bone (created once, nearest filtering, correct z). Back bones (`arm_back`, `leg_back`, `foot_back`) are shaded 0.72 by the armor layer.

If §2.3 of the doc names or places bones differently, change `BONES` / `BONE_ORDER` in `character_rig.gd` and `PARTS` offsets in `armor_layer.gd` (task 38) — nothing else depends on the numbers.

## Animations
`idle, walk, run, jump, fall, land, mine, attack, cast, hurt, die, dash, climb` — 13. `CharacterRig.pose(anim, t)` returns bone offsets/rotations; `pick_anim(on_floor, velocity, action, climbing, just_landed)` picks one from the player's state. Combat and mining set a short action through `PlayerArmor.play_action("attack", 0.3)` (and `cast`, `mine`, `hurt`, `die`, `dash`). The poses are procedural placeholders; when the doc's keyed poses exist, replace `pose()` — the animation names and the API stay.

## PlayerArmor
`PlayerArmor` (Node) is added as a child of the player and does all per-frame armor work, so `player.gd` gains one line here:
- builds the `CharacterRig` under the player, mirrors it with `player.facing`, picks and plays the animation every physics frame;
- task 38: dresses the armor layer whenever `player.equipment.changed` fires;
- task 39: ticks `ArmorEffects`, fires the timed events (`tick_0_5s`, `tick_1s`, `tick_20s`), shows the effects layer, handles **F** (`armor_ability`, added to the InputMap if your keybind system does not define it — make it rebindable in your settings menu), and draws the HUD line;
- `context()` builds the ArmorEffects context from the player (hp/mana ratios read from `player.hp`, `player.max_hp`, `player.mana`, `player.max_mana` when those exist; depth; still time; grounded).

38 and 39 are loaded by path, so after this task alone the rig runs and simply has nothing to dress.

## When the body sheet from 15 lands
Draw the body into the rig instead of the old sprite: set `rig.part("body", bone).texture` for each body part, make the rig always visible, and hide `player.sprite`. Hair and clothing go in their layers the same way.

## Files created
- `scripts/entities/character_rig.gd` — `CharacterRig`
- `scripts/entities/player_armor.gd` — `PlayerArmor`
- `tests/rig_probe.gd`

## Files edited
- `scripts/entities/player.gd` — in `_ready()`, after `_build()`: `add_child(PlayerArmor.new())`
- `cline_tasks/tools/run_tests.sh` — `rig_probe:38:37`

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 37`
2. Import, then `godot --headless -s res://tests/rig_probe.gd`, then `run_tests.sh`.

## Done when
- `rig_probe` PASS >= 38 (51 after 38, 53 after 39): 48x72/50x74, layer order, 9 bones, 13 animations each posing the bones, facing, the animation picker, and — in the real game scene — the player owning a `PlayerArmor` and a `CharacterRig` that is hidden with nothing worn and shown and animating once armor is on.
- `perf_walk` still PASS; every other baseline unchanged; 0 SCRIPT ERROR on boot.

## Commit message
```
Task 37: CharacterRig — layered, boned player with 13 animations

The player gains a 48x72 feet-pivot rig (9 bones, body > hair > clothing >
armor > held > effects) driven by PlayerArmor, which also hosts the armor
overlays, set-bonus ticking, the F ability and the HUD line in later tasks.
```
""")


# ════════════════════════════════════ 38 ════════════════════════════════════

w("38_armor_overlays.md", """
# Task 38 — Armor overlays: the armor is visible on the player

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Task 37 must already be applied.

## What the user wants (read this before anything else)
What you wear shows on your character, in every animation, in its own colours — and a full warrior set reads broad and imposing, a mage set trailing and robed, a ranger set cloaked and lean, a summoner set layered and strange.

## How it works
**One shader, few textures.** An overlay PNG carries no colour; each pixel stores a shade index and a role:

| Channel | Meaning |
|---|---|
| R | shade index 0-5 (0, 51, 102, 153, 204, 255) |
| G | role: 0 base, 85 accent, 170 glow, 255 outline/void |
| A | coverage |

`assets/shaders/armor_palette.gdshader` rebuilds two 6-step ramps at runtime from the piece's `icon_color` and `icon_accent` — the same formula as the icon generator, so the worn armor matches its inventory icon. Uniforms: `base_color`, `accent_color`, `glow` (0-1 pulse for signature sets and visible effects), `shade` (0.72 on back limbs).

**Parts ride bones.** Each overlay is one of four parts, placed on the rig's bones (task 37), so it follows all 13 animations:

| Part | Size | Bone(s) | Top-left offset from the bone |
|---|---|---|---|
| head | 20x20 | head | (-11, -17) |
| body | 20x22 | torso | (-11, -13) |
| leg | 12x22 | leg_back, leg_front | (-6, 0) |
| foot | 16x13 | foot_back, foot_front | (-6, -3) |

**Which overlay.** 80 shared overlays — 4 classes x 5 designs x 4 parts (`<class>_<design>_<part>.png`), the same 5 designs as the icons — serve every T0-T4 set. The 24 signature sets (T5, NG+) have their own 96 (`<set_id>_<part>.png`), with glowing eyes and richer shapes. `armor_sets.json` stores each set's 4 paths; `ArmorSets.overlay_path(set_id, slot)` returns one. Base ore armor uses `warrior_0_*` in its own colour, so it shows too.

They are drawn in **profile** (the game is a side-scroller) by `tools/armor_art/overlays.py` with the project's pixr renderer.

`ArmorLayer.refresh(rig, equipment)` dresses all four slots; `PlayerArmor` calls it whenever the equipment changes. `ArmorLayer.set_glow(rig, v)` pulses everything worn.

## Files created
- `assets/armor/overlays/*.png` — 176 (80 shared + 96 custom)
- `assets/shaders/armor_palette.gdshader`
- `scripts/entities/armor_layer.gd` — `ArmorLayer`

## Files edited
- `cline_tasks/tools/run_tests.sh` — `rig_probe` minimum raised to 51

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 38`
2. Import, `rig_probe`, `run_tests.sh`.

## Done when
- `rig_probe` PASS >= 51: 80 shared + 96 custom overlays, every set's 4 paths resolve, part sizes, the shader loads, a full set dresses 6 parts (head, torso, 2 legs, 2 feet) with the palette material tinted by `icon_color`, the back leg is darker, signature sets wear their custom overlay and others their shared one, ore armor shows, empty slots hide.
- In game: wear any full set and the player wears it while walking, jumping and falling.

## Commit message
```
Task 38: armor overlays — worn armor drawn on the rig with a palette shader

176 profile overlays (80 shared per class and design, 96 for the signature
sets) ride the rig's bones; armor_palette.gdshader tints them from each
piece's icon_color and icon_accent, so the player matches the inventory icon.
```
""")


# ════════════════════════════════════ 39 ════════════════════════════════════

by_cat = collections.defaultdict(list)
for d in design:
    by_cat[d["category"]].append(d)
cat_tables = []
for cat in (1, 2, 3, 4):
    rows = ["| Class | Band | Set | Bonus | Trigger (exact) | Effect | Hook | Probe check |", "|---|---|---|---|---|---|---|---|"]
    for d in by_cat[cat]:
        rows.append("| %s | %s | %s | %s | %s | %s | %s | %s |" % (
            d["cls"], d["band"], d["name"], esc(d["bonus"]), esc(d["trigger"]), esc(d["effect"]),
            esc(d["hook"]), esc(d["test"])))
    cat_tables.append("### %s — %d sets\n\n%s" % (CATN[cat], len(by_cat[cat]), "\n".join(rows)))

w("39_set_bonuses.md", """
# Task 39 — Set bonuses: all 120 fire, all 24 abilities work

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 36, 40, 37, 38 must already be applied, and your combat system (11A-C).

## What the user wants (read this before anything else)
Every one of the 120 set bonuses must DO what its text says — a number, a flag or a trigger, never flavour — and the 24 signature sets get a superpower on **F**: a visible effect, a sound, a mechanical change, a cooldown.

## How it works
`ArmorEffects` (`scripts/combat/armor_effects.gd`) is one engine for all 120 bonuses. It reads each set's **mechanics** from `data/armor_sets.json` (generated from `tools/armor_art/mechanics.py`) and never touches the world itself:

- **combat asks it for numbers:** `effects.stat("melee_mult", ctx)` -> 1.15
- **combat tells it what happened:** `effects.on_event("player_hit", ctx)` -> a list of *intents*, e.g. `{"do": "reflect", "params": {"amount": 4}}`, which combat carries out
- **the F key:** `effects.activate(ctx)` -> one intent, or `{}` while cooling down
- **time:** `effects.advance(delta)` every physics frame (PlayerArmor does this) — buffs, stacks and cooldowns run on it

`PlayerEquipment` switches the engine to the active set; `PlayerArmor` (task 37) ticks it, fires `tick_0_5s` / `tick_1s` / `tick_20s`, shows `visual_on()` in the effects layer (`ArmorFx`), and binds F. Every intent is also emitted on the `intent(action, params)` signal for VFX and sound.

### The context (`ctx`)
Pass what you know; every key has a safe default, so a missing key never turns a bonus on by accident.

| Key | Meaning | Default |
|---|---|---|
| `hp_ratio`, `mana_ratio` | player HP / mana, 0-1 | 1.0 |
| `missing_hp_pct` | 100 x (1 - hp_ratio) | 0 |
| `still_time` | seconds the player has been standing still | 0 |
| `grounded` | on the floor | true |
| `floor_tile`, `near_tiles` | block id under the player; ids within 3 tiles | "", [] |
| `depth` | the player's depth | 0 |
| `target_id` | stable id of the enemy involved | none |
| `target_hp_ratio`, `target_boss`, `target_airborne` | the enemy hit | 1.0, false, false |
| `target_tags` | statuses on the enemy: `slowed`, `chilled`, `frozen`, `burning`, `throat_mark`, `deepsight_glow` | [] |
| `target_aggro_on_player` | is the enemy targeting the player | true |
| `target_distance`, `tiles_travelled` | distance to the enemy; projectile flight | 0 |
| `hit_from_front` | the hit came from the way the player faces | true |
| `enemies_within_4`, `friendlies_within_6` | counts | 0 |
| `minions_alive`, `minion_distance`, `minion_has_company`, `summon_distance` | minion state | 0, 99, false, 99 |
| `hp_lost_total` | HP lost since the last full heal, 0-1 | 0 |
| `roll` | force a chance roll (tests) | random |

## Hooking into combat — 10 call sites
This zip has no combat scripts, so these are the places to wire in **your** 11A-C code. `fx` = `player.equipment.effects`, `eq` = `player.equipment`. `PlayerArmor.context()` gives the player half of `ctx`; add the target keys.

1. **Outgoing melee damage** — x `fx.stat("melee_mult", ctx)` x `fx.stat("damage_mult", ctx)` x (1 + `eq.piece_stat("melee_damage")`). Fire `melee_hit` after the hit; apply any `damage_mult` intent (Bladesong's x2) to that hit.
2. **Spells** — damage x `magic_mult` x `damage_mult` x (1 + piece `magic_damage`); mana cost x `mana_cost_mult`; cast time / (`cast_speed_mult` + piece `cast_speed`). Fire `cast` before resolving (handle `empower`, `star`, `double_cast`), then `spell_hit` / `spell_crit` / `spell_kill`; `heal_cast` after a heal spell.
3. **Ranged** — fire `ranged_attack` before spawning the projectile (handle `empower`: `force_crit`, `mult`, `pierce`); pierce + `fx.stat("pierce")`; attack interval / `attack_speed_mult`; damage x `ranged_mult` x `damage_mult` x (1 + piece `ranged_damage`); crit chance + `crit_chance` + piece `crit_chance`; crit damage x `crit_damage_mult` x (1 + piece `crit_damage`). Then `ranged_hit` / `ranged_crit`.
4. **Minions** — damage x `minion_mult` x (1 + piece `minion_damage`); max HP x `minion_hp_mult` x (1 + piece `minion_hp`); speed x `minion_speed_mult`; attack interval / `minion_attack_speed_mult`; slots + `fx.stat("minion_slots")` + `eq.minion_slots_bonus()`; lifesteal = piece `minion_lifesteal`. Fire `minion_hit`, `minion_kill`, `minion_death`, `summon`.
5. **The player is hit** (`Combat.hit`, target = player), in this order: if `fx.has_flag("invulnerable")` -> 0. Fire `player_hit`; a `negate_hit` intent -> 0 damage. Damage x `incoming_mult`. Defense = `eq.total_defense(ctx)`. `fx.record_damage(final)` (Chronomancer's Loop). Carry out `reflect`, `yank`, `stagger_attacker`, `decoy`, `share_damage`.
6. **Kills** — `kill` for any kill credited to the player (plus `spell_kill` / `minion_kill` when that was the source).
7. **Player stats** (recalc on `eq.changed` and buffs) — max HP x `max_hp_mult` + piece `max_hp`; max mana x `max_mana_mult` + `max_mana` + piece `max_mana`; regen x `mana_regen_mult` x (1 + piece `mana_regen`); move speed x `speed_mult` x (1 + piece `move_speed`); jump x `jump_mult` x (1 + piece `jump_height`); knockback x (1 - `knockback_resist` - piece `knockback_resist`); dash distance x (1 + piece `dash_distance`).
8. **Movement** — fire `dash` when the player dashes; a `hover` intent with `replaces_dash` (Windstep) cancels the dash impulse.
9. **Hazards and control** — burning ground skips the player while `has_flag("immune_burning_ground")`; stuns skip while `has_flag("immune_stun")`; casting is uninterruptible while `has_flag("uninterruptible")`.
10. **Healing** — fire `full_heal` when HP reaches max (clears Fungal Lord's mushrooms).

### Intents combat carries out
| `do` | Params | What to do |
|---|---|---|
| `reflect` | amount | damage the attacker, ignoring its armor |
| `negate_hit` | — | this hit deals 0 |
| `yank` | tiles, time | pull the attacker toward the player |
| `stagger_attacker` | duration | stun the attacker briefly |
| `decoy` | life, radius | spawn a decoy; nearby enemies target it |
| `share_damage` | fraction | split that share of the hit across living minions |
| `heal` / `restore_mana` | amount or fraction | to the player |
| `buff`, `stack`, `stack_set`, `clear_stack` | — | handled inside ArmorEffects; play a VFX if you like |
| `apply_status` | status, mult/dps, duration, max_stacks | slowed / bleed / burning on the target |
| `root` | duration | the target cannot move |
| `link` | fraction, duration | copy that share of damage on the target to the nearest other enemy |
| `chain` | fraction, radius | a minion hit jumps to a second enemy |
| `cleanse` | count | remove debuffs from the heal target |
| `damage_area` | amount, radius, at | damage around the player (or the corpse) |
| `flee_area`, `taunt_area` | radius, duration | enemies flee / retarget the player |
| `spawn_aura`, `spawn_bloom`, `spawn_cloud`, `spawn_trail` | radius, dps/hps, life, slow | timed areas |
| `spawn_projectile` | homing, damage, range | a homing cinder |
| `star` | damage, radius | a falling star at the cursor |
| `empower`, `damage_mult`, `double_cast` | force_crit, mult, pierce, mana_cost_mult | modify the attack being made |
| `give_ammo` | count | add the equipped ammo |
| `mark_nearest`, `reveal` | radius, tag | add `throat_mark` / `deepsight_glow` to enemies (and outline them) |
| `hover` | duration, gravity, replaces_dash | Windstep |
| `heal_minions`, `heal_minions_radius` | fraction / amount, radius | minion healing |
| `free_summon` | — | the next summon costs no mana |
| `minion_hp_mult` | mult | the minion being summoned |
| `hatch` | life, eggs, refill | a temporary minion that uses no slot |

Abilities (from `activate`): `stun_area`, `taunt_area`, `grasp`, `whirlwind`, `roar`, `plant_standard`, `power_zone`, `freeze_area`, `meteors`, `rewind_damage` (heal `params.amount`), `singularity`, `unmaking`, `charge_shots`, `ghost_dash`, `arrow_storm`, `hunters_mark`, `blade_rain`, `summon`, `minion_titan`, `soul_harvest`, `bone_wall`, `plague`, `return_minions`. Each one's params are in `36_INDEX.md`, "The 24 signature abilities". On activation also: play the ability sound, `ArmorLayer.set_glow(rig, 1.0)` fading over 0.5 s, and `PlayerArmor.play_action("cast", 0.4)` (done for you).

### Flags
`invulnerable`, `immune_stun`, `uninterruptible`, `soul_harvest` (timed, from abilities), `immune_burning_ground`, `minion_phase` (minions ignore terrain collision).

## The 120 bonuses by category

%s

## Testing
`tests/set_bonus_probe.gd` gives **one check per set (120)**. Each set's `probe` steps in `armor_sets.json` were generated by an independent Python evaluator (`mechanics.py`) and are replayed against the GDScript engine: stat values with the condition met and not met, scaled bonuses at three levels, stacks to their cap and back to zero, timed buffs on and off, triggers that must and must not fire, chance rolls, per-target cooldowns, every-Nth counters, the F ability firing, refusing during its cooldown and firing again after, and visual effects toggling. A pass means two separate implementations agree on every number. Plus: 20 T5 + 4 NG+ abilities, 24 different names, T5 cooldowns 30-90 s, NG+ 30 s, NG+ persistent cosmetics, and the hand-off through `PlayerEquipment` (Throne-Bound's +3 defense, Warlord's Call and its cooldown).

After wiring combat, add one check per hook to your combat probes (for example: a hit taken with Ironclad Guard worn damages the attacker by 4).

## Files created
- `scripts/combat/armor_effects.gd` — `ArmorEffects`
- `scripts/entities/armor_fx.gd` — `ArmorFx`, the effects-layer node
- `tests/set_bonus_probe.gd`

## Files edited
- `cline_tasks/tools/run_tests.sh` — `set_bonus_probe:136:39`, `rig_probe` minimum raised to 53
- your combat scripts — the 10 hooks above (by hand)

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 39`
2. Import, `set_bonus_probe`, `rig_probe`, `run_tests.sh`.
3. Wire the 10 hooks into your combat, one at a time, re-running your combat probes after each.

## Done when
- `set_bonus_probe` PASS >= 136, `rig_probe` >= 53, every baseline unchanged.
- In game, with combat wired: wear Ironclad Guard and attackers take 4 per hit; wear Void Chained Warlord, press F, enemies within 8 tiles stop for 2 s and the HUD shows the 90 s cooldown.

## Commit message
```
Task 39: set bonuses — ArmorEffects runs all 120 bonuses and 24 F abilities

One data-driven engine for every class set bonus: stat multipliers, triggers,
visible effects and signature abilities, exposed to combat as numbers and
intents. The effects layer shows visual bonuses; set_bonus_probe checks every
set against an independent Python evaluator.
```
""" % "\n\n".join(cat_tables))

print("wrote 6 task files to", TASKS)
