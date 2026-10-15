# Vortex — fix pack 00: summary

This folder is the `cline_tasks_fixes/` pack asked for in the review brief,
delivered under the folder name `cline_task/` as requested. Nothing inside
depends on the folder's name — drop it in the project root under whatever name
you like and hand the agent one numbered file at a time.

**No code was changed.** Nothing in the Vortex tree was edited, added or
deleted. This pack is diagnosis plus instructions only.

---

## COVER NOTE — the root cause of each bug, in one paragraph

Three of the six reported bugs come from one place and it is not the light
engine: **the light grid, its seeding and its propagation are correct**, and the
reason you cannot see that is `data/stats_base.json` sets `dark_floor.base` to
`0.5`, which `scripts/entities/player_stats_runtime.gd:128` pushes into
`WorldRenderer.player_light_min` on the first physics tick — so the block
shader's player term `mul = light_min + (1.0 - light_min) * t * t` can never
fall below `0.5` anywhere in the world, `max(vec3(mul), lamp)` throws the whole
propagated map away below half brightness, and the underground renders at
≥ 50 % of its depth shade forever (**B2**). The sky is black (**B3**) for a
different and equally mundane reason: `SkyLayer._draw()` paints its gradient,
sun and clouds in **world space** — `SkyLayer` is a plain `Node2D` child of the
`Main` `Node2D`, not a `CanvasLayer`, so the "screen space" its own header
claims never happens and the gradient lands at world origin ~57,600 px below
the player; on top of that all ten painterly biome plates in
`BIOME_FILES` are missing from the tree (`assets/reference/` does not exist), so
the only thing left on screen above ground is `_void_fill`, an opaque
`#050508` `ColorRect` on `CanvasLayer -50`. The light map's burstiness (**B4**)
is a real state-machine defect: every tile or wall edit calls `_light_begin()`
mid-flight, which discards all in-flight work **and** resets
`_light_frames_since_start` to 0, and because a dig raises `_light_dirty` twice
(once from `main.gd`'s `notify_tile_edited()`, once from `_poll_edits()` seeing
`world.edits` grow) a player holding the mouse to mine restarts the machine
faster than its six frames can complete, so `_light_buf` is never swapped while
digging and snaps when digging stops; separately `LIGHT_MARGIN = 2` is too small
to cover the `LIGHT_CHUNKS + LIGHT_MIN_INTERVAL` frames of designed lag, and
because `light_origin`/`light_size` only change at swap time the
`repeat_disable` sampler clamps newly revealed columns to the stale region's
edge texel until the swap lands. The purple columns (**B1**) are **not** the
wall layer: `p41_walls.gd`'s run chain is provably monotonic for every legal
column (`WALL_FLOOR_Z = 4 < l4 ≈ 400 < l3 ≈ 1200 < l2 ≈ 2200 < l1 ≈ 3000 <
split_z = 3240 < rock_line ≥ 3470 < surface − 2 ≥ 3553 < 4000`, with
`grid.surface` hard-clamped to `[3555, 3770]` at `p02_heightmap.gd:44`), every
column appends exactly `height` bytes, phase 2 only ever clears, and nothing
outside `p41` ever writes `walls` or `wall_edits` — so `get_wall()` cannot
return non-`WALL_NONE` at or above `surface − WALL_TOP_GAP`; the only purple
tile world generation places **above** the surface is `T_WELL_STONE`
(palette `(0.352, 0.273, 0.514)`, and an emitter at `(0.55, 0.36, 0.96)`),
which `p19_wells.gd:32-35` stamps as exactly **two 1-tile-wide vertical posts**
per well, and `p13_cave_plan.gd:222` snaps the spawn-adjacent well to
`x = ±WELL_SPAWN_GUARD = ±300`. Ores (**B5**) are a false alarm on the stated
grounds: `PASS_SCRIPTS` registration and order are correct, and a save carries
only `(seed, size)` plus the player's edit deltas — the world is regenerated
from `(seed, size, GEN_VERSION)` on every load, so **no save can be "from
before ores existed"**; what is real is that `Constants.exposed_variant()` is
never called by anything, so ore in a cave wall draws its dark buried art, and
with `player_light_min = 0.5` flattening every contrast you would not pick it
out anyway. Finally the world-creation screen (**B6**) deviates because it is
one of three screens that never adopted the Deep Well UI kit at all: it sets no
`theme`, so it renders in Godot's default system font instead of
`PixelifySans`, and it builds its own `StyleBoxFlat`es with 4 px corner radii
from `Constants.SKY_COLOR` and `Constants.top_color(T_GOLD)` instead of the
9-slice frames in `assets/ui/` — which `.clinerules:151` forbids in as many
words.

---

## Bug → file → fix

| Bug | Symptom | Root cause (file:line) | Fix file |
|---|---|---|---|
| B1 | Two 1-tile purple columns above ground near x ≈ 300 | **Not the wall layer.** `p19_wells.gd:32-35` stamps two 1-wide `T_WELL_STONE` posts above `grid.surface`; `p40_finalize.gd:26-29` never scans above `grid.surface` so `top_solid` misses them and they get a full sun seed | `01_walls_above_surface.md` |
| B2 | Underground at full brightness, no per-row falloff | `data/stats_base.json` `dark_floor.base = 0.5` → `player_stats_runtime.gd:128` → `WorldRenderer.player_light_min` → shader `mul` floors at 0.5 (`world_renderer.gd:280, 292`) | `02_underground_darkness.md` |
| B3 | Sky renders black above ground | `SkyLayer` is a `Node2D`, not a `CanvasLayer`, so `_draw()` (`sky_layer.gd:405-442`) paints in world space; plus all 10 `BIOME_FILES` missing (`assets/reference/` absent) leaving only `_void_fill` `#050508` | `03_sky_seed.md` |
| B4 | Light updates in bursts, not continuously | `_update_light()` (`world_renderer.gd:1017-1036`) restarts on every `_light_dirty`, resetting `_light_frames_since_start`; dig raises it twice; `LIGHT_MARGIN = 2` < designed lag; `light_origin` only moves at swap so the clamped sampler smears the leading edge | `04_light_follow.md` |
| B5 | Ores not visible in the test save | **Registration is correct** (`world_generator.gd:14-46`). The save format regenerates the world, so "old save" is impossible. Real defects: `Constants.exposed_variant()` has zero call sites; B2's lighting floor kills contrast | `05_ores_verify.md` |
| B6 | World creation screen off-style | `world_create.gd` sets no `theme`, uses `_stylebox()` `StyleBoxFlat` + `Constants` colours + default font instead of `UITheme` (violates `.clinerules:151`) | `06_world_creation_restyle.md` |
| — | Boot SCRIPT ERRORs; VERIFY steps unrunnable | `project.godot` autoloads `res://addons/...` but `addons/` is absent; `tests/`, `cline_tasks/tools/`, `cline_tasks/art_tools/`, `assets/reference/` absent; `.mcp.json` is invalid JSON | `07_missing_project_files.md` |
| — | Walls vanish for good after a save load | `_poll_wall_edits()` (`world_renderer.gd:936-949`) clears `_wall_blocks` but `_stream_blocks()` only rebuilds when `_blocks` lacks the key; `WorldData.get_wall()`/`WorldGrid.get_wall()` index `walls` with no size guard | `08_wall_mesh_invalidation.md` |
| — | `grid.top_solid` is dead, wrong, and misdocumented | `p40_finalize.gd:18-30` computes it; **nothing reads it**. Three files claim `p41_walls` reads it; `p41_walls` reads `grid.surface` | `09_top_solid_dead_and_misdocumented.md` |
| — | Dead code and stale comments | `CULL_NEAR_DEPTH`/`CULL_DEEP_DEPTH`/`CULL_DEEP_HEADROOM`, `_surface_z`, `rebuild_light()`, `_draw_background()`, `Constants.iso_to_screen`/`screen_to_iso`/`apply_top_sun`/`apply_side_sun`/`TILE_ELEV`/`background_color_for_z`, `EXPOSED_FOR_ORE`, `"TYPES holds exactly 31 types"` comments | `10_dead_code_cleanup.md` |
| — | Two more unthemed screens + leftovers | `loading_screen.gd`, `keybind_menu.gd` same defect as B6; `pause_menu.gd:109-123` dead `StyleBoxFlat` helpers | `11_unthemed_ui_screens.md` |
| — | Atlas seams and wasted VRAM | `_uv_of()` (`world_renderer.gd:717-724`) has no UV inset while `_piece_uv()` insets 0.02; `ATLAS_COLS = 32` is fixed while the atlas widens to fit piece sheets | `12_atlas_uv_bleed.md` |
| — | Remaining Terraria-parity gaps | One sweep per axis instead of two; walls do not block sun behind solid cells; no wall mining/placing; no day/night; player radial light has no Terraria equivalent | `13_terraria_parity.md` |

---

## Read this before handing out any file

**The tree I reviewed is missing directories the fix files' VERIFY steps would
otherwise use.** None of these are in `.gitignore`, so either they were left out
of the archive or they are genuinely gone:

- `tests/` — every probe (`lighting_probe.gd`, `cave_probe.gd`,
  `worldgen_probe.gd`, `ui_probe.gd`, `perf_walk.gd`, …) referenced by
  `.clinerules:128-133`, by `cline_tasks/tasks/44c_walls_and_light_amortization.md`
  and by the review brief.
- `cline_tasks/tools/` — `run_tests.sh`.
- `cline_tasks/art_tools/` — `make_wall_tiles.py` and the item-art generators.
- `addons/` — both `project.godot` autoloads and both enabled editor plugins
  point into it.
- `assets/reference/backgrounds/` — all ten `SkyLayer` biome plates.

So **every fix file in this pack carries its own self-contained verification**:
a throwaway `--headless -s` script the agent writes, runs, pastes and deletes,
plus a manual in-game check. Where the real probe exists on your machine, run it
too and hold its baseline — `07_missing_project_files.md` is the file that
settles which of these directories actually exist on your disk, and it is the
one to hand over **first** if the agent reports that a probe path is missing.

**Do not lower any probe baseline.** If a probe count changes after a fix,
something regressed; find it.

---

## Suggested order

`07` is a prerequisite for clean verification, so give it first if the agent
cannot run the suite. After that the bugs are independent, but this order puts
the biggest visual wins first and avoids chasing symptoms that another fix
removes:

1. `07_missing_project_files.md` — get a clean boot and a runnable suite.
2. `02_underground_darkness.md` — **do this before 04.** Until `player_light_min`
   is back at `0.0` you cannot see whether the light map is updating at all.
3. `03_sky_seed.md` — the sky comes back.
4. `04_light_follow.md` — the amortized sweep.
5. `01_walls_above_surface.md` — identify and remove the purple columns.
6. `08_wall_mesh_invalidation.md` — walls survive a load.
7. `05_ores_verify.md` — prove ore generates; make it readable.
8. `06_world_creation_restyle.md`, then `11_unthemed_ui_screens.md`.
9. `09`, `12`, `10` — correctness, then polish, then deletions.
10. `13_terraria_parity.md` — last, and only once 02/03/04 are in.

`GEN_VERSION` is `4` today (`scripts/world/gen/worldgen_config.gd:12`). Only two
files in this pack change world-generation output: `01` (→ **5**) and, if its
optional step 3 is taken, `13`. If both land in one session, bump **once** to
`5`; if they land separately, bump each time. Every other file in this pack
leaves `GEN_VERSION` alone — say so in its commit.
