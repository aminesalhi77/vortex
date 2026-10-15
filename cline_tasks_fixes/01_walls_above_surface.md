# FIX 01 — the two purple columns above the ground surface (B1)

Self-contained. You do not need to read any other file in this pack.

---

## CONTEXT

**The report.** In a running game, two 1-tile-wide vertical purple columns
render **above** the ground surface near `x ≈ 300` and `x ≈ 360`, roughly 20
tiles tall. The report names `T_VOID_WALL` (the deep-layer backdrop material)
as the suspect and `scripts/world/gen/passes/p41_walls.gd` as the prime cause.

**That diagnosis is wrong, and the reasoning matters because it stops you
editing a pass that is correct.**

### Why the wall layer cannot be the source — the arithmetic

`p41_walls.gd:36-52` builds each column bottom-up with a run chain, each `_run()`
appending `until - z` bytes and returning `until`:

```
z = 0
z = _run(col, z, WC.WALL_FLOOR_Z,            Constants.WALL_NONE)         # 4
z = _run(col, z, l4,                         Constants.T_VOID_WALL)
z = _run(col, z, l3,                         Constants.T_ASH_WALL)
z = _run(col, z, l2,                         Constants.T_FUNGAL_WALL)
z = _run(col, z, l1,                         Constants.T_CRYSTAL_WALL)
z = _run(col, z, split_z,                    Constants.T_DARK_STONE_WALL)
z = _run(col, z, rock,                       Constants.T_STONE_WALL)
z = _run(col, z, surf - WC.WALL_TOP_GAP,     Constants.T_DIRT_WALL)
z = _run(col, z, h,                          Constants.WALL_NONE)
```

Every one of those bounds is pinned:

| Bound | Source | Range |
|---|---|---|
| `WALL_FLOOR_Z` | `worldgen_config.gd:96` = `BEDROCK_TOP + 1` | `4` |
| `l4` | `p03_layer_lines.gd:29`, `SEA_LEVEL - 3200 + wiggle`, `LINE_WIGGLE = 12` | `388 … 412` |
| `l3` | same, `SEA_LEVEL - 2400` | `1188 … 1212` |
| `l2` | same, `SEA_LEVEL - 1400` | `2188 … 2212` |
| `l1` | same, `SEA_LEVEL - 600` | `2988 … 3012` |
| `split_z` | `SEA_LEVEL - STONEBEDS_SPLIT_DEPTH` | `3240` exactly |
| `rock` | `p03_layer_lines.gd:44`, `surface - roundi(depth)`, `depth ∈ [8, 85]` | `≥ 3555 - 85 = 3470` |
| `surf` | `p02_heightmap.gd:44`, **hard-clamped** to `[SURFACE_MIN, SURFACE_MAX]` | `3555 … 3770` |
| `h` | `grid.height` = `WorldGenConfig.HEIGHT` | `4000` |

So `4 < l4 < l3 < l2 < l1 < 3240 ≤ rock < surf - 2 < 4000` holds for **every
legal column of every seed and size**. The chain is monotonic, every `_run()`
fires, each column appends exactly `4000` bytes, and `T_VOID_WALL` is confined to
`[4, l4)` — more than 3,100 tiles below the surface. `_run()`'s cached
`PackedByteArray` is `WC.HEIGHT` long and the largest slice any step asks for is
`h - (surf - 2) = 402`, so no slice is ever truncated and `out` can never
drift out of column alignment.

Phase 2 (`p41_walls.gd:55-73`) only ever writes `out[i] = 0` — it **clears**
walls behind unenclosed air and never places one. And nothing outside this pass
writes the layer: `grid.walls` is assigned once at `p41_walls.gd:74`, and
`WorldData.wall_edits` has no producer anywhere in `scripts/` (`dig_wall()` and
`place_wall()` have zero call sites).

**Conclusion: `world_data.get_wall()` cannot return a non-`WALL_NONE` id at or
above `surface - WALL_TOP_GAP`. p41_walls.gd is correct. Do not edit its run
chain.**

### What actually puts purple above the surface

`T_WELL_STONE` (`Constants.T_WELL_STONE = 68`):

- Palette `constants.gd:291` — `top = Color(0.352, 0.273, 0.514)`: **purple**.
- An emitter, `tile_generator.gd:39` — `color = Color(0.55, 0.36, 0.96)`,
  `radius = 5.0`, `strength = 0.7`: **violet glow**.
- `p19_wells.gd:32-35` stamps it in **exactly two 1-tile-wide vertical posts**
  per well, at `wx = x0 ± (WELL_HALF_WIDTH + 1) = x0 ± 3`, from
  `surf - WELL_RING_DEPTH` (6 below) to `surf + WELL_PILLAR_HEIGHT` (3 above) —
  a 10-tile stack per post, with an open 5-wide shaft carved between them so
  the whole stack is visible from the side.
- `p13_cave_plan.gd:219-223` places `WELL_COUNT = 9` wells on slot centres and
  then **snaps any well inside `WELL_SPAWN_GUARD` to `x = ±300`**. On a medium
  world the middle slot lands at `x = 0 ± 339`, so the well nearest spawn sits
  at or very near `x = 300`.

It gets worse. `p40_finalize.gd:26-29` computes `grid.top_solid` by scanning
**down from `grid.surface[cx]`**, so it is blind to anything above the surface
line — the well posts included. `WorldData.get_top_solid_z()`
(`world_data.gd:158-176`) has the same ceiling: `var top := surf`, then
`for z in range(top, 3, -1)`. The renderer's sun seed
(`world_renderer.gd:1510-1514`) then reads
`wz >= _top_solid_col[wx]` and seeds **every solid cell at or above that z** at
`SUN_LEVEL`, so the posts are both sun-lit at 1.0 and glowing violet, against a
backdrop that (see `03_sky_seed.md`) is currently near-black. Two bright purple
sticks on a black sky is the reported symptom exactly.

**Why it matters.** Two visual bugs are tangled here: the posts should not be a
20-tile eyesore above a hill (`WELL_PILLAR_HEIGHT` is meant to be a 3-tile ruin
marker, and the posts are placed against the **well centre's** surface, not
their own column's, so on sloped ground they stick up much further), and
`get_top_solid_z()` is wrong for any column with terrain above
`grid.surface`, which silently mis-seeds the sun there.

---

## STEP 0 — INVESTIGATE (no code yet)

Run all of these and paste the raw output. Step 0.2 is the one that decides
which branch of STEP 1 you take.

### 0.1 — Confirm the facts above in the tree

```bash
sed -n '25,75p'  scripts/world/gen/passes/p41_walls.gd
sed -n '14,45p'  scripts/world/gen/passes/p19_wells.gd
sed -n '205,220p' scripts/world/gen/worldgen_config.gd
sed -n '213,227p' scripts/world/gen/passes/p13_cave_plan.gd
sed -n '18,31p'  scripts/world/gen/passes/p40_finalize.gd
sed -n '153,177p' scripts/world/world_data.gd
sed -n '1489,1527p' scripts/world/world_renderer.gd
grep -n "T_WELL_STONE" scripts/core/constants.gd scripts/world/tile_generator.gd
grep -rn "wall_edits\|place_wall\|dig_wall" scripts/ --include=*.gd
```

### 0.2 — DECISION: what is actually at those cells

Write this throwaway probe to `res://tests/tmp_b1_probe.gd` (create `tests/` if
it does not exist), run it, paste the output, **then delete the file**. It is
read-only: it generates a world and prints, it changes nothing.

```gdscript
extends SceneTree

# Throwaway: identifies what sits above the surface near the reported columns.
const SEED := 12345        # <-- replace with the seed of the save that shows the bug
const SIZE := "medium"     # <-- and its size

func _init() -> void:
	var grid: WorldGrid = WorldGenerator.new().generate(SEED, SIZE)
	var world := WorldData.new(SEED, SIZE, grid)
	print("walls array size = %d, expected %d" % [grid.walls.size(), grid.width * grid.height])
	# 1 — is ANY wall at or above surface - WALL_TOP_GAP, anywhere in the world?
	var leaks: int = 0
	var first := Vector2i(-99999, -99999)
	for cx in grid.width:
		var x: int = cx - grid.half_width
		var surf: int = grid.surface[cx]
		for z in range(surf - WorldGenConfig.WALL_TOP_GAP, mini(surf + 64, grid.height)):
			if world.get_wall(x, 0, z) != Constants.WALL_NONE:
				leaks += 1
				if first.x == -99999:
					first = Vector2i(x, z)
	print("WALL LEAKS above surface-gap: %d  first=%s" % [leaks, first])
	# 2 — what tiles sit ABOVE the surface in the reported span?
	for x in range(260, 420):
		var cx2: int = x + grid.half_width
		var surf2: int = grid.surface[cx2]
		for z2 in range(surf2 + 1, mini(surf2 + 40, grid.height)):
			var t: int = world.get_tile(x, 0, z2)
			if t != Constants.T_AIR:
				print("TILE ABOVE SURFACE x=%d z=%d (surf=%d, +%d) tile=%d %s  wall=%d  top_solid=%d" % [
					x, z2, surf2, z2 - surf2, t, Constants.tile_name(t),
					world.get_wall(x, 0, z2), world.get_top_solid_z(x, 0)])
	# 3 — where are the wells?
	for w: Array in grid.plans["cave_plan"]["wells"]:
		print("WELL x=%d bottom=%d  posts at x=%d and x=%d  surf=%d" % [
			int(w[0]), int(w[1]), int(w[0]) - 3, int(w[0]) + 3, grid.surface_at(int(w[0]))])
	quit()
```

```bash
godot --headless -s res://tests/tmp_b1_probe.gd 2>&1 | tail -60
rm res://tests/tmp_b1_probe.gd   # i.e. rm tests/tmp_b1_probe.gd
```

**Read the result like this:**

- `WALL LEAKS above surface-gap: 0` — expected, and it confirms the arithmetic
  above. **Do not touch `p41_walls.gd`'s run chain.** Apply STEP 1 anyway (it is
  a cheap permanent guard), then STEP 2 and STEP 3.
- `TILE ABOVE SURFACE … tile=68 Well Stone` at two x values ~6 apart, with
  `top_solid` equal to `surf` rather than the post's own z — **this is the bug.**
  STEP 2 and STEP 3 fix it.
- `WALL LEAKS` non-zero — the arithmetic above is wrong for your tree; paste the
  `first=` cell and the matching `grid.surface`, `rock_line` and
  `layer_lines[1..4]` for that column, and stop. Do not guess at a fix; report
  back with those five numbers.
- Nothing above the surface and no wall leaks — the columns are a **render**
  artefact, not data. Apply STEP 1, then go to
  `12_atlas_uv_bleed.md` in this pack: an un-inset atlas UV at fractional zoom
  is the remaining candidate.

### 0.3 — Baseline

```bash
grep -n "^const GEN_VERSION" scripts/world/gen/worldgen_config.gd
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -5 || echo "probe missing"
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -5 || echo "probe missing"
```

Write down every `PASS=` number. They must not drop.

---

## STEP 1 — IMPLEMENT: make a wall above the surface structurally impossible

**File:** `scripts/world/world_renderer.gd`, function `_push_wall()` (line 1172).

This is a guard, not the bug fix. It costs one integer compare per wall cell
and it means no future generation change, save-format change or wall-edit
feature can ever reintroduce B1 from the wall layer.

Add the surface test immediately after the `WALL_NONE` early-out:

```gdscript
func _push_wall(
	x: int, z: int,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var wall: int = world.get_wall(x, 0, z)
	if wall == Constants.WALL_NONE:
		return
	# Task 44c B1/§4.3: walls exist ONLY below surface - WALL_TOP_GAP. The
	# generator already guarantees this, so a wall arriving here above that line
	# means the wall layer was corrupted (a bad save, a future wall-edit feature,
	# a mis-ordered pass). Drop it rather than paint backdrop into the sky.
	if z >= world.get_surface_z(x, 0) - WorldGenConfig.WALL_TOP_GAP:
		return
	var variant: int = _variant_for(wall, x, z)
```

`world.get_surface_z()` (`world_data.gd:89-92`) is a direct
`grid.surface[...]` read — no scan, no cache, no allocation — so this is safe on
the mesh-build path. Leave the rest of the function untouched.

---

## STEP 2 — IMPLEMENT: `top_solid` must see above the surface

Two functions compute "the highest non-air tile of this column" and both start
their scan at `grid.surface`, so neither can see the well posts (or anything a
future pass puts above ground).

### 2.1 — `scripts/world/gen/passes/p40_finalize.gd`, `run()` line 22-29

Replace the scan's starting point. The generator's own ceiling for
above-surface structures today is `WorldGenConfig.WELL_PILLAR_HEIGHT`; give it
headroom and name the constant rather than writing a literal.

Add to `scripts/world/gen/worldgen_config.gd`, directly under the wells block
(after line 217):

```gdscript
# How far above grid.surface[] a pass may build (well posts today, sky islands
# in 14j). p40_finalize's top_solid scan and WorldData.get_top_solid_z() both
# start this far above the surface line, so anything standing on the ground is
# seen as the column's top solid tile instead of being missed.
const ABOVE_SURFACE_HEADROOM := 16
```

Then in `p40_finalize.gd`:

```gdscript
		# Passes may build ABOVE grid.surface (well posts, 14j sky islands), so
		# the scan starts above the surface line, not on it.
		var z: int = mini(grid.surface[cx] + WorldGenConfig.ABOVE_SURFACE_HEADROOM, h - 1)
		while z > 3 and grid.tiles[base + z] == 0:
			z -= 1
		top[cx] = z
```

Delete the now-false comment on the two lines above it ("Nothing generates above
the surface before task 14j (sky islands); 14j widens this scan…") — wells
already do, which is the whole point of this fix.

### 2.2 — `scripts/world/world_data.gd`, `get_top_solid_z()` line 153-176

Same ceiling, same reason. Replace:

```gdscript
	var top := surf
```

with:

```gdscript
	# Passes may build ABOVE the procedural surface (well posts, 14j sky
	# islands) and the player may stack blocks there, so the scan starts above
	# the surface line. Only an edit higher than that raises it further.
	var top := surf + WorldGenConfig.ABOVE_SURFACE_HEADROOM
	if top >= DEPTH:
		top = DEPTH - 1
```

Leave the `max_edit_z_cache` clause that follows it exactly as it is — it still
raises `top` further for a player-built tower, and it is now additive rather
than the only way `top` can exceed `surf`.

This is memoised per column in `top_z_cache`, so the extra 16 iterations are
paid once per column per session.

---

## STEP 3 — IMPLEMENT: the well posts themselves

**File:** `scripts/world/gen/passes/p19_wells.gd`, lines 31-35.

Two defects in four lines:

1. Both posts use `surf`, the surface at the well's **centre** column `x0`
   (`p19_wells.gd:23`). On sloped ground the post column's own surface is lower,
   so the post stands proud by `surf - surface_at(wx)` **plus**
   `WELL_PILLAR_HEIGHT` — which is how a 3-tile ruin marker becomes a 20-tile
   pillar. Each post must be measured against **its own** column.
2. `CaveCarver.fill()` overwrites whatever is there, so on a downslope the lower
   part of the ring is stamped into open air and reads as a floating stack.

Replace lines 31-35 with:

```gdscript
		# The old masonry: well_stone lining in the top rows and short posts above
		# ground. Each post is measured against ITS OWN column's surface, not the
		# well centre's — on sloped ground a shared surf makes one post stand
		# metres clear of the hillside (task 44c review, B1).
		for side: int in [-1, 1]:
			var wx := x0 + side * (hw + 1)
			var wsurf := grid.surface_at(wx)
			CaveCarver.fill(grid, wx, wsurf - C.WELL_RING_DEPTH, wsurf, Constants.T_WELL_STONE)
			CaveCarver.fill(grid, wx, wsurf + 1, wsurf + C.WELL_PILLAR_HEIGHT, Constants.T_WELL_STONE)
```

That is the whole change: `surf` → `wsurf` in three places, computed per side.
Do not change `WELL_PILLAR_HEIGHT`, `WELL_RING_DEPTH` or `WELL_HALF_WIDTH` —
`3` and `6` are the intended ruin proportions, and they read correctly once the
posts sit on their own ground.

### 3.1 — `GEN_VERSION`

STEP 2.1 and STEP 3 both change generated output (`grid.top_solid` and
`grid.tiles`, both of which feed `WorldGrid.compute_hash()` — `walls` and
`tiles` are hashed, `top_solid` is not, but `tiles` is and that is enough).

**File:** `scripts/world/gen/worldgen_config.gd`, line 12.
**Current value: `4`. New value: `5`.**

```gdscript
const GEN_VERSION := 5
```

A save carries only `(seed, size)` plus the player's edit deltas
(`save_manager.gd:276-294`), so every existing world regenerates under the new
version on its next load. Nothing in `save_manager.gd` changes.

---

## CONSTRAINTS

- **Do not edit `scripts/world/gen/passes/p41_walls.gd`.** The arithmetic in
  CONTEXT proves its run chain cannot place a wall above the surface. Its
  `_run()`, `_enclosed()` and phase-2 `find()` loop stay byte-for-byte as they
  are. (`09_top_solid_dead_and_misdocumented.md` fixes its stale header comment;
  that is a comment-only change and not this file's job.)
- **Do not change** `WALL_TOP_GAP`, `WALL_ENCLOSE_RADIUS`, `WALL_FLOOR_Z`,
  `SEA_LEVEL`, `SURFACE_MIN`, `SURFACE_MAX`, `LAYER_DEPTHS`, `LINE_WIGGLE` or
  `STONEBEDS_SPLIT_DEPTH`.
- **Do not touch** the light engine (`_update_light`, `_light_begin`,
  `_light_advance`, `_light_finish`, `_scan_region`, `_seed_region`,
  `_sweep_forward`, `_sweep_backward`, `_pull_into`, `_upload_light`), the
  shader string `TILE_SHADER_CODE`, `player_light_radius`/`player_light_min`,
  or `SkyLayer`. Other files in this pack own those.
- **Do not touch** combat, armor, bosses, renown, player movement, audio,
  crafting, inventory or any UI.
- **No `randf()` / `randi()`** anywhere under `scripts/world/gen/`. STEP 3 adds
  no randomness — `grid.surface_at()` is a pure array read, so `p19_wells`
  stays deterministic.
- **No literal tile ids** in generation passes — use `Constants.T_*`.
  **No literal numbers** in passes — new generation numbers go in
  `WorldGenConfig` (STEP 2.1 adds `ABOVE_SURFACE_HEADROOM` there, correctly).
- **TABS, not spaces.** Every existing file uses tabs; every snippet in this
  file is tab-indented.
- Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the probe from Step 0.2, re-run

Recreate `tests/tmp_b1_probe.gd` exactly as in Step 0.2, run it, paste the
output, delete it. Required:

- `WALL LEAKS above surface-gap: 0` — unchanged from the baseline.
- `TILE ABOVE SURFACE` lines: still two per well (the posts are meant to exist),
  but now every one reports `+1`, `+2` or `+3` — never more. Before the fix at
  least one well's posts report a larger `+N` on sloped ground.
- `top_solid` on a post column now equals the post's own top z, not `surf`.

### V2 — top_solid regression check

Add to the same throwaway probe and paste:

```gdscript
	# top_solid must equal the real highest non-air tile for every sampled column.
	var bad: int = 0
	for cx3 in range(0, grid.width, 97):
		var x3: int = cx3 - grid.half_width
		var want: int = 3
		for z3 in range(mini(grid.surface[cx3] + 32, grid.height - 1), 3, -1):
			if grid.get_tile(x3, z3) != Constants.T_AIR:
				want = z3
				break
		if grid.top_solid[cx3] != want or world.get_top_solid_z(x3, 0) != want:
			bad += 1
			print("TOP_SOLID MISMATCH x=%d grid=%d data=%d want=%d" % [
				x3, grid.top_solid[cx3], world.get_top_solid_z(x3, 0), want])
	print("top_solid mismatches: %d (expect 0)" % bad)
```

Required: `top_solid mismatches: 0`. Run it **before** the fix too and paste
both — the before run should show a non-zero count on well columns.

### V3 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/worldgen_probe.gd   2>&1 | tail -8
godot --headless -s res://tests/cave_probe.gd       2>&1 | tail -8
godot --headless -s res://tests/lighting_probe.gd   2>&1 | tail -8
godot --headless -s res://tests/save_probe.gd       2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh     2>&1 | tail -30
```

Every one at its Step 0.3 baseline, `FAIL=0`. If `tests/` or `run_tests.sh` do
not exist on your machine, say so explicitly and rely on V1/V2/V4 — do **not**
invent new baselines.

### V4 — manual, in game

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -i "error\|warning" | head -20
```

No new `SCRIPT ERROR`. Then launch for real, create a **new** world with the
seed from Step 0.2, and:

1. Walk to the well nearest spawn (the probe printed its `x`). The two posts
   are short ruin stubs rising **3 tiles** above their own ground, flanking an
   open 5-wide shaft. They are no longer a tall free-standing pillar.
2. Stand anywhere on open ground and look up: no purple anywhere above the
   skyline.
3. Dig one block out of a hillside: the cell behind it shows the dirt-wall
   backdrop, not daylight.

Paste a screenshot of the well and of a dug hillside pocket.

---

## COMMIT

One commit, after V1-V4 are clean:

```
Fix B1: well posts stand on their own column, top_solid sees above the surface

p19_wells measured both well_stone posts against the well centre's surface, so
on sloped ground a post stood many tiles clear of the hillside and read as a
free-floating purple column. Each post is now measured against its own column.

p40_finalize and WorldData.get_top_solid_z both started their scan at
grid.surface, so neither could see a tile standing above it; the sun seed then
treated the posts' cells as sky. Both now start ABOVE_SURFACE_HEADROOM above
the surface line.

WorldRenderer._push_wall gains a hard guard: a wall at or above
surface - WALL_TOP_GAP is never drawn, whatever the wall layer holds.

p41_walls.gd is unchanged — its run chain is monotonic for every legal column
and provably cannot place a wall above the surface.

GEN_VERSION 4 -> 5.
```

---

## REPORT BACK

1. Step 0.1 output, raw.
2. **Step 0.2's DECISION**: which of the four readings the probe gave, verbatim.
3. V2 before and after, both `top_solid mismatches:` lines.
4. V1 after, the full `TILE ABOVE SURFACE` list.
5. V3's probe table, baseline → final, or an explicit statement that `tests/`
   is absent on your machine.
6. The two V4 screenshots.
7. `git diff --stat`. Expect exactly five files:
   `scripts/world/gen/passes/p19_wells.gd`,
   `scripts/world/gen/passes/p40_finalize.gd`,
   `scripts/world/gen/worldgen_config.gd`,
   `scripts/world/world_data.gd`,
   `scripts/world/world_renderer.gd`.
   **`p41_walls.gd` must not appear.**
8. Anything you could not do, and the exact blocker.
