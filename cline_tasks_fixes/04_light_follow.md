# FIX 04 — the light map updates in bursts, not continuously (B4)

Self-contained. You do not need to read any other file in this pack.

**Apply `02_underground_darkness.md` first if you have it.** While
`player_light_min` is `0.5` the whole screen is floored at half brightness and
you cannot see the light map move at all, so you cannot verify this fix.

---

## CONTEXT

**The report.** Walking makes the light map update in bursts rather than
continuously. The amortized sweep from Task 44c was supposed to fix this.
Suspected causes: the state machine not advancing every frame,
`LIGHT_MIN_INTERVAL` being too aggressive, or a phase getting stuck.

The state machine **does** advance every frame — `_process()`
(`world_renderer.gd:373-384`) calls `_update_light()` unconditionally, and
`_update_light()` reaches `_light_advance()` on every frame a rebuild is in
flight. But there are three real defects, and one of them is the indefinite
stall the brief suspected.

### Defect 1 — an edit restarts the rebuild, and a dig raises the flag twice

```gdscript
# scripts/world/world_renderer.gd:1017-1036
if _light_phase != LightPhase.IDLE:
	# An edit landed mid-flight: throw the in-flight work away and restart
	# from SCAN. _light_buf keeps the last complete map until the swap.
	if _light_dirty:
		_light_dirty = false
		_light_begin(rect)
	_light_advance()
	return
```

`_light_begin()` (line 1040) sets `_light_phase = SCAN`, `_light_step = 0`,
zeroes `_light_work` and resets `_light_frames_since_start = 0`. So any edit
arriving mid-flight discards every frame of work done so far and starts over.

A rebuild needs `LIGHT_CHUNKS = 6` frames (`LIGHT_PHASE_FRAMES = [1, 1, 2, 2]`).
And a single dug tile raises `_light_dirty` **twice, on two consecutive
frames**:

1. `main.gd:714` / `main.gd:779` call
   `world_renderer.notify_tile_edited(cell)`, which sets `_light_dirty = true`
   (`world_renderer.gd:900-905`).
2. On the next frame `_poll_edits()` (`world_renderer.gd:912-930`) sees
   `world.edits.size()` has grown past `_edits_seen` and sets `_light_dirty =
   true` again (line 930).

`MiningController` breaks a tile roughly every `Constants.hardness(tile)`
seconds — dirt is `0.35 s`, about 21 frames at 60 fps. That alone is survivable.
But `_poll_edits()` **also** clears and reinvalidates when the overlay shrinks,
`_poll_wall_edits()` sets the same flag (line 949), and `request_redraw()`
(line 314) sets it too. Any source that dirties the map more often than once
every 6 frames — a held mouse on soft blocks, a falling-sand-style chain, a
script writing into `world.edits` directly, a boss hazard carving terrain —
starves the machine: **`_light_finish()` is never reached, `_light_buf` is never
swapped, and the presented map freezes until the edits stop.** Then it snaps.
That is the reported burst.

### Defect 2 — the region-move clock is reset by edits too

```gdscript
# scripts/world/world_renderer.gd:1033
if rect != _light_region and _light_frames_since_start >= LIGHT_MIN_INTERVAL:
```

`LIGHT_MIN_INTERVAL`'s own comment (line 173) says "min frames between two
rebuilds **started by a region move**". But `_light_frames_since_start` is reset
inside `_light_begin()`, which every trigger calls. So an edit-triggered rebuild
also pushes the next region-move rebuild back by 6 frames. Walk and mine at the
same time — the normal way anyone plays — and the camera-follow rebuild is
starved by the mining rebuilds on top of Defect 1.

### Defect 3 — `LIGHT_MARGIN` is smaller than the designed lag, and the sampler clamps

`_light_rect()` (line 976) covers the camera rect grown by
`LIGHT_MARGIN = 2` tiles (line 46). The presented region and the shader's
`light_origin` / `light_size` uniforms only change inside `_upload_light()`
(line 1614-1615), which only runs from `_light_finish()` — i.e. at swap time.

Task 44c §1.6 accepts that the presented map lags the camera by up to
`LIGHT_CHUNKS + LIGHT_MIN_INTERVAL` = **12 frames**, but `LIGHT_MARGIN` was
never widened to cover that lag. The shader's sampler is declared
`filter_nearest, repeat_disable` (line 259), which is **clamp-to-edge**:

```glsl
vec2 uv  = (tile - light_origin + vec2(0.5)) / light_size;
vec3 lamp = texture(light_tex, uv).rgb;
```

so every tile that has scrolled into view beyond the stale region samples that
region's **edge texel** and inherits its value until the swap. Two tiles of
margin buys about 2 tiles of camera travel; a sprinting player covers more than
that in 12 frames. The visible result is a smeared band of wrong light at the
leading screen edge that corrects itself in a jump every ~6 frames. **This is
the part the player actually sees as "bursty".**

### Defect 4 (latent) — `LIGHT_PHASE_FRAMES[-1]` does not error

```gdscript
# scripts/world/world_renderer.gd:1059
var frames: int = LIGHT_PHASE_FRAMES[_light_phase - LightPhase.SCAN]
```

`LightPhase.IDLE` is `0` and `LightPhase.SCAN` is `1`, so in `IDLE` the index is
`-1`. GDScript resolves a negative array index from the end, so this silently
returns `LIGHT_PHASE_FRAMES[3] == 2` instead of raising. The `match` below then
matches no case and does no work, `_light_step` increments, and after two
frames the function falls into `_light_phase += 1` → `SCAN` with `_light_work`
never resized or zeroed for the current region. No call site reaches this today
(`rebuild_light_sync()` always calls `_light_begin()` first), but it converts a
future mistake from a crash into silent corruption.

**Why it matters.** The amortized sweep is the mechanism that lets the wall
layer's extra `get_wall()` per air cell be affordable. If it starves, the whole
lighting feature behaves worse than the one-frame rebuild it replaced.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The state machine, in the tree

```bash
sed -n '164,200p'    scripts/world/world_renderer.gd
sed -n '40,48p'      scripts/world/world_renderer.gd
sed -n '251,300p'    scripts/world/world_renderer.gd
sed -n '310,320p'    scripts/world/world_renderer.gd
sed -n '894,950p'    scripts/world/world_renderer.gd
sed -n '972,1112p'   scripts/world/world_renderer.gd
sed -n '1586,1640p'  scripts/world/world_renderer.gd
grep -n "notify_tile_edited\|request_redraw" scripts/ -r --include=*.gd
grep -n "light_rebuilds\|light_frame_ms\|light_rebuild_ms" scripts/ -r --include=*.gd
```

### 0.2 — Measure the stall and the cadence

Write `res://tests/tmp_b4_probe.gd`, run it, paste the output, delete it. It
drives the state machine by hand — no scene, no camera — and is read-only with
respect to the project.

```gdscript
extends SceneTree

# Throwaway: how many frames a rebuild takes, and whether edits can starve it.
const SEED := 12345
const SIZE := "test"

func _init() -> void:
	var grid: WorldGrid = WorldGenerator.new().generate(SEED, SIZE)
	var world := WorldData.new(SEED, SIZE, grid)
	var r := WorldRenderer.new()
	r.world = world
	var top: int = world.get_top_solid_z(0, 0)
	var rect := Rect2i(-20, top - 24, 41, 48)

	# A — an undisturbed rebuild: how many _light_advance() calls to IDLE?
	r.rebuild_light_sync(rect)              # establishes _light_valid + a region
	var before: int = r.light_rebuilds
	r._light_begin(rect)
	var frames: int = 0
	while r.light_in_flight() and frames < 200:
		r._light_advance()
		frames += 1
	print("A undisturbed rebuild: %d advances, light_rebuilds %d -> %d (expect 6, +1)" % [
		frames, before, r.light_rebuilds])

	# B — STARVATION: dirty the map every 3rd frame and see if it ever finishes.
	var before2: int = r.light_rebuilds
	r._light_begin(rect)
	var f2: int = 0
	while f2 < 300:
		if f2 % 3 == 0:
			r._light_begin(rect)            # what an edit does today
		r._light_advance()
		f2 += 1
	print("B dirty every 3 frames, 300 frames: light_rebuilds %d -> %d (today: +0 = STARVED)" % [
		before2, r.light_rebuilds])

	# C — how far can the camera move before the region is stale by more than
	#     LIGHT_MARGIN? (a walking player does ~9 tiles/s, sprinting more)
	print("C LIGHT_MARGIN=%d  LIGHT_CHUNKS=%d  LIGHT_MIN_INTERVAL=%d  worst lag=%d frames = %.2f s" % [
		WorldRenderer.LIGHT_MARGIN, WorldRenderer.LIGHT_CHUNKS,
		WorldRenderer.LIGHT_MIN_INTERVAL,
		WorldRenderer.LIGHT_CHUNKS + WorldRenderer.LIGHT_MIN_INTERVAL,
		float(WorldRenderer.LIGHT_CHUNKS + WorldRenderer.LIGHT_MIN_INTERVAL) / 60.0])

	# D — LIGHT_PHASE_FRAMES must sum to LIGHT_CHUNKS (task 44c check A4)
	var sum: int = 0
	for n: int in WorldRenderer.LIGHT_PHASE_FRAMES:
		sum += n
	print("D LIGHT_PHASE_FRAMES %s sums to %d, LIGHT_CHUNKS=%d" % [
		WorldRenderer.LIGHT_PHASE_FRAMES, sum, WorldRenderer.LIGHT_CHUNKS])
	quit()
```

```bash
godot --headless -s res://tests/tmp_b4_probe.gd 2>&1 | tail -20
rm tests/tmp_b4_probe.gd
```

**Read the result like this.** `B` is the decisive line. If it reports
`+0`, Defect 1 is confirmed as an indefinite stall and STEP 1 is required. If
it reports a non-zero increment, paste the number and say so — STEP 1 still
applies (it removes the discarded work) but the stall is partial rather than
total.

### 0.3 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -6 || echo "probe missing"
godot --headless -s res://tests/perf_walk.gd      2>&1 | tail -8 || echo "probe missing"
```

Write down `PASS=` and the full `avg / p95 / p99 / worst / frames over 16.7 ms`
line. `perf_walk` is the gate for this fix.

---

## STEP 1 — IMPLEMENT: an edit can no longer starve the rebuild

**File:** `scripts/world/world_renderer.gd`.

The rule: an edit must always be honoured, but it must never discard work
indefinitely. Coalesce the flag instead of restarting on it, and let a rebuild
that is already past `SEED` run to completion before re-seeding.

### 1.1 — A field to remember a deferred edit

Add beside `_light_frames_since_start` (line 190):

```gdscript
# An edit that arrived mid-rebuild and could not be folded into the in-flight
# work. The rebuild runs to completion and this restarts it on the next frame,
# so a stream of edits can delay the presented map by at most one extra rebuild
# instead of starving it forever (bug B4, defect 1).
var _light_redo: bool = false
```

### 1.2 — `_update_light()` — the driver

Replace the whole body of `_update_light()` (lines 1007-1036) with:

```gdscript
func _update_light() -> void:
	_light_frames_since_start += 1
	var rect: Rect2i = _light_rect()

	# First frame of a session: lit immediately rather than black for a few frames.
	if not _light_valid:
		_light_begin(rect)
		rebuild_light_sync(rect)
		return

	if _light_phase != LightPhase.IDLE:
		if _light_dirty:
			_light_dirty = false
			# An edit landed mid-flight. Before SEED has run, the in-flight work
			# is only the solid mask, so restarting is nearly free and keeps the
			# result fresh. At or past SEED, restarting throws away up to five
			# frames of sweeping — and a steady stream of edits then never lets
			# the machine reach _light_finish() at all (bug B4). So the edit is
			# remembered and applied as the NEXT rebuild instead.
			if _light_phase <= LightPhase.SEED:
				_light_begin(rect)
			else:
				_light_redo = true
		_light_advance()
		return

	if _light_dirty or _light_redo:
		# Edit: start immediately, no interval.
		_light_dirty = false
		_light_redo = false
		_light_begin(rect)
		_light_advance()
		return

	if rect != _light_region and _light_frames_since_start >= LIGHT_MIN_INTERVAL:
		_light_begin(rect)
		_light_advance()
```

Note what did **not** change: `_light_begin()` is still the only way a rebuild
starts, `_light_advance()` still runs exactly one strip per frame, and
`_light_finish()` is still the only swap/upload point. The invariant in Task
44c §1.6 holds.

### 1.3 — Stop the double dirty on a single dig

`notify_tile_edited()` is the exact path and `_poll_edits()` is the net for
edits made without it. Today both fire for the same dig, on consecutive frames.
Make the exact path tell the poll it has already been accounted for.

In `notify_tile_edited()` (line 900), replace the body with:

```gdscript
func notify_tile_edited(cell: Vector3i) -> void:
	if cell.y != 0:
		return
	_invalidate_around(cell.x, cell.z)
	_light_dirty = true
	# This edit is already accounted for, so _poll_edits() must not raise
	# _light_dirty a second time for it on the next frame (bug B4, defect 1).
	# world.edits only ever grows, so advancing the watermark past this one key
	# is safe; an edit that overwrote an existing key leaves the size unchanged
	# and the clamp below handles it.
	_edits_seen = mini(world.edits.size(), _edits_seen + 1)
```

and in `_poll_edits()` (line 912), guard the flag so only genuinely unseen edits
raise it. Replace the tail of the function (lines 923-930) with:

```gdscript
	var keys: Array = world.edits.keys()
	var i: int = mini(_edits_seen, keys.size())
	var found: int = 0
	while i < n:
		var key: Vector3i = keys[i]
		_invalidate_around(key.x, key.z)
		i += 1
		found += 1
	_edits_seen = n
	# Only an edit this poll actually discovered dirties the light map;
	# notify_tile_edited() already did it for the ones it handled.
	if found > 0:
		_light_dirty = true
```

The `n < _edits_seen` wholesale-clear branch above it (lines 919-922) stays
exactly as it is — a save load must still invalidate everything, and the `found`
count will be non-zero on that path anyway.

### 1.4 — The region-move clock belongs to region moves

`LIGHT_MIN_INTERVAL` exists to stop the camera restarting a rebuild every frame.
An edit-triggered rebuild should not reset it. Split the counter.

Add beside `_light_redo`:

```gdscript
# Frames since the last rebuild started BY A REGION MOVE. Separate from
# _light_frames_since_start, which every _light_begin() resets: an edit must not
# push the camera-follow rebuild back by LIGHT_MIN_INTERVAL frames on top of its
# own cost (bug B4, defect 2).
var _light_frames_since_move: int = 0
```

Increment it next to the existing counter at the top of `_update_light()`:

```gdscript
	_light_frames_since_start += 1
	_light_frames_since_move += 1
```

Change the region-move gate in 1.2's final clause to read the new counter and
reset it:

```gdscript
	if rect != _light_region and _light_frames_since_move >= LIGHT_MIN_INTERVAL:
		_light_frames_since_move = 0
		_light_begin(rect)
		_light_advance()
```

Leave `_light_frames_since_start` and its reset inside `_light_begin()` alone —
the debug overlay and the probe read it.

---

## STEP 2 — IMPLEMENT: a margin that actually covers the lag

**File:** `scripts/world/world_renderer.gd`, line 44-46.

The region must extend past the viewport by at least the tiles the camera can
travel during one worst-case lag window, so the clamped sampler never serves an
edge texel for a tile that is on screen.

Worst-case lag is `LIGHT_CHUNKS + LIGHT_MIN_INTERVAL` = 12 frames = 0.2 s at
60 fps. Derive the margin from those constants rather than writing a number:

```gdscript
# Tiles of light map kept outside the screen, so a torch just off camera lights
# the visible edge instead of popping in the moment it is stepped on — and, more
# importantly, so a tile scrolling into view is never outside the PRESENTED
# region. light_origin / light_size only move at _light_finish(), and the
# shader's sampler is repeat_disable (clamp to edge), so a tile past the stale
# region's edge inherits that edge texel's value until the next swap. The
# presented map can lag the camera by LIGHT_CHUNKS + LIGHT_MIN_INTERVAL frames
# (task 44c §1.6), and the player's top speed is about 10 tiles/second, so the
# margin has to cover that much travel plus a tile of slack.
const LIGHT_LAG_FRAMES := LIGHT_CHUNKS + LIGHT_MIN_INTERVAL
const LIGHT_TILES_PER_SEC := 10.0
const LIGHT_MARGIN := int(ceil(LIGHT_TILES_PER_SEC * float(LIGHT_LAG_FRAMES) / 60.0)) + 2
```

`LIGHT_CHUNKS` and `LIGHT_MIN_INTERVAL` are declared at lines 172-173, below
line 46, and a `const` may not reference one declared later in the file —
**move this block to immediately after `LIGHT_MIN_INTERVAL`'s declaration**
(after line 173) and leave a one-line pointer where `LIGHT_MARGIN` used to be:

```gdscript
# LIGHT_MARGIN is derived from LIGHT_CHUNKS / LIGHT_MIN_INTERVAL and is declared
# with them, under "Amortized light sweep" below.
```

With `LIGHT_CHUNKS = 6` and `LIGHT_MIN_INTERVAL = 6` this evaluates to `4`
(`ceil(10 * 12 / 60) = 2`, `+2`), up from `2`. The light region grows from
roughly `45 × 39` to `49 × 43` tiles — about 2,100 texels, an RGB8 texture of
~6 KB. The sweep cost scales with that area, so expect `light_rebuild_ms` to
rise by roughly 20 %; V3 is where you confirm that stays inside the frame
budget.

If `perf_walk`'s `p99` regresses past its baseline, do **not** shrink
`LIGHT_MARGIN` back. Raise `LIGHT_CHUNKS` to `8` and set
`LIGHT_PHASE_FRAMES = [1, 1, 3, 3]` instead: more frames per rebuild, less work
per frame, and the derived margin grows with it automatically. Say in REPORT
BACK which you did and paste both `perf_walk` lines.

---

## STEP 3 — IMPLEMENT: close the `LIGHT_PHASE_FRAMES[-1]` hole

**File:** `scripts/world/world_renderer.gd`, `_light_advance()` line 1055.

Add an explicit guard as the first statement of the function:

```gdscript
func _light_advance() -> void:
	# IDLE has no entry in LIGHT_PHASE_FRAMES, and GDScript resolves the
	# resulting index -1 from the END of the array instead of erroring — which
	# would silently run two no-op frames and then enter SCAN with _light_work
	# never resized for the current region. Only _light_begin() may start a
	# rebuild.
	if _light_phase == LightPhase.IDLE:
		return
	var t0: int = Time.get_ticks_usec()
```

Then make the guard in `rebuild_light_sync()` (line 1629) honest about why it
exists:

```gdscript
func rebuild_light_sync(region: Rect2i) -> void:
	_light_begin(region)
	# LIGHT_CHUNKS advances is the expected cost; the guard is a belt-and-braces
	# bound so a future phase table cannot hang a headless probe.
	var guard: int = 0
	while _light_phase != LightPhase.IDLE:
		_light_advance()
		guard += 1
		if guard > 4096:
			push_error("[WorldRenderer] light sweep did not reach IDLE in %d advances" % guard)
			_light_finish()
			break
```

The only change is the added `push_error` — a silent 4,096-iteration bail-out is
a bug that hides itself.

---

## CONSTRAINTS

- **Do not change** `SUN_LEVEL`, `AIR_FALLOFF`, `SOLID_FALLOFF`,
  `Constants.tile_shade()` or `depth_darken()`. The grid values are correct;
  this fix changes **when** the map is published, never what it contains.
- **Do not change** `_seed_region()`, `_scan_region()`, `_sweep_forward()`,
  `_sweep_backward()`, `_pull_into()` or `_light_strip()`. Task 44c check A3
  requires the amortized buffer to be bit-identical to the single-shot one; V2
  below re-proves it and any edit to those five functions puts it at risk.
- **`_light_buf` is written in exactly one place: `_light_finish()`.** Keep it
  that way. Do not upload mid-rebuild; do not move `_upload_light()`.
- **Do not change** `player_light_min`, `player_light_radius`, `LIGHT_MIN`,
  `LIGHT_RADIUS` or `data/stats_base.json`. `02_underground_darkness.md` owns
  those; mixing them makes neither fix verifiable.
- **Do not change `TILE_SHADER_CODE`.** Task 44c §1.7 and §5.6 both freeze it,
  and the `repeat_disable` sampler mode is correct — the fix is a margin wide
  enough that clamping never shows.
- **Do not touch** `SkyLayer`, the wall layer, any generation pass, or
  `GEN_VERSION`. This fix changes no generated output; `GEN_VERSION` stays `4`.
- **Do not touch** `main.gd`. `notify_tile_edited()`'s call sites
  (`main.gd:714`, `main.gd:779`) are correct; the fix is inside the renderer.
- **Do not touch** combat, armor, bosses, renown, movement, audio, crafting or
  any UI.
- **Do not retire `LIGHT_MIN_INTERVAL` or `LIGHT_CHUNKS`**, and do not set
  either to `1` to "make it smooth". A one-frame rebuild is the 29 ms stall
  Task 44c was written to remove.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the probe from Step 0.2, re-run

Recreate and run `tests/tmp_b4_probe.gd`, paste, delete. Required:

- `A undisturbed rebuild: 6 advances, light_rebuilds N -> N+1` — unchanged.
- `B dirty every 3 frames, 300 frames: light_rebuilds N -> N+M` with **M ≥ 20**.
  Before the fix this reads `+0`. This is the line that proves the starvation is
  gone.
- `C` reports the new `LIGHT_MARGIN=4`.
- `D` still sums to `LIGHT_CHUNKS`.

### V2 — amortized must still equal single-shot (task 44c check A3)

Add to the same throwaway probe and paste:

```gdscript
	# A3: the amortized buffer must be bit-identical to the single-shot one.
	var a := WorldRenderer.new()
	a.world = world
	a.rebuild_light_sync(rect)
	var ref: PackedFloat32Array = a._light_buf.duplicate()
	var b := WorldRenderer.new()
	b.world = world
	b.rebuild_light_sync(rect)      # make it _light_valid with the same region
	b._light_begin(rect)
	while b.light_in_flight():
		b._light_advance()
	var diff: int = 0
	for i in ref.size():
		if not is_equal_approx(ref[i], b._light_buf[i]):
			diff += 1
	print("A3 amortized vs single-shot: %d of %d floats differ (expect 0)" % [diff, ref.size()])
```

Required: `0 of N floats differ`.

### V3 — frame cost

```bash
godot --headless -s res://tests/perf_walk.gd 2>&1 | tail -8
```

Paste the full `avg / p95 / p99 / worst / frames over 16.7 ms` line, from the
same machine and session as Step 0.3's. Required: `PERF PASS`, and `p99` at or
below baseline. STEP 2 grows the swept area ~20 %, so `light_rebuild_ms` rises
and `light_frame_ms` should stay roughly flat (the work is still divided over
`LIGHT_CHUNKS` frames). A `p99` that got **worse** means either more than one
strip is running per frame or `LIGHT_CHUNKS` needs the bump described at the end
of STEP 2.

Also add to the throwaway probe and paste:

```gdscript
	print("light_rebuild_ms=%.2f  light_frame_ms=%.2f  region=%s" % [
		r.light_rebuild_ms, r.light_frame_ms, r._light_region])
```

### V4 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -10
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/cave_probe.gd     2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0.3 baselines, `FAIL=0`. If `tests/` is absent on your
machine, say so explicitly and rely on V1-V3 and V5.

### V5 — manual, in game. This is the check that matters.

`02_underground_darkness.md` must be in first, or every one of these looks the
same.

1. **Walk 300 tiles along the surface at normal speed, then sprinting.** The lit
   area moves with you. No band of wrong brightness at the leading screen edge,
   no visible snap.
2. **Stand in a dark cave with one torch and hold the mouse on a dirt block for
   ten seconds, breaking several.** The lit pool keeps updating the whole time.
   Before this fix it freezes while you mine and jumps when you stop — that is
   the single clearest before/after.
3. **Dig straight down 40 tiles without releasing the mouse.** Light follows the
   shaft continuously.
4. **Place and break a torch repeatedly, fast.** Each change shows up within a
   few frames; nothing latches.
5. **Watch the debug overlay** if it surfaces `light_rebuilds` — the counter
   keeps climbing while you mine. Before the fix it stalls.

Paste a short screen recording or three stills of (2).

---

## COMMIT

One commit, after V1-V5 are clean:

```
Fix B4: edits can no longer starve the amortized light sweep

_update_light() called _light_begin() on every _light_dirty, discarding all
in-flight work and resetting the frame counter. A single dug tile raised the
flag twice — once from notify_tile_edited(), once from _poll_edits() seeing
world.edits grow — so a player holding the mouse to mine restarted the machine
faster than its six frames could complete and _light_buf was never swapped.

An edit before SEED still restarts (the work so far is only the solid mask);
at or past SEED it is remembered in _light_redo and applied as the next
rebuild. _poll_edits() only dirties on edits it actually discovered, and
notify_tile_edited() advances the watermark for the one it handled.

LIGHT_MIN_INTERVAL now measures from the last REGION-MOVE rebuild
(_light_frames_since_move), so an edit no longer pushes camera-follow back.

LIGHT_MARGIN was 2 tiles against a designed lag of LIGHT_CHUNKS +
LIGHT_MIN_INTERVAL = 12 frames. light_origin / light_size only move at swap
time and the shader sampler is repeat_disable, so tiles scrolling into view
inherited the stale region's edge texel. The margin is now derived from those
constants and the player's top speed.

_light_advance() returns immediately in IDLE: LIGHT_PHASE_FRAMES[-1] resolved
from the end of the array instead of erroring.

The sweep itself is untouched — the amortized buffer is still bit-identical to
the single-shot one (check A3).

GEN_VERSION unchanged (4).
```

---

## REPORT BACK

1. Step 0.1 output, raw.
2. **Step 0.2's `B` line** — the starvation measurement before the fix.
3. V1's four lines, after.
4. V2's `A3 amortized vs single-shot:` line.
5. V3's two `perf_walk` report lines, before and after, same machine and
   session, plus the `light_rebuild_ms / light_frame_ms / region` print. State
   whether you kept `LIGHT_CHUNKS = 6` or raised it to `8`.
6. V4's probe table, baseline → final; or an explicit statement that `tests/` is
   absent.
7. The V5 (2) recording or stills.
8. `git diff --stat`. Expect exactly one file:
   `scripts/world/world_renderer.gd`. **`main.gd`, `data/stats_base.json`,
   `sky_layer.gd` and anything under `scripts/world/gen/` must not appear.**
9. Anything you could not do, and the exact blocker.
