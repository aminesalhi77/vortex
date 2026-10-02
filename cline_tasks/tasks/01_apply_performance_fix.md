> **✅ DONE — verified on your October 2 project snapshot. Don't run this task again.** Kept for reference. Next steps: `cline_tasks/START_HERE.md`.

# Task 01 — Apply the performance fix (walking stutter)

**This is an instruction to act, not a question. Do it now; do not wait for "go".**

## Why
`WorldRenderer` rebuilt the whole visible terrain mesh every time the player moved one tile, because the player light was baked into vertex colours. Each tile also re-ran the noise world generator five times (itself plus four neighbours for autotiling). Measured: about 48 ms per frame while walking, with spikes up to 170 ms.

The fix is already written and tested. Your job is to apply it exactly, not to rewrite or "improve" it.

## What the patch does
- `scripts/world/world_data.gd`: adds a cache of generated tiles (`TileColumnCache`, 16 columns × 1024 levels per block) and a `tile_changed(x, y, z)` signal emitted by `dig()` and `place()`.
- `scripts/world/world_renderer.gd`: draws the world as 16×16-tile block meshes that are built once. The light and the underground cull band are now shader uniforms, so walking rebuilds nothing. Off-screen blocks are prepared within a 3 ms per-frame budget. A tile edit rebuilds only the blocks around it. The cave background moved to a child node that draws behind the tiles.
- `tests/perf_walk.gd` (new): boots `main.tscn`, walks right for 600 frames, and reports frame times.

## Steps
1. From the project root, check that the patch applies:
   `git apply --check cline_tasks/patches/01_performance.patch`
2. If the check passes, apply it:
   `git apply cline_tasks/patches/01_performance.patch`
3. If the check FAILS (the files changed since the patch was made), do NOT hand-merge. Instead, copy these three files over the project versions:
   - `cline_tasks/files/step1/scripts/world/world_data.gd` → `scripts/world/world_data.gd`
   - `cline_tasks/files/step1/scripts/world/world_renderer.gd` → `scripts/world/world_renderer.gd`
   - `cline_tasks/files/step1/tests/perf_walk.gd` → `tests/perf_walk.gd`

   Then tell the user which method you used.
4. Run `godot --headless --import`.
5. Run the tests below.

## Rules
- Touch only the three files above.
- Do not change constants, shader code or logic in the patched files.
- If a test fails, show the output and stop. Do not try to fix it by editing other files.

## Done when
- `godot --headless -s res://tests/cave_probe.gd` → `PASS=161 FAIL=0`
- `godot --headless -s res://tests/perf_walk.gd` → ends with `PERF PASS` (99% of frames under 16.7 ms)
- `godot --headless --path . res://scenes/main.tscn --quit-after 400` → no `SCRIPT ERROR`

Then tell the user to press F5, walk left and right, dig down a shaft and mine a few tiles, and confirm that walking is smooth and dug tiles disappear immediately.

## Commit message
`perf: block-mesh renderer, tile cache, light in shader (walk 48ms -> 7ms/frame)`
