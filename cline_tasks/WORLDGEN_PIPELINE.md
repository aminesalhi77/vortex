# Vortex — World Generation Pipeline (task pack 14)

Written 2026-10-02 from the Oct 2 snapshot. **Status: 14a, 14i and 14e built and green** (task files `14a_terrain_layers_seeds.md`, `14i_world_maps_preview.md`, `14e_caves.md`); 14b, 14c, 14d, 14f, 14g, 14h, 14j, 14k are design.
Sources: `WORLD_LAYERS_SPEC.md` (v2, with every depth × 0.4), Terraria's pass list (structure only), `VISION.md`, `PROJECT_BRIEF.md`, `data/blocks_catalog.json`, `data/items_catalog.json`, `docs/skills/sandbox-worldgen.md`.

---

## Decisions (Oct 2, from the user)

| # | Decision |
|---|---|
| D1 | Generation works like Terraria: an ordered list of small passes over the whole world, built once at creation |
| D2 | Seeds are a first-class feature: same seed + same size = same world, every time, on every PC; the seed is always visible so worlds can be shared (section 5.1) |
| D3 | Pickaxe tier chain accepted (7.2) |
| D4 | The Wells of Vael accepted (7.3) |
| D5 | Thicker dirt: solid dirt down to a noisy rock line 55–85 tiles under the surface (was 10–30), then stone with dirt pockets (0.2) |
| D6 | Biomes are solid, not a one-tile skin: a desert is sand all the way down, then sandstone; a tundra is snow, then ice; a swamp is mud and clay (0.2, passes 21–24) |
| D7 | Caves come next (14i map tools, then 14e), and every addition in section 1.1 is in: canals, underground and lava rivers, ravines, map preview, waterfalls and lakes, expedition camps, story stones, spider-web caves, hazards, sky islands, secret seeds. Goal: "like Terraria, but better" |

---

## 0. Ground rules this design rests on

### 0.1 World frame at height 4,000

| Item | Value |
|---|---|
| Height | 4,000 tiles for every size (Z 0–3,999) |
| Sea level (average surface) | Z 3,600 |
| Sky | Z 3,600–4,000 (400 tiles) |
| Surface shape | hills ±25, rare mountains up to +170, rare valleys to −45 (shape, not depth: **not** scaled) |
| Bedrock | Z 0–3, plus unbreakable walls beyond x = ±W/2 |
| Widths | Small 9,000 · Medium 13,000 · Large 17,000 · Massive 24,000 · **Test 2,400** (probes only) |
| x range | −W/2 … +W/2, spawn at x = 0, flat for 13 tiles |
| Oceans | 220 tiles at each edge, ~100-tile beach blend |

### 0.2 Layers (depth = tiles below Z 3,600, except Topsoil)

| Layer | Depth | Host rock | Ores | Liquids | Bosses (depth) |
|---|---|---|---|---|---|
| Surface skin | 1–3 tiles | grass / dune_sand / snow / swamp_grass / sand | — | ocean | 6 Warden (altar site), 8 Frozen Vigil (site), 15 Tides of Vael (ocean) |
| Topsoil Caves | 0–120 (from **local** surface) | dirt → stone | coal, copper | pools | — |
| Stonebeds | 120–600 | stone (upper) / dark_stone (lower) | iron, silver | lakes | 7 Iron Congregation ~400 · 1 Buried King ~540 |
| Crystal Caverns | 600–1,400 | crystal_rock | gold, crystal, diamond | big lakes | 9 Drowned Choir-Below ~1,040 · 2 The Choir ~1,200 · 16 Forgotten King ~1,320 |
| Fungal Deeps | 1,400–2,400 | fungal_rock | sporesteel | honey (hives only) | 12 Hive Mother ~1,760 · 3 The Rotmother ~2,160 |
| *Obsidian rim* | 2,320–2,480 | obsidian pockets | obsidian | water + lava → obsidian | — |
| Ash Halls | 2,400–3,200 | ash_stone | obsidian, emberite | lava lakes | 13 Singed One ~2,920 · 4 Mouth's Keeper ~3,080 |
| The Mouth | 3,200–3,600 | voidstone | vortexium | none | 10 First Visitor ~3,440 · 5 The Mouth ~3,560 |

- Deep layer lines are flat: Z = 3,600 − depth, wiggled ±12 (1D noise, periods ~260 and ~60), with a 20-tile dithered blend.
- `layer_depth(x, z)` = `surf(x) − z` while that is < 120, else `max(120, 3,600 − z)`. Every layer, ore band, and probe uses this one function.
- **Not scaled** (tile-scale, scaling makes them vanish): skin 1–3, cave radii, "worms start ≥ 10 tiles down".

**Topsoil, top to bottom (D5, Terraria's "dirt layer"):**
1. Skin 1–3 tiles, by biome.
2. Solid dirt down to the **rock line**, 55–85 tiles under the local surface (1D noise, never straight).
3. An 8-tile dithered dirt → stone transition.
4. Stone to depth 120, with dirt, clay and gravel pockets (pass 10). Below 120, dirt pockets keep appearing ("dirt in rocks") and thin out by ~300.
5. Mountains: the rock line follows the hill, so peaks show stone under a thin dirt cover and get rock/snow caps.

**Biomes are filled, not skinned (D6).** Each biome converts everything in its volume: dirt, stone and pocket rock. Ores, caves and liquids are left alone.

| Biome | Top body (14c) | Deep root (14d) | Shape |
|---|---|---|---|
| Desert | sand (dune_sand) 40–60 deep at the centre, ~15 at the edges | hardened_sand and sandstone in wavy strata 6–14 thick, sand pockets, down to **400** | U, full width at top, narrowing with depth |
| Tundra | snow 30–50 deep | ice_stone with ice blobs and snow pockets, down to **360** | trapezoid, ~30 % narrower at the bottom |
| Swamp | mud the whole way, swamp_grass skin | mud with clay bands, down to **160** | shallow bowl |
| Ocean / beach | sand 25–40 under the sea floor and beach | — | follows the slope |
| Verdant / autumn | grass on thick dirt (above) | none | — |

Tundra's root goes deeper than the spec's 280 so both big biomes reach Stonebeds, as Terraria's snow and desert reach the caverns.

### 0.3 Why the world is baked into a grid (measured here, Godot 4.7.2, 2 cores)

Finite widths (spec v2) make Terraria's model the right one: generate the whole array once, in ordered passes, then read it. The current per-tile pure function can't do global passes (liquid settling, falling sand, worms that cross chunks, biome width rules).

| Measurement (Medium, 13,000 × 4,000 = 52 M tiles) | Time |
|---|---|
| One GDScript loop touching every tile | **5.2 s** |
| Same loop split over WorkerThreadPool (scales with cores) | 3.6 s on 2 cores |
| Column fill from pre-built runs (`append_array`, C++ side) | **0.03 s** |
| FastNoiseLite sampled at every tile | **13 s** (so: never per-tile noise; 1D per column or coarse) |
| 7,000 worms × 60 steps, radius 5, per-tile writes | 6.8 s (needs column-span carving) |
| zstd compress of the tile array | 0.05 s, 52 MB → ~1 MB |

**Performance rules (every pass must follow):**
1. At most **two** whole-grid GDScript sweeps in the entire pipeline. Everything else is per column (C++ fills), sparse (feature lists), or planner-only.
2. Noise is 1D per column or sampled on a coarse lattice and interpolated.
3. Budget: Medium ≤ 45 s on a 4-core PC, Test size ≤ 8 s. Each pass prints its time.
4. A generated world is cached as `user://worlds/<seed>_<size>_<GEN_VERSION>.vxw` (zstd). Loading it meets the brief's "< 5 s world load". Edits stay in the existing sparse overlay.

### 0.4 Data layout

| Store | Type | Size (Medium) | Notes |
|---|---|---|---|
| `tiles` | one PackedByteArray, column-major (index = (x + W/2) × 4,000 + z) | 52 MB | value = tile id + 1, 0 = air. The fill pass appends whole columns on the C++ side |
| `meta` | same shape | 52 MB | bits 0–2 cave category (0 none, 1 pocket, 2 tunnel, 3 chamber, 4 cavern), bit 3 reserved room, bit 4 ever-carved |
| `surface`, `biome`, `layer_line[5]` | PackedInt32Array / PackedByteArray per column | < 1 MB | the "frame" planners read |
| `plans` | Dictionary of plan arrays (worms, rooms, entrances, ore blobs, wells) | small | each planner writes one key, each has a plan hash |
| `rooms`, `props`, `chests`, `spawn`, `safe_zone` | arrays of records | small | consumed by WorldData / future layers |

`WorldData` keeps its public API (`get_tile`, `dig`, `place`, `get_surface_z`, `get_top_solid_z`, `cave_size_at`, chests, trees). Inside: edits first, then the grid; `y` is ignored (the 2D slice); x outside ±W/2 is `T_BEDROCK`. The old `TileColumnCache` goes away (the grid is the cache), which also removes the spec's 330 MB cache concern.

**New files:** `scripts/world/gen/` → `worldgen_config.gd` (every number), `world_grid.gd`, `gen_rng.gd`, `gen_pass.gd`, `world_generator.gd`, `tile_runner.gd`, `worldgen_debug.gd`, `passes/pNN_<name>.gd` (one file per pass). Test: `tests/worldgen_probe.gd`.
Config conflict: `.clinerules` says gen numbers live in `Constants`; the worldgen skill doc (which wins) says one `WorldGenConfig`. 14a moves gen numbers to `WorldGenConfig` and updates the `.clinerules` line. Tile ids, hardness and tiers stay in `Constants`.

---

## 1. Pass pipeline (41 passes, 11 phases)

**Kinds:** **P** planner (reads only config + frame, writes a plan), **S** stamper (applies a plan to tiles), **C** column pass, **X** sparse pass, **W** whole-grid sweep (max 2).

| # | Phase | Pass | Kind | Purpose | Modifies | Task |
|---|---|---|---|---|---|---|
| 01 | 1 Base terrain | `reset` | — | Allocate tiles/meta/frame for W × 4,000, all air | grid | 14a |
| 02 | 1 | `heightmap` | C | Surface Z: 1D fBm hills ±25, rare mountains/valleys (recorded in the plan), flat 13 at spawn | frame.surface | 14a |
| 03 | 1 | `layer_lines` | C | Topsoil floor (surface − 120) + the 4 flat deep boundaries (±12 wiggle) + the 55–85 rock line | frame.layer_line, rock_line | 14a |
| 04 | 1 | `fill_columns` | C | Build each column from runs: grass skin (until 14c), dirt to the 55–85 rock line, 8-tile transition, stone, layer host rocks with 20-tile dither | tiles | 14a |
| 05 | 1 | `bedrock` | C | Z 0–3 bedrock; mark world walls | tiles | 14a |
| 06 | 2 Surface shape | `biome_layout` | P | 1D partition of x into biome spans, width rules, noisy borders | frame.biome, plans.biomes | 14c |
| 07 | 2 | `dunes` | C | Long low dunes on desert spans (amplitude 8–15) | frame.surface, tiles | 14c |
| 08 | 2 | `ocean_edges` | C | Outer 220 tiles slope to an ocean floor ~50 down, 100-tile beach blend | frame.surface, tiles | 14c |
| 09 | 2 | `surface_tunnels` | P+S | Short shallow tunnels and arches 4–20 under the skin (never in safe zone) | tiles, meta | 14e |
| 10 | 3 Minerals | `topsoil_pockets` | X | Dirt, clay, gravel pockets in Topsoil; dirt thins to mostly stone by 120 | tiles | 14b |
| 11 | 3 | `ore_bands` | P+S | 11 ores as TileRunner blobs in their bands, host-rock only | tiles, plans.ores | 14b |
| 12 | 3 | `gems` | P+S | Amethyst clusters, geodes, glowing quartz in Crystal Caverns | tiles | 14b |
| 13 | 4 Caves | `cave_plan` | P | Worm list (~1 per 7,000 tiles²), rooms, boss rooms, wells, entrances | plans.caves | 14e |
| 14 | 4 | `small_holes` | S | Pockets r 1–3 from Stonebeds down | tiles, meta | 14e |
| 15 | 4 | `topsoil_caves` | S | Worms r 2.5–5 in Topsoil | tiles, meta | 14e |
| 16 | 4 | `rock_caves` | S | Worms with radius by layer (3–7 … 3–8) below Topsoil | tiles, meta | 14e |
| 17 | 4 | `big_rooms` | S | Chambers 80–180, geodes 120–340, fungal caverns 300–700 (60–160 tall), Ash halls 600–1,400 × 40–90, Mouth voids | tiles, meta, rooms | 14e |
| 18 | 4 | `boss_rooms` | S | Reserve + carve the 11 underground arenas incl. The Mouth's final chamber (well_stone ring); record 3 surface sites | tiles, meta, rooms | 14e |
| 19 | 4 | `wells` | S | The Wells of Vael: shafts from surface ruins down to the Stonebeds floor (see 7.3) | tiles, meta, rooms | 14e |
| 20 | 4 | `entrances` | S | ~1 per 400 columns, grass → down, outside safe zone | tiles, meta | 14e |
| 21 | 5 Surface biomes | `biome_fill` | C | Biome top bodies (sand 40–60, snow 30–50, mud, beach sand) and skins; rock/snow caps on peaks above +100/+120 | tiles | 14c |
| 22 | 6 Biome roots | `desert_root` | X | U-shape to 400: hardened_sand + sandstone strata, sand pockets; converts all dirt/stone/pocket rock | tiles | 14d |
| 23 | 6 | `tundra_root` | X | Trapezoid to 360: ice_stone, ice blobs, snow pockets | tiles | 14d |
| 24 | 6 | `swamp_root` | X | Bowl to 160: mud with clay bands | tiles | 14d |
| 25 | 7 Pocket rocks | `pocket_rocks` | P+S | Big blobs: limestone (upper Stonebeds), granite + slate (lower), marble (Crystal), mycelium/spore_soil (Fungal), basalt + magma_rock (Ash), void_crystal (Mouth) | tiles | 14b |
| 26 | 8 Liquids | `water` | X | Cave pools/lakes (depth 4–1,200), ocean fill, swamp pools, flooded Drowned Choir room | tiles | 14f |
| 27 | 8 | `lava` | X | Ash Hall lava lakes; rare pockets from 1,920 | tiles | 14f |
| 28 | 8 | `honey_hives` | S | Hive Mother's side area: spore_block shells with honey | tiles, rooms | 14f |
| 29 | 8 | `gravitate_sand` | X | Floating sand / dune_sand falls | tiles | 14f |
| 30 | 8 | `settle_liquids` | X | Liquids fall and level; water touching lava becomes obsidian | tiles | 14f |
| 31 | 9 Decoration | `exposed_ore` | X | Ore touching air → exposed variant (ores with exposed art) | tiles | 14g |
| 32 | 9 | `ceiling_moss` | X | Moss stone on Topsoil/Stonebeds ceilings | tiles | 14g |
| 33 | 9 | `crystal_growth` | X | Crystal plates on Crystal room floors (today's plate rules), quartz/amethyst on walls | tiles | 14g |
| 34 | 9 | `fungal_growth` | X | Glow mushrooms, mycelium floors, giant mushrooms (fungal_stem + fungal_cap) | tiles | 14g |
| 35 | 9 | `deep_detail` | X | Ash floors, magma veins near lava; impossible_geometry in The Mouth | tiles | 14g |
| 36 | 9 | `speleothems` | X | Anchors for stalactites, stalagmites, webs, bones | props | 14g |
| 37 | 10 Spawn + cleanup | `smooth_world` | W | Remove floating single tiles, fill 1-tile holes (carved columns only) | tiles | 14h |
| 38 | 10 | `chests` | X | Treasure chests on room floors | chests | 14h |
| 39 | 10 | `spawn` | C | Flat 13 at x = 0, 3+ headroom, grass, safe zone ±60 (no caves, liquids or entrances; future enemy spawner reads it) | tiles, spawn, safe_zone | 14h |
| 40 | 11 Final | `finalize` | W | Top-solid per column, determinism hash (tiles + meta + plans), validation asserts | frame, hash | 14i |
| 41 | 11 | `debug_png` | — | 1 px = 1 tile PNG (scaled for big sizes); also per-pass snapshots when enabled | file | 14i |

### 1.1 Additions (D7)

Inserted with letter suffixes so no existing number moves. Pass names are seeds, so the order labels are cosmetic.

| # | Phase | Pass | Kind | Purpose | Task |
|---|---|---|---|---|---|
| 16a | 4 Caves | `canals` | S | Long, mostly flat tunnels 300–1,500 wide and 4–8 tall that wander gently. Some are tagged *river* (Stonebeds/Crystal) or *lava river* (Ash Halls) for 14f to fill | 14e |
| 16b | 4 | `ravines` | S | Rare deep cracks from the surface down 300–900, 3–12 wide, narrowing with depth. Several layers in view at once | 14e |
| 26a | 8 Liquids | `rivers` | X | Fill river canals with water (bottom half) and lava-river canals with lava; stone bridges every 80–160 tiles over lava | 14f |
| 26b | 8 | `lakes_and_ponds` | X | Surface ponds in hollows, underground lakes on big room floors | 14f |
| 26c | 8 | `waterfalls` | X | Water springs in cave walls above open drops; 14f places sources, gameplay shows the flow | 14f |
| 27a | 8 | `lava_crust` | X | Thin 1–2 tile floors over lava pockets in the Ash Halls (a hazard you can dig into) | 14f |
| 36a | 9 Structures | `expedition_camps` | P+S | Abandoned camps of the lost expeditions: planks floor, broken lantern, minecart, a chest, a journal page. Deeper = more desperate journal | 14j |
| 36b | 9 | `story_stones` | P+S | Carved stones in Topsoil/Stonebeds with the half-readable language (story beat "depth 0–60") | 14j |
| 36c | 9 | `spider_caves` | P+S | Small web-filled caves (prop anchors) in Stonebeds/Crystal | 14j |
| 36d | 9 | `sky_islands` | P+S | Floating islands of aether grass/soil and skystone, 3–6 per Medium world, some with a lake or a chest | 14j |
| — | UI | map preview | — | The creation screen generates the world in the background and shows its map; Create reuses that world, so starting is instant | 14i |
| — | Seeds | secret seeds | — | Special seed words give a world variant (e.g. "silence": no surface light; "the wells are open": wider wells). Listed in `WorldGenConfig.SECRET_SEEDS` | 14k |
| — | Gameplay | hazards | — | Sand and dune sand fall when dug under; spore gas pockets in the Fungal Deeps hurt over time; lava crust | 14k (gen part in 14f) |

### 1.2 How 14e was built (differences from the table above)

| Item | Spec | Built | Why |
|---|---|---|---|
| Worm density | 1 per 7,000 tiles² | 1 per 14,000, but 140–460 long (was 60–220) with branches (1.2 % per step) | Same open volume, longer connected tunnels instead of hatching |
| Worm spread | uniform | thinned by a slow 2D "cave density" field (700 × 320) | Caves bunch into busy regions and quiet ones, like Terraria |
| Carving | per tile | 8-byte column spans; worms and small holes carved in 32 strips on worker threads | Medium 8.7 s → 4.3 s on a 2-core VM; W29f proves threaded == single-threaded |
| Boss arenas | carved rooms | carved rooms on 3 rows of host-rock floor | Tunnels under an arena left holes in its floor |
| Pass order | 09 surface_tunnels in phase 2 | runs right after the cave passes | It reads the cave plan |
| Cave volume | — | `WorldGenConfig.CAVE_VOLUME` bands per layer; vael/small: topsoil 11 %, stonebeds 20 %, crystal 28 %, fungal 30 %, ash 30 %, mouth 22 % | Checked by W23 |

Notes:
- Phase 5 "corruption/ash" has no Vortex equivalent (VISION has no evil biome), so it is dropped. Sky islands are optional in the spec and left out. They can be added later as one pass after 21.
- Replace rules keep phase order safe: roots convert materials through a map (dirt → X, stone → Y) and never touch ore, air or liquid. Pocket rocks replace only the layer's host rock, so ores from phase 3 survive.

---

## 2. What exists today vs. rewrite vs. new

The current generator is **one per-tile function** (`WorldData._compute_procedural`), not a pass list. Twelve passes have equivalent logic in it.

| Pass | Today (`scripts/world/world_data.gd`) | Verdict |
|---|---|---|
| 05 bedrock | `z < 4 → T_BEDROCK` | **Keep** logic, move to a pass; add walls |
| 02 heightmap | `_compute_surface_z` (2D noise, 890–940) | **Rewrite** (1D, ×4 height, mountains, flat spawn) |
| 04 fill_columns | dirt 6 / gravel 10 in `_compute_procedural`; dark/deep stone in `_depth_stone` | **Rewrite** |
| 06 biome_layout | `_pick_biome` (temp/humid 2D noise) | **Rewrite** (1D spans with width rules) |
| 21 biome_fill | `_compute_surface_tile` (930 snow, 925 rock), one tile deep | **Rewrite** (whole top body, D6) |
| 11 ore_bands | `_check_ore`, `_region_veins`, `_vein_shape` | **Rewrite** (keep "exact count per region" idea, new bands) |
| 14–17 caves | `_cave_category` (4 noise fields per tile) | **Rewrite** as worms + rooms (per-tile noise is 13 s) |
| 20 entrances | `_is_entrance_column` | **Rewrite** |
| 26 water | `_is_lake_cell` | **Rewrite** |
| 27 lava | lava roll in `_depth_stone` | **Rewrite** |
| 31 exposed_ore | `_exposed_ore` | **Keep** the rule, rewrite as a sparse pass |
| 32 ceiling_moss | `_has_cave_ceiling` | **Rewrite** (same idea) |
| 33 crystal_growth | `_cluster_tile` plate rules | **Keep** plate rules, new depth band |
| 34 fungal_growth | mushroom roll in `_depth_stone` | **Rewrite** + new giant mushrooms |
| 38 chests | `_chest_in_column` | **Rewrite** placement, **keep** public API |
| 39 spawn | `find_spawn` | **Rewrite** (reads `grid.spawn`) |

**Totals:** keep 3 · rewrite 16 · new 22 (01, 02, 07, 08, 09, 10, 12, 13, 18, 19, 22–25, 28–30, 35–37, 40, 41).

**Code outside the generator that must follow (no renderer redesign, only constants and lookups):**

| File | Change | Task |
|---|---|---|
| `constants.gd` | `WORLD_DEPTH` 1536 → 4000; `MIN/MAX_SURFACE_Z` → 3,555 / 3,770; new `SEA_LEVEL_Z` 3,600; `BG_FADE_*`, `DARKNESS_SPAN` rescaled to the 3,600-tile underground | 14a |
| `sky_layer.gd` | `DEPTH_BANDS` and `_pick_biome` → `world.layer_at()` / `world.surface_biome_at()` | 14a (layers), 14c (biomes) |
| `tree_layer.gd` | `MIN_SURFACE_Z − 30` darkness cutoff → `SEA_LEVEL_Z`-based | 14a |
| `main.gd` | `WorldData.new(seed, size)`; generation moves behind the loading screen | 14a (sync), 14h (threaded) |
| `world_renderer.gd` `_draw_background` | the void starts under the lowest surface on screen, not the player's column (mountains painted the sky beside them as void) | 14a |
| `world_create.gd` + `GameSession` | world size choice (default Medium) | 14a |
| `tile_generator.gd`, `item_registry.gd`, `constants.gd` | register the 38 new tiles (section 7) | 14a |

---

## 3. Task files

| Task | Passes | Also builds | Probe checks added | Done when |
|---|---|---|---|---|
| **14a** Terrain shape + layers + bedrock + seeds | 01–05 | grid, config, rng, pass runner, WorldData switch-over, constants rescale, size option, seed fixes (5.1), 38 tile registrations + honey art, pickaxe chain, `.clinerules` update; trims cave_probe; gameplay_probe places its own gold | W1–W8 + S1–S3 | world walks, digs, renders at Z 3,600; ALL GREEN |
| **14i** Map tools + preview | 40–41 | PNG exporter (palette from `Constants.PALETTES`), per-pass snapshots, `tests/worldgen_map.gd` tool, plan hashes, **map preview on the creation screen** (generated on a worker thread; Create reuses the grid) | W9–W12 | PNG of seed 20260227 matches the layer picture; preview appears within the generation time |
| **14c** Surface biomes | 06, 07, 08, 21 | `surface_biome_at()`, SkyLayer biome names | W13–W17 | biomes 500–1,500 wide, oceans at both edges, deserts are deep sand |
| **14b** Ores + gems + pocket rocks | 10, 11, 12, 25 | `TileRunner` blob brush (shared with 14e) | W18–W22 | 11 ores in band, counts in range |
| **14e** Caves | 09, 13–20, 16a, 16b | worm carving by column spans; room shapes; canals; ravines | W23–W29 | cave % per layer in band, 11 boss rooms carved, canals and ravines present |
| **14d** Biome roots | 22–24 | material conversion maps | W30–W31 | roots at 400 / 280 / 160 with wiggled edges |
| **14f** Liquids | 26–30, 26a–26c, 27a | settle loop (sparse queue, iterative) | W32–W35 | nothing liquid hangs over air; honey only in hives; rivers in river canals |
| **14g** Cave decoration | 31–36 | `grid.props` anchors drawn in the debug PNG | W36–W38 | moss/crystals/mushrooms only where they belong |
| **14h** Spawn + cleanup | 37–39 | world file cache (zstd) + threaded generation with pass names on the loading screen | W39–W42 | spawn flat and safe; second launch loads from cache |
| **14j** Structures | 36a–36d | camps, story stones, spider caves, sky islands; `CaveDecorLayer` (DecorLayer pattern) draws webs, stalactites, lanterns | W43–W46 | each structure on solid ground, inside its layer, outside the safe zone |
| **14k** Secret seeds + hazards | — | `WorldGenConfig.SECRET_SEEDS`, falling sand on dig, spore gas damage | W47–W48 + gameplay checks | a secret seed changes the world and shows a hint on the creation screen |

Every task ends with `GODOT=godot bash cline_tasks/tools/run_tests.sh` → **ALL GREEN**, and raises the `worldgen_probe` minimum in `run_tests.sh` to the number of checks active so far.

---

## 4. Build order and dependencies

Revised after D7: caves move up, because 14a already writes a grass skin for entrances to start from.

| Order | Task | Needs | Why here |
|---|---|---|---|
| 1 | 14a ✓ | — | Everything reads the grid and frame |
| 2 | 14i | 14a | Skill rule: exporter + determinism test before any tuning. The preview also needs it |
| 3 | 14e | 14a, 14i | Caves are the biggest visual change; tuned by looking at maps |
| 4 | 14c | 14a | Biome layout and fill. Fill converts dirt/stone but never fills cave air, so it can follow caves |
| 5 | 14b | 14a | Ores and pocket rocks replace host rock only, so caves stay open |
| 6 | 14d | 14c | Roots follow the biome spans |
| 7 | 14f | 14e, 14d | Pools, rivers and lakes need cave floors; sand falls inside roots |
| 8 | 14g | 14b, 14e, 14f | Exposed ore needs caves and ores; decoration skips liquid cells |
| 9 | 14j | 14e, 14g | Structures sit in finished caves and on finished ground |
| 10 | 14h | all gen tasks | Spawn cleanup and the world cache come last |
| 11 | 14k | 14h | Secret seeds change config before generation; hazards are gameplay |

Gameplay stays playable after every step: 14a writes a grass skin everywhere, so trees still grow before 14c exists.

---

## 5. Determinism rules

1. **Pass seed.** `pass_seed = GenRng.pass_seed(world_seed, pass_name)`: two FNV-1a 32-bit lanes plus the murmur3 finalizer, in `gen_rng.gd`. Every multiply is split into 16-bit halves, because signed 64-bit overflow is undefined in the C++ that runs GDScript. An independent Python port gives identical numbers. Not `String.hash()`, because its algorithm isn't a documented contract across Godot versions. Pass names are frozen once shipped. Renaming a pass changes worlds, so it requires a `GEN_VERSION` bump.
2. **One RNG per pass.** `RandomNumberGenerator` seeded with `pass_seed`, never shared. No global `randf()` / `randi()` anywhere in `scripts/world/gen/`. The probe greps for these.
3. **Feature sub-streams.** Feature *i* of a planner uses `hash(pass_seed, i)`. Changing the worm count then never reshuffles the worms before it.
4. **Position randomness** uses `hash3(x, z, pass_seed)` (integer mixing, masked to 63 bits), never RNG state. Pass seeds replace today's hand-picked salts.
5. **Planners read only config + frame**, never `tiles`. So a plan doesn't depend on which passes ran before it, and adding, removing or reordering any other pass leaves it byte-identical. Stampers read `tiles` only to apply their replace rules.
6. **Ordered iteration.** Plans are arrays sorted by (x, z). No Dictionary iteration decides generation order.
7. **Threads.** Allowed only in column passes. Each worker owns a disjoint x range and uses position hashes only. Settling passes are single-threaded.
8. **Floats.** FastNoiseLite seeds derive from `pass_seed`. It is sampled only at integer coordinates and in 1D/coarse lattices. No float feeds a hash.
9. **Versioning.** `WorldGenConfig.GEN_VERSION` is stored in the cache file name and the save. A cached world with a different version is regenerated.
10. **Hash.** `finalize` SHA-256s tiles + meta + every plan (`HashingContext`, C++ fast) and keeps per-plan hashes for rule 5's test.

### 5.1 Seeds for players (D2)

| Rule | Today | 14a |
|---|---|---|
| A number seed is used as-is | yes | yes (masked to 63 bits) |
| A text seed always gives the same number | `String.hash()`: 32-bit, not a documented contract | `GenRng.seed_from_text()` = FNV-1a 64, so "vael" is the same world on every PC and Godot version |
| A blank seed | `randi()` drawn but never shown, so the world can't be shared | a random number is drawn **and written into the seed text** before the world is made |
| Seed shown | only on the creation screen | creation screen, pause menu ("Seed: vael · Medium"), console at boot |
| World identity | seed | seed + size + `GEN_VERSION` (the cache file name uses all three) |

Probe checks: **S1** the same text gives the same seed number in two runs and matches a frozen expected value; **S2** a blank seed ends up with non-empty, numeric seed text; **S3** the same seed and size twice → identical world hash (this is W9's twin on the player path through `GameSession`).

---

## 6. Test plan

### 6.1 `cave_probe.gd` (161 checks today)

It samples a 64 × 64 **x/y** square, which is meaningless once the world is a 2D slice. It becomes the API/gameplay-invariant suite. Generation statistics move to `worldgen_probe`.

| Check group (today) | Change | When |
|---|---|---|
| Sweep region `X0/Y0 = −100`, 64 × 64 | → x −1,200…+1,199 at y = 0 on a Test world | 14a |
| z < 4 is bedrock | keep | — |
| top-Z, dig, place, dig to bedrock, edit bounds | keep; coordinates (4000, 4000) → in-range x | 14a |
| lava stops a dig | keep; search Ash Halls for a lava column | 14f (skipped until then) |
| spawn on solid, top-Z | keep | — |
| background colour + `depth_darken` at Z 940/800/700/400/200 | same assertions at rescaled Z | 14a |
| palette / TYPES / item checks per cave tile | keep and extend to the 38 new tiles; `TYPES.size() == 31` → 69 | 14a |
| cave entrance near spawn / entrances exist / every air tile has a category / chamber with roof / exposed ore | **move** → worldgen_probe W24, W25, W26 | 14a moves, 14e activates |
| ore in band / every ore exists / vein sizes | **move** → W18–W20 (new bands and blob sizes) | 14b |
| cave volume 15–20 %, tunnels largest | **move** → W23 (per-layer bands; tunnels largest in Topsoil + Stonebeds only, since Ash halls dwarf tunnels by design) | 14e |
| cluster plates 4–6 wide, rich 10–26 | **move** → W37, rules unchanged, depth band 600–1,400 | 14g |
| chests in chamber, on floor, count | **move** → W41 (count per room instead of per area) | 14h |
| lakes exist, every lake cell holds water | **move** → W32–W35 | 14f |

`run_tests.sh` minimum for cave_probe drops to the kept count after 14a.

### 6.2 Other existing tests

| Test | Change | Task |
|---|---|---|
| `gameplay_probe` "found gold ore" (searches depth 90–280) | Tier checks place their own gold with `world.place()`. "Gold exists" becomes W19 | 14a |
| `gameplay_probe` "copper pickaxe can mine gold" | → "iron pickaxe can mine gold" if the tier chain in 7.2 is accepted | 14a |
| `tiles_probe` image count = TYPES | needs honey PNGs (made with `cline_tasks/art_tools`) | 14a |
| `perf_walk`, `ui_probe`, `weapons_probe`, `smooth_probe` | none expected; run them | — |
| boot 400 frames | generates Medium synchronously until 14h; watch the 300 s timeout | 14a–14h |

### 6.3 `worldgen_probe.gd` — 42 checks

Runs a **Test** world (2,400 × 4,000) twice and a **Small** world once (for biome widths). A check whose pass isn't in the pipeline prints `SKIP` and isn't counted.

| # | Check | Task |
|---|---|---|
| W1 | Grid is W × 4,000 for Test and Small; x beyond ±W/2 reads bedrock | 14a |
| W2 | Z 0–3 is bedrock in every column | 14a |
| W3 | Mean surface 3,600 ± 10; all columns within 3,555–3,770 | 14a |
| W4 | ≥ 95 % of columns within ±25 of the mean (mountains and valleys rare) | 14a |
| W5 | Spawn columns x −6…+6 share one surface Z | 14a |
| W6 | Each layer line stays within ±12 of nominal and has ≥ 8 distinct values per 1,000 columns | 14a |
| W7 | Mid-band of each layer: ≥ 70 % of solid tiles are that layer's host family | 14a |
| W8 | Rock line sits 55–85 under the surface in ≥ 95 % of land columns, with ≥ 8 distinct values per 1,000 columns | 14a |
| W9 | Every planner's plan hash is identical across two runs | 14i |
| W10 | Plans unchanged with `fill_columns` and `bedrock` switched off (planners never read tiles) | 14i |
| W11 | Map at 1/4 is W/4 × 1,000 px with ≥ 8 colours | 14i |
| W12 | Preview map ≤ 560 px wide, sky on top, rock below; `finalize` found no bad cells | 14i |
| W13 | Small has verdant, desert, tundra, swamp, and an ocean at each edge | 14c |
| W14 | Major biome spans 500–1,500 wide; small patches 150–400 | 14c |
| W15 | Spawn column is verdant | 14c |
| W16 | 220 ocean columns per edge with water at the surface; beach ≤ 100 | 14c |
| W17 | Desert centre is sand ≥ 40 deep, tundra centre snow ≥ 30 deep, swamp mud to its root; skin matches biome in ≥ 98 % of columns | 14c |
| W18 | Every ore tile is inside its band (all 11) | 14b |
| W19 | All 11 ores present on Small | 14b |
| W20 | Ore count per 1,000 columns within ±40 % of the config target | 14b |
| W21 | Gems only in Crystal Caverns; limestone only upper Stonebeds; slate and granite only lower | 14b |
| W22 | Pocket rocks never replaced ore | 14b |
| W23 | Cave volume per layer inside its config band; tunnels largest in Topsoil + Stonebeds | 14e |
| W24 | Entrances = W / 400 ± 30 %; none within the safe zone | 14e |
| W25 | Every cave air tile has a category (`cave_size_at` ≠ NONE) | 14e |
| W26 | A chamber with a solid roof exists; cave walls expose ore | 14e |
| W27 | Ash halls 600–1,400 wide; fungal caverns 300–700 | 14e |
| W28 | All 11 underground boss rooms carved within ±40 of target depth, solid floor | 14e |
| W29 | Mouth chamber at depth ≥ 3,500 on well_stone; Forgotten King room has no opening (secret) | 14e |
| W29a | Canals 300–1,500 long, open end to end; rivers and lava rivers tagged | 14e |
| W29b | Ravines ≥ 300 deep, open halfway down, ≥ 300 from spawn | 14e |
| W29c | 9 wells open from surface to the Stonebeds floor, with well_stone posts, ≥ 300 from spawn | 14e |
| W29d | No cave opens within 60 columns of spawn down to 40 deep | 14e |
| W29e | Cave plan identical with `small_holes` and `rock_caves` switched off | 14e |
| W29f | Threaded and single-threaded carving give the same world hash | 14e |
| W30 | Desert root bottom 400 ± 40 and narrower with depth; tundra 360 ± 40; swamp 160 ± 20; no dirt or plain stone left inside any root | 14d |
| W31 | Root side edges move ≥ 6 columns over their depth (not straight) | 14d |
| W32 | After settling, no water/lava/honey has air directly below | 14f |
| W33 | Honey only inside hive rooms in the Fungal Deeps | 14f |
| W34 | Lava only at depth ≥ 1,920; non-ocean, non-swamp water only at depth ≤ 1,200 | 14f |
| W35 | No water touches lava (contact became obsidian) | 14f |
| W36 | Exposed ore only where ore touches air, and every such ore is exposed | 14g |
| W37 | Crystal plates 4–6 wide, 10–26 ore each, only 600–1,400 | 14g |
| W38 | Moss only on ceilings; mushrooms and mycelium only in the Fungal Deeps | 14g |
| W39 | Spawn: 13 flat columns, 3+ headroom, standing on grass | 14h |
| W40 | No cave air, liquid or entrance inside the safe zone | 14h |
| W41 | Chests on room floors (solid below, air at the chest) | 14h |
| W42 | No floating single tiles in carved columns | 14h |

Also printed, not asserted: per-pass time, total time, tiles per type, cave % per layer.

---

## 7. New tiles (ids 32–69)

### 7.1 Table

Hardness from `blocks_catalog.json` (seconds). "Tier" = lowest pickaxe that mines it (see 7.2). Light = emits through `TileGenerator.EMISSION`. All 37 tiles with art already have their 3 variants in `assets/tiles/vortex/`.

| ID | Const | Art / catalog id | Hardness | Tier | Drop item | Item exists? | Light |
|---|---|---|---|---|---|---|---|
| 32 | T_GRANITE | granite | 1.1 | 1 | granite | add | — |
| 33 | T_SLATE | slate | 1.0 | 1 | slate | add | — |
| 34 | T_LIMESTONE | limestone | 0.8 | 0 | limestone | add | — |
| 35 | T_CRYSTAL_ROCK | crystal_rock | 1.1 | 3 | crystal_rock | add | — |
| 36 | T_FUNGAL_ROCK | fungal_rock | 1.1 | 5 | fungal_rock | add | — |
| 37 | T_ASH_STONE | ash_stone | 1.4 | 6 | ash_stone | add | — (catalog says #ff5020, off: host rock) |
| 38 | T_BASALT | basalt | 1.4 | 6 | basalt | yes | — |
| 39 | T_MAGMA_ROCK | magma_rock | 1.6 | 7 | magma_rock | add | #ff8a2a r4 |
| 40 | T_VOIDSTONE | voidstone | 2.2 | 8 | voidstone | add | — (catalog says #8b5cf6, off: host rock) |
| 41 | T_COAL | coal_ore | 1.2 | 0 | coal | yes | — |
| 42 | T_SILVER | silver_ore | 1.5 | 2 | silver_ore | yes | — |
| 43 | T_DIAMOND | diamond_ore | 1.65 | 4 | diamond | yes | — |
| 44 | T_SPORESTEEL | sporesteel_ore | 1.8 | 5 | sporesteel_ore | yes | — |
| 45 | T_EMBERITE | emberite_ore | 2.1 | 7 | emberite_ore | yes | #ff8a2a r3 |
| 46 | T_VORTEXIUM | vortexium_ore | 2.4 | 8 | vortexium_ore | yes | #8b5cf6 r3 |
| 47 | T_HONEY | honey (made in 14a: the water tile recoloured amber) | ∞ (liquid) | — | none (like water) | — | — |
| 48 | T_CLAY | clay | 0.45 | 0 | clay | yes | — |
| 49 | T_MUD | mud | 0.35 | 0 | mud | yes | — |
| 50 | T_SWAMP_GRASS | swamp_grass | 0.35 | 0 | mud | yes | — |
| 51 | T_DUNE_SAND | dune_sand | 0.3 | 0 | dune_sand | add | — |
| 52 | T_HARDENED_SAND | hardened_sand | 0.8 | 0 | hardened_sand | add | — |
| 53 | T_SANDSTONE | sandstone | 1.0 | 0 | sandstone | yes | — |
| 54 | T_ICE | ice | 0.5 | 0 | ice | yes | — |
| 55 | T_ICE_STONE | ice_stone | 1.0 | 1 | ice_stone | add | — |
| 56 | T_MYCELIUM | mycelium | 0.45 | 0 | spore_soil | yes | — |
| 57 | T_SPORE_SOIL | spore_soil | 0.45 | 0 | spore_soil | yes | #ffd040 r2 |
| 58 | T_FUNGAL_STEM | fungal_stem | 0.6 | 0 | fungal_log ("Fungal Stalk") | yes | — |
| 59 | T_FUNGAL_CAP | fungal_cap | 0.5 | 0 | fungus_block | yes | — |
| 60 | T_MARBLE | marble | 1.1 | 3 | marble | yes | — |
| 61 | T_GLOWING_QUARTZ | glowing_quartz | 1.2 | 3 | glowing_quartz | add | #ffffff r4 |
| 62 | T_AMETHYST | amethyst_cluster | 1.5 | 4 | amethyst | yes | #c49aff r3 |
| 63 | T_GEODE | geode | 1.6 | 4 | amethyst | yes | — |
| 64 | T_ASH | ash | 0.4 | 0 | ash_block | yes | — |
| 65 | T_OBSIDIAN_BLOCK | obsidian | 2.0 | 6 | obsidian | yes | — |
| 66 | T_VOID_CRYSTAL | void_crystal | 2.0 | 8 | void_crystal | add | #a066f0 r4 |
| 67 | T_IMPOSSIBLE | impossible_geometry | 2.5 | 8 | impossible_geometry | add | — |
| 68 | T_WELL_STONE | well_stone | ∞ | — | none (story-only) | — | #8b5cf6 r5 |
| 69 | T_SPORE_BLOCK | spore_block | 0.4 | 0 | spore_block | add | #ffd040 r2 |

- **Voidstone verified:** `voidstone` is The Mouth's host rock (art, catalog entry, VISION 2.3). The ore is `vortexium_ore` (items catalog). No item `voidstone` exists yet, so 14a adds it.
- `T_OBSIDIAN` (15) stays the ore in stone. `T_OBSIDIAN_BLOCK` (65) is the plain glass where water met lava. Both drop `obsidian`.
- Exposed variants exist only for the 5 old ores. The new ores show no exposed look until art is made (W36 checks only ores with exposed art).
- Host rocks (ash_stone, voidstone) don't emit, even though the catalog gives them a colour. They fill whole layers, so every on-screen tile would become a light source. Their art already carries the glow.
- Item defs added in 14a (15, icons made with `cline_tasks/art_tools`): granite, slate, limestone, crystal_rock, fungal_rock, ash_stone, magma_rock, voidstone, dune_sand, hardened_sand, ice_stone, glowing_quartz, void_crystal, impossible_geometry, spore_block. Ash, fungal cap and fungal stem reuse the existing `ash_block`, `fungus_block` and `fungal_log` items.
- `impossible_geometry` and `well_stone` shipped with three identical variant PNGs. 14a made real variants (mirrored/flipped triangle; dimmer/brighter rune).
- `T_DEEP_STONE` (19) is no longer generated (kept for saves, recipes, items). `T_DARK_STONE` (18) becomes the lower-Stonebeds host.

### 7.2 Pickaxe tier chain (accepted, D3): one tier below the pickaxe each ore makes

| Pickaxe tier | 0 Hand | 1 Wood | 2 Copper | 3 Iron | 4 Gold | 5 Crystal | 6 Sporesteel | 7 Obsidian | 8 Emberite | 9 Vortexium |
|---|---|---|---|---|---|---|---|---|---|---|
| Unlocks | dirt, stone, coal, clay… | copper, granite, slate | iron, silver | gold, crystal_rock, marble, quartz | crystal ore, diamond, amethyst | fungal_rock, sporesteel | ash_stone, basalt, obsidian | emberite, magma_rock | voidstone, vortexium, void_crystal | — |

This **changes four existing values**: iron 1 → 2, gold 2 → 3, crystal 3 → 4, obsidian 4 → 6. `TIER_NAMES` grows from 5 to 10 entries.

### 7.3 Notes for 14e and 14g

- **Wells (pass 19, accepted, D4)** come from the lore ("the Wells are open again — but they hum"). Nine shafts on every world size, each 4–6 wide, from a ruined well_stone ring on the surface down to the Stonebeds floor (depth 600), where they break into the cave system. They stop there so they aren't a shortcut to The Mouth.
- **Stalactites and the other props (pass 36)** are recorded as anchors and shown in the debug PNG. Drawing them in game needs a `CaveDecorLayer` copied from the `DecorLayer` pattern. That's a separate small task, not part of 14g.
