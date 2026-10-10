# Task 14b — Ores, gems, pocket rocks

**Needs:** 14a (terrain layers + seeds), 14e (caves) and 14i (finalize/maps) committed. ALL GREEN before you start.
**Pack:** `vortex_ores_pack.zip` (extracted into the project root — see `README_ORES.md`).
**One Cline chat.** Plan mode first: this task touches more than two files.

Read first, in this order: `.clinerules`, `VISION.md` (§1 palette, §2.4 ores), `docs/skills/sandbox-worldgen.md`
(the "Ores & gems" pass and the validation section), `cline_tasks/WORLDGEN_PIPELINE.md`, then this file.

---

## 1. What this adds

Since 14a swapped the old grid in, the world generator places **no ore at all**: there is nothing to mine,
smelt or craft a pickaxe from. 14b fixes that with four world-gen passes, the 11 original ores' first depth
bands, 15 new ores, 6 new gems and a decorative pocket-rock pass.

| Pass (frozen name) | File | Phase | Type | Runs after → before | Job |
|---|---|---|---|---|---|
| `topsoil_pockets` | `p10_topsoil_pockets.gd` | 3 | planner + stamper | `bedrock` → `ore_bands` | Fossil, Amber, Bone Block and Salt in the first 120 tiles |
| `ore_bands` | `p11_ore_bands.gd` | 3 | planner + stamper | `topsoil_pockets` → `gems` | Every metal/utility ore in its depth band |
| `gems` | `p12_gems.gd` | 3 | planner + stamper | `ore_bands` → `cave_plan` | 1-3 tile gem clusters |
| `pocket_rocks` | `p25_pocket_rocks.gd` | 6 | planner + stamper | `surface_tunnels` → `finalize` | Limestone, granite, slate, marble, mycelium, spore soil, basalt, magma rock, void crystal blobs |

Passes 10-12 run **before** the caves on purpose (Terraria order): the worms then cut through the veins, so
ore shows in cave walls. Pass 25 runs **after** the caves so its blobs never fill a tunnel back in.

Each pass first builds a **plan** from config + frame only (surface, layer lines — never `grid.tiles`) and
stores it in `grid.plans[pass_name]`, so `WorldGenerator` hashes it and W9/W10 keep proving planners are
tile-independent. Then it stamps the plan, and only the stamping half reads tiles (host-rock checks).

New content:

- **4 tier ores** with a full 9-piece gear set each (pickaxe, axe, hammer, sword, helmet, chestplate,
  leggings, boots, shield) + bar: Meteorite (2.5), Mythril (4.5), Adamantite (6.5), Aether (8.5).
- **11 utility ores**: Fossil, Salt, Quartz, Amber, Resonance Ore, Ghost Iron, Bone Block, Sulfur, Sunstone,
  Well Stone (story only — already exists as `T_WELL_STONE`), Voidstone Shard.
- **6 gems**: Ruby, Sapphire, Emerald, Topaz, Onyx, Moonstone (+ the 3 existing gem tiles Glowing Quartz,
  Amethyst and Geode get placed for the first time).
- **20 new tile ids (70-89)**, 60 tile sprites, 56 new items with icons, 44 recipes.
- **42 sound effects**: pickaxe-hit and break sounds for 7 material groups (metal, glowing, void, resonant,
  gem, soft ore, soft deposit), played from one small `OreSfx` node.

---

## 2. Decisions made for this task (read before coding)

| # | Decision | Why |
|---|---|---|
| D14b-1 | **Depths in the brief's ore table are ×0.4.** Mythril "2600-3400" is 1040-1360 here, etc. | The table was written for the 9,000-deep spec; the world is 3,600 deep. ×0.4 is the factor `BOSS_ROOMS` already uses, and with it every ore lands in the layer the brief names (Mythril → Crystal Caverns, Adamantite → lower Fungal Deeps, Aether → Ash/Mouth edge). Values past the floor (Voidstone Shard 8600-9500 → 3440-3800) are clamped to 3590. |
| D14b-2 | **Depth = `WorldGrid.layer_depth(x, z)`** everywhere (bands, probe). | One definition for every layer, band and check (14a rule). |
| D14b-3 | **Half tiers are ranks, not gates.** `Constants.MIN_TIER` and `tool_tier` stay integers. A x.5 ore needs the integer pickaxe below it (Mythril → Gold 4); its own tools have `tool_tier` = that integer and `tool_power`/damage/defense half-way to the next tier. Items carry `"tier_rank": 4.5`. | Renumbering `TIER_NAMES`/`MIN_TIER` would break every pickaxe in saves and `cave_probe`. |
| D14b-4 | **Per-ore numbers live in JSON** (`data/ore_definitions.json`, `data/ore_bands.json`), loaded by `OreConfig`. `WorldGenConfig` holds the file paths and the global knobs (retries, tolerance, budgets). | The brief asks for "no hardcoded tile ids in pass files — read from ore_definitions.json". `OreConfig` resolves `"tile_const": "T_MYTHRIL"` through `Constants`' constant map, so ids still live only in `Constants`. |
| D14b-5 | **Cluster brush:** ore and gem clusters use a seeded *growth* brush (exact tile count); pocket rocks reuse `CaveCarver.worm()` in its existing **sink mode** (path only, no carving) as the TileRunner, then stamp rock on the recorded discs. | Ore clusters must hit an exact 3-8 tiles for W20; a worm disc cannot be that small. Pocket rocks want the organic TileRunner shape. No change to `cave_carver.gd`. |
| D14b-6 | **Host-rock only.** Ores replace only the host rocks in `ore_bands.json → layers.*.host` (stone, dark stone, crystal rock, fungal rock, ash stone, voidstone); topsoil pockets may also use dirt. Never air, sand, snow, mud, water, lava, honey, bedrock, well stone, grass, or another ore. A cell is also refused if a 4-neighbour is a *different* ore/gem, so clusters are always single-type. | Brief rules for p11/p12 + W25. |
| D14b-7 | **Gems by layer:** Ruby → Ash Halls, Onyx → The Mouth (below 3440), **Emerald → Fungal Deeps** (the gem table), Sapphire/Topaz/Moonstone/Glowing Quartz/Amethyst/Geode → Crystal Caverns. | The brief's p12 text puts Emerald in the Crystal Caverns but its gem table says Fungal Deeps; the table is more specific and matches Emerald's poison/nature theme. OR04 checks each gem against its own listed layer. |
| D14b-8 | **Deferred placements:** Sunstone (sky islands) and Aether's sky veins wait for **14j**; Meteorite's surface craters wait for a sky-fall **event** task. Their bands are in the JSON flagged `deferred`; OR02 skips Sunstone until a `sky_islands` pass exists. Aether and Meteorite already spawn underground. | Neither sky islands nor events exist yet; no pass may invent them. |
| D14b-9 | **Salt "near ocean edges":** there are no oceans yet, so salt spawns in the topsoil within `ocean_edge_columns` (350) of each world edge — where the Tides of Vael ocean will be. Desert salt is added by 14c when biome ids exist. | Keeps the rule honest without inventing a biome. |
| D14b-10 | **Void Crystal is a pocket rock** (brief p25 list), not a gem cluster. Well Stone keeps being placed only by the `wells` pass, never by 14b. | Brief. |
| D14b-11 | **Existing items are reused:** `ruby`, `sapphire`, `emerald`, `topaz`, `onyx`, `amber` and `bone` already exist with icons. Only `moonstone` is a new gem item. Optional restyled icons are in `reference/ores/alt_gem_icons/` and are NOT installed. | Never overwrite working art. |
| D14b-12 | **Socket effects are data only.** `gem_definitions.json` holds the numbers; wiring a socket slot into `Combat.hit()` is a later combat task (`scripts/combat/` is off-limits here). | Brief rule: do not touch `scripts/combat/`. |
| D14b-13 | **No new ore gates.** `Bosses.ORE_GATE` is not touched; the new ores are gated by depth + pickaxe tier only. | `scripts/bosses/` is off-limits. Gate them later if wanted. |
| D14b-14 | **No exposed variants** for the new ores (VISION §2.5 is for the original five). | Would double the new tile ids; can be added later with the next free ids. |
| D14b-15 | **GEN_VERSION 2 → 3.** | Every world's hash changes (ore is now placed). |

---

## 3. Files

### 3.1 Files created (copy from `cline_tasks/files/step14b/`, do not retype)

| Pack path → project path | What |
|---|---|
| `scripts/world/gen/passes/p10_topsoil_pockets.gd` | pass `topsoil_pockets` |
| `scripts/world/gen/passes/p11_ore_bands.gd` | pass `ore_bands` |
| `scripts/world/gen/passes/p12_gems.gd` | pass `gems` |
| `scripts/world/gen/passes/p25_pocket_rocks.gd` | pass `pocket_rocks` |
| `scripts/world/ore_config.gd` | `class_name OreConfig` — loads the 3 JSON files, resolves tile consts, shared brushes/helpers for the 4 passes |
| `scripts/fx/ore_sfx.gd` | `class_name OreSfx` — pooled `AudioStreamPlayer2D`s, `play_hit(tile, pos)` / `play_break(tile, pos)` |
| `data/ore_definitions.json` | 26 ores + 9 gems (identity, tiers, colours, art, sfx group) |
| `data/ore_bands.json` | every placement band, layer/host table, pocket rocks |
| `data/gem_definitions.json` | socket effects for the 6 new gems |
| `tests/ore_probe.gd` | 29 checks (OR01-OR29) |
| `assets/tiles/vortex/*_16x16{,_v1,_v2}.png` | 60 tile sprites (20 tiles x 3 variants) |
| `assets/items/*.png` | 56 icons (32x32) |
| `assets/audio/sfx/ores/*.wav` | 42 sounds |

### 3.2 Files edited (surgical — exact snippets ship in `files/step14b/snippets/`)

| File | Edit |
|---|---|
| `scripts/world/gen/world_generator.gd` | Preload p10, p11, p12 right after `p05_bedrock`; preload p25 right after `p09_surface_tunnels`, before `p40_finalize`. |
| `scripts/world/gen/worldgen_config.gd` | `GEN_VERSION := 3`; new "Ores (task 14b)" block: the three JSON paths, `ORE_PLACE_ATTEMPTS`, `ORE_COUNT_TOLERANCE := 0.40`, `ORE_PASS_BUDGET_MS`, `OCEAN_EDGE_COLUMNS := 350`. |
| `scripts/world/gen/world_grid.gd` | One field: `var ore_stats: Dictionary = {}` (placed counts, host histogram, rejects per ore). Not part of the world hash. |
| `scripts/core/constants.gd` | Tile ids 70-89 (table 4.1), `ORE_PACK_TILES` list, `PALETTES`, `HARDNESS`, `MIN_TIER` and `tile_name()` entries. **Do not touch `WORLD_LAYER_TILES`** (cave_probe asserts its 38 entries). Never renumber. |
| `scripts/world/tile_generator.gd` | Append the 20 ids to `TYPES`, their files to `IMAGE_TILES`, their families to `MERGE_FAMILY`, and the 8 glowing ones to `EMISSION`. |
| `scripts/items/item_registry.gd` | 20 `TILE_ITEMS` entries (table 4.1 "drops"). |
| `data/items_catalog.json` | Append the 56 entries of `files/step14b/data/items_catalog_14b.json`. |
| `data/recipes.json` | Append the 44 entries of `files/step14b/data/recipes_14b.json` (5 bars, 36 gear, gunpowder, glass from quartz, bone from bone block). |
| `scripts/main.gd` | Create one `OreSfx` node next to `particles`; call `ore_sfx.play_break(tile, pos)` in `_on_tile_broken()`; hand it to the mining controller. |
| `scripts/entities/mining_controller.gd` | `var sfx: OreSfx = null`; while a valid ore/gem cell is being mined, `sfx.play_hit()` every `OreSfx.HIT_INTERVAL` seconds. (Not `player.gd`.) |
| `tests/cave_probe.gd` | `TileGenerator.TYPES.size() == 69` → `== 89` (the count rises; nothing is lowered). |
| `tests/worldgen_probe.gd` | Add W31-W35 (section 6.2). |
| `cline_tasks/tools/run_tests.sh` | Register `ore_probe.gd` with `PASS>=29`; raise `worldgen_probe` to `PASS>=34`; cave_probe count unchanged. |

**Do not touch:** `scripts/combat/`, `scripts/entities/player.gd`, `scripts/bosses/`, boss data, save files /
`save_manager.gd`, renown, character creation, `cave_carver.gd`.

---

## 4. Tiles, ores, gems

### 4.1 New tile ids (append-only; next free id after this task: 90)

| id | const | tile_name() | art file | hardness | MIN_TIER | drops | merge family | sfx |
|---|---|---|---|---|---|---|---|---|
| 70 | `T_METEORITE` | Meteorite Ore | `meteorite_ore_16x16.png` | 1.30 | 1 (Wooden) | `meteorite_ore` | stone | ore_glow |
| 71 | `T_MYTHRIL` | Mythril Ore | `mythril_ore_16x16.png` | 1.60 | 4 (Gold) | `mythril_ore` | stone | ore_metal |
| 72 | `T_ADAMANTITE` | Adamantite Ore | `adamantite_ore_16x16.png` | 1.90 | 6 (Sporesteel) | `adamantite_ore` | fungal | ore_metal |
| 73 | `T_AETHER` | Aether Ore | `aether_ore_16x16.png` | 2.30 | 8 (Emberite) | `aether_ore` | void | ore_void |
| 74 | `T_FOSSIL` | Fossil | `fossil_deposit_16x16.png` | 0.60 | 0 (Hand) | `fossil` | soil | deposit_soft |
| 75 | `T_SALT` | Salt | `salt_deposit_16x16.png` | 0.50 | 0 (Hand) | `salt` | soil | deposit_soft |
| 76 | `T_QUARTZ` | Quartz | `quartz_ore_16x16.png` | 1.10 | 2 (Copper) | `quartz` | stone | gem |
| 77 | `T_AMBER` | Amber | `amber_deposit_16x16.png` | 0.70 | 1 (Wooden) | `amber` | stone | deposit_soft |
| 78 | `T_RESONANCE_ORE` | Resonance Ore | `resonance_ore_16x16.png` | 1.50 | 4 (Gold) | `resonance_ore` | stone | ore_resonant |
| 79 | `T_GHOST_IRON` | Ghost Iron Ore | `ghost_iron_ore_16x16.png` | 1.50 | 4 (Gold) | `ghost_iron_ore` | stone | ore_metal |
| 80 | `T_BONE_BLOCK` | Bone Block | `bone_block_16x16.png` | 0.60 | 0 (Hand) | `bone_block` | stone | deposit_soft |
| 81 | `T_SULFUR` | Sulfur | `sulfur_deposit_16x16.png` | 1.00 | 6 (Sporesteel) | `sulfur` | volcanic | deposit_soft |
| 82 | `T_SUNSTONE` | Sunstone | `sunstone_ore_16x16.png` | 1.80 | 8 (Emberite) | `sunstone` | (none) | gem |
| 83 | `T_VOIDSTONE_SHARD` | Voidstone Shard | `voidstone_shard_ore_16x16.png` | 2.40 | 8 (Emberite) | `voidstone_shard` | void | ore_void |
| 84 | `T_RUBY` | Ruby | `ruby_gem_16x16.png` | 1.80 | 6 (Sporesteel) | `ruby` | volcanic | gem |
| 85 | `T_SAPPHIRE` | Sapphire | `sapphire_gem_16x16.png` | 1.50 | 4 (Gold) | `sapphire` | stone | gem |
| 86 | `T_EMERALD` | Emerald | `emerald_gem_16x16.png` | 1.60 | 5 (Crystal) | `emerald` | fungal | gem |
| 87 | `T_TOPAZ` | Topaz | `topaz_gem_16x16.png` | 1.50 | 4 (Gold) | `topaz` | stone | gem |
| 88 | `T_ONYX` | Onyx | `onyx_gem_16x16.png` | 2.40 | 8 (Emberite) | `onyx` | void | ore_void |
| 89 | `T_MOONSTONE` | Moonstone | `moonstone_gem_16x16.png` | 1.50 | 4 (Gold) | `moonstone` | stone | gem |

Palettes (`Constants.PALETTES`, top = average colour of the tile art, side = top x 0.62) and light
(`TileGenerator.EMISSION`, only tiles with glow >= 0.25):

| id | const | top (r, g, b) | side (r, g, b) | emission (colour, radius, strength) |
|---|---|---|---|---|
| 70 | `T_METEORITE` | 0.315, 0.295, 0.345 | 0.195, 0.183, 0.214 | (1.00, 0.54, 0.24), 3.8, 0.60 |
| 71 | `T_MYTHRIL` | 0.196, 0.243, 0.385 | 0.121, 0.150, 0.239 | - |
| 72 | `T_ADAMANTITE` | 0.234, 0.326, 0.263 | 0.145, 0.202, 0.163 | - |
| 73 | `T_AETHER` | 0.357, 0.267, 0.441 | 0.221, 0.166, 0.274 | (1.00, 0.95, 0.75), 3.5, 0.50 |
| 74 | `T_FOSSIL` | 0.452, 0.324, 0.245 | 0.280, 0.201, 0.152 | - |
| 75 | `T_SALT` | 0.466, 0.334, 0.266 | 0.289, 0.207, 0.165 | - |
| 76 | `T_QUARTZ` | 0.401, 0.405, 0.460 | 0.249, 0.251, 0.285 | - |
| 77 | `T_AMBER` | 0.373, 0.344, 0.359 | 0.231, 0.213, 0.223 | - |
| 78 | `T_RESONANCE_ORE` | 0.216, 0.211, 0.402 | 0.134, 0.131, 0.249 | (0.88, 0.44, 1.00), 2.9, 0.30 |
| 79 | `T_GHOST_IRON` | 0.212, 0.244, 0.391 | 0.131, 0.151, 0.242 | (0.78, 0.94, 0.94), 2.8, 0.25 |
| 80 | `T_BONE_BLOCK` | 0.356, 0.352, 0.398 | 0.221, 0.218, 0.247 | - |
| 81 | `T_SULFUR` | 0.447, 0.261, 0.181 | 0.277, 0.162, 0.112 | - |
| 82 | `T_SUNSTONE` | 0.512, 0.529, 0.522 | 0.317, 0.328, 0.323 | (1.00, 0.82, 0.25), 4.4, 0.80 |
| 83 | `T_VOIDSTONE_SHARD` | 0.231, 0.159, 0.390 | 0.143, 0.099, 0.242 | (0.78, 0.85, 1.00), 3.5, 0.50 |
| 84 | `T_RUBY` | 0.455, 0.214, 0.209 | 0.282, 0.133, 0.129 | - |
| 85 | `T_SAPPHIRE` | 0.180, 0.217, 0.399 | 0.111, 0.134, 0.248 | - |
| 86 | `T_EMERALD` | 0.220, 0.310, 0.253 | 0.136, 0.192, 0.157 | - |
| 87 | `T_TOPAZ` | 0.212, 0.232, 0.352 | 0.131, 0.144, 0.218 | (1.00, 0.94, 0.38), 2.8, 0.25 |
| 88 | `T_ONYX` | 0.222, 0.143, 0.373 | 0.138, 0.088, 0.231 | - |
| 89 | `T_MOONSTONE` | 0.220, 0.249, 0.407 | 0.136, 0.155, 0.252 | (0.91, 0.94, 1.00), 3.0, 0.35 |

### 4.2 Depth bands — every ore and gem

Layer depths: Topsoil 0-120 · Stonebeds 120-600 · Crystal Caverns 600-1400 · Fungal Deeps 1400-2400 ·
Ash Halls 2400-3200 · The Mouth 3200-3592. *(existing)* = tile, art and items were already in the game; 14b
only gives them a band. Pickaxe chain check: every ore's required pickaxe is made from an ore whose band
starts **above** it (checked by OR09).

| Ore | kind | pass | depth (layer depth, tiles) | layers | clusters / 1,000 cols | cluster size | pickaxe to mine | tier |
|---|---|---|---|---|---|---|---|---|
| Coal *(existing)* | ore | ore_bands | 10-600 | topsoil, stonebeds | 120 | 4-10 | Hand | 0 |
| Copper *(existing)* | ore | ore_bands | 12-360 | topsoil, stonebeds | 110 | 4-9 | Wooden | 1 |
| Iron *(existing)* | ore | ore_bands | 130-600 | stonebeds | 90 | 4-9 | Copper | 2 |
| Silver *(existing)* | ore | ore_bands | 220-720 | stonebeds, crystal | 60 | 3-8 | Copper | 2 |
| Gold *(existing)* | ore | ore_bands | 450-1100 | stonebeds, crystal | 55 | 3-8 | Iron | 3 |
| Crystal *(existing)* | ore | ore_bands | 700-1400 | crystal | 50 | 3-7 | Gold | 4 |
| Diamond *(existing)* | ore | ore_bands | 950-1400 | crystal | 22 | 2-5 | Gold | 4 |
| Sporesteel *(existing)* | ore | ore_bands | 1450-1950 | fungal | 50 | 3-8 | Crystal | 5 |
| Obsidian *(existing)* | ore | ore_bands | 2420-3200 | ash | 50 | 3-8 | Sporesteel | 6 |
| Emberite *(existing)* | ore | ore_bands | 2650-3200 | ash | 35 | 3-6 | Obsidian | 7 |
| Vortexium *(existing)* | ore | ore_bands | 3220-3590 | mouth | 28 | 2-6 | Emberite | 8 |
| Meteorite | ore | ore_bands | 160-360 | stonebeds | 14 | 3-6 | Wooden | 2.5 |
| Mythril | ore | ore_bands | 1040-1360 | crystal | 34 | 3-8 | Gold | 4.5 |
| Adamantite | ore | ore_bands | 2000-2320 | fungal | 30 | 3-7 | Sporesteel | 6.5 |
| Aether | ore | ore_bands | 3120-3440 | ash, mouth | 24 | 2-6 | Emberite | 8.5 |
| Fossil | ore | topsoil_pockets | 8-80 | topsoil | 3 | 3-6 | Hand | 0 |
| Salt | ore | topsoil_pockets | 4-110 | topsoil | 14 per world edge | 5-12 | Hand | 0 |
| Quartz | ore | ore_bands | 160-720 | stonebeds, crystal | 40 | 3-7 | Copper | 1 |
| Amber | ore | topsoil_pockets | 40-119 | topsoil | 1.5 | 2-4 | Wooden | 1 |
| Amber | ore | ore_bands | 1400-1800 | fungal | 8 | 2-4 | Wooden | 1 |
| Resonance Ore | ore | ore_bands | 640-1400 | crystal | 22 | 3-6 | Gold | 4 |
| Ghost Iron | ore | ore_bands | 800-1800 | crystal, fungal | 22 | 3-6 | Gold | 4.5 |
| Bone Block | ore | topsoil_pockets | 10-119 | topsoil | 2 | 2-5 | Hand | 0 |
| Bone Block | ore | ore_bands | 120-2000 | stonebeds, crystal, fungal | 12 | 2-5 | Hand | 0 |
| Sulfur | ore | ore_bands | 2400-3000 | ash | 40 | 4-9 | Sporesteel | 6 |
| Sunstone | ore | deferred: sky islands only (needs task 14j) | - | - | - | - | Emberite | 8 |
| Well Stone | ore | story (wells pass) | - | - | - | - | unbreakable | None |
| Voidstone Shard | ore | ore_bands | 3440-3590 | mouth | 26 | 2-5 | Emberite | 8 |
| Glowing Quartz *(existing)* | gem | gems | 620-1400 | crystal | 14 | 1-3 | Iron | 3 |
| Amethyst *(existing)* | gem | gems | 620-1400 | crystal | 14 | 1-3 | Gold | 4 |
| Geode *(existing)* | gem | gems | 800-1400 | crystal | 6 | 1-1 | Gold | 4 |
| Ruby | gem | gems | 2420-3180 | ash | 14 | 1-3 | Sporesteel | 6 |
| Sapphire | gem | gems | 620-1000 | crystal | 12 | 1-3 | Gold | 4 |
| Emerald | gem | gems | 1420-2380 | fungal | 12 | 1-3 | Crystal | 5 |
| Topaz | gem | gems | 900-1300 | crystal | 12 | 1-3 | Gold | 4 |
| Onyx | gem | gems | 3440-3590 | mouth | 12 | 1-3 | Emberite | 8 |
| Moonstone | gem | gems | 1100-1390 | crystal | 10 | 1-3 | Gold | 4 |

### 4.3 Gear sets (tier ores) — each sits between its neighbours

| Set | tier rank | pickaxe power / tool_tier | axe | hammer | sword dmg | helmet | chest | legs | boots | shield |
|---|---|---|---|---|---|---|---|---|---|---|
| Meteorite | 2.5 | 2.6 / 2 | 2.86 | 2.6 | 10 | 2 | 4 | 3 | 1 | 2 |
| Mythril | 4.5 | 4.5 / 4 | 4.95 | 4.5 | 16 | 4 | 7 | 5 | 3 | 4 |
| Adamantite | 6.5 | 6.6 / 6 | 7.26 | 6.6 | 24 | 6 | 11 | 7 | 4 | 7 |
| Aether | 8.5 | 9.2 / 8 | 10.12 | 9.2 | 34 | 9 | 14 | 11 | 5 | 9 |

Recipes: bar = 3 ore at the furnace; pickaxe/axe 3 bars + 3 sticks, hammer 4 bars + 3 sticks, sword 4 bars +
1 stick, helmet 5, chestplate 8, leggings 6, boots 4, shield 6 bars — all at the anvil, locked by default like
the existing gold/iron gear.

### 4.4 Gems — socket effects (data only, D14b-12)

| Gem | Layer | Focus | Socketed weapon |
|---|---|---|---|
| Ruby | Ash Halls | Fire | +20% fire damage; Burning 2 s |
| Sapphire | Crystal Caverns | Water/Ice | +20% ice damage; Slow 25% for 2 s |
| Emerald | Fungal Deeps | Poison/Nature | +15% poison damage; Poison 3 s; wielder regenerates 1 HP/s |
| Topaz | Crystal Caverns | Lightning | +15% lightning; chains to 1 enemy within 4 tiles for 50% |
| Onyx | The Mouth (≥3440) | Void | +15% void; 25% of the hit ignores armor |
| Moonstone | Crystal Caverns | Moon/Light | +15% light; reveals hidden blocks/enemies within 6 tiles |

### 4.5 Pocket rocks (p25) — decoration, never counted as ore

| Rock | tile | depth | layers | blobs / 1,000 cols | blob size |
|---|---|---|---|---|---|
| limestone | `T_LIMESTONE` | 40-500 | topsoil, stonebeds | 70 | 10-40 |
| granite | `T_GRANITE` | 120-600 | stonebeds | 80 | 10-40 |
| slate | `T_SLATE` | 300-900 | stonebeds, crystal | 70 | 10-40 |
| marble | `T_MARBLE` | 650-1380 | crystal | 70 | 10-40 |
| mycelium | `T_MYCELIUM` | 1420-2380 | fungal | 60 | 10-40 |
| spore_soil | `T_SPORE_SOIL` | 1420-2380 | fungal | 60 | 10-40 |
| basalt | `T_BASALT` | 2420-3180 | ash | 80 | 10-40 |
| magma_rock | `T_MAGMA_ROCK` | 2600-3180 | ash | 50 | 10-40 |
| void_crystal | `T_VOID_CRYSTAL` | 3220-3590 | mouth | 50 | 10-40 |

---

## 5. Pass specs

Shared by all four (in `OreConfig`):

- **Seeds.** Each pass uses `seed` (its `pass_seed`). Ore *o* gets `GenRng.sub_seed(seed, GenRng.hash_text(o) & 0x7FFFFFFF)`,
  band *k* of that ore `sub_seed(ore_seed, k)`, cluster *i* `sub_seed(band_seed, i)`. Keyed by the ore's **id**,
  so reordering or adding JSON entries never moves another ore. No `randf()`/`randi()`.
- **Count.** `clusters = round(width / 1000 * clusters_per_1000_columns)` (Small 9,000 wide → x9).
- **Position.** x uniform in `[min_x + 8, max_x - 8]`; depth *d* uniform in the band; `z = surface[x] - d`
  when `d < TOPSOIL_DEPTH`, else `SEA_LEVEL - d` (the inverse of `layer_depth`). Accepted only if
  `grid.layer_at(x, z)` is one of the band's layers; up to `ORE_PLACE_ATTEMPTS` (12) tries, then the cluster
  is dropped and counted in `ore_stats[o].dropped`. Uses frame only → plan is tile-independent.
- **Plan row:** `[ore_index, x, z, size, seed]`, stored in `grid.plans[pass_name]["clusters"]`.
- **Growth brush (stamper).** Start at (x, z); repeat until `size` cells placed or 4·size tries: pick a random
  cell of the cluster, step to a random 4-neighbour, place if `_can_place` passes. `_can_place`: in bounds,
  tile is in the band's host set, `layer_depth` inside the band, `layer_at` in the band's layers, no 4-neighbour
  holds a different ore/gem.
- **Stats.** `grid.ore_stats[ore_id] = {placed, clusters, dropped, hosts: {tile: n}}`.

`topsoil_pockets` (p10): bands with `"pass": "topsoil_pockets"`. Hosts = `pocket_hosts` (dirt, stone).
Fossil 30% / 100 columns (3 per 1,000), cluster 3-6; Amber 15% (1.5), 2-4; Bone Block 20% (2), 2-5;
Salt: `clusters_per_edge` (14) clusters inside the outer 350 columns at each world edge, 5-12.

`ore_bands` (p11): bands with `"pass": "ore_bands"` — the 11 original ores plus Meteorite, Mythril,
Adamantite, Aether, Quartz, Amber (fungal band), Resonance, Ghost Iron, Bone Block (deep band), Sulfur,
Voidstone Shard. Hosts = the layer's host rock(s).

`gems` (p12): bands with `"pass": "gems"`. Size clamps to `passes.gems.max_cluster` (3). Same host and
neighbour rules — a gem never replaces or touches ore.

`pocket_rocks` (p25): per rock, `blobs_per_1000_columns` blobs; each blob runs `CaveCarver.worm(...,
radius_override = Vector2(1.0, 2.2), use_sink = true)` for a short length (size / 3 tiles) to get discs, then
writes the rock into every disc cell whose tile is a host rock of its layer — **never** ore, gem, air or
anything else — until `blob_size_max` cells are placed. Runs after the caves, so it never refills a tunnel.

Performance budget: all four passes together ≤ `ORE_PASS_BUDGET_MS` (1,500 ms) on a Small world (OR29).
They touch ~0.2% of cells; no full-grid scans except the probe.

---

## 6. Tests

### 6.1 `tests/ore_probe.gd` — new, PASS ≥ 29

Generates one Small world (seed 20260227) and two Test worlds, like `worldgen_probe`. Brief numbers in brackets.
IDs are `OR..` because `worldgen_probe` already uses W18-W30.

| ID | Check |
|---|---|
| OR01 [W18] | every ore tile's `layer_depth` is inside one of its bands |
| OR02 [W19] | all 11 original + 14 placeable new ores present on a Small world (Sunstone skipped until a `sky_islands` pass exists; Well Stone never counted) |
| OR03 [W20] | placed tiles per 1,000 columns within ±40% of target (`clusters × mean size`) for every ore with ≥ 5 planned clusters |
| OR04 [W21] | every gem tile is in its own listed layer (Ruby ash, Onyx mouth, Emerald fungal, rest crystal) |
| OR05 [W22] | pocket rocks never replace ore: ore layout hash identical with `pocket_rocks` on and off |
| OR06 [W23] | no ore/gem tile in a carved cell or above the surface |
| OR07 [W24] | every ore was placed on an allowed host (host histogram ⊆ allowed set; never sand/snow/mud/ice) |
| OR08 [W25] | every 4-connected ore/gem component is a single type |
| OR09 [W26] | pickaxe chain: every ore's required pickaxe is made from an ore whose band starts above it (Mythril needs Gold; Gold starts at 450 < 1040) |
| OR10 [W27] | Adamantite's band starts below Sporesteel's band ends |
| OR11 [W28] | deterministic: same seed twice → identical ore layout hash and identical plan hashes for the 4 passes |
| OR12 | another seed → a different ore layout |
| OR13 | ore plans unchanged with `fill_columns` and `bedrock` switched off (planners never read tiles) |
| OR14 | gem clusters never exceed 3 tiles |
| OR15 | Onyx only below layer depth 3440 |
| OR16 | Well Stone: no band, unbreakable, drops nothing, and its tile count is identical with the 4 ore passes off |
| OR17 | tile ids 70-89 unique, in `TYPES`, with palette, PNG art for all 3 variants, name, hardness, and `MIN_TIER` = JSON `pickaxe_tier_required` |
| OR18 | every breakable new tile drops an item that exists in `ItemRegistry` |
| OR19 | each tier ore has bar + 9 gear items + 10 recipes (bar at furnace, gear at anvil) |
| OR20 | each tier set's pickaxe power, sword damage and armour total sit strictly between its neighbour tiers |
| OR21 | every 14b item has a 32x32 icon |
| OR22 | `ore_bands.json` bands lie inside the matching `ore_definitions.json` depth range and layers |
| OR23 | every band's depth range overlaps every layer it lists |
| OR24 | all 9 pocket rocks present on the Small world |
| OR25 | ores + gems + pocket rocks leave every deep layer's mid-band ≥ 70% host rock (W7 still holds) |
| OR26 | every `sfx` group used in `ore_definitions.json` has `_hit_1..3` and `_break_1..3` WAVs |
| OR27 | every tile with glow ≥ 0.25 is in `TileGenerator.EMISSION` |
| OR28 | topsoil-pocket ores stay inside the topsoil; salt stays within 350 columns of a world edge |
| OR29 | the 4 passes run in ≤ 1,500 ms on a Small world |

### 6.2 `tests/worldgen_probe.gd` — 29 → 34

| ID | Check |
|---|---|
| W31 | pipeline order: `bedrock` < `topsoil_pockets` < `ore_bands` < `gems` < `cave_plan`, and `surface_tunnels` < `pocket_rocks` < `finalize` |
| W32 | `GEN_VERSION >= 3` |
| W33 | `plan_hashes` holds all four new planners |
| W34 | caves cut through veins: ≥ 500 ore tiles on a Small world touch cave air |
| W35 | every layer from Topsoil to The Mouth holds at least one ore type |

### 6.3 Expected totals

| Suite | Before | After |
|---|---|---|
| worldgen_probe | PASS=29 | PASS ≥ 34, FAIL=0 |
| ore_probe | — | PASS ≥ 29, FAIL=0 |
| cave_probe | PASS=all | unchanged count of checks, `TYPES` assertion now 89 |
| ui_probe | 26 | 26 (now also covers the 56 new icons and 44 recipe outputs) |
| gameplay / perf | unchanged | unchanged, `perf_walk` still PERF PASS |

---

## 7. Done when

- [ ] `GODOT=godot bash cline_tasks/tools/run_tests.sh` → **ALL GREEN**
- [ ] `worldgen_probe` PASS ≥ 34 (was 29), FAIL = 0
- [ ] `ore_probe` PASS ≥ 29, FAIL = 0
- [ ] No test baseline lowered (cave_probe's `TYPES` count goes **up** 69 → 89)
- [ ] Boot: `godot --headless --path . res://scenes/main.tscn --quit-after 400` → no SCRIPT ERROR
- [ ] `godot --headless -s res://tests/worldgen_map.gd` map shows ore speckles in every layer (attach the PNG)
- [ ] TABS only in every `.gd` file; no `randf()`/`randi()` in `scripts/world/gen/`; no literal tile ids in the 4 pass files
- [ ] Nothing changed under `scripts/combat/`, `scripts/bosses/`, `scripts/entities/player.gd`, saves, renown, character creation

## 8. Commit

```
worldgen: 14b - ores, gems, pocket rocks (15 new ores, 6 gems)
```

## 9. F5 test list

1. New world (Small). Dig straight down from spawn with a wooden pickaxe: copper and coal within the first
   ~100 tiles; fossils, bone and amber in the dirt; a pickaxe-hit "ring" while mining ore and a crumble on break.
2. Stonebeds (120-600): iron, silver, quartz (glass at the furnace), and rare glowing meteorite chunks
   (160-360) — mine them with the wooden pickaxe, smelt a Meteorite Bar, craft the Meteorite set at the anvil.
3. A world edge: salt deposits in the topsoil within 350 columns of the edge.
4. Crystal Caverns: gold early, then mythril needles (1040-1360) — the HUD says "Needs a Gold pickaxe" with an
   iron one. Sapphire / topaz / moonstone / amethyst / glowing quartz specks; resonance ore hums when hit.
5. Fungal Deeps: sporesteel, then adamantite below 2000; emerald gems; ghost iron; amber again.
6. Ash Halls: obsidian, sulfur (gunpowder at the alchemy table), ruby, emberite; Aether starts at 3120.
7. The Mouth: vortexium, voidstone shards and onyx below 3440; void crystal blobs. The nine Wells still have
   their well-stone rings and nothing mines them.
8. Inventory: every new item shows its icon and tooltip; the four new gear sets equip and show stats between
   their neighbouring tiers.
9. Lighting: meteorite, aether, resonance, ghost iron, voidstone shard,
   topaz and moonstone glow softly in the dark.
