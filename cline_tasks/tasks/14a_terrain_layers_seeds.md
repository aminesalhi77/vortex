# Task 14a — World gen, part 1: Terraria-style pass pipeline, layers, bedrock, seeds

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 01–13 must already be applied. This is the first task of pack 14 (world generation). Read `cline_tasks/WORLDGEN_PIPELINE.md` sections 0, 1 and 5 first. They explain everything below.

## What the user wants (read this before anything else)
- World generation that works **like Terraria's**: an ordered list of small passes, each doing one job (shape the ground, fill the layers, add bedrock…), run once when the world is created.
- **Seeds that work:** the same seed and size give the same world on every PC and every Godot version. The seed is always visible, so worlds can be shared.
- A **thicker dirt layer** (55–85 tiles of solid dirt, like Terraria), not 6.
- The world from the spec, at **4,000 tiles tall**: Sky → Topsoil → Stonebeds → Crystal Caverns → Fungal Deeps → Ash Halls → The Mouth → bedrock.
- The **pickaxe chain**: each ore needs the pickaxe one tier below the one it makes.

What 14a does **not** do yet (later tasks): biomes (14c), ores (14b), caves (14e), biome roots (14d), liquids (14f), decoration (14g), safe spawn + world file cache (14h), the debug PNG exporter (14i). After 14a the world is solid layered rock under grass. That is expected.

## Everything is already written and tested
All files are in `cline_tasks/files/step14a/` at their project paths. They were built and run on the Oct 2 snapshot with Godot 4.7.2: `run_tests.sh` → **ALL GREEN**. `14a_changes.patch` is the same change as a diff, for reading or for applying by hand if a file in your game has changed since Oct 2.

## Steps
1. **Copy** every file from `cline_tasks/files/step14a/` into the project root, keeping paths (it overwrites the 17 changed files and adds the new ones). Do not copy `14a_changes.patch`.
   - If `git status` shows one of the overwritten files had local changes made after Oct 2, do NOT overwrite that file. Apply its hunks from `14a_changes.patch` by hand instead.
2. **Copy** `cline_tasks/tools/run_tests.sh` as-is (it is already updated in this pack's `cline_tasks/`).
3. **Import:** `godot --headless --path . --import`
4. **Run:** `GODOT=<your godot> bash cline_tasks/tools/run_tests.sh` → must print **ALL GREEN** with:

   | Test | Expected |
   |---|---|
   | cave_probe | PASS=124 FAIL=0 |
   | worldgen_probe | PASS=11 FAIL=0 |
   | gameplay_probe | PASS=28 FAIL=0 |
   | ui_probe | PASS=26 |
   | tiles_probe | PASS=7 |
   | weapons_probe | PASS=13 |
   | perf_walk | PERF PASS |
   | boot 400 frames | no SCRIPT ERROR |

5. **Look at it in the game** (report numbers, not adjectives):
   - Start a new world. The creation screen has a **World size** row (Small / Medium / Large / Massive). Leave the seed blank and create.
   - Press Esc → Settings word → the pause menu shows **"Seed: <9 digits> · Medium world"** and a **Copy Seed** button.
   - Spawn is flat grass. Dig down: ~55–85 tiles of dirt, then stone, dark stone (~360 down), blue crystal rock (~600), green fungal rock (~1,400), red ash stone (~2,400), purple voidstone (~3,200), bedrock at the very bottom.
   - Walk ~2,000 tiles either way: you should meet a mountain (up to +170) with a stone core, and the sky beside it is sky, not black.
   - Boot log prints `[Vortex] generating medium world, seed "…"` and `world ready in ~1000 ms (13000 x 4000, hash …)`.

## What changed, and why

### New: `scripts/world/gen/` — the pass pipeline
| File | What it is |
|---|---|
| `worldgen_config.gd` (`WorldGenConfig`) | **Every** world-gen number: sizes, height 4,000, sea level 3,600, hills, mountains, layer depths, rock line, `GEN_VERSION` |
| `gen_rng.gd` (`GenRng`) | Deterministic hashing. `pass_seed(world_seed, "name")`, `hash3(x, z, seed)`, `seed_from_text()`. All math in overflow-free 32-bit lanes |
| `world_grid.gd` (`WorldGrid`) | The generated world: `tiles` (one byte per cell, id + 1), `meta` (cave category bits, used from 14e), per-column `surface` / `biome` / `rock_line` / `layer_lines`, `plans`, `layer_at()`, `layer_depth()`, `compute_hash()` |
| `gen_pass.gd` (`GenPass`) | Base class: `pass_name` (= its seed), own `rng`, `make_noise()` |
| `world_generator.gd` (`WorldGenerator`) | Runs `PASS_SCRIPTS` in order, times each pass, can disable passes by name, hashes the result |
| `passes/p01_reset.gd` … `p05_bedrock.gd` | Passes 01–05: reset, heightmap, layer_lines, fill_columns, bedrock |

Timings measured here (2-core VM): Small 0.53 s, Medium 0.72 s for these five passes.

### Changed
| File | Change |
|---|---|
| `world_data.gd` | Reads the generated grid instead of computing each tile from noise. **Public API unchanged** (`get_tile`, `dig`, `place`, `get_surface_z`, `get_top_solid_z`, `cave_size_at`, chests, trees). New: `WorldData.new(seed, size, pre_generated := null)`, `layer_at()`, `layer_name_at()`, `surface_biome_at()`, `min_x`/`max_x`/`width`. `y` is accepted but the world is one slice. x beyond ±W/2 is a bedrock wall. The old noise caves, ore veins and chamber chests are removed (they come back as passes in 14b/14e/14h) |
| `constants.gd` | `WORLD_DEPTH` 4000, `SEA_LEVEL_Z` 3600, `MIN/MAX_SURFACE_Z` 3555/3770, `LIGHT_FULL_Z`, `DARKNESS_SPAN` 2900, background fade rescaled. 38 new tiles (ids 32–69) with names, palettes (average colour of their art), hardness. Pickaxe chain in `MIN_TIER`, `TIER_NAMES` → 10 entries. Old cave/ore tuning constants removed (they now live in `WorldGenConfig`) |
| `tile_generator.gd` | The 38 tiles in `TYPES` (31 → 69) and `IMAGE_TILES`. Emission only for sparse tiles (magma rock, emberite, vortexium, quartz, amethyst, void crystal, spore soil/block, well stone). Host rocks that fill whole layers don't emit |
| `item_registry.gd` | Tile → item for the new tiles. Honey and well stone drop nothing (unbreakable) |
| `data/items_catalog.json` + `assets/items/` | 15 new block items with icons made by `cline_tasks/art_tools` (`catalog.py` / `mats.py` updated so the tool stays the source) |
| `data/smooth_rules.json` | Tile numbers 32–69 → their catalog blocks, so smooth edges work on them; honey is "open" like water |
| `world_create.gd`, `game_session.gd`, new `world_seed.gd` (`WorldSeed`) | World size picker. Text seeds through `WorldSeed`/`GenRng` (not `String.hash()`). A blank seed draws a 9-digit number and stores it as the seed text |
| `pause_menu.gd` | "Seed: … · <Size> world" line and a Copy Seed button (below Achievements so focus still lands on Resume) |
| `main.gd` | `WorldData.new(seed, size)`, fills `GameSession.active_world`, logs size/seed/hash |
| `sky_layer.gd` | Underground backgrounds follow `world.layer_name_at()` instead of the old 10/60/200/500/700/900 depth bands |
| `world_renderer.gd` | **One** change in `_draw_background()`: the void starts under the lowest surface on screen, not the player's column (mountains up to +170 painted the sky beside them black) |
| `assets/tiles/vortex/` | `honey_16x16` (+v1, v2): the water tile recoloured amber. `impossible_geometry` and `well_stone` `_v1`/`_v2` made distinct (they were byte-identical copies, which tiles_probe now catches) |
| `tests/cave_probe.gd` | Now the world-API suite on a 2D strip of a "test" world. Generation statistics moved to worldgen_probe |
| `tests/worldgen_probe.gd` (new) | W1–W8 (frame, bedrock, surface, layers, thick dirt) + S1–S3 (seeds, determinism). Checks name their pass; future tasks add theirs |
| `tests/gameplay_probe.gd` | Tier checks place their own gold block; copper can no longer mine gold, iron can |
| `cline_tasks/tools/run_tests.sh` | worldgen_probe added; cave_probe min 124, gameplay min 28 |
| `.clinerules` | World-gen rules: passes, `WorldGenConfig`, pass seeds, seed identity |

## Do NOT change
- The renderer beyond the one `_draw_background()` change, autotiling, the light shader, smooth blocks, combat, the UI theme.
- Tile ids 0–31, or the order of ids 32–69 (saved edits store ids).
- Pass names (`reset`, `heightmap`, `layer_lines`, `fill_columns`, `bedrock`): a name is its seed, so renaming one changes every world. Bump `WorldGenConfig.GEN_VERSION` if a pass's output changes on purpose.
- Don't call `randf()`/`randi()` anywhere under `scripts/world/gen/`.

## If something fails
- `Identifier not found: GameSession` in a test → the test referenced an autoload at compile time; use `root.get_node("/root/GameSession")`.
- `tiles_probe` "distinct second variant" fails → a variant PNG was not copied (step 1).
- Boot takes > 300 s → you are not on the step14a `world_data.gd` (old per-tile generation at 4,000 height is very slow).
- worldgen_probe S1 fails → `gen_rng.gd` was edited. The frozen value 789652687271177568 for "vael" is what every shared text seed depends on.

## Done when
`run_tests.sh` prints ALL GREEN with the numbers above, and the in-game checks in step 5 are reported with numbers.
