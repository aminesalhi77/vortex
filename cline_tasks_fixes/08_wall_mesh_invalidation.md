# FIX 08 — walls disappear permanently after a save load, and `get_wall()` can crash

Self-contained. You do not need to read any other file in this pack.

---

## CONTEXT

Three defects in the wall layer's render and read path, all of them latent today
and all of them one feature away from being live. Found while tracing B1; none
of them is the purple-columns bug.

### Defect 1 — `_poll_wall_edits()` clears meshes that then never rebuild

```gdscript
# scripts/world/world_renderer.gd:936-949
func _poll_wall_edits() -> void:
	var n: int = world.wall_edits.size()
	if n == _wall_edits_seen:
		return
	if n < _wall_edits_seen:
		_wall_blocks.clear()          # <-- clears only the WALL meshes
	...
```

and the only two places a wall mesh is built:

```gdscript
# scripts/world/world_renderer.gd:790-794 (on screen)
if not _blocks.has(key):
	_fill_block_tiles(key)
	_blocks[key] = _build_block(key)
	_wall_blocks[key] = _build_wall_block(key)

# scripts/world/world_renderer.gd:804-809 (prebuild)
if _blocks.has(key2):
	continue
if _warm_block(key2, deadline):
	_blocks[key2] = _build_block(key2)
	_wall_blocks[key2] = _build_wall_block(key2)
```

**Both are gated on `_blocks`, not on `_wall_blocks`.** So after
`_wall_blocks.clear()`, every key still present in `_blocks` is skipped and its
wall mesh is **never rebuilt**. `_draw()` (line 1680) then finds `null` for
those keys and draws no backdrop. The walls are gone until the block mesh
happens to be invalidated for an unrelated reason, or the block is evicted and
streamed back in.

The same asymmetry exists in `_poll_edits()` (line 919-922): it clears
`_blocks`, `_tile_blocks`, `_warming` and `_warming_buf` wholesale on a shrunken
overlay but leaves `_wall_blocks` populated with stale meshes. That direction
self-heals (`_blocks` is missing the key, so `_stream_blocks` rebuilds both), but
it is the same bug written the other way round and it will not stay benign.

**When it fires.** `n < _wall_edits_seen` means the overlay shrank, i.e. it was
replaced wholesale — which is exactly what `WorldData.load_wall_edits()`
(`world_data.gd:295-296`) does. Nothing calls that today, which is why this has
not bitten: Task 44c §2.5 deliberately deferred persisting wall edits. The
moment the `walls.bin` sidecar lands, **loading a save deletes every visible
wall** and no amount of walking fixes it.

### Defect 2 — `get_wall()` indexes `walls` with no size guard

```gdscript
# scripts/world/gen/world_grid.gd:110-113
func get_wall(x: int, z: int) -> int:
	if not in_bounds(x, z):
		return Constants.WALL_NONE
	return walls[(x + half_width) * height + z] - 1
```

```gdscript
# scripts/world/world_data.gd:261-269
func get_wall(x: int, y: int, z: int) -> int:
	...
	return _walls[(x + _half_width) * DEPTH + z] - 1
```

`in_bounds()` (`world_grid.gd:85-86`) checks `x` and `z` against `width` and
`height`. **Neither function checks that the array is populated.**
`WorldGrid.walls` is declared empty (`world_grid.gd:34`), is **not** allocated by
`p01_reset` (unlike `tiles`, `meta`, `surface`, `biome`, `rock_line` and
`layer_lines`), and is only assigned at the very last line of the very last pass
(`p41_walls.gd:74`). So any of these produces an out-of-bounds index error on
**every** wall read, i.e. once per cell of every wall mesh:

- `p41_walls` disabled via `WorldGenerator.disabled` (which the determinism
  tests do, by name, `world_generator.gd:49`),
- a pass between `p01` and `p41` calling `grid.get_wall()`,
- `generate()` returning early on `cancel_requested` (`world_generator.gd:91-92`)
  — the creation screen's preview cancels at a pass boundary on every keystroke,
  and `WorldPregen._finish_task()` only discards a `null` grid, so a grid
  cancelled *after* `p40` but *before* `p41` is impossible today only because
  they are adjacent,
- a future save format that restores a grid without walls.

`tiles` is safe from the same class of bug because `p01_reset` allocates it.
`walls` should be too.

### Defect 3 — `redraw_all()` drops meshes but not the edit watermarks

```gdscript
# scripts/world/world_renderer.gd:321-328
func redraw_all() -> void:
	_blocks.clear()
	_tile_blocks.clear()
	_warming.clear()
	_warming_buf.clear()
	_wall_blocks.clear()
	_light_dirty = true
	queue_redraw()
```

Task 44c §5.4 requires `_wall_blocks` here and it is there — good. But
`_edits_seen` and `_wall_edits_seen` are left at their old values. That is
harmless as long as the overlays only grow, which is the documented assumption
(`world_renderer.gd:908-910`). It stops being harmless the moment
`load_wall_edits()` is wired up, and the fix is two lines.

**Why it matters.** The wall layer is the mechanism that stops a dug tunnel
leaking daylight (Task 44c §4.3, §6.1). Walls silently vanishing after a load
would reintroduce that as a "sunlight in my mine" bug a long way from its cause.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The three defects, in the tree

```bash
sed -n '206,232p'   scripts/world/world_renderer.gd
sed -n '310,330p'   scripts/world/world_renderer.gd
sed -n '780,815p'   scripts/world/world_renderer.gd
sed -n '866,968p'   scripts/world/world_renderer.gd
sed -n '1669,1690p' scripts/world/world_renderer.gd
sed -n '28,50p'     scripts/world/gen/world_grid.gd
sed -n '80,122p'    scripts/world/gen/world_grid.gd
sed -n '253,300p'   scripts/world/world_data.gd
cat scripts/world/gen/passes/p01_reset.gd
sed -n '82,100p'    scripts/world/gen/world_generator.gd
grep -rn "load_wall_edits\|wall_changed\|redraw_all\|_wall_edits_seen" scripts/
```

Confirm: `p01_reset` allocates `tiles`, `meta`, `surface`, `biome`, `rock_line`
and `layer_lines` and **not** `walls`; `load_wall_edits` and `wall_changed` have
zero consumers; `redraw_all` has one caller.

### 0.2 — Reproduce defect 1 without waiting for the save feature

Write `res://tests/tmp_f08_probe.gd`, run it, paste, delete. Read-only with
respect to the project.

```gdscript
extends SceneTree

const SEED := 12345
const SIZE := "test"

func _init() -> void:
	var grid: WorldGrid = WorldGenerator.new().generate(SEED, SIZE)
	var world := WorldData.new(SEED, SIZE, grid)

	# 1 — walls allocated, and non-empty well below the surface?
	print("grid.walls size=%d expected=%d" % [grid.walls.size(), grid.width * grid.height])
	var x: int = 0
	var deep: int = grid.surface_at(x) - 200
	print("wall at x=%d z=%d (200 below surface) = %d %s" % [
		x, deep, world.get_wall(x, 0, deep), Constants.tile_name(world.get_wall(x, 0, deep))])

	# 2 — DEFECT 1: a shrunken wall overlay clears _wall_blocks, and nothing
	#     rebuilds them because _stream_blocks gates on _blocks.
	var r := WorldRenderer.new()
	r.world = world
	var key := Vector2i(0, deep / 16)
	r._fill_block_tiles(key)
	r._blocks[key] = r._build_block(key)
	r._wall_blocks[key] = r._build_wall_block(key)
	print("built: block=%s wall=%s" % [r._blocks[key] != null, r._wall_blocks[key] != null])
	# Simulate what load_wall_edits() will do: grow then replace with fewer keys.
	world.wall_edits[Vector3i(x, 0, deep)] = Constants.WALL_NONE
	r._poll_wall_edits()
	world.wall_edits = {}
	r._poll_wall_edits()
	print("after a shrunken wall overlay: _wall_blocks.has(key)=%s  _blocks.has(key)=%s" % [
		r._wall_blocks.has(key), r._blocks.has(key)])
	print("  -> _blocks still holds the key, so _stream_blocks SKIPS it and the")
	print("     wall mesh is never rebuilt. Expected after the fix: both false,")
	print("     or _wall_blocks rebuilt on its own.")

	# 3 — DEFECT 2: what does get_wall() do on a grid with no walls?
	var bare := WorldGrid.new()
	bare.setup(SEED, SIZE)
	print("bare grid walls size=%d; calling get_wall() on it next" % bare.walls.size())
	print("bare.get_wall(0, 100) = %d  (before the fix this raises an index error)" % bare.get_wall(0, 100))
	quit()
```

```bash
godot --headless -s res://tests/tmp_f08_probe.gd 2>&1 | tail -25
rm tests/tmp_f08_probe.gd
```

Expect, before the fix: `_wall_blocks.has(key)=false` with
`_blocks.has(key)=true` — defect 1 — and an index-out-of-bounds error on the
last line — defect 2.

### 0.3 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/save_probe.gd     2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/perf_walk.gd      2>&1 | tail -8 || echo "probe missing"
```

---

## STEP 1 — IMPLEMENT: a wall mesh rebuilds when its own cache is empty

**File:** `scripts/world/world_renderer.gd`, `_stream_blocks()` line 782.

The two build sites must consider `_wall_blocks` as well as `_blocks`. Replace
the on-screen loop (lines 787-794) with:

```gdscript
	# On screen: build now, whatever it costs, so the player never sees a hole.
	for bz in range(screen.position.y, screen.end.y):
		for bx in range(screen.position.x, screen.end.x):
			var key := Vector2i(bx, bz)
			if not _blocks.has(key):
				_fill_block_tiles(key)
				_blocks[key] = _build_block(key)
				_wall_blocks[key] = _build_wall_block(key)
				built += 1
			elif not _wall_blocks.has(key):
				# The wall cache can be dropped on its own — _poll_wall_edits()
				# clears it wholesale when the wall overlay shrinks. Gating only
				# on _blocks meant those wall meshes were never rebuilt and the
				# backdrop vanished for good.
				_wall_blocks[key] = _build_wall_block(key)
				built += 1
```

and the prebuild loop (lines 803-809) with:

```gdscript
			var key2 := Vector2i(bx2, bz2)
			if _blocks.has(key2):
				if not _wall_blocks.has(key2):
					_wall_blocks[key2] = _build_wall_block(key2)
					built += 1
				continue
			if _warm_block(key2, deadline):
				_blocks[key2] = _build_block(key2)
				_wall_blocks[key2] = _build_wall_block(key2)
				built += 1
```

A `null` entry still counts as built — `_build_wall_block()` returns `null` for a
block with no walls (line 1156-1157) and `Dictionary.has()` is true for a `null`
value, so a wall-free block is not rebuilt every frame. That is the same contract
`_blocks` already relies on (`world_renderer.gd:208-209`).

Both wall rebuilds are inside the existing `PREBUILD_BUDGET_MS` loop, so
streaming stays time-bounded (Task 44c §5.5).

### 1.1 — And make `_poll_edits()` symmetric

**File:** same, `_poll_edits()` line 919-922.

The wholesale-clear branch drops every block cache but leaves stale wall meshes:

```gdscript
		# An overlay that shrank was replaced wholesale (a save load), so nothing
		# cached about it can be trusted any more.
		if n < _edits_seen:
			_blocks.clear()
			_tile_blocks.clear()
			_warming.clear()
			_warming_buf.clear()
			# A block mesh and its wall mesh are always dropped together
			# elsewhere (_invalidate_around, _evict_far_blocks, redraw_all);
			# leaving the wall half of the cache behind here was the one
			# exception.
			_wall_blocks.clear()
```

---

## STEP 2 — IMPLEMENT: `walls` is allocated with every other array

Two halves: allocate it up front, and refuse to read past the end of it.

### 2.1 — `p01_reset` allocates it

**File:** `scripts/world/gen/passes/p01_reset.gd`, `run()`.

Add immediately after the `meta` allocation:

```gdscript
	grid.meta = PackedByteArray()
	grid.meta.resize(cells)
	# Background walls (task 44c). Allocated here with tiles and meta rather
	# than only at the end of p41_walls, so get_wall() is safe to call from any
	# pass, from a disabled-pass test run, and from a generation cancelled at a
	# pass boundary. Zero-filled = WALL_NONE.
	grid.walls = PackedByteArray()
	grid.walls.resize(cells)
```

`p41_walls.gd:74` still assigns `grid.walls = out` wholesale, which replaces this
allocation with the real data. **Do not change `p41_walls.gd`** — its `out` is
built from scratch and is exactly `width * height` bytes, so the assignment is
correct and this pre-allocation is purely a safety net for the window before it
runs.

`walls` is already in `compute_hash()` (`world_grid.gd:171`), and a zero-filled
array hashes the same as the empty one did not — so **a world whose `p41_walls`
is disabled now hashes differently than before this change.** That only affects
a test run that disables the pass by name; it does not change any shipped world,
because `p41_walls` always replaces the array. `GEN_VERSION` therefore stays at
`4`; say so in the commit.

### 2.2 — Both `get_wall()` / `set_wall()` check the array

**File:** `scripts/world/gen/world_grid.gd`, lines 107-119.

```gdscript
# Wall id at (x, z), or Constants.WALL_NONE when out of range. Mirrors
# get_tile() exactly, same +1 encoding (0 -> WALL_NONE). Walls are backdrop and
# never collide; this is a separate layer from tiles.
func get_wall(x: int, z: int) -> int:
	if not in_bounds(x, z):
		return Constants.WALL_NONE
	# walls is allocated by p01_reset and replaced by p41_walls, but a grid that
	# was cancelled mid-generation or had p41 disabled by name can still reach
	# here with a short array. A missing backdrop is correct behaviour; an
	# out-of-bounds index is not.
	var i: int = (x + half_width) * height + z
	if i >= walls.size():
		return Constants.WALL_NONE
	return walls[i] - 1


func set_wall(x: int, z: int, wall: int) -> void:
	if not in_bounds(x, z):
		return
	var i: int = (x + half_width) * height + z
	if i >= walls.size():
		return
	walls[i] = wall + 1
```

**File:** `scripts/world/world_data.gd`, `get_wall()` line 261-269.

```gdscript
func get_wall(x: int, y: int, z: int) -> int:
	var ekey := Vector3i(x, y, z)
	if wall_edits.has(ekey):
		return wall_edits[ekey]
	if z < 0 or z >= DEPTH:
		return Constants.WALL_NONE
	if x < min_x or x > max_x:
		return Constants.WALL_NONE
	# Same guard as WorldGrid.get_wall(): a grid generated with p41_walls
	# disabled, or cancelled before it ran, has a short walls array. The
	# renderer reads this once per cell of every wall mesh, so an unguarded
	# index here is thousands of errors per frame rather than one.
	var i: int = (x + _half_width) * DEPTH + z
	if i >= _walls.size():
		return Constants.WALL_NONE
	return _walls[i] - 1
```

This is on the wall-mesh build path, so keep it to the one integer compare shown
— no `is_empty()` call, no method call, no allocation.

---

## STEP 3 — IMPLEMENT: `redraw_all()` resets the watermarks

**File:** `scripts/world/world_renderer.gd`, `redraw_all()` line 321.

```gdscript
# Throws every block away. Only needed if the tile art or the atlas changes.
func redraw_all() -> void:
	_blocks.clear()
	_tile_blocks.clear()
	_warming.clear()
	_warming_buf.clear()
	_wall_blocks.clear()
	# Every mesh is gone, so every edit has to be re-applied to the caches that
	# replace them. Leaving the watermarks ahead of a replaced (shrunken)
	# overlay would skip exactly the edits the rebuild needs.
	_edits_seen = 0
	_wall_edits_seen = 0
	_light_dirty = true
	queue_redraw()
```

Setting both to `0` makes the next `_poll_edits()` / `_poll_wall_edits()` walk
the whole overlay and invalidate every touched block — which is correct, because
every mesh was just thrown away. `redraw_all()` has one caller and is only for an
art or atlas change, so the one-off cost is irrelevant.

---

## CONSTRAINTS

- **Do not edit `scripts/world/gen/passes/p41_walls.gd`.** Its run chain,
  `_run()`, `_enclosed()` and phase-2 `find()` loop are correct and its final
  `grid.walls = out` assignment is correct.
- **Do not change** `WALL_TOP_GAP`, `WALL_ENCLOSE_RADIUS`, `WALL_FLOOR_Z`,
  `WALL_SHADE`, `Constants.wall_shade()`, the seven `T_*_WALL` ids,
  `TileGenerator.TYPES` or `IMAGE_TILES`.
- **Do not add a `_wall_tile_blocks` buffer.** Task 44c §5.3 decided against it
  and the reasoning still holds: `world.get_wall()` is one `Dictionary.has()`
  plus one array index.
- **Do not run the smooth-block path on walls.** `_build_wall_block()` uses
  plain quads on purpose (Task 44c §5.2); leave it that way.
- **Do not change `_draw()`'s two-loop order.** Walls first, then blocks, in two
  separate loops (Task 44c §5.5). Do not introduce `z_index`.
- **Do not wire up `load_wall_edits()`, `dig_wall()`, `place_wall()` or the
  `wall_changed` signal.** Task 44c explicitly defers wall mining and the
  `walls.bin` sidecar; this fix makes the render path survive them, it does not
  add them.
- **Do not touch** the light engine beyond nothing at all: `_light_dirty` in
  `redraw_all()` was already there. No change to `_update_light`,
  `_light_begin`, `_light_advance`, `_light_finish`, `_seed_region`,
  `_scan_region`, the sweeps or `_upload_light`.
- **Do not touch** `TILE_SHADER_CODE`, `player_light_min`, `SkyLayer`, any other
  generation pass, combat, armor, bosses, renown, movement, audio or any UI.
- **`GEN_VERSION` stays at `4`.** STEP 2.1 changes no shipped world's output —
  `p41_walls` always replaces the array it allocates.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the probe from Step 0.2, re-run

Recreate, run, paste, delete. Required after the fix:

- `grid.walls size` equals `width * height` — unchanged.
- The deep wall read still returns a real `T_*_WALL` id, same as baseline.
- `after a shrunken wall overlay:` — `_wall_blocks.has(key)=false` is still fine
  (STEP 1 rebuilds it on the next `_stream_blocks()`), but add the proof:

```gdscript
	# After the fix, one streaming pass must restore the wall mesh.
	r._stream_blocks()
	print("after _stream_blocks(): _wall_blocks.has(key)=%s" % r._wall_blocks.has(key))
```

  Required: `true`. Before the fix this is `false` and stays `false`.
- `bare.get_wall(0, 100) = -1` with **no error** — `-1` is
  `Constants.WALL_NONE`. Before the fix this line raises an index error.

### V2 — a block with no walls is not rebuilt every frame

Add and paste:

```gdscript
	# A wall-free block caches as null and must not be rebuilt every frame.
	var sky_key := Vector2i(0, (grid.surface_at(0) + 40) / 16)
	r._fill_block_tiles(sky_key)
	r._blocks[sky_key] = r._build_block(sky_key)
	r._wall_blocks[sky_key] = r._build_wall_block(sky_key)
	var before: int = r.blocks_built_total
	r._stream_blocks()
	r._stream_blocks()
	print("wall-free block: mesh=%s  blocks_built_total %d -> %d (must not climb per frame)" % [
		r._wall_blocks[sky_key], before, r.blocks_built_total])
```

Required: `mesh=<null>` and the counter not climbing by one per
`_stream_blocks()` call for that key.

### V3 — frame cost

```bash
godot --headless -s res://tests/perf_walk.gd 2>&1 | tail -8
```

Paste the full report line against Step 0.3's. Required: `PERF PASS`, `p99` at
or below baseline. STEP 1 adds one `Dictionary.has()` per visible block per
frame (a few dozen), STEP 2.2 adds one integer compare per wall cell. Neither is
measurable; a regression means something else moved.

### V4 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/cave_probe.gd     2>&1 | tail -8
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/save_probe.gd     2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0.3 baselines, `FAIL=0`.

**`worldgen_probe` is the one to watch.** If it has a determinism check that
disables `p41_walls` by name and compares `world_hash`, STEP 2.1 changes that
hash (empty array → zero-filled array). The check's *result* should not change —
it compares two runs with the same pass set — but if it holds a hardcoded hash
string, it will fail. If it does, paste the failure and the two hashes and
**report back before changing the probe**; the right answer is to update the
stored hash in the probe, with a comment, not to revert STEP 2.1.

If `tests/` is absent on your machine, say so explicitly.

### V5 — manual, in game

1. Create a new world, dig a pocket into a hillside. The cell behind the dug
   block shows the dirt-wall backdrop. **Save and quit.**
2. Load that save. The wall backdrop is still there in the pocket. (This is the
   case STEP 1 protects; today `load_wall_edits()` is not wired so it passes
   either way — the point is that it keeps passing once it is.)
3. Walk 500 tiles so blocks stream in and evict, and come back. Walls behind
   every dug cell are still drawn.
4. Dig and refill the same cell five times in a row. The wall behind it reappears
   each time, immediately.

Paste a screenshot of (1) and of (2).

---

## COMMIT

One commit, after V1-V5 are clean:

```
Fix wall meshes never rebuilding, and unguarded wall reads

_poll_wall_edits() clears _wall_blocks wholesale when the wall overlay shrinks,
but _stream_blocks() gated both of its build sites on _blocks alone — so every
cleared wall mesh whose block mesh was still cached was never rebuilt and the
backdrop vanished for good. That path goes live the moment the walls.bin
sidecar lands, and loading a save would have deleted every visible wall. Both
build sites now consider _wall_blocks, and _poll_edits()'s wholesale-clear
branch drops the wall half of the cache too.

WorldGrid.walls was the only grid array p01_reset did not allocate — it was
created at the very last line of the very last pass — while WorldGrid.get_wall()
and WorldData.get_wall() indexed it after an in_bounds() check that says nothing
about the array's length. A generation cancelled at a pass boundary, or a test
run with p41_walls disabled by name, produced an out-of-bounds error on every
wall read. walls is now allocated with tiles and meta, and both accessors return
WALL_NONE past the end of the array.

redraw_all() threw every mesh away but left _edits_seen and _wall_edits_seen
ahead of the overlays it needs to re-apply.

p41_walls.gd is unchanged.

GEN_VERSION unchanged (4) — p41_walls always replaces the array p01_reset now
pre-allocates, so no shipped world's output moves.
```

---

## REPORT BACK

1. Step 0.1 output, raw — in particular `p01_reset.gd` showing `walls` absent,
   and the `load_wall_edits` grep showing zero consumers.
2. Step 0.2's output before the fix: the `_wall_blocks.has(key)=false /
   _blocks.has(key)=true` pair and the index error on the bare grid.
3. V1's output after, including the `after _stream_blocks()` line.
4. V2's wall-free-block line.
5. V3's two `perf_walk` report lines, before and after.
6. V4's probe table, baseline → final. **If `worldgen_probe` holds a hardcoded
   hash that STEP 2.1 moved, paste both hashes and stop.** Or an explicit
   statement that `tests/` is absent.
7. V5's two screenshots.
8. `git diff --stat`. Expect exactly four files:
   `scripts/world/world_renderer.gd`,
   `scripts/world/world_data.gd`,
   `scripts/world/gen/world_grid.gd`,
   `scripts/world/gen/passes/p01_reset.gd`.
   **`p41_walls.gd` must not appear.**
9. Anything you could not do, and the exact blocker.
