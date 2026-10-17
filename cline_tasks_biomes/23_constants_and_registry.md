# Task 23 — Constants and registry: every id, name and knob of the pack (audit)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Run it twice:** at the end of 14c (phase 3) and at the end of the pack. It changes nothing; it proves every name the pack uses resolves. **One Cline chat.**

---

## CONTEXT

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

This file is the single list of everything the pack registers. Task 09 makes the changes; this task checks them against the tree. Append-only rules: never renumber a tile id, a wall id, an item id, a biome `num` or a pass name.

### Tile ids: blocks 97–106 (all art already in the tree)

| Id | Const | Art (`assets/tiles/vortex/`) | Hardness | Min tier | Merge family | Drops | Wall |
|---|---|---|---|---|---|---|---|
| 97 | `T_FLOWER_GRASS` | `flower_grass_16x16[_v1\|_v2].png` (existing) | 0.30 | 0 | soil | `dirt` | — (grass) |
| 98 | `T_CRACKED_STONE` | `cracked_stone_16x16[_v1\|_v2].png` (existing) | 0.70 | 0 | stone | `cracked_stone` | 140 |
| 99 | `T_COBBLESTONE` | `cobblestone_16x16[_v1\|_v2].png` (existing) | 0.90 | 0 | stone | `cobblestone` | 141 |
| 100 | `T_AETHER_GRASS` | `aether_grass_16x16[_v1\|_v2].png` (existing) | 0.40 | 0 | aether | `aether_soil` | — (grass) |
| 101 | `T_AETHER_SOIL` | `aether_soil_16x16[_v1\|_v2].png` (existing) | 0.40 | 0 | aether | `aether_soil` | 143 |
| 102 | `T_SKYSTONE` | `skystone_16x16[_v1\|_v2].png` (existing) | 1.20 | 1 | skystone | `skystone` | 144 |
| 103 | `T_SKYSTONE_BRICK` | `skystone_brick_16x16[_v1\|_v2].png` (existing) | 1.20 | 1 | — | `skystone_brick` | 145 |
| 104 | `T_STARBRASS_PLATE` | `starbrass_plate_16x16[_v1\|_v2].png` (existing) | 1.50 | 2 | — | `starbrass_plate` | 146 |
| 105 | `T_SUNGLASS` | `sunglass_16x16[_v1\|_v2].png` (existing) | 0.30 | 0 | — (emits light r 6) | `sunglass` | — (glass/light) |
| 106 | `T_RAIN_CLOUD` | `rain_cloud_16x16[_v1\|_v2].png` (existing) | 0.30 | 0 | cloud | `rain_cloud` | — (cloud) |

Every one is also: a `Constants.PALETTES` entry (top = mean colour of its art, side = top × 0.62), `Constants.tile_name()`, `Constants.TILE_BY_NAME` (so biomes.json can name it), `Constants.BIOME_TILES`, `TileGenerator.TYPES` + `IMAGE_TILES`, `ItemRegistry.TILE_ITEMS` (drop), and `data/smooth_rules.json` `constants_tile_ids` (so the smooth renderer uses its existing piece sheet).

**107–126: reserved for future blocks** (14g/14j ruin bricks, the two evil biomes). Block ids must stay ≤ `Constants.MAX_BLOCK_ID` (126): the renderer's smooth key is 7 bits per id.

### Tile ids: walls 127–146

| Id | Const | Art | Item (`places_wall`, placeable, stack 999) | Recipe (workbench) |
|---|---|---|---|---|
| 127 | `T_SANDSTONE_WALL` | `sandstone_wall_16x16[_v1\|_v2].png`, `items/sandstone_wall_item.png` | `sandstone_wall_item` | 1 `sandstone` → 4 |
| 128 | `T_HARDENED_SAND_WALL` | `hardened_sand_wall_16x16[_v1\|_v2].png`, `items/hardened_sand_wall_item.png` | `hardened_sand_wall_item` | 1 `hardened_sand` → 4 |
| 129 | `T_SNOW_WALL` | `snow_wall_16x16[_v1\|_v2].png`, `items/snow_wall_item.png` | `snow_wall_item` | 1 `snow` → 4 |
| 130 | `T_ICE_WALL` | `ice_wall_16x16[_v1\|_v2].png`, `items/ice_wall_item.png` | `ice_wall_item` | 1 `ice` → 4 |
| 131 | `T_ICE_STONE_WALL` | `ice_stone_wall_16x16[_v1\|_v2].png`, `items/ice_stone_wall_item.png` | `ice_stone_wall_item` | 1 `ice_stone` → 4 |
| 132 | `T_SLATE_WALL` | `slate_wall_16x16[_v1\|_v2].png`, `items/slate_wall_item.png` | `slate_wall_item` | 1 `slate` → 4 |
| 133 | `T_GRANITE_WALL` | `granite_wall_16x16[_v1\|_v2].png`, `items/granite_wall_item.png` | `granite_wall_item` | 1 `granite` → 4 |
| 134 | `T_LIMESTONE_WALL` | `limestone_wall_16x16[_v1\|_v2].png`, `items/limestone_wall_item.png` | `limestone_wall_item` | 1 `limestone` → 4 |
| 135 | `T_MARBLE_WALL` | `marble_wall_16x16[_v1\|_v2].png`, `items/marble_wall_item.png` | `marble_wall_item` | 1 `marble` → 4 |
| 136 | `T_BASALT_WALL` | `basalt_wall_16x16[_v1\|_v2].png`, `items/basalt_wall_item.png` | `basalt_wall_item` | 1 `basalt` → 4 |
| 137 | `T_OBSIDIAN_WALL` | `obsidian_wall_16x16[_v1\|_v2].png`, `items/obsidian_wall_item.png` | `obsidian_wall_item` | 1 `obsidian` → 4 |
| 138 | `T_MUD_WALL` | `mud_wall_16x16[_v1\|_v2].png`, `items/mud_wall_item.png` | `mud_wall_item` | 1 `mud` → 4 |
| 139 | `T_CLAY_WALL` | `clay_wall_16x16[_v1\|_v2].png`, `items/clay_wall_item.png` | `clay_wall_item` | 1 `clay` → 4 |
| 140 | `T_CRACKED_STONE_WALL` | `cracked_stone_wall_16x16[_v1\|_v2].png`, `items/cracked_stone_wall_item.png` | `cracked_stone_wall_item` | 1 `cracked_stone` → 4 |
| 141 | `T_COBBLESTONE_WALL` | `cobblestone_wall_16x16[_v1\|_v2].png`, `items/cobblestone_wall_item.png` | `cobblestone_wall_item` | 1 `cobblestone` → 4 |
| 142 | `T_MOSS_STONE_WALL` | `moss_stone_wall_16x16[_v1\|_v2].png`, `items/moss_stone_wall_item.png` | `moss_stone_wall_item` | 1 `moss_stone` → 4 |
| 143 | `T_AETHER_SOIL_WALL` | `aether_soil_wall_16x16[_v1\|_v2].png`, `items/aether_soil_wall_item.png` | `aether_soil_wall_item` | 1 `aether_soil` → 4 |
| 144 | `T_SKYSTONE_WALL` | `skystone_wall_16x16[_v1\|_v2].png`, `items/skystone_wall_item.png` | `skystone_wall_item` | 1 `skystone` → 4 |
| 145 | `T_SKYSTONE_BRICK_WALL` | `skystone_brick_wall_16x16[_v1\|_v2].png`, `items/skystone_brick_wall_item.png` | `skystone_brick_wall_item` | 1 `skystone_brick` → 4 |
| 146 | `T_STARBRASS_WALL` | `starbrass_wall_16x16[_v1\|_v2].png`, `items/starbrass_wall_item.png` | `starbrass_wall_item` | 1 `starbrass_plate` → 4 |

Every wall is also: `Constants.WALL_IDS` (so `is_wall()` is true and `is_solid()` false), `PALETTES` (from `make_biome_tiles.py --palettes`), `tile_name()`, `TILE_BY_NAME`, `TileGenerator.TYPES` + `IMAGE_TILES`, `ItemRegistry.WALL_ITEMS`. The seven existing walls 90–96 are added to `TILE_BY_NAME` only (no other change).

No wall for: grass (flower_grass, aether_grass), sunglass (glass, a light), rain_cloud (cloud), and the 7 materials that already have one (dirt, stone, dark_stone, crystal_rock, fungal_rock, ash_stone, voidstone).

### Items (28, `data/items_catalog.json`) and recipes (20, `data/recipes.json`)
- 8 block items: `cracked_stone`, `cobblestone`, `aether_soil`, `skystone`, `skystone_brick`, `starbrass_plate`, `sunglass`, `rain_cloud` (category `"block"`, stack 999, icon from `make_biome_tiles.py`; placed through `ItemRegistry.TILE_ITEMS` like every block item).
- 20 wall items: the column above (`places_wall`, `"placeable"`, stack 999).
- 20 recipes: `<wall>_item`, 1 block → 4 walls, `station: "workbench"`, `unlocked_by_default: true` (the same shape as 44c's seven).

### Biome nums (`data/biomes.json`, `WorldGrid.biome` / `biome_cells`)

| num | id | kind | name | where / what |
|---|---|---|---|---|
| 0 | `verdant` | surface | Verdant Hills | surface, spawn_and_filler |
| 1 | `wildwood` | surface | Wildwood | surface, special |
| 2 | `dunes` | surface | Sunwrack Dunes | surface, special |
| 3 | `frostreach` | surface | Frostreach | surface, big |
| 4 | `mirefen` | surface | Mirefen | surface, big |
| 5 | `crag` | surface | Greyspire Crags | surface, special |
| 6 | `ocean` | surface | Saltmarch Coast | surface, edges |
| 7 | `sky_islands` | sky | Sky Islands | sky |
| 8 | `space` | sky | Space | sky |
| 9 | `rootways` | root | Rootways | root under verdant (topsoil) |
| 10 | `hollow_roots` | root | Hollow Roots | root under wildwood (column) |
| 11 | `buried_halls` | root | Buried Halls | root under dunes (ellipse) |
| 12 | `rime_caverns` | root | Rime Caverns | root under frostreach (column) |
| 13 | `drowned_hollows` | root | Drowned Hollows | root under mirefen (column) |
| 14 | `granite_deeps` | root | Granite Deeps | root under crag (column) |
| 15 | `tidecaves` | root | Tidecaves | root under ocean (shore) |
| 16 | `stoneworks` | region | Stoneworks | stonebeds region, default |
| 17 | `old_mines` | region | Old Mines | stonebeds region |
| 18 | `silkveil_nests` | region | Silkveil Nests | stonebeds region |
| 19 | `bone_pits` | region | Bone Pits | stonebeds region |
| 20 | `echo_chasms` | region | Echo Chasms | stonebeds region |
| 21 | `shardfields` | region | Shardfields | crystal region, default |
| 22 | `amethyst_deeps` | region | Amethyst Deeps | crystal region |
| 23 | `prism_lakes` | region | Prism Lakes | crystal region |
| 24 | `singing_hollows` | region | Singing Hollows | crystal region |
| 25 | `mycelial_wastes` | region | Mycelial Wastes | fungal region, default |
| 26 | `glowcap_forest` | region | Glowcap Forest | fungal region |
| 27 | `rot_marsh` | region | Rot Marsh | fungal region |
| 28 | `chitin_hive` | region | Chitin Hive | fungal region |
| 29 | `cinder_wastes` | region | Cinder Wastes | ash region, default |
| 30 | `basalt_colonnade` | region | Basalt Colonnade | ash region |
| 31 | `magma_sea` | region | Magma Sea | ash region |
| 32 | `charred_forest` | region | Charred Forest | ash region |
| 33 | `forge_ruins` | region | Forge Ruins | ash region |
| 34 | `obsidian_spires` | region | Obsidian Spires | ash region |
| 35 | `silent_expanse` | region | Silent Expanse | mouth region, default |
| 36 | `impossible_gardens` | region | Impossible Gardens | mouth region |
| 37 | `void_reefs` | region | Void Reefs | mouth region |
| 38 | `marble_vaults` | pocket | Marble Vaults | stonebeds pocket |
| 39 | `limestone_grottos` | pocket | Limestone Grottos | stonebeds pocket |
| 40 | `geode_halls` | pocket | Geode Halls | crystal pocket |
| 41 | `quartz_gardens` | pocket | Quartz Gardens | crystal pocket |
| 42 | `spore_groves` | pocket | Spore Groves | fungal pocket |
| 43 | `mycelium_lakes` | pocket | Mycelium Lakes | fungal pocket |
| 44 | `basalt_pools` | pocket | Basalt Pools | ash pocket |
| 45 | `magma_pockets` | pocket | Magma Pockets | ash pocket |
| 46 | `throne_buried_king` | set_piece | Throne of the Buried King | arena of `buried_king` |
| 47 | `iron_forge` | set_piece | Iron Forge | arena of `iron_congregation` |
| 48 | `choir_sanctum` | set_piece | Choir Sanctum | arena of `the_choir` |
| 49 | `forgotten_vault` | set_piece | Forgotten Vault | arena of `forgotten_king` |
| 50 | `drowned_sea` | set_piece | The Drowned Sea | arena of `drowned_choir_below` |
| 51 | `rotmothers_hive` | set_piece | Rotmother's Hive | arena of `the_rotmother` |
| 52 | `hive_mothers_nest` | set_piece | Hive Mother's Nest | arena of `hive_mother` |
| 53 | `keepers_bridge` | set_piece | Keeper's Bridge | arena of `mouths_keeper` |
| 54 | `singed_chamber` | set_piece | Singed Chamber | arena of `singed_one` |
| 55 | `the_throat` | set_piece | The Throat | arena of `the_mouth` |
| 56 | `nine_wells` | set_piece | The Nine Wells | the Wells |
| 57 | `hum_rifts` | set_piece | Hum Rifts | cross-layer rifts |

58–63: reserved (a later pack; the two evil biomes go here). 255 = `BIOME_NONE`. A biome grid cell is one byte.

Every entry carries `"spreads": false, "converts": [], "weakness": ""` (B1).

### Passes (pass names are seeds: frozen)

| Order | Name | File | Phase | Task | New / hook |
|---|---|---|---|---|---|
| 1 | reset | p01_reset.gd | 1 | — | |
| 2 | **biome_layout** | p06_biome_layout.gd | 2 | 01 | new |
| 3 | heightmap | p02_heightmap.gd | 1 | 02 | extended (biome shapes) |
| 4 | layer_lines | p03_layer_lines.gd | 1 | — | |
| 5 | **biome_grid** | p07_biome_grid.gd | 2 | 06 | new |
| 6 | **underground_regions** | p08_underground_regions.gd | 2 | 11 | new |
| 7 | **biome_roots** | p08a_biome_roots.gd | 2 | 10 | new |
| 8–9 | fill_columns, bedrock | p04, p05 | 1 | — | |
| 10–12 | topsoil_pockets, ore_bands, gems | p10, p11, p12 | 3 | 16 | hook: ore bias in `OreConfig.build_plan` |
| 13 | cave_plan | p13_cave_plan.gd | 4 | — | |
| 14 | **set_pieces** | p13a_set_pieces.gd | 4 | 13 | new |
| 15 | **hum_rifts** | p13b_hum_rifts.gd | 4 | 14 | new |
| 16 | **layer_pockets** | p13c_layer_pockets.gd | 4 | 12 | new |
| 17 | small_holes | p14 | 4 | — | |
| 18–19 | topsoil_caves, rock_caves | p15, p16 | 4 | 15 | hook: `styles = true` |
| 20–26 | canals, ravines, big_rooms, boss_rooms, wells, entrances, surface_tunnels | p16a … p09 | 4 / 2 | — | |
| 27 | pocket_rocks | p25 | 6 | — | |
| 28 | **biome_strata** | p21_biome_strata.gd | 5 | 03 | new |
| 29 | **biome_convert** | p22_biome_convert.gd | 6 | 10 | new |
| 30 | exposed_ore | p26 | 6 | — | |
| 31 | **sky_islands** | p36_sky_islands.gd | 9 | 05 | new |
| 32 | finalize | p40 | 11 | — | |
| 33 | walls | p41_walls.gd | 11 | 03, 10 | hook: biome walls |

### `WorldGenConfig` knobs (biome block, task 09)

| Const | Value | Used by |
|---|---|---|
| `GEN_VERSION` | 6 (was 5) | save header; every world changes |
| `BIOMES_PATH` | `res://data/biomes.json` | BiomeData |
| `BIOME_REF_WIDTH` | 13000.0 | widths in biomes.json are Medium tiles, scaled by world width / this |
| `BIOME_SPAWN_HALF` | 400 | spawn Verdant x −400…399 |
| `BIOME_FILLER_MIN` | 200 | Verdant fillers (scaled) |
| `BIOME_LAYOUT_TRIES` | 200 | side-assignment tries |
| `BIOME_HEIGHT_BLEND` | 120 | heightmap blend between biomes |
| `BIOME_BORDER_WOBBLE` / `_PERIOD` | 24.0 / 70.0 | surface biome borders (grid + strata) |
| `BIOME_BLEND` | 24 | dithered strata blend |
| `BIOME_CELL` | 4 | grid cell edge |
| `BIOME_NONE` | 255 | empty cell |
| `BIOME_FEATURE_SHAPES` | `["ridged", "coast"]` | recorded as heightmap features (W4) |
| `BIOME_VALLEY_HOST` | `"verdant"` | valleys only inside Verdant |
| `SEA_FILL_TILE` | `Constants.T_WATER` | sea fill |
| `REGION_SPLIT_WOBBLE` / `_PERIOD` | 45.0 / 300.0 | upper/lower band split |
| `REGION_BORDER_WOBBLE` / `_PERIOD` | 40.0 / 90.0 | region borders |
| `ROOT_WOBBLE_PERIOD` | 80.0 | root edges |
| `SET_PIECE_HALO` | (120, 40) | host region around an arena |
| `POCKET_TRIES` / `POCKET_LAYER_MARGIN` | 40 / 12 | pockets |
| `RIFT_START_GAP` / `RIFT_EASE` | 6 / 150.0 | Hum Rifts |
| `ORE_BIAS_SPREAD` | (60, 30) | extra biased clusters |
| `SKY_ISLAND_CLEARANCE` | 40 | island bottom above the ground |

### New scripts and classes
- `class_name BiomeData` — `scripts/world/gen/biome_data.gd` (task 04)
- `class_name BiomeEffects` — `scripts/world/biome_effects.gd` (task 18)
- `scripts/entities/biome_tracker.gd` (no class_name; a child "BiomeTracker" of the player, task 18)
- `tools/biome_map.gd` (task 07), `tests/biome_probe.gd` (08), `tests/biome_effects_probe.gd` (19)
- `WorldGrid.biome_cells`, `cell_w`, `cell_h`, `biome_at(x, z)`; `WorldData.biome_at`, `biome_id_at` (task 06)

---

## STEP 0 — INVESTIGATE

```bash
grep -cE "^const T_[A-Z_]+ := (9[7-9]|10[0-6])$" scripts/core/constants.gd
grep -cE "^const T_[A-Z_]+_WALL := (12[7-9]|13[0-9]|14[0-6])$" scripts/core/constants.gd
grep -cE "^const T_[A-Z_]+ := (10[7-9]|11[0-9]|12[0-6])$" scripts/core/constants.gd
grep -n "GEN_VERSION :=" scripts/world/gen/worldgen_config.gd
```
Expected: `10`, `20`, `0` (107–126 free), `GEN_VERSION := 6`.

## STEP 1 — Cross-check data against code

```bash
python3 - <<'PY'
import json, re
src = open("scripts/core/constants.gd").read()
ids = {m.group(1): int(m.group(2)) for m in re.finditer(r"^const (T_[A-Z0-9_]+) := (\d+)$", src, re.M)}
items = set()
def walk(x):
	if isinstance(x, dict):
		if isinstance(x.get("id"), str): items.add(x["id"])
		for v in x.values(): walk(v)
	elif isinstance(x, list):
		for v in x: walk(v)
for f in ["data/items_catalog.json", "data/items_catalog_14b.json", "data/items.json"]:
	walk(json.load(open(f)))
rec = {r["id"]: r for r in json.load(open("data/recipes.json"))["recipes"] if isinstance(r, dict)}
bad = []
for name, i in ids.items():
	if name.endswith("_WALL") and i >= 127:
		it = name[2:].lower() + "_item"
		if it not in items: bad.append("no item " + it)
		if it not in rec: bad.append("no recipe " + it)
		elif rec[it]["inputs"][0]["item_id"] not in items: bad.append("bad input " + it)
bio = json.load(open("data/biomes.json"))
def names(x):
	if isinstance(x, dict):
		for k, v in x.items():
			if isinstance(k, str) and k.startswith("T_"): yield k
			yield from names(v)
	elif isinstance(x, list):
		for v in x: yield from names(v)
	elif isinstance(x, str) and x.startswith("T_"): yield x
for n in set(names(bio)):
	if n not in ids: bad.append("biomes.json names unknown tile " + n)
print("bad:", bad)
PY
```
Expected: `bad: []`.

## STEP 2 — The probes that own these lists

```bash
godot --headless --path . --import
godot --headless -s res://tests/biome_probe.gd 2>&1 | grep -E " B[1-4] "
godot --headless -s res://tests/tiles_probe.gd 2>&1 | tail -3
godot --headless -s res://tests/smooth_probe.gd 2>&1 | tail -2
```
B1 (58 biomes, nums, reserved, evil fields), B2 (every tile/ore/audio/cave-style name resolves), B3 (10 blocks registered, ≤ 126), B4 (27 walls with item, recipe, art, palette, never solid): ok. tiles 7 / 0. smooth 4981 / 0.

## CONSTRAINTS

- Change nothing. If a check fails, report it with the output; the fix belongs to the task that owns the list (09 for ids/items/recipes, 04 for biomes.json).

## VERIFY

STEP 0 counts, STEP 1 `bad: []`, STEP 2 all ok.

## COMMIT

None (audit only).

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
