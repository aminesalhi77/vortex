# Task 14c-04 — `data/biomes.json` and its loader `BiomeData`

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 1 of 14c.** **Needs:** task 09 (tile and wall ids: biomes.json names `T_FLOWER_GRASS`, `T_SANDSTONE_WALL`… which must resolve).
**One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §6.1 ("every biome is data"). Every biome — surface, sky, root, region, pocket, set piece — is one entry in `data/biomes.json`, and every biome pass reads it through `BiomeData` (`scripts/world/gen/biome_data.gd`). Passes hold no biome-specific numbers; global knobs live in `WorldGenConfig` (the split 14b made for ores, D14b-4).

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

### Conventions (match the real tree)
- **Tiles are named by their `Constants` const** (`"T_SAND"`), like `data/ore_bands.json` does, and resolved with `Constants.tile_id()`. An unknown name is a `push_error`, never a silent air tile.
- **`num` is the stored id** (`WorldGrid.biome`, `WorldGrid.biome_cells`): append-only, never renumbered. Nums 0–57 are used; **58–63 are reserved** for a later pack.
- Every key that points elsewhere points at something that exists today (checked by `biome_probe` B2):
  - `music` → `data/audio_catalog.json` `music` keys (verdant, wildwood, dunes, frostreach, mirefen, crag, ocean, sky, stonebeds, crystal, fungal, ash, mouth)
  - `ambience` → `audio_catalog.json` `ambience` keys (verdant_day, old_mines, silkveil, glowcap, hum_rift, well_hum, …)
  - `background` → `SkyLayer.BIOME_FILES` keys (verdant_hills, forest, desert, tundra, topsoil, stonebeds, crystal, fungal, ash, mouth). Mirefen, Crag, Coast have no painting of their own yet and use `verdant_hills`/`forest`.
  - `enemy_pool` → `EnemySpawner.BIOME_POOLS` keys (verdant_hills, topsoil_caves, stonebeds, crystal_caverns, fungal_deeps, ash_halls, the_mouth). No new pools are created; the design's `frostreach_surface`-style names would point at nothing.
  - `ore_bias` keys → `data/ore_bands.json` `"ore"` ids (coal, iron, silver, gold, amethyst, resonance, …).
  - `cave_style` → a key of the file's own `cave_styles` table.
- **Evil-biome readiness:** every entry carries `"spreads": false`, `"converts": []`, `"weakness": ""`. A later pack flips them for its two biomes; nothing in this pack reads them.

### Every field

| Field | Kinds | Meaning |
|---|---|---|
| `id`, `num`, `kind`, `name`, `map_color` | all | identity; `map_color` paints the debug map and the 14i preview |
| `spreads`, `converts`, `weakness` | all | reserved (above) |
| `lore`, `light`, `hazards`, `rewards` | all | design notes for later tasks (14g/14j/15+); no code reads them yet |
| `music`, `ambience`, `background`, `enemy_pool` | all | runtime hooks (task 18) |
| `effects` | all | runtime effects (task 18): `floor_friction`/`accel`/`move_mult` `{tile: mult}`, `gravity_mult`, `max_fall_mult` |
| `ore_bias` | all | `{ore id: multiplier}` read by the ore planner (task 16); missing = 1.0 |
| `cave_style` | all | worm style name (task 15) |
| `layout` | surface | `width` [min, max] Medium tiles; `count` per size (test/small/medium/large/massive); `role` spawn_and_filler / special / big / edges |
| `terrain` | surface | `shape` hills/flat/dunes/ridged/coast, `base`, `amp`, `period`, optional `snow_cap` (task 02) |
| `strata` | surface | `top`, `soil_depth`, `soil`, `subsoil`, `stone` mixes `[[tile, weight]…]`, `pockets` {band, share, tiles}, `cave_skin` (task 03) |
| `walls` | all | surface `{soil, stone}`; root `{root}`; region `{region}`; pocket `{pocket}`; `""` = keep the layer's wall |
| `liquids` | surface | `sea_fill` (still water up to SEA_LEVEL), `ponds` (for 14f) |
| `trees` | surface | for 14g decoration (TreeLayer); not read in this pack |
| `root` | surface: id string; root: object | surface: which root biome lives under it. Root object: `parent`, `shape` column/ellipse/shore/topsoil, `width_mult`, `wobble`, `bottom`, `taper`, `blocks`, ellipse `center_depth`/`height`/`extra_width` (task 10) |
| `sky` | sky | islands: `z`, `count`, `width`, `thickness`, `min_gap`, `jitter`, `ground_clearance`, `edge_margin`, `shrine_every`, `pool_chance`, `blocks`; space: `z_min`, `shards_per_1000`, `shard_size`, `block` (task 05) |
| `region` | region | `layer`, `weight`, `width`, `default`, `features` [blobs/geodes/columns] (task 11) |
| `pocket` | pocket | `layer`, `size`, `per_2600`, `min_gap`, `shell`, `core`, `liquid` (task 12) |
| `set_piece` | set piece | `boss_room` (an id of `WorldGenConfig.BOSS_ROOMS`), `host`, `size`, `boss`; or `wells`/`rifts` (tasks 13, 14) |

Top level: `version`, `none` (255 = unpainted grid cell), `reserved_nums`, `cell` (4), `convertible` (the only tiles any biome pass may replace), `cave_styles`.

### All 58 biomes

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

---

## STEP 0 — INVESTIGATE

```bash
python3 -c "import json;print(json.load(open('data/audio_catalog.json'))['music'].keys())"
grep -n '^\t"[a-z_]*": "res://assets/reference/backgrounds' scripts/world/sky_layer.gd
grep -n '^\t"[a-z_]*":  *\[' scripts/combat/enemy_spawner.gd
grep -n '"T_FLOWER_GRASS"\|"T_SANDSTONE_WALL"\|"T_STARBRASS_WALL"' scripts/core/constants.gd
ls data/biomes.json 2>&1
```
Expected: the music/background/pool keys listed above; the three `TILE_BY_NAME` entries exist (task 09); `data/biomes.json` does not exist yet.

---

## STEP 1 — Put `data/biomes.json` in place

```bash
cp cline_tasks_biomes/20_data_files/data/biomes.json data/biomes.json
```
(or run `python3 cline_tasks_biomes/20_data_files/merge_biome_data.py`, which also does it). Its top level:

```json
{
	"version": 1,
	"_comment": "Every biome of tasks 14c/14d (design: 14_biomes_UPDATED.md). 'num' is the id stored in WorldGrid.biome and WorldGrid.biome_cells: append-only, never renumber. Tile names are Constants const names (resolved with Constants.tile_id). Ore names are data/ore_bands.json 'ore' ids. music/ambience are data/audio_catalog.json keys, background is a SkyLayer.BIOME_FILES key, enemy_pool is an EnemySpawner.BIOME_POOLS key.",
	"none": 255,
	"reserved_nums": [
		58,
		63
	],
	"_reserved_comment": "nums 58-63 are kept free for a later pack; biomes there will set spreads/converts/weakness.",
	"cell": 4,
	"convertible": [
		"T_DIRT",
		"T_STONE",
		"T_DARK_STONE",
		"T_DEEP_STONE",
		"T_CAVE_GRAVEL",
		"T_GRAVEL",
		"T_CLAY",
		"T_MOSS_STONE",
		"T_CRYSTAL_ROCK",
		"T_FUNGAL_ROCK",
		"T_ASH_STONE",
		"T_VOIDSTONE",
		"T_LIMESTONE",
		"T_GRANITE",
		"T_SLATE",
		"T_MARBLE",
		"T_MYCELIUM",
		"T_SPORE_SOIL",
		"T_BASALT",
		"T_MAGMA_ROCK"
	],
	"_convertible_comment": "Biome conversion (strata, roots, regions, pockets, rifts) only ever replaces these: the layer host rocks, plain soil and the pocket rocks of 14b. Ores, gems, deposits, liquids, well_stone, bedrock and air are never touched (WORLDGEN_PIPELINE.md D6).",
	"cave_styles": {
		"_comment": "Multipliers on the EXISTING worm carver (CaveCarver.worm), applied per worm by the biome at its start cell. No new carver.",
		"none": {
			"radius": 1.0,
			"vertical": 1.0,
			"length": 1.0,
			"branch": 1.0
		},
		"standard": {
			"radius": 1.0,
			"vertical": 1.0,
			"length": 1.0,
			"branch": 1.0
		},
		"worm_twist": {
			"radius": 0.85,
			"vertical": 1.2,
			"length": 1.15,
			"branch": 2.0
		},
		"vertical_shafts": {
			"radius": 1.0,
			"vertical": 1.8,
			"length": 0.9,
			"branch": 0.5
		},
		"wide_chambers": {
			"radius": 1.3,
			"vertical": 0.9,
			"length": 0.85,
			"branch": 1.0
		},
		"long_flat": {
			"radius": 1.05,
			"vertical": 0.35,
			"length": 1.3,
			"branch": 0.8
		},
		"angular": {
			"radius": 1.1,
			"vertical": 1.0,
			"length": 0.9,
			"branch": 1.5
		},
		"straight_shafts": {
			"radius": 0.9,
			"vertical": 0.25,
			"length": 1.4,
			"branch": 0.5
		},
		"many_small": {
			"radius": 0.75,
			"vertical": 1.0,
			"length": 0.7,
			"branch": 2.5
		},
		"sunken_pits": {
			"radius": 1.15,
			"vertical": 1.4,
			"length": 0.8,
			"branch": 1.0
		},
		"vertical_chasms": {
			"radius": 1.0,
			"vertical": 2.0,
			"length": 1.0,
			"branch": 0.6
		},
		"round_chambers": {
			"radius": 1.25,
			"vertical": 1.0,
			"length": 0.75,
			"branch": 1.0
		},
		"wide_flat": {
			"radius": 1.2,
			"vertical": 0.4,
			"length": 1.1,
			"branch": 1.0
		},
		"tall_vaults": {
			"radius": 1.2,
			"vertical": 1.5,
			"length": 0.9,
			"branch": 1.0
		},
		"tall_open": {
			"radius": 1.3,
			"vertical": 1.2,
			"length": 1.0,
			"branch": 1.0
		},
		"low_flooded": {
			"radius": 0.9,
			"vertical": 0.4,
			"length": 1.2,
			"branch": 1.2
		},
		"honeycomb": {
			"radius": 0.8,
			"vertical": 1.0,
			"length": 0.6,
			"branch": 3.0
		}
	}
}
```

The surface and sky entries (the ones 14c reads), verbatim:

```json
[
	{
		"id": "verdant",
		"num": 0,
		"kind": "surface",
		"name": "Verdant Hills",
		"map_color": "#6fae4f",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "Where every Vael city stood in the sun. Spawn is here.",
		"layout": {
			"width": [
				200,
				800
			],
			"count": {
				"test": 0,
				"small": 0,
				"medium": 0,
				"large": 0,
				"massive": 0
			},
			"role": "spawn_and_filler"
		},
		"terrain": {
			"shape": "hills",
			"base": 0,
			"amp": 18.0,
			"period": 320.0
		},
		"strata": {
			"top": [
				[
					"T_GRASS",
					0.85
				],
				[
					"T_FLOWER_GRASS",
					0.15
				]
			],
			"soil_depth": 10,
			"soil": [
				[
					"T_DIRT",
					1.0
				]
			],
			"subsoil": [
				[
					"T_DIRT",
					1.0
				]
			],
			"stone": [
				[
					"T_STONE",
					1.0
				]
			],
			"pockets": {
				"band": "subsoil",
				"share": 0.1,
				"tiles": [
					[
						"T_CLAY",
						0.6
					],
					[
						"T_GRAVEL",
						0.25
					],
					[
						"T_ROCK",
						0.15
					]
				]
			},
			"cave_skin": [
				[
					"T_MOSS_STONE",
					0.5
				]
			]
		},
		"walls": {
			"soil": "T_DIRT_WALL",
			"stone": "T_STONE_WALL"
		},
		"liquids": {
			"sea_fill": false,
			"ponds": "water"
		},
		"trees": {
			"type": "oak",
			"chance": 0.06
		},
		"root": "rootways",
		"ore_bias": {},
		"cave_style": "standard",
		"music": "verdant",
		"ambience": "verdant_day",
		"background": "verdant_hills",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [],
		"rewards": [
			"starter wood",
			"herbs",
			"first chests"
		],
		"effects": {}
	},
	{
		"id": "wildwood",
		"num": 1,
		"kind": "surface",
		"name": "Wildwood",
		"map_color": "#2f7a3a",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "Old forests that grew over the roads after the Silence.",
		"layout": {
			"width": [
				500,
				900
			],
			"count": {
				"test": 0,
				"small": 1,
				"medium": 2,
				"large": 3,
				"massive": 4
			},
			"role": "special"
		},
		"terrain": {
			"shape": "hills",
			"base": 0,
			"amp": 22.0,
			"period": 220.0
		},
		"strata": {
			"top": [
				[
					"T_GRASS",
					1.0
				]
			],
			"soil_depth": 12,
			"soil": [
				[
					"T_DIRT",
					1.0
				]
			],
			"subsoil": [
				[
					"T_DIRT",
					1.0
				]
			],
			"stone": [
				[
					"T_STONE",
					0.85
				],
				[
					"T_MOSS_STONE",
					0.15
				]
			],
			"pockets": {
				"band": "subsoil",
				"share": 0.12,
				"tiles": [
					[
						"T_MUD",
						0.7
					],
					[
						"T_GRAVEL",
						0.3
					]
				]
			},
			"cave_skin": [
				[
					"T_MOSS_STONE",
					0.6
				]
			]
		},
		"walls": {
			"soil": "T_DIRT_WALL",
			"stone": "T_MOSS_STONE_WALL"
		},
		"liquids": {
			"sea_fill": false,
			"ponds": "water"
		},
		"trees": {
			"type": "pine_autumn",
			"chance": 0.12
		},
		"root": "hollow_roots",
		"ore_bias": {},
		"cave_style": "standard",
		"music": "wildwood",
		"ambience": "wildwood",
		"background": "forest",
		"enemy_pool": "verdant_hills",
		"light": "dim canopy",
		"hazards": [
			"dark under the canopy"
		],
		"rewards": [
			"lots of wood"
		],
		"effects": {}
	},
	{
		"id": "dunes",
		"num": 2,
		"kind": "surface",
		"name": "Sunwrack Dunes",
		"map_color": "#e2b25c",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "A city-state that the sand swallowed in one season.",
		"layout": {
			"width": [
				700,
				1100
			],
			"count": {
				"test": 0,
				"small": 1,
				"medium": 2,
				"large": 2,
				"massive": 3
			},
			"role": "special"
		},
		"terrain": {
			"shape": "dunes",
			"base": 0,
			"amp": 14.0,
			"period": 160.0
		},
		"strata": {
			"top": [
				[
					"T_DUNE_SAND",
					1.0
				]
			],
			"soil_depth": 12,
			"soil": [
				[
					"T_SAND",
					1.0
				]
			],
			"subsoil": [
				[
					"T_SANDSTONE",
					1.0
				]
			],
			"stone": [
				[
					"T_HARDENED_SAND",
					1.0
				]
			],
			"pockets": {
				"band": "subsoil",
				"share": 0.15,
				"tiles": [
					[
						"T_SAND",
						1.0
					]
				]
			},
			"cave_skin": []
		},
		"walls": {
			"soil": "T_SANDSTONE_WALL",
			"stone": "T_HARDENED_SAND_WALL"
		},
		"liquids": {
			"sea_fill": false,
			"ponds": ""
		},
		"trees": {
			"type": "cactus",
			"chance": 0.03
		},
		"root": "buried_halls",
		"ore_bias": {
			"gold": 1.5
		},
		"cave_style": "standard",
		"music": "dunes",
		"ambience": "dunes_wind",
		"background": "desert",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [
			"heat (later)",
			"sand pits"
		],
		"rewards": [
			"gold"
		],
		"effects": {}
	},
	{
		"id": "frostreach",
		"num": 3,
		"kind": "surface",
		"name": "Frostreach",
		"map_color": "#e1f0fa",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "The cold came down from the north the year the Wells closed and never left.",
		"layout": {
			"width": [
				900,
				1300
			],
			"count": {
				"test": 1,
				"small": 1,
				"medium": 1,
				"large": 1,
				"massive": 1
			},
			"role": "big"
		},
		"terrain": {
			"shape": "hills",
			"base": 8,
			"amp": 17.0,
			"period": 140.0
		},
		"strata": {
			"top": [
				[
					"T_SNOW",
					1.0
				]
			],
			"soil_depth": 6,
			"soil": [
				[
					"T_SNOW",
					1.0
				]
			],
			"subsoil": [
				[
					"T_ICE",
					0.6
				],
				[
					"T_SNOW",
					0.4
				]
			],
			"stone": [
				[
					"T_ICE_STONE",
					0.7
				],
				[
					"T_SLATE",
					0.3
				]
			],
			"pockets": {
				"band": "stone",
				"share": 0.08,
				"tiles": [
					[
						"T_ICE",
						1.0
					]
				]
			},
			"cave_skin": []
		},
		"walls": {
			"soil": "T_SNOW_WALL",
			"stone": "T_ICE_STONE_WALL"
		},
		"liquids": {
			"sea_fill": false,
			"ponds": "ice"
		},
		"trees": {
			"type": "snowy_pine",
			"chance": 0.06
		},
		"root": "rime_caverns",
		"ore_bias": {
			"silver": 1.5,
			"iron": 1.2
		},
		"cave_style": "standard",
		"music": "frostreach",
		"ambience": "frost_wind",
		"background": "tundra",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [
			"ice slides"
		],
		"rewards": [
			"silver"
		],
		"effects": {
			"floor_friction": {
				"T_ICE": 0.15,
				"T_ICE_STONE": 0.15
			},
			"accel": {
				"T_ICE": 0.4,
				"T_ICE_STONE": 0.4
			}
		}
	},
	{
		"id": "mirefen",
		"num": 4,
		"kind": "surface",
		"name": "Mirefen",
		"map_color": "#5b6b3a",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "Flooded lowlands where a city's canals broke.",
		"layout": {
			"width": [
				1000,
				1400
			],
			"count": {
				"test": 1,
				"small": 1,
				"medium": 1,
				"large": 1,
				"massive": 1
			},
			"role": "big"
		},
		"terrain": {
			"shape": "flat",
			"base": -2,
			"amp": 4.0,
			"period": 90.0
		},
		"strata": {
			"top": [
				[
					"T_SWAMP_GRASS",
					1.0
				]
			],
			"soil_depth": 10,
			"soil": [
				[
					"T_MUD",
					1.0
				]
			],
			"subsoil": [
				[
					"T_CLAY",
					1.0
				]
			],
			"stone": [
				[
					"T_SLATE",
					0.6
				],
				[
					"T_STONE",
					0.4
				]
			],
			"pockets": {
				"band": "soil",
				"share": 0.05,
				"tiles": [
					[
						"T_WATER",
						1.0
					]
				]
			},
			"cave_skin": []
		},
		"walls": {
			"soil": "T_MUD_WALL",
			"stone": "T_SLATE_WALL"
		},
		"liquids": {
			"sea_fill": true,
			"ponds": "water"
		},
		"trees": {
			"type": "willow",
			"chance": 0.05
		},
		"root": "drowned_hollows",
		"ore_bias": {},
		"cave_style": "standard",
		"music": "mirefen",
		"ambience": "mirefen",
		"background": "forest",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [
			"mud slows"
		],
		"rewards": [
			"clay",
			"swamp herbs"
		],
		"effects": {
			"move_mult": {
				"T_MUD": 0.75,
				"T_SWAMP_GRASS": 0.75
			}
		}
	},
	{
		"id": "crag",
		"num": 5,
		"kind": "surface",
		"name": "Greyspire Crags",
		"map_color": "#8b8f99",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "Quarry mountains; the Hollin's ancestors cut stone here.",
		"layout": {
			"width": [
				300,
				600
			],
			"count": {
				"test": 0,
				"small": 1,
				"medium": 2,
				"large": 3,
				"massive": 4
			},
			"role": "special"
		},
		"terrain": {
			"shape": "ridged",
			"base": 60,
			"amp": 110.0,
			"period": 180.0,
			"snow_cap": 90
		},
		"strata": {
			"top": [
				[
					"T_ROCK",
					1.0
				]
			],
			"soil_depth": 4,
			"soil": [
				[
					"T_GRAVEL",
					1.0
				]
			],
			"subsoil": [
				[
					"T_ROCK",
					1.0
				]
			],
			"stone": [
				[
					"T_GRANITE",
					0.65
				],
				[
					"T_STONE",
					0.35
				]
			],
			"pockets": {
				"band": "stone",
				"share": 0.1,
				"tiles": [
					[
						"T_CRACKED_STONE",
						0.6
					],
					[
						"T_MARBLE",
						0.4
					]
				]
			},
			"cave_skin": []
		},
		"walls": {
			"soil": "T_GRANITE_WALL",
			"stone": "T_GRANITE_WALL"
		},
		"liquids": {
			"sea_fill": false,
			"ponds": ""
		},
		"trees": {
			"type": "pine",
			"chance": 0.03
		},
		"root": "granite_deeps",
		"ore_bias": {
			"iron": 1.3,
			"silver": 1.3,
			"gold": 1.3
		},
		"cave_style": "standard",
		"music": "crag",
		"ambience": "crag_wind",
		"background": "verdant_hills",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [
			"cliffs",
			"long falls"
		],
		"rewards": [
			"iron",
			"silver",
			"gold",
			"granite",
			"marble"
		],
		"effects": {}
	},
	{
		"id": "ocean",
		"num": 6,
		"kind": "surface",
		"name": "Saltmarch Coast",
		"map_color": "#2d6fb3",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "The edge of the world.",
		"layout": {
			"width": [
				300,
				300
			],
			"count": {
				"test": 2,
				"small": 2,
				"medium": 2,
				"large": 2,
				"massive": 2
			},
			"role": "edges"
		},
		"terrain": {
			"shape": "coast",
			"base": -44,
			"amp": 0.0,
			"period": 0.0
		},
		"strata": {
			"top": [
				[
					"T_SAND",
					1.0
				]
			],
			"soil_depth": 20,
			"soil": [
				[
					"T_SAND",
					1.0
				]
			],
			"subsoil": [
				[
					"T_SANDSTONE",
					1.0
				]
			],
			"stone": [
				[
					"T_STONE",
					0.7
				],
				[
					"T_LIMESTONE",
					0.3
				]
			],
			"pockets": {
				"band": "subsoil",
				"share": 0.08,
				"tiles": [
					[
						"T_GRAVEL",
						1.0
					]
				]
			},
			"cave_skin": []
		},
		"walls": {
			"soil": "T_SANDSTONE_WALL",
			"stone": "T_LIMESTONE_WALL"
		},
		"liquids": {
			"sea_fill": true,
			"ponds": "water"
		},
		"trees": {
			"type": "",
			"chance": 0.0
		},
		"root": "tidecaves",
		"ore_bias": {},
		"cave_style": "standard",
		"music": "ocean",
		"ambience": "ocean_waves",
		"background": "verdant_hills",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [
			"deep water"
		],
		"rewards": [
			"sand",
			"shells (later)"
		],
		"effects": {}
	},
	{
		"id": "sky_islands",
		"num": 7,
		"kind": "sky",
		"name": "Sky Islands",
		"map_color": "#a8d8f0",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "Pieces of the old cities that the Vortex threw upward and never let fall.",
		"sky": {
			"z": [
				3700,
				3840
			],
			"count": {
				"test": 2,
				"small": 5,
				"medium": 8,
				"large": 11,
				"massive": 15
			},
			"width": [
				40,
				90
			],
			"thickness": [
				10,
				22
			],
			"min_gap": 150,
			"jitter": 200,
			"ground_clearance": 40,
			"edge_margin": 360,
			"shrine_every": 3,
			"pool_chance": 0.4,
			"blocks": {
				"top": "T_AETHER_GRASS",
				"soil": "T_AETHER_SOIL",
				"core": "T_SKYSTONE",
				"shrine": "T_SKYSTONE_BRICK",
				"trim": "T_STARBRASS_PLATE",
				"lamp": "T_SUNGLASS",
				"pool": "T_RAIN_CLOUD"
			}
		},
		"walls": {
			"soil": "",
			"stone": ""
		},
		"ore_bias": {},
		"cave_style": "none",
		"music": "sky",
		"ambience": "sky_wind",
		"background": "verdant_hills",
		"enemy_pool": "verdant_hills",
		"light": "sun",
		"hazards": [
			"long falls"
		],
		"rewards": [
			"aether soil",
			"skystone",
			"shrine chests (14j)"
		],
		"effects": {}
	},
	{
		"id": "space",
		"num": 8,
		"kind": "sky",
		"name": "Space",
		"map_color": "#0b0d1e",
		"spreads": false,
		"converts": [],
		"weakness": "",
		"lore": "Above the islands the sky gives out. The stars are close.",
		"sky": {
			"z_min": 3880,
			"shards_per_1000": 0.6,
			"shard_size": [
				3,
				8
			],
			"block": "T_SKYSTONE",
			"edge_margin": 200
		},
		"walls": {
			"soil": "",
			"stone": ""
		},
		"ore_bias": {},
		"cave_style": "none",
		"music": "sky",
		"ambience": "space",
		"background": "verdant_hills",
		"enemy_pool": "verdant_hills",
		"light": "stars",
		"hazards": [
			"low gravity"
		],
		"rewards": [],
		"effects": {
			"gravity_mult": 0.4,
			"max_fall_mult": 0.6
		}
	}
]
```

Roots, regions, pockets and set pieces (nums 9–57) are in the same file; tasks 10–14 describe them.

## STEP 2 — Create `scripts/world/gen/biome_data.gd` (`class_name BiomeData`)

```gdscript
class_name BiomeData
extends RefCounted

# ============================================================
#	data/biomes.json, loaded once (tasks 14c/14d)
# ============================================================
#	Every biome (surface, sky, root, region, pocket, set piece) is one entry.
#	`num` is what the world stores (WorldGrid.biome, WorldGrid.biome_cells):
#	append-only, never renumbered. Tiles are named by their Constants const
#	("T_SAND") and resolved here, so tile ids still live only in Constants
#	(the 14b rule, D14b-4).
#
#	Pure data, no nodes: safe on the world-generation worker thread. Loaded
#	lazily on first use; reload() is for tests that edit the file.
# ============================================================

static var _loaded: bool = false
static var _doc: Dictionary = {}
static var _by_id: Dictionary = {}		# id -> entry
static var _by_num: Dictionary = {}		# num -> entry
static var _convertible: PackedByteArray = PackedByteArray()	# 256, indexed by tile + 1


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var path := WorldGenConfig.BIOMES_PATH
	if not FileAccess.file_exists(path):
		push_error("[BiomeData] %s is missing" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("[BiomeData] %s is not a JSON object" % path)
		return
	_doc = parsed
	var list: Array = _doc.get("biomes", [])
	for v: Variant in list:
		var e: Dictionary = v
		_by_id[str(e["id"])] = e
		_by_num[int(e["num"])] = e
	_convertible = PackedByteArray()
	_convertible.resize(256)
	for n: Variant in _doc.get("convertible", []):
		var t: int = tile(str(n))
		if t >= 0:
			_convertible[t + 1] = 1


static func reload() -> void:
	_loaded = false
	_doc = {}
	_by_id.clear()
	_by_num.clear()
	_ensure()


static func doc() -> Dictionary:
	_ensure()
	return _doc


static func all() -> Array:
	_ensure()
	return _doc.get("biomes", [])


static func has(id: String) -> bool:
	_ensure()
	return _by_id.has(id)


static func by_id(id: String) -> Dictionary:
	_ensure()
	var e: Variant = _by_id.get(id, {})
	return e


static func by_num(num: int) -> Dictionary:
	_ensure()
	var e: Variant = _by_num.get(num, {})
	return e


static func num_of(id: String) -> int:
	var e := by_id(id)
	return int(e.get("num", WorldGenConfig.BIOME_NONE))


static func id_of(num: int) -> String:
	var e := by_num(num)
	return str(e.get("id", ""))


# Entries of one kind ("surface", "sky", "root", "region", "pocket",
# "set_piece"), in num order, so every loop over them is deterministic.
static func of_kind(kind: String) -> Array[Dictionary]:
	_ensure()
	var out: Array[Dictionary] = []
	var nums: Array = _by_num.keys()
	nums.sort()
	for n: Variant in nums:
		var e: Dictionary = _by_num[n]
		if str(e.get("kind", "")) == kind:
			out.append(e)
	return out


# A Constants tile name ("T_SAND") -> id. Unknown names are an error, never a
# silent air tile.
static func tile(name: String) -> int:
	if name.is_empty():
		return Constants.T_AIR
	var t := Constants.tile_id(name)
	if t < 0 and name != "T_AIR":
		push_error("[BiomeData] unknown tile name '%s' in biomes.json" % name)
	return t


# A weighted mix [["T_SAND", 0.6], ["T_SANDSTONE", 0.4]] as a 256-entry table:
# lut[b] is the tile for a dither byte b. One array read per tile at stamp time
# instead of a weighted pick. Empty mix -> empty table.
static func mix_lut(mix: Array) -> PackedInt32Array:
	var lut := PackedInt32Array()
	if mix.is_empty():
		return lut
	lut.resize(256)
	var total := 0.0
	for m: Variant in mix:
		total += float((m as Array)[1])
	var acc := 0.0
	var b := 0
	for i in mix.size():
		var m: Array = mix[i]
		acc += float(m[1]) / maxf(total, 0.0001)
		var until := 256 if i == mix.size() - 1 else clampi(roundi(acc * 256.0), 0, 256)
		var t := tile(str(m[0]))
		while b < until:
			lut[b] = t
			b += 1
	return lut


# 256 bytes indexed by (tile + 1): 1 where biome conversion may replace the
# tile (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits,
# liquids, well_stone, bedrock and air are 0.
static func convertible() -> PackedByteArray:
	_ensure()
	return _convertible


static func cave_style(name: String) -> Dictionary:
	_ensure()
	var styles: Dictionary = _doc.get("cave_styles", {})
	var s: Variant = styles.get(name, styles.get("standard", {}))
	return s


# How many of a surface/sky biome a world of this size gets.
static func count_for(e: Dictionary, size_name: String) -> int:
	var c: Dictionary = {}
	if e.has("layout"):
		c = (e["layout"] as Dictionary).get("count", {})
	elif e.has("sky"):
		c = (e["sky"] as Dictionary).get("count", {})
	elif e.has("set_piece"):
		c = (e["set_piece"] as Dictionary).get("count", {})
	return int(c.get(size_name, c.get("medium", 0)))


# Biome widths in biomes.json are Medium tiles; every size scales them.
static func width_scale(grid_width: int) -> float:
	return float(grid_width) / WorldGenConfig.BIOME_REF_WIDTH


# Ore bias of a biome for one ore id (data/ore_bands.json "ore"); 1.0 if none.
static func ore_bias(num: int, ore_id: String) -> float:
	var e := by_num(num)
	var b: Dictionary = e.get("ore_bias", {})
	return float(b.get(ore_id, 1.0))


# Every tile a biome places on purpose (root blocks, region feature tiles and
# cores, pocket shell/core, rift veins), as a set of tile ids. worldgen_probe W7
# and ore_probe OR25 count these as "host rock" inside that biome (task 14d).
static var _signature: Dictionary = {}


static func is_signature(num: int, t: int) -> bool:
	if num == WorldGenConfig.BIOME_NONE:
		return false
	if not _signature.has(num):
		var out := {}
		var e := by_num(num)
		var mixes: Array = []
		var kind := str(e.get("kind", ""))
		if kind == "root":
			mixes.append((e["root"] as Dictionary)["blocks"])
		if kind == "pocket":
			mixes.append((e["pocket"] as Dictionary)["shell"])
			mixes.append((e["pocket"] as Dictionary)["core"])
		if kind == "set_piece" and (e["set_piece"] as Dictionary).has("veins"):
			mixes.append((e["set_piece"] as Dictionary)["veins"])
		for m: Variant in mixes:
			for pair: Variant in (m as Array):
				out[tile(str((pair as Array)[0]))] = true
		if kind == "region":
			for f: Variant in (e["region"] as Dictionary)["features"]:
				out[tile(str((f as Dictionary)["tile"]))] = true
				out[tile(str((f as Dictionary).get("core", (f as Dictionary)["tile"])))] = true
		_signature[num] = out
	return (_signature[num] as Dictionary).has(t)


static func map_color(num: int) -> Color:
	var e := by_num(num)
	if e.is_empty():
		return Color(0.0, 0.0, 0.0)
	return Color.html(str(e.get("map_color", "#000000")))


static func display_name(num: int) -> String:
	var e := by_num(num)
	return str(e.get("name", ""))
```

Then **`godot --headless --path . --import`** (new `class_name`).

`is_signature()` is used only by two probes in task 10; it is here so the loader is complete in one file.

## STEP 3 — Config knobs

`WorldGenConfig.BIOMES_PATH`, `BIOME_REF_WIDTH`, `BIOME_NONE`, `BIOME_CELL` and the rest come from task 09. If 09 is not in yet, stop.

## CONSTRAINTS

- Tabs, not spaces, in GDScript and Python. Type every GDScript variable; `absf()` / `absi()`; warnings are errors.
- World generation: no `randf()` / `randi()`. Each pass uses its own `rng` / `GenRng.sub_seed(seed, k)` / `GenRng.hash3`. Pass names are frozen once shipped (they are seeds).
- A planner never reads `grid.tiles`. Stampers may.
- Never renumber a tile id, wall id, item id or biome `num`. Append only.
- Block (non-wall) tile ids stay ≤ `Constants.MAX_BLOCK_ID` (126).
- Biomes convert only `data/biomes.json` → `"convertible"` tiles (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits, liquids, well stone, bedrock and air are never replaced; boss arenas and Wells are never touched.
- Save format unchanged: the biome grid is rebuilt with the world from the seed; nothing new is saved.
- Do not touch combat, armor, bosses, renown, weapons, character creation, enemy animations, the wall-mining code, the cave carver's algorithm, ore logic, boss rooms, wells, entrances or the enemy spawner beyond the hooks named in this file.
- Do not lower any probe threshold. Where a probe line changes, this file says exactly which line and why.
- Never `sleep` in a command. Never edit `.godot/`.
- After adding a file with a new `class_name`, run `godot --headless --path . --import` once, or every script that uses the class fails to parse.
- Do not name a GDScript method `_set`, `_get`, `_init` (with arguments), `_notification` or any other `Object` virtual: `_set(a, b, c...)` fails with "function signature doesn't match the parent".

## VERIFY

```bash
godot --headless --path . --import
python3 -c "import json;d=json.load(open('data/biomes.json'));b=d['biomes'];print(len(b), sorted(x['num'] for x in b)==list(range(58)))"
godot --headless --path . --import 2>&1 | grep -c "SCRIPT ERROR"
```
Expected `58 True` and `0` (BiomeData parses). biome_probe **B1** and **B2** are checked once task 08 exists (phase-1 check).

## COMMIT

```
Biomes 14c-04: data/biomes.json (58 biomes) and the BiomeData loader
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
