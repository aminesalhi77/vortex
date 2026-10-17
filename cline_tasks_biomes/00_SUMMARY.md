# Biomes pack (tasks 14c / 14d / 14l) — summary

**For:** a coding agent (Cline), one task file per chat, in the order of `24_phases.md`.
**Design:** `14_biomes_UPDATED.md` (58 biomes). **Tree:** the `vortex` snapshot of Oct 14, Godot 4.7.2.
**Rule used throughout:** where the design and the real tree disagree, the tree wins and the file says so.

Every number in this pack was measured by building the whole pack into a copy of the tree and running every probe headless (and booting `main.tscn`), and the end of 14c was checked separately on a copy with 14d and 14l taken out again.

---

## The arc

| Part | What the player gets | Tasks |
|---|---|---|
| **14c** — surface, sky, space | 7 surface biomes laid out by rules (spawn Verdant, Frostreach and Mirefen on opposite sides, oceans at both edges), each with its own terrain shape, soil/stone strata, top tiles, walls and sea; sky islands with shrines and rain-cloud basins; Space above 3880 with drifting skystone shards | 01–09, 21 |
| **14d** — under the ground | a root biome under each special surface biome; 22 regional biomes in two staggered rows per deep layer; 8 pocket biomes; the 10 boss arenas and the Nine Wells labelled as set pieces with their host regions around them; 2–5 Hum Rifts; per-biome cave shapes and ore bias | 10–17 |
| **14l** — runtime | ice slides, mud drags, low gravity in Space, a biome tracker (`biome_changed` with 1 s hysteresis), biome enemy pools and backgrounds | 18–19 |

Biomes add **hooks only**. The pipeline, caves, ores, walls, boss rooms, wells, entrances and the enemy spawner are not redesigned; each hook is named in its task with the exact diff.

## Files

| File | Is |
|---|---|
| `00_SUMMARY.md` | this |
| `01`–`09`, `21` | 14c tasks (21 = art script, runs first) |
| `10`–`17` | 14d tasks |
| `18`, `19` | 14l tasks |
| `20_data_files/` | `data/biomes.json`, `merge_biome_data.py` (items, recipes, smooth ids; idempotent), `additions/*.json` |
| `21_art_pipeline.md` + `21_art_pipeline/make_biome_tiles.py` | the art script |
| `22_assets/` | its 88 outputs, plus the fixed sunglass variants (copy in, or regenerate) |
| `23_constants_and_registry.md` | every id / name / knob, and an audit task |
| `24_phases.md` | running order, phase checks, the review stop, the estimate |
| `run_tests_biomes.sh` | the test runner (the tree's own `run_tests.sh` is not in this snapshot) |
| `files/` | every created or changed source file as tested, for diffing (`files/README.md`) |
| `previews/` | debug maps of seed "vael", Medium, at the end of 14c and at the end of the pack (`biomes_*` = 1 px per 4×4 biome cell, whole world; `tiles_*` = real tiles of the top 1,300 rows), and the art contact sheet |

## Phases and estimate

Phase 1 (21, 09, 04, 01, 06, 07, 08) → biome_probe 13 · phase 2 (02, 03) → 18 · phase 3 (05, 23) → 20, **stop for review** · 14d (10 … 17) → 30 · 14l (18, 19) → effects 13. About **22 Cline chats**. Details: `24_phases.md`.

---

## Evil biomes

Two evil biomes (Nuclear, Rusted) are reserved for a later pack. The schema and layout pass are prepared for them, but the biomes themselves are not designed here.

Prepared: every biomes.json entry carries `"spreads": false, "converts": [], "weakness": ""` (biome_probe B1 checks it); biome nums 58–63 are reserved; block ids 107–126 are free; the header comment of `p06_biome_layout.gd` documents the placement (one evil biome per world, at a random edge, 500–800 wide, never adjacent to spawn or to the other evil biome, laid out after the surface biomes and before the roots). The Hum Rifts are the natural seed of a spreading biome; nothing spreads in this pack.

---

## New blocks: 10 (the design's 29 all exist in the catalog; these had no tile id)

The 29 blocks the design references all exist in `data/blocks_catalog.json` with art. But a catalog entry is not a tile: world generation can only place a block that has a `T_*` id. Ten blocks the biomes place had none, so they get ids **97–106**. **No new art for them** (their 16×16 × 3 tiles and smooth sheets are already in the tree); each also gets `PALETTES`, `tile_name`, `TILE_BY_NAME`, `TileGenerator.TYPES` / `IMAGE_TILES`, a merge family where the smooth rules have one, a drop item, and the smooth id.

| Id | Block | Why the biomes cannot ship without it |
|---|---|---|
| 97 | flower_grass | Verdant's top tile is 15% flowering grass |
| 98 | cracked_stone | Crag stone pockets, Granite Deeps root, Stoneworks and Bone Pits blocks |
| 99 | cobblestone | Stoneworks (the Stonebeds default region) and Old Mines blocks |
| 100 | aether_grass | the sky islands' surface |
| 101 | aether_soil | the sky islands' soil |
| 102 | skystone | sky island cores; Space's drifting shards |
| 103 | skystone_brick | sky island shrines |
| 104 | starbrass_plate | shrine trim |
| 105 | sunglass | shrine lamp (emits light) |
| 106 | rain_cloud | sky island rain-cloud basins |

Not added: `darkwood_log`, `willow_leaves` (trees are render-side props in `TreeLayer`; 14g decides biome trees), `hive_comb` (Chitin Hive uses the existing `spore_block`). Ruin/structure blocks are placed by 14g/14j, not by any biome pass; they get ids from 107 up in the task that places them.

**Id ceiling found in the tree:** `WorldRenderer` packs block ids in 7 bits for its smooth-block memo, so a block id ≥ 127 aliases air. Blocks stay ≤ 126 (`Constants.MAX_BLOCK_ID`, enforced by B3); walls never go through that path and start at 127.

## New walls: 20 (ids 127–146)

One per solid buildable biome material, each with wall PNG × 3 (from `make_biome_tiles.py`), an item (`<name>_wall_item`, `places_wall`, category `"placeable"`, stack 999), a workbench recipe (1 block → 4 walls), `ItemRegistry.WALL_ITEMS`:

sandstone, hardened_sand, snow, ice, ice_stone, slate, granite, limestone, marble, basalt, obsidian, mud, clay, cracked_stone, cobblestone, moss_stone, aether_soil, skystone, skystone_brick, starbrass (from starbrass_plate).

None for grass, loose sand, gravel, leaves, wood, plants, ores, gems, crystal formations, glass (sunglass) or cloud; ash_stone and voidstone already had walls. 13 of the 20 are used naturally by a biome; the other 7 are build-only (table in task 09).

---

## ⚠ One decision for the user (blocks task 10's commit)

`worldgen_probe` W7 and `ore_probe` OR25 require the middle of every deep layer to be ≥ 70% plain host rock. Root biomes exist to convert that rock: on Small the Stonebeds mid-band measures **66%** with roots in. The brief forbids lowering a threshold; the design forbids shallow roots.

- **Option A (recommended, implemented, measured: W7 and OR25 pass):** keep 70%, and count a block as host rock for its cell when the biome at that cell places it on purpose (`BiomeData.is_signature(num, tile)`). Two lines, one per probe.
- **Option B:** keep the probes; make roots thin (≈ 40% of their volume). Roots then read as speckled stone, and B21 (≥ 60% signature) fails.

## Decisions taken (the design deferred to the tree, or the tree forced them)

| Design | This pack | Why |
|---|---|---|
| Strata as an extension of `fill_columns` | a separate conversion pass `biome_strata` after caves and ores | ores' host rules, cave cover and W8 read p04's plain grass/dirt/stone; converting afterwards leaves all of them unchanged |
| Ocean floor −70 | −44 | W3 keeps every surface inside SURFACE_MIN 3555 |
| Frostreach base +25 / amp 30 | base +8 / amp 17 | W4: non-feature columns within ±25, feature share ≤ 20% (measured 14.6–16.4%) |
| Random 14a mountains | replaced by the Crags (recorded as heightmap features, like 14a's) | one source of big relief |
| Hum Rifts from the top of the Mouth | from a Well's bottom (the Stonebeds floor) down to the Mouth | the Wells end at the Stonebeds floor in the tree |
| 10 boss set pieces reserved by biomes | the 11 existing arenas and 9 Wells, **read** from `cave_plan` and labelled; none moved | the arenas and Wells already exist (14e) |
| The First Visitor set piece | none: its arena keeps the Silent Expanse label | the design lists it as "special"; nothing to add |
| Stonebeds set pieces "under a Verdant stretch" | not enforced | it would mean moving arenas |
| Deep layers converted whole | host rock + signature features (blobs, geodes, columns) | 45 M tile visits on Medium (~5 s) and it would wipe the host rock ores need |
| Liquids (lakes, lava, sludge) | only the sea fill | 14f |
| Ruins, webs, mine supports, giant mushrooms, trees, decor | not placed | 14g / 14j; their biomes.json `lore` names them |
| Enemy pools, backgrounds, music | only keys that already exist | new content is other packs' work; the data starts using a new key with no code change |

## Conflicts between the brief and the tree

- "Arena walls 97–106": **do not exist**; the tree has 7 walls (90–96). The pack uses 97–106 for blocks and 127–146 for walls.
- `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (`make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs: **not in the snapshot**. The pack ships its own runner and art script (structure reconstructed from the walls 44c shipped; `--calibrate` matches them within 6%).
- `addons/` (the MCP editor plugins) is missing, so the project's autoload lines for them fail to load headless. The test copy had those lines removed; **nothing in this pack edits `project.godot`** — on a machine with the addons, nothing changes.

## Findings in the tree (pre-existing, not fixed, reported)

- `data/recipes.json` holds a **nested list of 44 recipes** at index 46 (`meteorite_bar` …); `RecipeRegistry` skips non-dictionary entries, so those 44 recipes are silently unavailable. `merge_biome_data.py` only appends top-level entries and leaves it alone.
- The `walls` pass takes **~44 s of a 49 s Medium world**. The biome passes add ~2 s.
- `sunglass_16x16.png` and its `_v1` / `_v2` were byte-identical (tiles_probe would fail once sunglass has an id). The art script derives distinct variants by flip / rotation — the only existing art file the pack rewrites.
- Pre-existing probe failures, unchanged: ore_probe OR26 (42 ore sfx .wav missing), ui_probe 2 (weapon icons), weapons_probe 2 (special weapon art).
- The painted backgrounds `SkyLayer.BIOME_FILES` points at (`assets/reference/backgrounds/*.jpeg`) are not in the snapshot; SkyLayer logs them as missing and uses its procedural sky. The biome `background` keys are `BIOME_FILES` keys, so they work as soon as the JPEGs are added.
- `TreeLayer` grows trees only on `T_GRASS` / `T_SNOW`, so Verdant's flowering-grass columns (15%) get no trees. Noted for 14g; not changed.

## Known limits of this pack

- `ore_bias` of pocket and set-piece biomes (Geode Halls, Magma Pockets, Hum Rifts) is **inert**: they are planned after the ore passes, because they need `cave_plan`. Their richness comes from their shell/core blocks instead (task 16).
- Music / ambience: the keys are in biomes.json and the tracker emits `biome_changed`, but nothing listens yet (audio and Renown packs).

---

## Measured results (end of pack)

## VERIFY

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh
```

Expected at the end of the whole pack (measured on a 2-core Linux VM, Godot 4.7.2):

| Probe | PASS / FAIL | Note |
|---|---|---|
| biome_probe | 30 / 0 | new (B1–B30) |
| biome_effects_probe | 13 / 0 | new (task 19) |
| worldgen_probe | 34 / 0 | baseline 34 |
| ore_probe | 28 / 1 | baseline 28 / 1 (OR26: 42 sfx .wav files missing, pre-existing) |
| cave_probe | 125 / 0 | baseline 125 |
| tiles_probe | 7 / 0 | baseline 7 |
| lighting_probe | 18 / 0 | baseline 18 |
| gameplay_probe | 82 / 0 | baseline 82 |
| save_probe | 86 / 0 | baseline 86 |
| smooth_probe | 4981 / 0 | baseline 4981 |
| ui_probe | 27 / 2 | baseline 27 / 2 (missing weapon icons, pre-existing) |
| weapons_probe | 11 / 2 | baseline 11 / 2 (missing weapon art, pre-existing) |
| boot (`main.tscn --quit-after 400`) | no SCRIPT ERROR | |

A task in the middle of the pack checks only its own lines (each file's VERIFY says which); probes for passes that do not exist yet print `SKIP`.

Biome passes on Medium (B19, 2-core VM): **~1,970 ms** of the 2,500 ms budget — biome_layout 3, heightmap 42, biome_grid 24, biome_strata ~640, sky_islands 10, biome_roots ~330, underground_regions ~260, set_pieces 28, layer_pockets 10, hum_rifts 6, biome_convert ~610. Old saves load (save_probe 86 / 0): nothing new is saved, the biome grid is rebuilt from the seed. `GEN_VERSION` 5 → 6.

**End of 14c (phase 3), measured on a copy with 14d and 14l removed:**

| Probe | PASS / FAIL |
|---|---|
| biome_probe | 20 / 0 (B21–B30 SKIP) |
| worldgen_probe | 34 / 0 (W7 without any probe change) |
| ore_probe | 28 / 1 (OR26, pre-existing) |
| cave_probe | 125 / 0 |
| tiles_probe | 7 / 0 |
| lighting_probe | 18 / 0 (no probe change in 14c) |
| gameplay_probe | 82 / 0 |
| save_probe | 86 / 0 |
| smooth_probe | 4981 / 0 |
| boot (`main.tscn --quit-after 400`) | 0 SCRIPT ERROR |

That copy's `p41_walls.gd` was built by applying task 03's STEP 3 edits literally to the original file, so task 03's instructions are tested as written.

## Stop here

Produce the whole pack, then wait: **do not start 14d before the user has reviewed 14c** (phase 3 stop in `24_phases.md`), and do not commit task 10 before the W7 / OR25 answer.
