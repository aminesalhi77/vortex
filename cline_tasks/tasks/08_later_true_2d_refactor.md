# Task 08 (LATER) — Make the world truly 2D

**Don't run this yet.** Do it only after tasks 01–07 are done, all tests pass, and saves exist (so you can check that old saves still load). Run it in Cline's **Plan mode** first and review the plan yourself before switching to Act.

## Why
The project still carries the old isometric 3D world model. Every tile call is `get_tile(x, y, z)` with `y` always 0, chunks are keyed `Vector2i(x, y)`, the surface is sampled from 2D noise, and caches are keyed by `(x, y)`. That costs speed, memory and clarity, and it confused the ore generation (fixed in task 02 by making veins flat per slice).

## Goal
`WorldData.get_tile(x, z)`: two coordinates everywhere. Same seed → same world on the old `y = 0` slice, tile for tile.

## Approach (to put in the plan)
1. Write a golden test first. Record a hash of every tile in x −2000..2000 and every z for seed 20260227 on the current code (y = 0), and save it to `tests/golden_slice.json`. The refactor must reproduce it exactly.
2. Change the `WorldData` API to `(x, z)` internally, passing `y = 0` into the noise and hash calls, so the output is identical.
3. Update every caller (search for `, 0, ` and `get_tile(`). Use one commit per folder.
4. Change chunks to 1D (column ranges) and drop `LOAD_RADIUS_Y` and `CHUNK_Y`.
5. Change `edits` keys from `Vector3i` to `Vector2i`. The save loader converts format_version 1 saves (drop y) and writes version 2.
6. Rewrite `cave_probe.gd` to sample the slice instead of a 3D volume. Keep the same invariants.

## Done when
The golden slice test passes, old saves load, all suites pass, and `perf_walk` is the same or faster.
