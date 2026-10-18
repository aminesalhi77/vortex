# SB-08 — Races and customisation data v4

**Goal:** the appearance data matches what the HD art can do: race, gender, outfit, hairstyle, beard, and every colour (with an "Original" choice that keeps the generated colours). Old saves load.

## Read first
`data/character_options.json`, `scripts/core/character_data.gd`, `data/races.json` (`looks`), `data/character_palettes.json`, `cline_tasks/starbound_pack/ART_PROMPTS.md` §3–§8, `data/character_art.json`.

## The new appearance block (version 4)
```json
{"version": 4, "gender": "male", "outfit": "wanderer", "hair": "windswept", "facial_hair": "none",
 "skin": "original", "hair_color": "original", "highlight_color": "none", "eye_color": "original",
 "top_color": "original", "trim_color": "original", "bottom_color": "original",
 "leather": "original", "metal": "original", "feature_color": "original"}
```
- `outfit` ∈ `wanderer, miner, robe, tribal, smith, voidsuit` (ART_PROMPTS §4); any race may wear any outfit; the creator offers only outfits that have an installed set for that race × gender (`CharacterSprite.find_set` fallback otherwise).
- `hair` ∈ the installed hair parts of `<race>_<gender>` (`data/character_art.json` → parts.hair), plus `bald`. The race lists in ART_PROMPTS §6 are the ids (snake_case).
- `facial_hair` ∈ installed beard parts of the race, plus `none`; races without a beard sheet (Elf, Alien) show no beard row.
- Colours: `original` or a ramp id from `character_palettes.json` (the existing per-race lists: skins, eye colours, feature colours; shared cloth / leather / metal lists).

## Steps
1. `character_options.json` v4: categories `outfit`, `hair`, `facial_hair` + the colour categories. Keep the old type categories in the file under `"legacy"` (the procedural fallback still reads them) but out of `tabs`.
2. `CharacterData`:
   - `default_appearance(race, gender)`: v4 block; defaults: outfit from `character_art.json.default_outfit[race]`, the first hair id of the race's list, `facial_hair: none`, every colour `original`.
   - migration v1/v2/v3 → v4 on load: keep gender, map colours that still exist, map `top`/`bottom` types to the closest outfit (`wanderer_tunic → wanderer`, `padded_jacket → miner`, `robe_top → robe`, `wrap_shirt → tribal`, `sleeveless_jerkin → smith`, `delver_vest → wanderer`), unknown hair → race default, keep the old fields under `appearance.legacy` so nothing is lost.
   - `palette_image()` is no longer used by `CharacterSprite` (it builds its own); leave it for the fallback rig.
3. Race identity lives in the art; keep `races.json` stats, traits and lore untouched. Add each race's `outfit_default` and `hair_list` from ART_PROMPTS §3 / §6 for the creator's ordering. (Race ids are already human, dwarf, elf, orc, demon, alien after SB-01b.)
4. **Randomize** (used by SB-09): pick an installed outfit, hair and beard; colours: 50 % `original`, else a harmonious scheme (the existing randomizer's contrast rule on top vs bottom lightness ≥ 0.15).
5. Probe `tests/appearance_v4_probe.gd`: defaults valid for 12 race × gender; every old save fixture (write 3: a 15a default, a fully customised v3, a v3 with unknown ids) migrates without errors and keeps gender / colours where possible; 1,000 randomized looks are valid and pass the contrast rule; appearance never changes stats (PlayerStats identical for 1,000 looks).

## Done when
Probe green, ALL GREEN, old saves load with the new look, boot clean.
