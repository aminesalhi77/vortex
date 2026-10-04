# Task 14i — World gen, part 2: world maps, plan hashes, and the map preview on world creation

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Task 14a must already be applied. Read `cline_tasks/WORLDGEN_PIPELINE.md` sections 1.1 and 5.

## What the user wants
- To **see** a world before playing it: the World Creation screen shows a map of the whole world (sky to bedrock) for the typed seed and size, with a yellow mark where you start.
- Pressing **Create World** uses the exact world in the preview, so starting a game takes no extra generation time.
- A map tool for tuning world generation (skill rule: "see before you tune").

## Everything is already written and tested
Files are in `cline_tasks/files/step14i/` at their project paths (built and run with Godot 4.7.2 on the Oct 2 snapshot + 14a: ALL GREEN). `14i_changes.patch` shows the same change as a diff.

## Steps
1. **Copy** every file from `cline_tasks/files/step14i/` into the project root, keeping paths (this includes `cline_tasks/tools/run_tests.sh`). Do not copy the `.patch`. If a target file has local changes made after 14a, apply its hunks from the patch by hand instead.
2. `godot --headless --path . --import`
3. `GODOT=<your godot> bash cline_tasks/tools/run_tests.sh` → **ALL GREEN**: cave_probe 124, **worldgen_probe 15**, gameplay_probe 28, ui_probe 26, tiles_probe 7, weapons_probe 13, perf_walk PERF PASS, boot clean.
4. **In the game** (report numbers):
   - New World. The right half of the screen shows **World map** with a progress bar, then the map and "Seed "…" · Medium · 13,000 x 4,000 · made in N s".
   - Type a different seed or pick another size: after ~0.5 s the map regenerates.
   - Leave the seed blank: the label shows the random seed it will use, and the map is that world.
   - Create the world. The log must say `[Vortex] using the world generated for the preview` and `world ready in ~0 ms`.
5. **Make a map file:**
   `godot --headless -s res://tests/worldgen_map.gd -- --seed vael --size small` → prints the path of `vael_small.png` (1 px = 2 x 2 tiles) and `vael_small_preview.png`. Add `--snapshots` for one picture after every pass.

## What changed
| File | Change |
|---|---|
| `scripts/world/gen/worldgen_debug.gd` (new, `WorldgenDebug`) | `render(grid, scale)` the world as an image (one colour per tile from `Constants.PALETTES`, sky blue, cave air tinted by cave system); `preview(grid, 560)` a small map that keeps narrow caves visible, with the spawn marker; `export_png()` |
| `scripts/world/gen/world_pregen.gd` (new, `WorldPregen`) | Generates a world on a `WorkerThreadPool` task, makes its preview, keeps the grid. A new request cancels the running one at the next pass boundary. `take(seed, size)` hands the grid to the game (waits if it is still being made) |
| `scripts/world/gen/world_generator.gd` | `cancel_requested`, `passes_done` / `passes_total` for progress, per-pass `snapshot_dir`, and a plan hash per planner pass (`grid.plan_hashes`) |
| `scripts/world/gen/passes/p40_finalize.gd` (new) | Pass 40 `finalize`, always last: `grid.top_solid` per column and a sampled validation (bedrock floor, only known tile ids). Errors name the seed |
| `scripts/world/gen/world_grid.gd` | `top_solid`, `bad_cells` |
| `scripts/core/game_session.gd` | Owns the `WorldPregen` (`pregen`), polls it every frame, `request_world_preview()`, `take_pregenerated()`, waits for it on exit |
| `scripts/ui/world_create.gd` | Two columns: the form and the **World map** (preview, progress bar, status). Blank seed → a random seed is drawn when the screen opens, shown, previewed, and used by Create |
| `scripts/main.gd` | Takes the pre-generated grid when seed + size match |
| `tests/worldgen_map.gd` (new) | The map tool above. Not a test; not in `run_tests.sh` |
| `tests/worldgen_probe.gd` | W9 plan hashes stable, W10 plans independent of stampers, W11 map export, W12 preview |
| `cline_tasks/tools/run_tests.sh` | worldgen_probe minimum 15 |

## Do NOT change
- Generation must stay data-only: nothing in `scripts/world/gen/` may touch nodes, scenes or textures (`WorldPregen` creates the `ImageTexture` nowhere; the creation screen does, on the main thread).
- Do not connect UI to `WorldGenerator.pass_started` from the preview: it is emitted on the worker thread. Poll `GameSession.pregen.progress()` instead.

## If something fails
- `ERROR: [WorldGen] finalize: 600 bad cells` in the worldgen_probe log is **expected**: W10 switches bedrock off on purpose. The probe prints a line saying so just before it.
- Map is all one colour: you are on a world without 14a's `fill_columns`; re-copy step 14a.
- The game freezes for a few seconds after Create: the preview was still generating when you pressed it, and the game waits for that world instead of making it twice. Expected until task 14h moves this behind the loading screen.

## Done when
ALL GREEN with the numbers above, the preview appears and changes with the seed, and the boot log shows the preview's world being reused.
