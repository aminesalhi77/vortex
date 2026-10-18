# SB-03b — Armor on the HD characters

**Goal:** worn armor looks like real armor on every race: the chest piece switches the body to its set's armor look (`data/armor_looks.json`), recoloured in that set's colours; legs and boots recolour their parts; helmets are drawn from the headwear parts. Stats, set bonuses, icons and slots are untouched.

## Read first
`data/armor_looks.json`, `scripts/entities/character_sprite.gd` (`set_armor_look`, `set_armor_colors`, `set_headwear`), `scripts/main.gd` `_update_armor_visuals()` and `_color_to_ramp()`, `cline_tasks/starbound_pack/ART_PROMPTS.md` §10, SB-03.

## Rules
- Chest piece of set S → `look = armor_looks.set_look[S]` (`<class>_<style>`). If S is in `special_sets`: `look.set_armor_look("unique_" + S, class_look)`, else `look.set_armor_look(class_look)`. No chest piece → `set_armor_look("")`. `CharacterSprite` already falls back: unique → class look → class style 0 → the character's outfit.
- Armor items that are not in any set (copper, iron … in `data/items.json`): use `armor_looks.basic_armor.look` with their own icon colours.
- Colours (`armor_looks.recolor`): chest main → `cloth_main`, chest accent → `cloth_trim`; legs main → `cloth_bottom`; boots main → `leather`; helmet main → `metal`, accent → `cloth_trim` (only while a helmet is worn). Pieces from different sets mix (each recolours its own slots).
- Helmet piece of set H → `set_headwear("helmet_" + set_look[H], mode)` with mode `partial` for the looks listed in `helmet_hair_mode.partial` (hats), else `hidden` (hoods, full helms). If that headwear part is not installed, draw nothing (hair stays).
- **Ramps:** replace `_color_to_ramp()` (it lightens both ends, which flattens shading) with the hue-shifted ramp of `docs/skills/character-customization.md` (6 shades, darkest first, shadows toward blue, highlights toward yellow). The same function is in `cline_tasks/starbound_pack/tools/sbclean.py` → `ramp_from()`; port it to GDScript as `CharacterData.ramp_from_color(hex) -> Array`.

## Steps
1. In `_update_armor_visuals()`, add the `body.look` branch implementing the rules (keep the old rig branch for the fallback).
2. Vanity-ready: read the pieces through one function `_visible_armor(slot) -> String` that returns the equipped item id today; a cosmetic slot can override it later without touching the rest.
3. `sbclean.py install` names: armor looks install as `<race>_<gender>_armor_<class>_<style>` and `<race>_<gender>_unique_<set_id>`; helmets: `install-parts headwear all ... --names helmet_<class>_0,...,helmet_<class>_4`. Add these lines to the SB-02 procedure table.
4. Probe `tests/armor_look_probe.gd`:
   - every one of the 120 sets maps to a look; every special set resolves (fallback ok);
   - equipping a chest piece changes `look.armor_look` and palette rows 14/15 to the set's ramps; removing it restores the outfit and the native rows;
   - mixed pieces: chest from set A + legs from set B → row 14 from A, row 16 from B;
   - a helmet sets `hair_mode` (`partial` for hats, `hidden` otherwise) and restores `full` when removed;
   - with no armor art installed nothing crashes and the outfit is shown recoloured.

## Done when
F5: equip a full set, a mixed set and a helmet; the character changes look and colours, both facings, every animation. Probe green, ALL GREEN, boot clean.
