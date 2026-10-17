# 24 — Phases: the order to run this pack in

Not a code task: the running order, what each phase proves, and where to stop for review.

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

**Rules for every phase**
- One task file = one Cline chat (two where the file says so). Paste the whole file; Cline reads `14_biomes_UPDATED.md` only for flavour, never over the file.
- Plan mode first for tasks marked so (09, 10).
- After each task: its own VERIFY, then commit. After each phase: the phase check below, then the full runner.
- A failing check is reported, never "fixed" by loosening a threshold.
- **Stop after phase 3 for the user's review of 14c.** Do not start 14d until the user says so. Task 10 additionally waits for the W7 / OR25 decision.

---

## 14c — the surface, the sky, space

### Phase 1 — data, layout, grid, map, probe (7 chats)

| Order | Task | What lands |
|---|---|---|
| 1 | `21_art_pipeline.md` | `make_biome_tiles.py`; 88 PNGs (or copy `22_assets/`) |
| 2 | `09_14c_constants.md` | ids 97–106 and 127–146, items, recipes, smooth ids, config, `GEN_VERSION` 6 |
| 3 | `04_14c_biomes_json.md` | `data/biomes.json`, `BiomeData` |
| 4 | `01_14c_biome_layout.md` | pass `biome_layout` |
| 5 | `06_14c_biome_grid.md` | pass `biome_grid`, `WorldGrid.biome_at`, `WorldData.biome_at` |
| 6 | `07_14c_debug_map.md` | `tools/biome_map.gd` |
| 7 | `08_14c_tests.md` | `tests/biome_probe.gd` |

Phase check: `BIOME_MIN=13 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe worldgen_probe ore_probe cave_probe tiles_probe lighting_probe smooth_probe` → biome_probe **PASS=13 FAIL=0** (B1–B9, B17–B20; 17 SKIP); worldgen 34 / 0, ore 28 / 1, cave 125 / 0, tiles 7 / 0, lighting 18 / 0, smooth 4981 / 0. Tiles in the world are unchanged except that `GEN_VERSION` is 6 (layout and grid only label columns). The map shows the surface patchwork.

### Phase 2 — terrain and strata (2–3 chats)

| Order | Task | What lands |
|---|---|---|
| 8 | `02_14c_biome_heights.md` | heightmap per biome (hills / flat / dunes / ridged / coast), W29c probe fix |
| 9 | `03_14c_biome_strata.md` | pass `biome_strata`, the sea, topsoil biome walls, cave_probe dry-land spots |

Phase check (`BIOME_MIN=18`, same probes): biome_probe **18 / 0** (+ B10–B14); worldgen 34 / 0, ore 28 / 1, cave 125 / 0, lighting 18 / 0.

### Phase 3 — sky and space (1 chat)

| Order | Task | What lands |
|---|---|---|
| 10 | `05_14c_sky_and_space.md` | pass `sky_islands` (islands, shrines, rain-cloud basins), Space, shards |
| 11 | `23_constants_and_registry.md` | audit (no change) |

Phase check: biome_probe **20 / 0** (+ B15, B16). Then the whole runner without the 14l probe:
```bash
BIOME_MIN=20 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe worldgen_probe ore_probe cave_probe tiles_probe lighting_probe gameplay_probe save_probe smooth_probe ui_probe weapons_probe
```
Every row ok, boot ok, `ALL GREEN`.

**⏸ STOP — 14c review.** Send the user: the runner table, `.test_logs/biomes_vael_medium.png`, `_top.png`, `tiles_vael_medium_top.png`, and the open questions in `00_SUMMARY.md` (deviations; W7 / OR25 for 14d).

---

## 14d — under the ground (after the user's go)

| Order | Task | Chats | biome_probe after |
|---|---|---|---|
| 12 | `10_14d_roots.md` (**W7 / OR25 decision first**) | 1–2 | 23 / 0 (+ B21, B22, B28) |
| 13 | `11_14d_regions.md` | 1 | 25 / 0 (+ B23, B24) |
| 14 | `12_14d_pockets.md` | 1 | 26 / 0 (+ B25) |
| 15 | `13_14d_set_pieces.md` | 1 | 28 / 0 (+ B26, B30) |
| 16 | `14_14d_rifts.md` | 1 | 29 / 0 (+ B27) |
| 17 | `15_14d_cave_style.md` | 1 | 29 / 0 |
| 18 | `16_14d_ore_bias.md` | 1 | **30 / 0** (+ B29) |
| 19 | `17_14d_tests.md` | 1 | the whole suite |

The pipeline order is fixed by the registrations (set_pieces → hum_rifts → layer_pockets), not by the task order: once 13 and 14 land, pockets automatically avoid arenas and rifts.

## 14l — the player feels it

| Order | Task | Chats | Check |
|---|---|---|---|
| 20 | `18_14l_runtime.md` | 1 | gameplay 82 / 0, boot clean |
| 21 | `19_14l_tests.md` | 1 | biome_effects_probe 13 / 0, then the whole suite |
| 22 | `23_constants_and_registry.md` | 1 | audit again |

---

## End state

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

## Estimate

About **22 Cline chats**: 11 for 14c (phase 1: 7, phase 2: 2–3, phase 3: 2), 8–9 for 14d, 3 for 14l. The longest are 03 (strata, 160 lines of new pass plus the sea and walls) and 10 (roots + the shared conversion pass + deep walls + the probe decision). The full runner takes ~15 minutes on a 2-core VM (worldgen and ore probes ~140 s each, because the pre-existing `walls` pass takes ~44 s of every Medium world).
