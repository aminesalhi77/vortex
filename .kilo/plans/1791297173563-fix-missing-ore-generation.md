# Plan: Fix missing ore generation (task 14b)

## Root cause

Pass 11 (`ore_bands`) was **never implemented**. The `PASS_SCRIPTS` array in `world_generator.gd` jumps from `p05_bedrock` directly to `p13_cave_plan`, skipping passes 10, 11, and 12 entirely. No pass ever places ore tiles, so the world is solid host rock with zero ore veins. This matches Cline's finding: a full-column histogram returned zero ore tiles.

The debug script (`debug_ore.gd`) scanned the correct tile IDs (7, 8, 13, 14, 15, 24, 25, 26, 27, 28) and the correct depth range, so option (b) is ruled out — the world genuinely has no ore.

## Fix summary

Implement the three missing 14b passes and register them in the pipeline:

1. **`p10_topsoil_pockets.gd`** — sparse dirt/clay/gravel pockets in topsoil (below rock line, thinning after depth 120).
2. **`p11_ore_bands.gd`** — planner+stamper that writes `plans["ore_blobs"]` (TileRunner-style blobs) then stamps them, replacing only host rock with ore tiles in their depth bands.
3. **`p12_gems.gd`** — amethyst clusters, geodes, glowing quartz in Crystal Caverns.

Register all three in `world_generator.gd` after `p05_bedrock.gd` and before `p13_cave_plan.gd`.

## Detailed steps

### Step 1 — Add ore config to `worldgen_config.gd`

Add a `ORES` dictionary mapping each ore tile id to its config:

```gdscript
const ORES := {
    #  [tile_id,      min_depth, max_depth, count_per_1000, radius_min, radius_max]
    Constants.T_COAL:       [20,   300,  120, 3.0, 5.0],
    Constants.T_COPPER:     [20,   200,   80, 2.0, 4.0],
    Constants.T_IRON:       [120,  600,  100, 2.5, 4.5],
    Constants.T_SILVER:     [120,  600,   60, 2.0, 3.5],
    Constants.T_GOLD:       [400,  1400,  50, 2.5, 4.0],
    Constants.T_CRYSTAL:    [600,  1400,  50, 2.5, 4.0],
    Constants.T_DIAMOND:    [800,  1400,  40, 2.0, 3.5],
    Constants.T_SPORESTEEL: [1400, 2400,  50, 3.0, 5.0],
    Constants.T_OBSIDIAN:   [2320, 2480,  60, 3.0, 5.0],
    Constants.T_EMBERITE:   [2400, 3200,  50, 3.0, 4.5],
    Constants.T_VORTEXIUM:  [3200, 3600,  40, 2.5, 4.0],
}
```

Depths are absolute (below sea level, matching `layer_depth` semantics). Radius matches existing worm-scale conventions.

### Step 2 — Create `p10_topsoil_pockets.gd`

**Phase 3 · Pass 10 · topsoil_pockets · Sparse stamper**

Reads `grid.rock_line` and `grid.surface`. For each column, pick a few random depths between `surface - rock_line` and `surface - 120` where pockets appear. Use `GenRng.hash3(x, depth, pass_seed)` for deterministic per-cell decisions (not RNG state). Replace `T_STONE` with `T_DIRT`, `T_CLAY`, or `T_GRAVEL` in small discs (radius 2–5). Thin the probability by depth so below ~300 they are rare.

This pass must run before `p11_ore_bands` so ore can still replace host rock inside the pocket volumes (ore replaces whatever host is there; pocket rock is later converted by roots).

### Step 3 — Create `p11_ore_bands.gd`

**Phase 3 · Pass 11 · ore_bands · Planner + Stamper**

**Planner (`run()`):**
- For each ore in `WorldGenConfig.ORES`, compute how many blobs are needed for the world width (`maxi(roundi(width / 1000.0 * count_per_1000), 1)`).
- For each blob:
  - Pick x uniformly across the world (respect `SAFE_ZONE_HALF` guard: skip x within 60 of 0).
  - Pick z uniformly in the ore's depth band.
  - Pick radius from `[radius_min, radius_max]`.
  - Assign a deterministic sub-seed (`GenRng.sub_seed(seed, ore_tile_id * 1000000 + blob_index)`).
- Store `plans["ore_blobs"]` as an array of `[x, z, radius, tile_id, sub_seed]`.
- Print the plan hash for W9.

**Stamper (second pass or same pass with a flag):**
Actually the spec says P+S, but the existing pipeline uses one `run()` per pass script. Looking at `p09_surface_tunnels.gd`, it is also P+S but implemented as a single pass that reads `grid.plans["cave_plan"]` (written by p13 which runs before it in the list, even though its phase number is lower). So we should implement ore_bands as a single pass that acts as both planner and stamper **only if a prior pass wrote the plan**. But no prior pass can write `ore_blobs`.

Looking more carefully at the pipeline order in `world_generator.gd`: p13 runs before p09 even though p09 is "phase 2" and p13 is "phase 4". This means phase numbers are cosmetic; the order in `PASS_SCRIPTS` is what matters.

For ore_bands we have two options:
- **Option A**: Split into two scripts: `p11_ore_plan.gd` (P) and a stamper that reads it.
- **Option B**: Make ore_bands a single pass that both plans and stamps in one `run()`. This is simplest and consistent with how `p02_heightmap.gd` both plans and writes the frame.

The spec says "P+S" but the codebase shows "P+S" often means one pass reads a plan written by another pass earlier in the list. Since there's no prior ore plan writer, the cleanest approach for 14b is a **single pass that plans then immediately stamps** (like p02_heightmap). This keeps `PASS_SCRIPTS` simple.

**Stamping logic:**
- For each blob in `plans["ore_blobs"]`:
  - Compute the disc: all tiles within `ceil(radius)` of `(x, z)`.
  - For each affected column, replace `T_STONE`, `T_DARK_STONE`, `T_CRYSTAL_ROCK`, `T_FUNGAL_ROCK`, `T_ASH_STONE`, or `T_VOIDSTONE` with the ore tile id (whichever is the host rock at that depth).
  - Use `GenRng.hash01(x, z, sub_seed)` to jitter the effective radius per column so blobs look organic.
- Do **not** replace air, bedrock, liquids, or already-placed ore. Do **not** touch tiles outside the world bounds.

**Determinism:** The plan is written and consumed in the same pass run, so the output depends only on the pass seed and the grid frame. Other passes' order relative to this one does not change the ore layout.

### Step 4 — Create `p12_gems.gd`

**Phase 3 · Pass 12 · gems · Sparse stamper**

Similar to ore_bands but simpler:
- Amethyst clusters: small discs of `T_AMETHYST` in Crystal Caverns (600–1400), radius 2–4.
- Geodes: larger discs of `T_GEODE` in Crystal Caverns, radius 6–12, hollow centre (fill with air after placing the shell).
- Glowing quartz: thin vertical veins of `T_GLOWING_QUARTZ` in Crystal Caverns, length 4–10, radius 1–2.

All replace `T_CRYSTAL_ROCK` only. Use position hashes (`GenRng.hash3(x, z, seed)`) for deterministic placement without per-cell RNG.

### Step 5 — Register passes in `world_generator.gd`

Insert after `p05_bedrock.gd` and before the phase-4 cave comment:

```gdscript
preload("res://scripts/world/gen/passes/p10_topsoil_pockets.gd"),
preload("res://scripts/world/gen/passes/p11_ore_bands.gd"),
preload("res://scripts/world/gen/passes/p12_gems.gd"),
```

### Step 6 — Add probe checks in `worldgen_probe.gd`

Add after the layer checks and before seed checks:

- **W18**: Every ore tile is inside its depth band (check all 11 ores; sample every 100th column, scan full depth, verify ore z matches its min/max).
- **W19**: All 11 ores present on Small world (count > 0 for each).
- **W20**: Ore count per 1,000 columns within ±40 % of `ORES` config target.
- **W21**: Gems only in Crystal Caverns (600–1400); limestone only upper Stonebeds; slate and granite only lower Stonebeds.
- **W22**: Pocket rocks (p10) never replaced an existing ore tile (scan p10 output).

### Step 7 — Update `run_tests.sh`

Change `worldgen_probe:29:14a/i/e` → `worldgen_probe:34:14a/i/e/b` (5 new checks = 29 + 5 = 34 minimum).

## Validation

1. `GODOT --headless --path . --import`
2. `GODOT=godot bash cline_tasks/tools/run_tests.sh`
3. Expected: ALL GREEN, worldgen_probe PASS ≥ 34, FAIL = 0.
4. Run `debug_ore.gd` — expect non-zero ore counts in hist_full_col.

## Risks

- **Performance**: p11 scans every column for every ore. With 11 ores that's 11 × width passes. Use per-column loops with `rng.randf()` only in the planner phase (once per blob, not per tile), and tile replacement via a direct array scan. For Test size (2,400 wide) this is negligible. For Medium (13,000) it is ~140K column checks × 11 ores ≈ 1.5M simple comparisons — fine in GDScript (< 1 s).
- **Exposed ore**: Pass 31 (`exposed_ore`) is not yet implemented. Ore touching cave air will not get its exposed variant until 14g. That is acceptable; the tiles will still render as buried ore art (TileGenerator._ore draws metal flecks on dark_stone).
- **Biome roots (14d)**: Roots run after ore (build order: 14b before 14d). Root conversion maps must exclude ore tiles so roots don't overwrite them. The spec already states this.

## Files changed

| File | Action |
|---|---|
| `scripts/world/gen/worldgen_config.gd` | Add `ORES` dict |
| `scripts/world/gen/passes/p10_topsoil_pockets.gd` | New |
| `scripts/world/gen/passes/p11_ore_bands.gd` | New |
| `scripts/world/gen/passes/p12_gems.gd` | New |
| `scripts/world/gen/world_generator.gd` | Register p10, p11, p12 |
| `tests/worldgen_probe.gd` | Add W18–W22 |
| `cline_tasks/tools/run_tests.sh` | Raise worldgen_probe min to 34 |
