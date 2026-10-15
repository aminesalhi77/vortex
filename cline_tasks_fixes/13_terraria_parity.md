# FIX 13 — remaining gaps against the Terraria lighting and wall model

Self-contained. You do not need to read any other file in this pack, but
**apply `02`, `03` and `04` first.** This file tunes and extends a system those
three make visible; applied first, every check below looks the same.

---

## CONTEXT

The brief's PART C sets the target: *"If your fixes make Vortex behave like
this, they're correct."* Reading the code against it point by point, most of it
is already there. This file is the list of what is not, with each item's
measured consequence.

### Already correct — do not change these

| PART C | Status |
|---|---|
| C1 — a light value per tile, grid separate from tile data, uploaded as a one-texel-per-tile `ImageTexture`, sampled by the block shader | ✓ `_light_buf` / `_light_px` / `_light_tex` / `_upload_light()` (`world_renderer.gd:140-165, 1590-1615`) |
| C2 — every air tile that can see the sky seeded at full daylight, including the surface tile and the grass | ✓ `_seed_region()` (`world_renderer.gd:1510-1514`): `wz >= _top_solid_col[wx]` covers the top solid tile and all air above it |
| C2 — a vertical shaft lets sky light flow all the way down | ✓ `get_top_solid_z()` is edit-aware (`world_data.gd:153-176`), so a dug shaft lowers the seed line in that column |
| C2 — torches, lava, glow mushrooms, crystals emit on their own tile | ✓ `TileGenerator.EMISSION` (`tile_generator.gd:23-51`), splatted in `_seed_region()` lines 1516-1522 |
| C2 — sunlight does not pass through a solid tile | ✓ air with a solid tile above it is below `top_solid`, so it gets no seed |
| C3 — flood fill: take the brightest neighbour, multiply by this tile's material falloff, keep the max | ✓ `_pull_into()` (`world_renderer.gd:1557-1571`) |
| C4 — the shader multiplies the block's base colour by the light value | ✓ `COLOR.rgb * light` (`world_renderer.gd:293`) |
| C5 — walls sit behind blocks at ~60 % brightness | ✓ the dimming is baked into the wall art; `WALL_SHADE = 1.0` is a live knob (`constants.gd:828-838`) |
| C5 — walls are not solid, the player walks through | ✓ `Constants.is_solid()` returns false for all seven ids (`constants.gd:630-633`), and wall ids never enter `grid.tiles` |
| C5 — walls do **not** block torch/lava/glow light | ✓ `_solid_mask` is `Constants.is_solid(block)` only (`world_renderer.gd:1484`); nothing in the sweep reads a wall |
| C5 — walls **do** block sunlight | ✓ the `get_wall(...) == WALL_NONE` clause in the sky seed (`world_renderer.gd:1511`) |
| C5 — walls only below the surface | ✓ `p41_walls.gd:50-51` ends the stack at `surf - WALL_TOP_GAP` |
| C5 — walls fill the carved-out space of caves | ✓ `p41_walls.gd` phase 2 clears only **unenclosed** air (`_enclosed()`, lines 95-107), so a narrow carved tunnel keeps its wall and an open cavern does not |

### Gap 1 — air falloff is 0.88, Terraria's is ~0.91

```gdscript
# scripts/world/world_renderer.gd:155-156
const AIR_FALLOFF := 0.88
const SOLID_FALLOFF := 0.4
```

PART C3 asks for *"Air: keep ~0.91 per step → torch reaches ~15-20 tiles"*, and
PART C6 for *"Placing a torch: ~15-tile lit circle"*. The arithmetic:

| steps | at 0.88 | at 0.91 |
|---|---|---|
| 10 | 0.279 | 0.389 |
| 15 | 0.147 | 0.243 |
| 20 | 0.078 | 0.152 |

A torch emits at `strength 1.0` (`tile_generator.gd:24`). At 0.88 it is down to
15 % by 15 tiles and effectively gone; at 0.91 it is still a visible 24 %. So the
current value gives a torch a reach closer to 10-12 tiles than 15-20.

### Gap 2 — the brief contradicts itself on `SOLID_FALLOFF`, and the code follows one half

PART C3 asks for *"Solid: keep ~0.60 per step → sunlight dies within 3-4 tiles
of dirt"*. PART B2 asks for *"`SOLID_FALLOFF = 0.4` should give 3 tiles deep =
0.06, 4 tiles = 0.024, near-black"*. Those are different numbers:

| rows of dirt | at 0.40 | at 0.60 |
|---|---|---|
| 3 | 0.064 | 0.216 |
| 4 | 0.026 | 0.130 |
| 5 | 0.010 | 0.078 |

**`0.40` is what the code has and what PART B2 explicitly asks for, and it is
the more dramatic read** — near-black by row 4, which is the look PART C6
describes as *"near-black by 4 rows"*. `0.60` only reaches 0.078 by row 5.

**Recommendation: keep `SOLID_FALLOFF = 0.4`.** Step 0.2 measures both so you can
look at them, and STEP 1 leaves it alone. Flag the contradiction back to the
brief's author rather than silently picking one.

### Gap 3 — one sweep per axis, so corners and re-descent are wrong

PART C3: *"Repeat until stable — a couple of passes handle almost everything. We
do a forward vertical sweep (down each column, both directions) followed by a
backward horizontal sweep (across each row, both directions), **once each, or
twice each for corner coverage**."*

The code does **once each**:

```gdscript
# scripts/world/world_renderer.gd:179
const LIGHT_PHASE_FRAMES: Array[int] = [1, 1, 2, 2]  # SCAN, SEED, FORWARD, BACKWARD
```

Two measurable consequences:

1. **A torch is a diamond, not a circle.** Light reaches a cell at `(dx, dz)`
   only along one vertical run then one horizontal run, so its value is
   `k^(|dx| + |dz|)` — the Manhattan distance. Terraria's repeated passes
   converge on something closer to Euclidean. A torch in an open cave reads as a
   rhombus with flat diagonals.
2. **Light that spread sideways never descends again.** `BACKWARD` (horizontal)
   runs after `FORWARD` (vertical) and nothing runs after it, so sun that
   entered a cave mouth, spread horizontally along the ceiling and should then
   fall to the floor simply does not. A wide cave lit through a hole in its roof
   gets a lit ceiling and a dark floor directly below the lit part.

### Gap 4 — the view band culls, and PART C4 says nothing should

PART C4: *"Nothing is culled — everything renders; darkness hides it. Walking
into a cave doesn't change what's drawn, only what you can see."*

The shader discards per pixel outside a band:

```glsl
// scripts/world/world_renderer.gd:274-276
if (world_pos.y < band_top || world_pos.y > band_bottom) {
    discard;
}
```

driven by `cull_top_for()` / `cull_bottom_for()` with `CULL_BELOW = 60` and a
60-tile headroom (`world_renderer.gd:64-69, 356-370`). So a band roughly 120
tiles tall around the player, against a viewport showing about 35.

**This is a deliberate performance mechanism and it is 85 tiles wider than the
viewport in each direction, so in practice it discards nothing the player could
see.** Do **not** remove it on the strength of PART C4 alone — it is cheap
insurance and the band is a shader uniform, so moving it costs two
`set_shader_parameter()` calls. STEP 3 is an optional measurement, not a change.

### Gap 5 — `SUN_LEVEL` is a constant, so there is no day or night

```gdscript
# scripts/world/world_renderer.gd:151-153
# Sun level (day = 1.0, night = ~0.15). Static for now; the day/night
# task converts this to a tweening var.
const SUN_LEVEL := 1.0
```

PART C2 says *"seeded at full daylight (~1.0 by day)"* and the report's B3 title
says "Sky is black **at night**". There is no night: `SUN_LEVEL` never changes
and `SkyLayer.time_of_day_tint` (`sky_layer.gd:47`) is declared and left at
`1.0`. The hooks are in place on both sides; nothing drives them. STEP 2 wires
them to one clock without building a whole day/night feature.

### Gap 6 — walls cannot be mined or placed, and are not saved

`WorldData.dig_wall()`, `place_wall()`, `load_wall_edits()` and the
`wall_changed` signal all exist (`world_data.gd:274-296`) with **zero call
sites**, and `_poll_wall_edits()` in the renderer is ready for them. Task 44c's
CONSTRAINTS defer this on purpose:

> no wall-mining UI, no wall items, no wall recipes, no wall placement tool. The
> data model supports them; this task does not build them.

In Terraria walls are mined with a hammer, placed from the inventory, and
persist in the save. **This is a feature, not a bug, and it does not belong in a
fix pack.** STEP 4 is a scoping note for a future task, not an instruction.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The constants and the sweep, in the tree

```bash
sed -n '144,200p'    scripts/world/world_renderer.gd
sed -n '60,70p'      scripts/world/world_renderer.gd
sed -n '251,300p'    scripts/world/world_renderer.gd
sed -n '1050,1110p'  scripts/world/world_renderer.gd
sed -n '1489,1575p'  scripts/world/world_renderer.gd
sed -n '14,55p'      scripts/world/tile_generator.gd
sed -n '44,50p'      scripts/world/sky_layer.gd
grep -n "time_of_day_tint\|SUN_LEVEL" -r scripts/
grep -rn "dig_wall\|place_wall\|load_wall_edits\|wall_changed" scripts/
```

### 0.2 — Measure the four light gaps

Write `res://tests/tmp_f13_probe.gd`, run it, paste, delete.

```gdscript
extends SceneTree

# Throwaway: measures torch reach, dirt falloff and the corner shape against
# PART C's targets. Read-only.
const SEED := 12345
const SIZE := "test"

func _init() -> void:
	# --- falloff arithmetic, both candidate values ---
	print("--- AIR_FALLOFF reach (PART C3 wants a torch at ~15-20 tiles) ---")
	for k: float in [0.88, 0.91]:
		var line: String = "  keep=%.2f :" % k
		for n: int in [5, 10, 15, 20]:
			line += "  %d->%.3f" % [n, pow(k, float(n))]
		print(line)
	print("--- SOLID_FALLOFF (PART C3 says ~0.60, PART B2 says 0.40) ---")
	for k2: float in [0.40, 0.60]:
		var line2: String = "  keep=%.2f :" % k2
		for n2: int in [1, 2, 3, 4, 5]:
			line2 += "  %d->%.3f" % [n2, pow(k2, float(n2))]
		print(line2)

	# --- the real grid, in a carved cave ---
	var grid: WorldGrid = WorldGenerator.new().generate(SEED, SIZE)
	var world := WorldData.new(SEED, SIZE, grid)
	# Find a wide-ish pocket of air well below the surface.
	var cx: int = 0
	var cz: int = -1
	for x in range(-200, 200):
		for z in range(grid.surface_at(x) - 400, grid.surface_at(x) - 60):
			if world.get_tile(x, 0, z) == Constants.T_AIR \
					and world.get_tile(x + 6, 0, z) == Constants.T_AIR \
					and world.get_tile(x - 6, 0, z) == Constants.T_AIR \
					and world.get_tile(x, 0, z + 5) == Constants.T_AIR:
				cx = x
				cz = z
				break
		if cz > 0:
			break
	if cz < 0:
		print("no open pocket found; raise the search range")
		quit()
		return
	print("test pocket at x=%d z=%d (%d below surface)" % [cx, cz, grid.surface_at(cx) - cz])

	# Put a torch in it and sweep.
	world.edits[Vector3i(cx, 0, cz)] = Constants.T_TORCH
	var r := WorldRenderer.new()
	r.world = world
	var rect := Rect2i(cx - 30, cz - 30, 61, 61)
	r.rebuild_light_sync(rect)

	print("--- torch reach along the four axes (air cells only) ---")
	for d in [1, 3, 5, 8, 10, 12, 15, 18, 20]:
		print("  d=%-3d  E=%.3f  W=%.3f  N=%.3f  S=%.3f" % [d,
			r.light_at(cx + d, cz).r, r.light_at(cx - d, cz).r,
			r.light_at(cx, cz + d).r, r.light_at(cx, cz - d).r])

	print("--- diagonal vs axis at the same Euclidean distance (GAP 3) ---")
	print("  axis  (8, 0) = %.4f" % r.light_at(cx + 8, cz).r)
	print("  diag  (6, 6) = %.4f   (Euclidean 8.49, Manhattan 12)" % r.light_at(cx + 6, cz + 6).r)
	print("  -> a value far below the axis one at a similar real distance is the")
	print("     Manhattan-shaped falloff a single sweep per axis produces.")

	print("--- sunlight into dirt from the surface (PART C6: near-black by 4 rows) ---")
	var top: int = world.get_top_solid_z(0, 0)
	var r2 := WorldRenderer.new()
	r2.world = world
	r2.rebuild_light_sync(Rect2i(-20, top - 20, 41, 40))
	for d2 in range(0, 7):
		print("  %d rows below top solid: %.4f" % [d2, r2.light_at(0, top - d2).r])
	quit()
```

```bash
godot --headless -s res://tests/tmp_f13_probe.gd 2>&1 | tail -45
rm tests/tmp_f13_probe.gd
```

Keep this output. It is the before measurement for every VERIFY below.

### 0.3 — DECISION

Three independent calls. Make each one explicitly and say so in REPORT BACK:

1. **`AIR_FALLOFF`**: 0.88 → 0.91? (STEP 1.1. Recommended: yes.)
2. **`SOLID_FALLOFF`**: keep 0.40, or move to 0.60? (Recommended: **keep 0.40** —
   PART B2 asks for it and PART C6's "near-black by 4 rows" matches it.)
3. **A second sweep per axis**: yes, at the cost of `LIGHT_CHUNKS` rising from
   6 to 10? (STEP 1.2. Recommended: yes, and measure with `perf_walk`.)

### 0.4 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/perf_walk.gd      2>&1 | tail -8 || echo "probe missing"
```

Write down `PASS=` and the full `avg / p95 / p99 / worst / frames over 16.7 ms`
line. `perf_walk` is the gate for STEP 1.2.

---

## STEP 1 — IMPLEMENT: the sweep matches PART C3

**File:** `scripts/world/world_renderer.gd`.

### 1.1 — `AIR_FALLOFF`

Lines 154-156:

```gdscript
# Falloff per tile-step, multiplied into each channel during the sweep.
# PART C3 / Terraria: air keeps ~0.91 per step, which puts a torch's useful
# reach at 15-20 tiles (0.91^15 = 0.24, 0.91^20 = 0.15). At 0.88 a torch was
# down to 0.15 by 15 tiles and read as a 10-12 tile light.
const AIR_FALLOFF := 0.91
# Solid keeps 0.40, NOT the ~0.60 of PART C3: PART B2 asks for 0.40 explicitly
# and PART C6's "near-black by 4 rows" needs it — 0.40^4 = 0.026, where
# 0.60^4 = 0.130 is still clearly visible. Do not raise this to 0.60 without
# re-reading both parts of the brief; they disagree with each other.
const SOLID_FALLOFF := 0.4
```

### 1.2 — A second sweep per axis, for corner coverage

Only if Step 0.3 decided yes.

The state machine already splits each sweep into strips by frame; adding a
second pass of each is a phase-table change plus two enum entries. The strips of
one sweep are independent of each other but the **sweeps are order-dependent**,
so `FORWARD2` must run after `BACKWARD`, not beside it.

Replace lines 172-181:

```gdscript
const LIGHT_CHUNKS := 10
const LIGHT_MIN_INTERVAL := 6	# min frames between two rebuilds started by a region move
# Frames each phase gets. Must sum to LIGHT_CHUNKS.
#   SCAN solid mask · SEED sky+emitters · FORWARD vertical column-strips ·
#   BACKWARD horizontal row-strips · FORWARD2 · BACKWARD2.
# PART C3: "once each, or twice each for corner coverage". Once each makes a
# cell's value k^(|dx| + |dz|) — the MANHATTAN distance — so a torch is a
# diamond with flat diagonals, and sun that entered a cave mouth and spread
# along the ceiling never descends to the floor because nothing runs after the
# horizontal pass. A second pair converges on the Euclidean shape and lets
# horizontally-spread light fall. The sweeps are order-dependent (each reads the
# previous one's output); the strips WITHIN a sweep are not, so the amortized
# result is still bit-identical to the single-shot one (probe check A3).
const LIGHT_PHASE_FRAMES: Array[int] = [1, 1, 2, 2, 2, 2]	# SCAN, SEED, FORWARD, BACKWARD, FORWARD2, BACKWARD2

enum LightPhase { IDLE, SCAN, SEED, FORWARD, BACKWARD, FORWARD2, BACKWARD2 }
```

and in `_light_advance()` (line 1060-1072) add the two cases. The existing
`FORWARD` / `BACKWARD` bodies are reused verbatim — the sweep functions are
stateless over `_light_work`:

```gdscript
		match _light_phase:
			LightPhase.SCAN:
				_scan_region(_light_work_region)
				w = _region_size.x
				h = _region_size.y
			LightPhase.SEED:
				_seed_region()
			LightPhase.FORWARD:
				var s: Vector2i = _light_strip(w, frames, _light_step)
				_sweep_forward(s.x, s.y)
			LightPhase.BACKWARD:
				var s2: Vector2i = _light_strip(h, frames, _light_step)
				_sweep_backward(s2.x, s2.y)
			LightPhase.FORWARD2:
				var s3: Vector2i = _light_strip(w, frames, _light_step)
				_sweep_forward(s3.x, s3.y)
			LightPhase.BACKWARD2:
				var s4: Vector2i = _light_strip(h, frames, _light_step)
				_sweep_backward(s4.x, s4.y)
```

`_light_advance()`'s tail already reads
`if _light_phase >= LightPhase.BACKWARD: _light_finish()` (line 1078) —
**that must become `LightPhase.BACKWARD2`**, or the rebuild finishes two phases
early:

```gdscript
		if _light_step >= frames:
			_light_step = 0
			if _light_phase >= LightPhase.BACKWARD2:
				_light_finish()
			else:
				_light_phase += 1
```

`_pull_into()` keeps the max, so a second pass can only raise a cell's value and
the sweep converges — it cannot oscillate. `rebuild_light_sync()`'s guard loop
(`while _light_phase != LightPhase.IDLE`) needs no change.

**Cost.** `LIGHT_CHUNKS` 6 → 10 means a rebuild takes 10 frames instead of 6, and
the worst-case presented-map lag rises from 12 frames to 16. If you have applied
`04_light_follow.md`, its `LIGHT_MARGIN` is derived from
`LIGHT_CHUNKS + LIGHT_MIN_INTERVAL` and widens automatically — check that it
did. If you have not, **raise `LIGHT_MARGIN` (line 46) from `2` to at least
`4`** or the leading screen edge will smear; `04` explains why.

Per-frame work is unchanged: the same strip count per frame, two more phases of
them. `light_frame_ms` should hold; `light_rebuild_ms` roughly doubles for the
sweep portion. V3 confirms.

---

## STEP 2 — IMPLEMENT: one clock drives sun level and sky tint

Optional. It is the smallest honest version of a day/night cycle: one value, two
existing hooks, no new feature surface.

### 2.1 — `SUN_LEVEL` becomes a variable

**File:** `scripts/world/world_renderer.gd`, lines 151-153.

```gdscript
# Sun level. 1.0 at midday, SUN_LEVEL_NIGHT at midnight. Written by main.gd from
# one clock; the sweep reads it in _seed_region() exactly as it read the const.
const SUN_LEVEL_DAY := 1.0
const SUN_LEVEL_NIGHT := 0.15
var sun_level: float = SUN_LEVEL_DAY:
	set(value):
		var clamped: float = clampf(value, 0.0, 1.0)
		if is_equal_approx(clamped, sun_level):
			return
		sun_level = clamped
		# The sky seed changed, so the map has to be recomputed, not just
		# re-uploaded.
		_light_dirty = true
```

and in `_seed_region()` (lines 1512-1514) replace the three `SUN_LEVEL`
references with `sun_level`:

```gdscript
				if wz >= int(_top_solid_col[wx]):
					if _solid_mask[i] == 1 or world.get_wall(wx, 0, wz) == Constants.WALL_NONE:
						r = sun_level
						g = sun_level
						b = sun_level
```

**Keep a `SUN_LEVEL` alias** if Step 0.1's grep found a probe reading it:

```gdscript
# Kept for callers from before the day/night clock.
const SUN_LEVEL := SUN_LEVEL_DAY
```

### 2.2 — The clock

**File:** `scripts/main.gd`.

One field, one line in `_process()`, pushed to the two existing hooks. A Vortex
day is ten real minutes; put the number where every other tuning number lives.

Add to `scripts/core/constants.gd`, under the sun/lighting block (after line
184):

```gdscript
# --- Day / night ---
# Seconds of real time per in-game day. The sun level is a cosine over this,
# clamped to [SUN_LEVEL_NIGHT, SUN_LEVEL_DAY] by WorldRenderer's setter.
const DAY_SECONDS := 600.0
# Where in the day a new world starts: 0.0 = midnight, 0.25 = dawn, 0.5 = noon.
const DAY_START := 0.3
```

In `main.gd`, beside the other per-frame state:

```gdscript
# Fraction through the current in-game day, 0.0 = midnight, 0.5 = noon.
var day_t: float = Constants.DAY_START
```

and in `_process()` (line 142), alongside the existing `_update_sky()` call:

```gdscript
	day_t = fposmod(day_t + delta / Constants.DAY_SECONDS, 1.0)
	if world_renderer != null:
		# A cosine from midnight, remapped so night is a floor rather than a
		# trough: the sun does not go out, it goes dim (Terraria's night is lit
		# enough to walk in).
		var daylight: float = 0.5 - 0.5 * cos(day_t * TAU)
		world_renderer.sun_level = lerpf(
			WorldRenderer.SUN_LEVEL_NIGHT, WorldRenderer.SUN_LEVEL_DAY, daylight)
	if sky != null:
		sky.time_of_day_tint = clampf(0.25 + 0.75 * (0.5 - 0.5 * cos(day_t * TAU)), 0.0, 1.0)
```

`SkyLayer.time_of_day_tint` (`sky_layer.gd:47`) is already multiplied into
`_proc_alpha` (`sky_layer.gd:276`), so the procedural sky dims with the sun with
no change to `sky_layer.gd`.

`sun_level`'s setter raises `_light_dirty`, so the light map re-seeds whenever
the value moves — about once every few frames over a ten-minute day, which is
well inside the amortized budget. **If you have applied `04_light_follow.md`,
this interacts with its `_light_redo` coalescing and is handled; if you have
not, apply `04` first or the clock will restart the sweep continuously and the
map will never publish.**

### 2.3 — Persist it

`day_t` is session state the player will notice resetting. Add it to the save
the way `save_manager.gd` already handles scalar world state, in
`build_world_data()` beside `"seed"` and `"size"`, and read it back in
`load_into()`. One key, one default:

```gdscript
		"day_t": float(game.get("day_t")) if game.get("day_t") != null else Constants.DAY_START,
```

Bump `FORMAT_VERSION` (`save_manager.gd:29`) from `1` to `2` and keep the
existing `version > FORMAT_VERSION` guard (line 465-468) — an older save simply
has no `day_t` key and falls back to `DAY_START`, so old saves keep loading.

---

## STEP 3 — INVESTIGATE ONLY: is the view band actually culling anything?

**No code change.** PART C4 says nothing should be culled. The band is 60 tiles
of headroom plus 60 below against a ~35-tile viewport, so it should be invisible
— but "should be" is not a measurement.

Add a temporary print to `set_view_z()` and paste the result:

```gdscript
	if _light_valid and not _band_logged:
		var cam := _camera()
		if cam != null:
			var half: float = get_viewport_rect().size.y * 0.5 / cam.zoom.y
			var top_tile: int = int(floor(-(cam.get_screen_center_position().y - half) / float(TILE_H)))
			var bot_tile: int = int(ceil(-(cam.get_screen_center_position().y + half) / float(TILE_H)))
			_band_logged = true
			print("[C4] viewport tiles %d..%d (%d tall), band %d..%d (%d tall), slack above=%d below=%d" % [
				bot_tile, top_tile, top_tile - bot_tile,
				view_z_min, view_z_max, view_z_max - view_z_min,
				view_z_max - top_tile, bot_tile - view_z_min])
```

with `var _band_logged: bool = false` beside the other fields. Play for a minute
— walk, fall off a ledge, dig down fast, zoom if you can — and report the
smallest `slack above` and `slack below` you saw.

- **Both slacks stay positive** — the band never clips anything visible. PART C4
  is satisfied in practice. **Leave the band alone**; say so and remove the
  print.
- **Either slack goes negative, even for one frame** — the band is clipping the
  viewport, which shows as a strip of missing world at the top or bottom of the
  screen during fast movement. Raise `CULL_HEADROOM` / `CULL_BELOW` from `60` to
  `96` and re-measure. Do **not** remove the band: it is two shader uniforms and
  the mesh it saves is real.

Remove the print and the flag before committing either way.

---

## STEP 4 — SCOPE NOTE ONLY: wall mining, placing and persistence

**Do not implement any of this here.** Task 44c's CONSTRAINTS defer it
explicitly, and a fix pack is the wrong place for a feature. This is the list so
whoever writes that task does not have to rediscover it.

What already exists and works: `WorldData.dig_wall()`, `place_wall()`,
`load_wall_edits()`, the `wall_changed` signal, `wall_edits` as a sparse
overlay, `WorldRenderer._poll_wall_edits()`, and the sun seed's wall clause. All
of it has zero call sites.

What a future task needs:

1. **A hammer tool class.** `Constants.tool_kind_for()` (`constants.gd:586-589`)
   returns only `"axe"` or `"pickaxe"`. Terraria mines walls with a hammer.
2. **Wall items.** Seven `T_*_WALL` ids with no entry in
   `ItemRegistry.TILE_ITEMS`, no drop, no recipe, no pickaxe tier — Task 44c's
   CONSTRAINTS forbade adding them, deliberately.
3. **A `MiningController` branch** that targets the wall layer when the block
   layer at that cell is already air, and calls `dig_wall()`.
4. **Placement** from the hotbar into `place_wall()`.
5. **`walls.bin`**, the save sidecar — the `load_wall_edits()` half is written
   and waiting; the write half and the `FORMAT_VERSION` bump are not.
   **`08_wall_mesh_invalidation.md` in this pack is a prerequisite**: until it
   lands, loading a save that shrinks `wall_edits` clears every wall mesh and
   none of them is ever rebuilt.
6. **A `wall_changed` consumer.** Nothing connects the signal, so a wall edit
   reaches the renderer only through `_poll_wall_edits()`'s size comparison —
   which, exactly like `_poll_edits()` (see `04_light_follow.md`), cannot see an
   edit that overwrote an existing key.

Beyond PART C, the Terraria mechanics this codebase does not have at all, for
the same reason — each is its own task, none is a defect:

| Mechanic | State |
|---|---|
| Enemy AI | animation sheets imported, no AI (the brief says so) |
| Liquid flow | `T_WATER` and `T_LAVA` are static tiles; no flow, no pressure |
| Falling sand / gravel | `T_SAND`, `T_GRAVEL`, `T_DUNE_SAND` never fall |
| Grass spread | `T_GRASS` is placed at generation and never spreads |
| Tree growth | `tree_layer.gd` scatters by column hash; felled trees are remembered (`world_data.gd:338-346`) but nothing regrows |
| Wiring / mechanisms | none |
| Housing / NPCs | `docs/archive/scripts/entities/npc.gd` only |

---

## CONSTRAINTS

- **Do not raise `SOLID_FALLOFF` to 0.60 without an explicit decision.** The
  brief contradicts itself (PART C3 vs PART B2); 0.40 is what the code has, what
  B2 asks for and what C6's "near-black by 4 rows" needs.
- **Do not change `_pull_into()`, `_sweep_forward()`, `_sweep_backward()`,
  `_scan_region()` or `_seed_region()`'s structure.** STEP 1.2 adds two phases
  that call the existing sweeps again; STEP 2.1 changes three `SUN_LEVEL`
  references to `sun_level` inside `_seed_region()`. Nothing else in those five
  functions moves — Task 44c check A3 requires the amortized buffer to equal the
  single-shot one, and V2 re-proves it.
- **`_light_buf` is written in exactly one place: `_light_finish()`.**
- **Do not remove the view band or the shader's `discard`.** STEP 3 is a
  measurement. The band is two uniforms and the geometry it saves is real.
- **Do not change `TILE_SHADER_CODE`** beyond nothing at all. STEP 2 changes the
  CPU-side seed value, not the shader.
- **Do not change `player_light_min`, `player_light_radius`, `LIGHT_MIN`,
  `LIGHT_RADIUS` or `data/stats_base.json`.** `02_underground_darkness.md` owns
  those. (Note for the record: a player-attached radial light has **no Terraria
  equivalent** at all. It is a Vortex design choice. Once `02` has it fading to
  zero at the radius it is a courtesy light rather than a world-flattening
  floor, and it should stay.)
- **Do not implement STEP 4.** Not the hammer, not the wall items, not the
  recipes, not `walls.bin`.
- **Do not add a weather system, a moon, stars, or a clock UI.** STEP 2 is one
  float and two existing hooks.
- **Do not touch** the wall generation pass, `SkyLayer`'s drawing, the atlas,
  combat, armor, bosses, renown, movement, audio, inventory or any UI.
- **`GEN_VERSION` stays as it is** — nothing here changes generated output.
  STEP 2.3 bumps `SaveManager.FORMAT_VERSION` `1 → 2`, which is a different
  number; do not confuse them.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the probe from Step 0.2, re-run

Recreate and run `tests/tmp_f13_probe.gd`, paste, delete. Required:

- **Torch reach.** With `AIR_FALLOFF = 0.91`, the four-axis table shows a
  visible value (≳ 0.15) out to 15-18 tiles where the baseline was down to
  ~0.08 by 15. Compare row by row against Step 0.2.
- **Corner shape.** With STEP 1.2 in, `diag (6, 6)` is much closer to
  `axis (8, 0)` than it was. It will not be equal — two passes converge toward
  Euclidean, they do not reach it — but the gap should close substantially.
  Paste both numbers before and after.
- **Dirt falloff.** The "rows below top solid" column is **unchanged** from
  Step 0.2 if you kept `SOLID_FALLOFF = 0.4`: `1.0 / 0.4 / 0.16 / 0.064 /
  0.026`. If it moved, you changed something you should not have.

### V2 — amortized still equals single-shot (task 44c check A3)

Add to the throwaway probe and paste:

```gdscript
	var a := WorldRenderer.new()
	a.world = world
	a.rebuild_light_sync(rect)
	var ref: PackedFloat32Array = a._light_buf.duplicate()
	var b := WorldRenderer.new()
	b.world = world
	b.rebuild_light_sync(rect)
	b._light_begin(rect)
	var fr: int = 0
	while b.light_in_flight() and fr < 400:
		b._light_advance()
		fr += 1
	var diff: int = 0
	for i in ref.size():
		if not is_equal_approx(ref[i], b._light_buf[i]):
			diff += 1
	print("A3: %d of %d floats differ (expect 0);  advances=%d (expect LIGHT_CHUNKS=%d)" % [
		diff, ref.size(), fr, WorldRenderer.LIGHT_CHUNKS])
	var sum: int = 0
	for n: int in WorldRenderer.LIGHT_PHASE_FRAMES:
		sum += n
	print("A4: LIGHT_PHASE_FRAMES %s sums to %d, LIGHT_CHUNKS=%d" % [
		WorldRenderer.LIGHT_PHASE_FRAMES, sum, WorldRenderer.LIGHT_CHUNKS])
```

Required: `0 of N floats differ`, `advances = 10`, and the phase table summing
to `LIGHT_CHUNKS`. The `advances` figure is the one that catches a missed
`LightPhase.BACKWARD2` in `_light_advance()`'s tail.

### V3 — frame cost. This is STEP 1.2's gate.

```bash
godot --headless -s res://tests/perf_walk.gd 2>&1 | tail -8
```

Paste the full report line against Step 0.4's, same machine and session.
Required: `PERF PASS` and `p99` at or below baseline. Per-frame work is
unchanged — the same strips per frame, more phases of them — so `p99` should
hold and `light_rebuild_ms` roughly double for the sweep portion. A worse `p99`
means more than one strip is running per frame; check `_light_advance()`'s tail.

Also add and paste:

```gdscript
	print("light_rebuild_ms=%.2f  light_frame_ms=%.2f  LIGHT_MARGIN=%d" % [
		b.light_rebuild_ms, b.light_frame_ms, WorldRenderer.LIGHT_MARGIN])
```

`LIGHT_MARGIN` must be at least `4`.

### V4 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -12
godot --headless -s res://tests/save_probe.gd     2>&1 | tail -8
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0.4 baselines, `FAIL=0`.

**`lighting_probe` is the one to watch.** Task 44c's check A4 asserts the phase
table sums to `LIGHT_CHUNKS` (STEP 1.2 keeps that true), and check A2 asserts a
rebuild reaches `IDLE` **within `LIGHT_CHUNKS` frames** — still true at 10. If
either reads a hardcoded `6`, paste the failure and update the probe's constant
with a comment; do not revert STEP 1.2 and do not lower the count.
**`save_probe` matters for STEP 2.3** — a `FORMAT_VERSION` bump is exactly what
it covers. If `tests/` is absent, say so.

### V5 — manual, in game. Against PART C6 point by point.

`02`, `03` and `04` must be in, or none of this is observable.

1. **Above ground, daytime.** Everything bright. Sky visible. Trees bright.
2. **Just below the surface.** Dirt fades noticeably per row, near-black by
   row 4. Unchanged by this fix — confirm it did not regress.
3. **A vertical shaft.** Dig straight down 40 tiles: a bright column all the way
   down, rock either side going dark within a few tiles.
4. **A cave.** Black except near torches, lava, glow and the player.
5. **Place a torch in an open cave.** A lit area about 15 tiles across. **Look at
   its shape**: with STEP 1.2 in it should read as a rough circle. Before, it is
   a diamond with flat diagonals. This is the single clearest before/after in
   this file — screenshot both.
6. **A cave lit through a hole in its roof.** The floor directly below the lit
   ceiling is now lit too. Before STEP 1.2 the ceiling is lit and the floor
   below it is black.
7. **A dug tunnel into a hillside.** The wall backdrop shows and no daylight
   leaks through it.
8. **A natural cave in stone.** The air shows a stone wall behind it where the
   tunnel is narrow, and stays black where the cavern is wide.
9. **With STEP 2:** wait out a full `DAY_SECONDS`. The sky dims, the surface
   dims with it, and the underground is unaffected (it was never sunlit). At
   night the surface is walkable, not black. Save at night, reload, and the time
   of day is preserved.
10. **With STEP 3:** no strip of missing world at the top or bottom of the screen
    while falling or digging fast.

Paste screenshots of (5) before and after, (6) and (9) at night.

---

## COMMIT

One commit per step group, in this order, so a `perf_walk` regression is
attributable:

**Commit 1 — STEP 1:**

```
Terraria parity: air falloff 0.91, and a second sweep per axis

PART C3 asks for ~0.91 air falloff so a torch reaches 15-20 tiles. At 0.88 a
torch was down to 0.147 by 15 tiles and read as a 10-12 tile light.

SOLID_FALLOFF stays at 0.40. The brief contradicts itself — PART C3 says ~0.60,
PART B2 says 0.40 — and 0.40 is what PART C6's "near-black by 4 rows" needs:
0.40^4 = 0.026 against 0.60^4 = 0.130.

PART C3 also asks for the vertical and horizontal sweeps "once each, or twice
each for corner coverage". Once each makes a cell's value k^(|dx| + |dz|) — the
Manhattan distance — so a torch was a diamond with flat diagonals, and sunlight
that entered a cave mouth and spread along the ceiling never descended, because
nothing ran after the horizontal pass. FORWARD2 and BACKWARD2 reuse the
existing sweeps; LIGHT_CHUNKS 6 -> 10, LIGHT_PHASE_FRAMES [1,1,2,2] ->
[1,1,2,2,2,2]. Per-frame work is unchanged. _pull_into keeps the max, so a
second pass converges and the amortized buffer is still bit-identical to the
single-shot one (check A3).

GEN_VERSION unchanged.
```

**Commit 2 — STEP 2, if taken:**

```
Day/night: one clock drives the sun seed and the sky tint

SUN_LEVEL was a const 1.0 with a comment promising a tweening var, and
SkyLayer.time_of_day_tint was declared and left at 1.0 — both hooks present,
nothing driving them, so there was no night. WorldRenderer.sun_level is now a
setter that raises _light_dirty, main.gd advances day_t over
Constants.DAY_SECONDS and pushes a cosine to both hooks, and day_t is saved.
Night is a floor (SUN_LEVEL_NIGHT 0.15), not darkness: the surface stays
walkable, as Terraria's does.

SaveManager.FORMAT_VERSION 1 -> 2. An older save has no day_t key and falls back
to DAY_START, so it still loads. GEN_VERSION unchanged.
```

---

## REPORT BACK

1. Step 0.1 output, raw.
2. **Step 0.2's full measurement table** — the before figures for torch reach,
   diagonal vs axis, and dirt falloff.
3. **Step 0.3's three DECISIONS**, each with your reasoning. In particular: did
   you keep `SOLID_FALLOFF` at 0.40, and did you take the second sweep?
4. V1's table after, row by row against Step 0.2's, with the diag/axis pair
   called out.
5. V2's `A3` and `A4` lines, including the `advances=10` figure.
6. V3's two `perf_walk` report lines and the
   `light_rebuild_ms / light_frame_ms / LIGHT_MARGIN` print.
7. V4's probe table, baseline → final. **If `lighting_probe` hardcodes
   `LIGHT_CHUNKS = 6`, say so and what you did.** Or an explicit statement that
   `tests/` is absent.
8. V5's screenshots: the torch shape before and after, the roof-lit cave, and
   the night surface. Plus a yes/no against all ten points.
9. **STEP 3's measurement**: the smallest `slack above` and `slack below` you
   observed, and your verdict on whether the band clips anything visible.
   Confirm the temporary print is removed.
10. Confirmation that **STEP 4 was not implemented**, and anything you would add
    to its scope list.
11. `git diff --stat` per commit. Commit 1: `scripts/world/world_renderer.gd`
    only. Commit 2: `scripts/world/world_renderer.gd`, `scripts/main.gd`,
    `scripts/core/constants.gd`, `scripts/core/save_manager.gd`.
    **`scripts/world/sky_layer.gd`, `data/stats_base.json` and anything under
    `scripts/world/gen/` must not appear in either.**
12. Anything you could not do, and the exact blocker.
