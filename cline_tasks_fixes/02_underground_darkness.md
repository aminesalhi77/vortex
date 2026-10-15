# FIX 02 — the underground is never dark (B2)

Self-contained. You do not need to read any other file in this pack.

**Apply this before any other lighting fix.** Until it lands you cannot see
whether the light map is updating, whether a torch does anything, or whether a
cave is black — the symptom described here hides all three.

---

## CONTEXT

**The report.** Standing at the surface looking down, the soil below renders at
full brightness. It should fade to black within 4-5 rows: with
`SOLID_FALLOFF = 0.4` three tiles of dirt is `0.4³ = 0.064` and four is
`0.026`, i.e. near-black. Suspected causes were the light map not being
seeded/propagated, the shader not multiplying, or the sun seed being too strong.

**All three suspicions are wrong. The light grid is correct.** Verified by
reading `scripts/world/world_renderer.gd`:

- `_seed_region()` (line 1491) seeds `SUN_LEVEL = 1.0` only where
  `wz >= _top_solid_col[wx]` — the top solid tile and the open air above it.
  The dirt one row under the grass is **not** seeded. Correct, and it matches
  Terraria.
- `_scan_region()` (line 1470) fills `_solid_mask` from
  `Constants.is_solid(tile)`, one byte per cell, correctly indexed `z * w + x`.
- `_sweep_forward()` (line 1532) walks each column upward then **downward**.
  The downward pass runs `for z in range(h - 2, -1, -1)` and reads the row it
  just wrote, so sunlight cascades the full column in one pass:
  `1.0 → 0.4 → 0.16 → 0.064 → 0.026`.
- `_pull_into()` (line 1557) takes `SOLID_FALLOFF` from the **destination**
  cell's mask, which is the right choice, and `SOLID_FALLOFF` is `0.4` — more
  aggressive than the 0.60 the brief's Terraria target asks for, not less.
- `_light_finish()` (line 1086) **does** call `_upload_light()`, and
  `_upload_light()` (line 1590) sets `light_tex`, `light_origin` and
  `light_size`. On the first frame of a session `_update_light()` takes the
  `not _light_valid` branch and runs `rebuild_light_sync()`, which finishes and
  uploads, so the GPU never sees the initial black frame.
- `TILE_SHADER_CODE` (line 251) does multiply: `COLOR.rgb * light`.

### The actual cause

`TILE_SHADER_CODE`, lines 279-280 and 292:

```glsl
float t   = clamp(1.0 - distance(tile, light_pos) / light_radius, 0.0, 1.0);
float mul = light_min + (1.0 - light_min) * t * t;
...
vec3 light = max(vec3(mul), lamp);
COLOR = vec4(COLOR.rgb * light, COLOR.a);
```

`mul` is the player's own radial light. Note what `light_min` does: it is not a
floor *outside* the radius, it is an **additive constant across the whole
term**. At `light_min = 0.0`, `mul` falls to `0.0` at and beyond the radius,
which is what the renderer's own default intends:

```gdscript
# scripts/world/world_renderer.gd:236-242
const LIGHT_RADIUS := 8.0
# Floor for tiles outside the radius. 0.0 so the player's light fades cleanly
# to zero at the radius edge and hands over smoothly to the grid light.
const LIGHT_MIN := 0.0
var player_light_radius: float = LIGHT_RADIUS
var player_light_min: float = LIGHT_MIN
```

But `player_light_min` is overwritten on the first physics tick:

```gdscript
# scripts/entities/player_stats_runtime.gd:125-128
var r: Variant = m.get("world_renderer")
if r is Object and "player_light_radius" in (r as Object):
	(r as Object).set("player_light_radius", BASE_LIGHT_RADIUS * float(v.get("light_radius", 1.0)))
	(r as Object).set("player_light_min", float(v.get("dark_floor", 0.5)))
```

and `dark_floor`'s base value is **0.5**:

```json
// data/stats_base.json:116-120
"dark_floor": {
 "base": 0.5,
 "unit": "player's LIGHT_MIN",
 "kind": "add",
 "hook": "hook, 15f"
},
```

`PlayerStatsRuntime._physics_process()` calls `tick()` every physics frame, and
`tick()` always reaches `_push()`, so from frame one of every session
`player_light_min = 0.5` — `0.7` for the Hushed race, which adds `+0.2`
(`data/races.json:1483`); the clamp is `[0.0, 1.0]` (`stats_base.json:239`).

With `light_min = 0.5`:

| distance from player | `t` | `mul` |
|---|---|---|
| 0 tiles | 1.00 | 1.000 |
| 4 tiles | 0.50 | 0.625 |
| 8 tiles (radius) | 0.00 | **0.500** |
| 80 tiles | 0.00 | **0.500** |
| 3,000 tiles | 0.00 | **0.500** |

`mul` never drops below `0.5` **anywhere on screen**, and
`light = max(vec3(mul), lamp)` then discards every grid value under `0.5`. So:

- The propagated sun map is irrelevant below half brightness — the `0.064` at
  three tiles of dirt is thrown away and replaced by `0.5`.
- Every tile renders at `tile_shade(z) × ≥ 0.5`. Near the surface
  `depth_darken` is about `0.83` (`constants.gd:792-797`), so the first rows of
  soil land near `0.42`, and because there is no gradient at all past 8 tiles
  the whole visible column reads as one flat, evenly-lit sheet — exactly
  "the soil below is at full brightness."
- A cave is never black. A torch changes nothing until its own contribution
  exceeds `0.5`. `DARKNESS_FLOOR = 0.15` becomes the only remaining depth cue.

**Why it matters.** This single number defeats the entire Task 44 / 44c
lighting feature, the wall layer's reason to exist, and every emitter in
`TileGenerator.EMISSION`. Terraria has no player-attached light at all; the
intended Vortex behaviour (`world_renderer.gd:237-238`) is a small radial
courtesy light that **fades to zero** and hands over to the grid.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The chain, in the tree

```bash
sed -n '232,245p'   scripts/world/world_renderer.gd
sed -n '251,296p'   scripts/world/world_renderer.gd
sed -n '150,160p'   scripts/world/world_renderer.gd
sed -n '116,132p'   scripts/entities/player_stats_runtime.gd
sed -n '24,30p'     scripts/entities/player_stats_runtime.gd
grep -n -A6 '"dark_floor"'  data/stats_base.json
grep -n -A4 '"light_radius"' data/stats_base.json | head -12
grep -n -B4 -A4 'dark_floor' data/races.json
grep -rn "player_light_min\|player_light_radius" scripts/
```

### 0.2 — Prove it at runtime

Write `res://tests/tmp_b2_probe.gd`, run it, paste the output, delete it:

```gdscript
extends SceneTree

# Throwaway: the light grid's own numbers, and what the shader floor does to them.
const SEED := 12345
const SIZE := "test"

func _init() -> void:
	var grid: WorldGrid = WorldGenerator.new().generate(SEED, SIZE)
	var world := WorldData.new(SEED, SIZE, grid)
	var r := WorldRenderer.new()
	r.world = world
	var x: int = 0
	var top: int = world.get_top_solid_z(x, 0)
	var rect := Rect2i(x - 20, top - 20, 41, 45)
	r.rebuild_light_sync(rect)
	print("top_solid at x=%d is z=%d" % [x, top])
	for d in range(-2, 9):
		var z: int = top - d
		var l: Color = r.light_at(x, z)
		var shade: Color = Constants.tile_shade(z)
		var solid: bool = Constants.is_solid(world.get_tile(x, 0, z))
		# What the shader would show, at the two values of light_min.
		var t: float = clampf(1.0 - absf(float(d)) / 8.0, 0.0, 1.0)
		var mul_0: float = 0.0 + 1.0 * t * t
		var mul_05: float = 0.5 + 0.5 * t * t
		print("d=%+d z=%d solid=%s  grid=%.4f  shown(min=0.0)=%.3f  shown(min=0.5)=%.3f" % [
			d, z, solid, l.r,
			shade.r * maxf(mul_0, l.r), shade.r * maxf(mul_05, l.r)])
	quit()
```

```bash
godot --headless -s res://tests/tmp_b2_probe.gd 2>&1 | tail -20
rm tests/tmp_b2_probe.gd
```

Expected shape of the result, and the thing to confirm before editing anything:
the `grid=` column falls `1.0000 → 0.4000 → 0.1600 → 0.0640 → 0.0256`, the
`shown(min=0.0)` column follows it down into the hundredths, and the
`shown(min=0.5)` column flattens out around `0.4`-`0.5` and stops falling.
**If `grid=` does not fall like that, stop and report — the defect is then in
the sweep, not here, and this fix file does not apply.**

### 0.3 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/perf_walk.gd       2>&1 | tail -6 || echo "probe missing"
```

Write down `PASS=` and the `avg / p95 / p99` line.

---

## STEP 1 — IMPLEMENT: `dark_floor` base becomes 0.0

**File:** `data/stats_base.json`, the `dark_floor` entry (line 116).
**Current `base`: `0.5`. New `base`: `0.0`.**

```json
  "dark_floor": {
   "base": 0.0,
   "unit": "player's LIGHT_MIN — additive floor on the whole radial term, so any value > 0 lifts the ENTIRE screen and discards the propagated light map",
   "kind": "add",
   "hook": "hook, 15f"
  },
```

Change the `base` value and the `unit` string. **Do not touch** `kind`,
`hook`, the `clamp` entry at line 239 (`[0.0, 1.0]` is correct), the
`stat_order` entry at line 188, or any other stat.

This is the whole fix for B2. Everything below is making sure it stays fixed.

### 1.1 — Race traits keep working, and now mean something

`data/races.json:1483` gives the Hushed `"dark_floor": 0.2`. With the base at
`0.0` that race now sees `mul ≥ 0.2` — a genuine 20 % nightsight advantage
instead of a 70 % one on top of everyone else's 50 %. **Do not change
`races.json`.** `light_radius` modifiers (`+0.2` Vessari, `-0.1`, `+0.1`) are
multiplicative on `BASE_LIGHT_RADIUS` and are unaffected.

---

## STEP 2 — IMPLEMENT: the renderer stops trusting the push blindly

**File:** `scripts/world/world_renderer.gd`, lines 236-242.

STEP 1 fixes the value. This stops a future data edit, a buff or a bad mod set
from silently re-breaking the whole lighting feature, and it documents the trap.

Replace the block at lines 236-242 with:

```gdscript
# Floor for tiles outside the radius. 0.0 so the player's light fades cleanly
# to zero at the radius edge and hands over smoothly to the grid light.
const LIGHT_MIN := 0.0
# Highest value player_light_min may take. light_min is ADDITIVE across the
# whole radial term in TILE_SHADER_CODE (mul = light_min + (1 - light_min) * t * t),
# so it is a floor on EVERY pixel on screen, not just the ones outside the
# radius — and `light = max(vec3(mul), lamp)` then throws away every grid value
# below it. At 0.5 the propagated map is invisible and the underground never
# goes dark; that was bug B2. A race trait is allowed a modest nightsight, so
# the setter clamps here rather than refusing.
const PLAYER_LIGHT_MIN_MAX := 0.35
# Task 15f light hook (doc §1.4): the player's own light radius and dark floor
# (Vessari Inner Light, Hushed Nightsight...). Read-only; the light grid is unchanged.
var player_light_radius: float = LIGHT_RADIUS:
	set(value):
		player_light_radius = clampf(value, 1.0, 64.0)
var player_light_min: float = LIGHT_MIN:
	set(value):
		player_light_min = clampf(value, 0.0, PLAYER_LIGHT_MIN_MAX)
```

`PlayerStatsRuntime._push()` uses `Object.set()`, which runs the setter, so a
future `dark_floor: 0.9` is clamped to `0.35` instead of flattening the world.
`"player_light_radius" in (r as Object)` at `player_stats_runtime.gd:126` still
answers true for a `var` with a setter, so the hook keeps working — do not
change that line.

---

## STEP 3 — IMPLEMENT: fix the stale unit comment

**File:** `scripts/entities/player_stats_runtime.gd`, line 26.

`BASE_LIGHT_RADIUS := 8.0` is correct (it matches `WorldRenderer.LIGHT_RADIUS`),
but `data/stats_base.json:112` still documents the unit as
`"x WorldRenderer.LIGHT_RADIUS (24)"`. Fix the JSON string only:

```json
   "unit": "x WorldRenderer.LIGHT_RADIUS (8)",
```

No code change. It is one stale number in a doc string, and it is the kind of
thing that makes the next reader tune the wrong knob.

---

## CONSTRAINTS

- **Do not change** `SUN_LEVEL`, `AIR_FALLOFF`, `SOLID_FALLOFF`,
  `LIGHT_RADIUS`, `DARKNESS_SPAN`, `DARKNESS_FLOOR`, `DARKNESS_CURVE`,
  `LIGHT_FULL_Z` or `Constants.tile_shade()` / `depth_darken()`. The grid and
  the depth curve are not the bug; raising or lowering them to compensate hides
  it again.
- **Do not change `TILE_SHADER_CODE`.** The shader math is correct; a
  `light_min` of `0.0` makes it behave as documented.
- **Do not touch** `_update_light`, `_light_begin`, `_light_advance`,
  `_light_finish`, `_light_strip`, `_scan_region`, `_seed_region`,
  `_sweep_forward`, `_sweep_backward`, `_pull_into`, `_upload_light`,
  `_light_rect`, `LIGHT_CHUNKS`, `LIGHT_MIN_INTERVAL`, `LIGHT_PHASE_FRAMES` or
  `LIGHT_MARGIN`. `04_light_follow.md` owns those; changing them here makes two
  bugs indistinguishable.
- **Do not touch** `SkyLayer`, the wall layer, any generation pass, or
  `GEN_VERSION`. This fix changes no generated output; `GEN_VERSION` stays at
  `4`.
- **Do not touch** `data/races.json` — the race light traits are correct and
  become meaningful only once the base is `0.0`.
- **Do not touch** combat, armor, bosses, renown, movement, audio, crafting or
  any UI. `PlayerStatsRuntime._push()`'s combat/health half (lines 129-163) is
  not part of this fix.
- **Do not change any other stat** in `data/stats_base.json`. One `base` value
  and two `unit` strings; that is the whole JSON diff.
- **TABS, not spaces** in GDScript. JSON keeps the file's existing one-space
  indent — match the surrounding lines exactly.
- Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the probe from Step 0.2, re-run

Recreate and run `tests/tmp_b2_probe.gd`, paste, delete. The
`shown(min=0.0)` column is the one that now matches reality. Required:

- `grid=` unchanged from the Step 0.2 baseline — this fix must not move the
  light map by a single float.
- At `d=+3` (three rows of solid under the top tile) the grid value is
  `≈ 0.064`, and the rendered value is in the hundredths, not the tenths.

### V2 — the pushed value is actually 0 in a live game

Add a one-shot print and paste it, then remove the print:

In `scripts/entities/player_stats_runtime.gd`, temporarily, inside `_push()`
right after the two `set()` calls:

```gdscript
			if not _logged_light:
				_logged_light = true
				print("[B2] pushed player_light_radius=%.2f player_light_min=%.3f" % [
					float(r.get("player_light_radius")), float(r.get("player_light_min"))])
```

with `var _logged_light: bool = false` beside the other vars. Then:

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 240 2>&1 | grep "\[B2\]"
```

Required: `player_light_min=0.000`. Run it before the fix too and paste both —
the before run must read `0.500`. **Remove the print and the flag before
committing**; `git diff` must not contain them.

### V3 — the clamp holds

Temporarily set `dark_floor`'s `base` to `0.9` in `data/stats_base.json`, re-run
V2, confirm the print reads `0.350` (`PLAYER_LIGHT_MIN_MAX`), then **set it back
to `0.0`**. Paste both prints. This proves STEP 2's setter is wired.

### V4 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/character_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/race_probe.gd      2>&1 | tail -8
godot --headless -s res://tests/perf_walk.gd       2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh    2>&1 | tail -30
```

All at their Step 0.3 baselines, `FAIL=0`. `perf_walk` must hold its `p99` —
this fix removes work from no path and adds none, so a p99 change means
something else moved. If `tests/` is absent on your machine, say so explicitly.

### V5 — manual, in game. This is the check that matters.

Launch, create a new world, and confirm each of these. They are the brief's own
Terraria targets, and they are what B2 was hiding.

1. **Surface, daytime, looking down a dug hole.** Row 1 under the grass is
   clearly dimmer than the grass; row 2 dimmer again; by row 4-5 it is near
   black. A visible step per row, not a flat sheet.
2. **A cave.** Walk into a natural cave away from any emitter: black, except a
   small pool around the player. Not a dim grey room.
3. **A torch.** Place one in that cave: a lit circle roughly 15 tiles across,
   falling off to black outside it. Before this fix a torch made no visible
   difference at all.
4. **A vertical shaft.** Dig straight down 30 tiles: a bright column all the way
   down, with the rock either side going dark within a few tiles of the shaft.
5. **Deep.** At 1,000+ tiles down, away from lava and glow, it is black.

Paste a screenshot of (1), (2) and (3).

---

## COMMIT

One commit, after V1-V5 are clean:

```
Fix B2: dark_floor base 0.5 -> 0.0, so the propagated light map is visible

player_light_min is additive across the whole radial term in TILE_SHADER_CODE
(mul = light_min + (1 - light_min) * t * t), so it floors EVERY pixel on screen,
and max(vec3(mul), lamp) then discards every grid value below it.
data/stats_base.json shipped dark_floor.base = 0.5, which PlayerStatsRuntime
pushes into WorldRenderer.player_light_min on the first physics tick, so the
whole world rendered at >= 50% of its depth shade: no per-row falloff, no black
caves, and torches with no visible effect.

The light grid itself was correct and is unchanged — not one float of
_light_buf moves. player_light_min now clamps to PLAYER_LIGHT_MIN_MAX = 0.35 so
a data edit or a race trait can never flatten the world again.

GEN_VERSION unchanged (4).
```

---

## REPORT BACK

1. Step 0.1 output, raw.
2. Step 0.2's table and your confirmation that `grid=` falls `1.0 / 0.4 / 0.16 /
   0.064 / 0.026`.
3. V1's table, side by side with Step 0.2's, proving `grid=` did not move.
4. V2's two `[B2] pushed …` lines, before and after.
5. V3's two prints, proving the clamp.
6. V4's probe table, baseline → final, plus the two `perf_walk` report lines; or
   an explicit statement that `tests/` is absent.
7. The three V5 screenshots.
8. `git diff --stat`. Expect exactly three files:
   `data/stats_base.json`, `scripts/world/world_renderer.gd`, and nothing else —
   `player_stats_runtime.gd` only if you kept the `unit` fix there, which you
   should not have (STEP 3 is a JSON string). No temporary print must survive.
9. Anything you could not do, and the exact blocker.
