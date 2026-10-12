# TASK 44c — Amortized light sweep + world walls

> **CORRECTION (post-ship).** This file was written before task 14b landed.
> Three numbers in it are stale and the shipped code is right:
> - The seven `T_*_WALL` ids are **90-96**, not 70-76 — 14b took 70-89 first.
>   See `scripts/core/constants.gd:158-164`.
> - "Next free id is 70" was true when this was written. It is not now.
> - `TileGenerator.TYPES.size()` is **96**, not 76: 29 originals + 2 built
>   blocks + 38 layer blocks (14a) + 20 ores and gems (14b) + 7 walls (44c).
>   Any probe assertion on that number should read 96.
>
> `GEN_VERSION` is also past this file's "2 -> 3": it is 4 in the shipped tree.

Two features in one task. They are combined because they interact: walls change
the sky-seed condition of the light sweep (a walled air tile stops receiving
sun), and the amortized sweep is what makes that extra work cheap enough to run
without blowing the frame budget.

Place this file at `cline_tasks/44c_walls_and_light_amortization.md`.

---

## CONTEXT

**Required reads before any code** (`.clinerules` rule):

1. `.clinerules`
2. `VISION.md`
3. `PROJECT_BRIEF.md`
4. `docs/skills/tile-rendering-lighting.md` — this task is tile rendering + lighting
5. `docs/skills/sandbox-worldgen.md` — this task adds a generation pass
6. `cline_tasks/WORLDGEN_PIPELINE.md` — pass order and the determinism contract

**Files this task touches** (verified paths — do not invent others):

| File | Why |
|---|---|
| `scripts/world/world_renderer.gd` | light state machine, wall meshes, wall draw pass |
| `scripts/world/world_data.gd` | wall reads, `wall_edits` overlay, `wall_changed` |
| `scripts/world/gen/world_grid.gd` | `walls: PackedByteArray`, accessors, hash |
| `scripts/world/gen/world_generator.gd` | register `p41_walls` in `PASS_SCRIPTS` |
| `scripts/world/gen/passes/p41_walls.gd` | **new file** — the wall pass |
| `scripts/world/gen/worldgen_config.gd` | `GEN_VERSION` bump + wall gen numbers |
| `scripts/core/constants.gd` | 7 wall tile ids (70-76), palettes, names, `wall_shade()` |
| `scripts/world/tile_generator.gd` | 7 ids into `TYPES` + `IMAGE_TILES` |
| `assets/tiles/vortex/*_wall_16x16*.png` | **21 new files** — 7 walls x 3 variants |
| `cline_tasks/art_tools/make_wall_tiles.py` | **new file** — the wall art generator |
| `tests/cave_probe.gd` | one assertion value: `TYPES.size()` 69 -> 76 |
| `tests/lighting_probe.gd` | all new probe checks (no new test file) |
| `cline_tasks/tools/run_tests.sh` | threshold bump |

**Architecture facts you must not break** (from `.clinerules`, all verified in
the current tree):

- World gen is a pure function of `(seed, size, WorldGenConfig.GEN_VERSION)`.
  No `randf()` / `randi()`. Each pass uses its own `rng` from
  `GenRng.pass_seed(world_seed, pass_name)`. Pass names are frozen once shipped.
- Generation numbers live in `WorldGenConfig`. Tile ids live in `Constants`.
  Passes carry no literals.
- `WorldGrid.tiles` is a `PackedByteArray`, **column-major**, index
  `(x + half_width) * height + z`, value = `tile id + 1`, `0` = air.
- `WorldData` holds the player's delta in `edits: Dictionary` keyed
  `Vector3i(x, y, z)`. `WorldGrid` is generation-time only.
- **Never renumber a tile id.** Next free id is `70` (`T_SPORE_BLOCK = 69`).
- Rendering: never one node per tile. The world draws as `BLOCK x BLOCK`
  (`BLOCK = 16`) `ArrayMesh` blocks. Never rebuild every block; edits go
  through `tile_changed`.
- Light is a shader uniform / sampled texture in `WorldRenderer`. Never bake
  light into meshes.
- GDScript 4.7: TABS, type everything, `absf()` / `absi()`, no `class_name`
  colliding with a Godot native.

**Naming collision — read this before you grep.** `tests/cave_probe.gd` already
has a function `_measure_walls()`. It means the *bedrock wall at the world
edge* (`min_x - 1` / `max_x + 1`), and has nothing to do with this task. Do not
rename it, do not extend it, do not put wall-layer checks in it.

---

## STEP 0 — INVESTIGATE (no code yet)

Run every command below and **paste the raw output into your reply** before
writing a single line. Do not summarise. Do not skip a command because you
think you know the answer. If a command returns nothing, paste the empty
result and say so.

These are all pattern-anchored, never line-numbered, so they survive drift.

### 0.1 — Does task 44 (light propagation) exist in this tree?

Everything in FEATURE A assumes the sweep from task 44 has landed.

```bash
grep -n "LIGHT_THROTTLE\|SUN_LEVEL\|_light_throttle\|sweep" scripts/world/world_renderer.gd
grep -rn "lighting_probe" cline_tasks/tools/run_tests.sh tests/ || echo "NO lighting_probe"
ls -la tests/lighting_probe.gd || echo "MISSING tests/lighting_probe.gd"
```

**DECISION — gate on this output:**

- If `LIGHT_THROTTLE` **and** a sweep function **and** `tests/lighting_probe.gd`
  all exist → task 44 landed. Proceed with the whole file as written.
- If they are **absent** → this tree predates task 44. **STOP. Do not
  implement FEATURE A against a splat-only light map, and do not invent the
  sweep.** Report back that 44 is missing, paste the output of 0.2, and ask
  whether to (a) run task 44 first, or (b) implement FEATURE B alone against
  the current splat-only lighting, with FEATURE A deferred to 44d. Do not
  choose for the user.

### 0.2 — The current light system, verbatim

```bash
sed -n '/^#	Light map$/,/^var _material/p' scripts/world/world_renderer.gd
sed -n '/^func _light_rect/,/^func _build_block/p' scripts/world/world_renderer.gd
sed -n '/^func _scan_region/,/^func _tile_cached/p' scripts/world/world_renderer.gd
sed -n '/^func _upload_light/,/^func _push_quad/p' scripts/world/world_renderer.gd
grep -n "_light_dirty" scripts/world/world_renderer.gd
grep -n "const LIGHT_\|const TILE_SHADER_CODE" scripts/world/world_renderer.gd
```

### 0.3 — The shader and the draw pass

```bash
sed -n '/^const TILE_SHADER_CODE/,/^"""$/p' scripts/world/world_renderer.gd
sed -n '/^func _draw()/,/^func _draw_background/p' scripts/world/world_renderer.gd
sed -n '/^func _push_tile/,/^func _push_plain/p' scripts/world/world_renderer.gd
grep -n "draw_mesh\|_atlas\b" scripts/world/world_renderer.gd
```

Pay attention to the `draw_mesh(...)` call signature in `_draw()`. It decides
B4 — see the DECISION there.

### 0.3b — The tile art pipeline (walls need 21 new files)

```bash
grep -n "USE_IMAGE_TILES\|CUSTOM_TILE_DIR\|^const TYPES\|^const IMAGE_TILES" scripts/world/tile_generator.gd
sed -n '/^static func _variant_file/,/^static func _image_variant/p' scripts/world/tile_generator.gd
cat tests/tiles_probe.gd
grep -n "TYPES.size()" tests/cave_probe.gd
ls assets/tiles/vortex/ | grep -c .
for b in dirt stone dark_stone crystal_rock fungal_rock ash_stone voidstone; do
  ls assets/tiles/vortex/${b}_16x16.png assets/tiles/vortex/${b}_16x16_v1.png \
     assets/tiles/vortex/${b}_16x16_v2.png 2>&1
done
ls cline_tasks/art_tools/ 2>&1
python3 -c "import PIL, numpy; print('PIL', PIL.__version__, 'numpy', numpy.__version__)"
```

All seven source blocks and their `_v1` / `_v2` variants must exist — the wall
art is derived from them. The last line checks the generator's dependencies;
if Pillow or numpy are missing, `pip install pillow numpy` before STEP 3B.

Note what `tiles_probe` demands of **every** entry in `TileGenerator.TYPES`:
a PNG that loads, 16×16, and a variant 1 whose bytes differ from variant 0.
Adding wall ids without the art fails it immediately.

### 0.4 — The grid, the column fill idiom, and the hash

```bash
sed -n '/^var tiles: PackedByteArray/,/^var layer_lines/p' scripts/world/gen/world_grid.gd
sed -n '/^func idx/,/^func get_meta_bits/p' scripts/world/gen/world_grid.gd
sed -n '/^func layer_at/,/^func layer_depth/p' scripts/world/gen/world_grid.gd
sed -n '/^func compute_hash/,$p' scripts/world/gen/world_grid.gd
sed -n '/^func run(grid: WorldGrid)/,/^func _run(/p' scripts/world/gen/passes/p04_fill_columns.gd
sed -n '/^func _run(/,$p' scripts/world/gen/passes/p04_fill_columns.gd
```

`p04_fill_columns.run()` is the idiom `p41_walls` must copy: build a column
out of `append_array()` runs, then `out.append_array(col)` once per column.
Per-tile `set_tile()` over 52 M cells is the wrong shape and will not meet the
generation-time constraint.

### 0.5 — Pass order, the finalize pass, and GEN_VERSION

```bash
sed -n '/^const PASS_SCRIPTS/,/^]$/p' scripts/world/gen/world_generator.gd
cat scripts/world/gen/passes/p40_finalize.gd
grep -n "GEN_VERSION\|^const HEIGHT\|^const SIZES\|^const BEDROCK_TOP\|^const SEA_LEVEL\|LAYER_DEPTHS\|LINE_BLEND\|STONEBEDS_SPLIT" scripts/world/gen/worldgen_config.gd
```

### 0.6 — World data: edits, signal, top-solid

```bash
sed -n '/^func get_tile/,/^func cave_size_at/p' scripts/world/world_data.gd
sed -n '/^func dig(/,/^func _invalidate_column/p' scripts/world/world_data.gd
sed -n '/^func get_top_solid_z/,/^#	Dig \/ place/p' scripts/world/world_data.gd
grep -n "signal tile_changed\|var edits\|var object_state\|func load_edits" scripts/world/world_data.gd
```

### 0.7 — Save format (walls interact with it)

```bash
grep -n "EDITS_FILE\|HEADER_BYTES\|RECORD_BYTES\|func pack_edits\|func write_edits\|func read_edits\|VXED" scripts/core/save_manager.gd
sed -n '/^static func pack_edits/,/^static func _write_atomic/p' scripts/core/save_manager.gd
```

### 0.8 — The test suite and its thresholds

```bash
cat cline_tasks/tools/run_tests.sh
ls tests/
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -20
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -20
godot --headless -s res://tests/cave_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/perf_walk.gd 2>&1 | tail -6
```

**Write down the baseline `PASS=` number of every probe.** You need
`lighting_probe`'s baseline to compute the threshold bump in Step 9, and you
need all of them to prove in VERIFY that nothing regressed.

### 0.9 — Memory headroom

```bash
grep -n "const SIZES" -A 8 scripts/world/gen/worldgen_config.gd
```

A `walls: PackedByteArray` is one byte per cell, same shape as `tiles`:

| size | width | cells | `walls` cost |
|---|---|---|---|
| test | 2 400 | 9.6 M | 9.6 MB |
| small | 9 000 | 36 M | 36 MB |
| medium | 13 000 | 52 M | 52 MB |
| large | 17 000 | 68 M | 68 MB |
| massive | 24 000 | 96 M | 96 MB |

`tiles` and `meta` already cost that each, so a massive world goes from ~192 MB
to ~288 MB of grid. Report the number you measure. See B1 for the fallback if
this is unacceptable.

---

# FEATURE A — amortize the light sweep across frames

## STEP 1 — Replace the one-frame rebuild with a state machine

**File:** `scripts/world/world_renderer.gd` only.

### 1.1 Constants

Add, in the `Light map` section:

```gdscript
const LIGHT_CHUNKS := 6
const LIGHT_MIN_INTERVAL := 6
```

- `LIGHT_CHUNKS` — the number of frames one full rebuild is spread over.
- `LIGHT_MIN_INTERVAL` — minimum frames between two rebuilds **started by a
  region move**. An edit ignores it (see 1.5).

**Delete `LIGHT_THROTTLE` and every reference to it.** It is retired by this
task: there is nothing left to throttle once the work is amortized, and leaving
it in means a 4-second stale window on top of a 6-frame one. Grep for it after
the edit and confirm zero hits.

### 1.2 DECISION — how the work divides into LIGHT_CHUNKS frames

A full rebuild is four ordered phases: scan → seed → forward sweep → backward
sweep. The two sweeps are **order-dependent**: the backward sweep reads what
the forward sweep wrote. You therefore cannot run "a column-strip and a
row-strip" of *different* sweeps in the same frame without changing the result.

**Recommended:** one frame executes one strip of the **current** phase, and the
phases get a fixed share of the `LIGHT_CHUNKS` frames, declared in one table:

```gdscript
# Frames each phase gets. Must sum to LIGHT_CHUNKS.
const LIGHT_PHASE_FRAMES: Array[int] = [1, 1, 2, 2]   # SCAN, SEED, FORWARD, BACKWARD
```

- `SCAN` — 1 frame, the whole `_scan_region()` (it reads block tile buffers;
  it is the cheap phase).
- `SEED` — 1 frame, sky seed + every emitter splat.
- `FORWARD` — 2 frames, each one column-strip of `ceil(region.size.x / 2)`
  columns, left to right.
- `BACKWARD` — 2 frames, each one row-strip of `ceil(region.size.y / 2)` rows,
  top to bottom.

Total = 6 frames = `LIGHT_CHUNKS`, ~4.8 ms per frame against a 29 ms rebuild,
inside the 16.7 ms budget with room for the rest of the frame.

**Alternative, if the measured split is lopsided** (e.g. `SEED` alone is 15 ms):
change only the numbers in `LIGHT_PHASE_FRAMES` and raise `LIGHT_CHUNKS` to
match. The table is the single source of truth; nothing else encodes the split.
A probe check (A4 in Step 8) asserts the table sums to `LIGHT_CHUNKS`, so a
mismatch fails the suite instead of silently truncating a sweep.

Do **not** hard-code the strip count anywhere else. Derive it from
`LIGHT_PHASE_FRAMES[phase]`.

### 1.3 New fields

Add to the `Light map` section. Keep the existing `_light_buf`,
`_light_region`, `_light_valid`, `_light_px`, `_light_tex`, `_light_dirty`,
`_region_size`, `_sources`, `light_rebuild_ms`, `light_sources` — they stay,
with the meanings noted.

```gdscript
enum LightPhase { IDLE, SCAN, SEED, FORWARD, BACKWARD }

var _light_phase: int = LightPhase.IDLE
# Strips of the current phase already done.
var _light_step: int = 0
# The in-flight rebuild builds here; _light_buf keeps the last COMPLETE map.
var _light_work: PackedFloat32Array = PackedFloat32Array()
# The rect the in-flight rebuild is for. _light_region stays the rect the
# PRESENTED map is for until the swap.
var _light_work_region: Rect2i = Rect2i()
# Frames since the last rebuild STARTED, for LIGHT_MIN_INTERVAL.
var _light_frames_since_start: int = 0
# Accumulated across the frames of the in-flight rebuild.
var _light_work_usec: int = 0
# Stats for the debug overlay and the probe.
var light_frame_ms: float = 0.0
var light_rebuilds: int = 0
```

**Double buffering is not optional.** `light_at()` and `_upload_light()` read
`_light_buf`; the state machine writes `_light_work`. Without the split, a
half-swept buffer reaches the GPU and the world strobes while walking.

### 1.4 New functions

Exact signatures:

```gdscript
func _light_begin(region: Rect2i) -> void
func _light_advance() -> void
func _light_finish() -> void
func _light_strip(total: int, frames: int, step: int) -> Vector2i
func _seed_region() -> void
func _sweep_forward(x0: int, x1: int) -> void
func _sweep_backward(z0: int, z1: int) -> void
func rebuild_light_sync(region: Rect2i) -> void
func light_in_flight() -> bool
```

- `_light_begin(region)` — resizes `_light_work` to `region.size.x *
  region.size.y * 3` **only when the size changed**, fills it with `0.0`, sets
  `_light_work_region = region`, `_light_phase = LightPhase.SCAN`,
  `_light_step = 0`, `_light_frames_since_start = 0`, `_light_work_usec = 0`.
  It must not touch `_light_buf`, `_light_region`, `_light_tex` or any
  shader uniform.
- `_light_advance()` — executes exactly one strip of `_light_phase`, adds the
  elapsed µs to `_light_work_usec`, sets `light_frame_ms`, increments
  `_light_step`; when `_light_step == LIGHT_PHASE_FRAMES[_light_phase]` it
  moves to the next phase and resets `_light_step` to 0. After the last
  `BACKWARD` strip it calls `_light_finish()`.
- `_light_finish()` — **the only place the swap and the upload happen.** Swaps
  `_light_work` into `_light_buf`, sets `_light_region = _light_work_region`,
  `_light_valid = true`, `light_rebuild_ms = _light_work_usec / 1000.0`,
  `light_rebuilds += 1`, `_light_phase = LightPhase.IDLE`, then calls the
  existing `_upload_light()`.
- `_light_strip(total, frames, step)` — returns `Vector2i(lo, hi)`, the
  half-open index range this strip covers, with the last strip absorbing the
  remainder so no row or column is ever skipped or done twice. One helper, used
  by both sweeps.
- `rebuild_light_sync(region)` — runs all four phases back to back into
  `_light_work` and finishes. **Test-only and edge-case-only path.** It is what
  the probe compares the amortized result against (check A3), and it is what
  `_update_light()` calls when `_light_valid` is false, so the very first frame
  of a session is lit rather than black for 6 frames. Keep the old
  `rebuild_light(region)` name as a thin wrapper calling this, so nothing
  outside the file breaks (`scripts/main.gd` calls `request_redraw()` only, but
  do not assume that is the whole story — grep).

### 1.5 `_update_light()` — the driver

Rewrite it to exactly this logic (pseudocode, not code to paste):

```
_light_frames_since_start += 1
rect = _light_rect()

if not _light_valid:
    _light_begin(rect); rebuild_light_sync(rect); return     # first frame only

if _light_phase != IDLE:
    if _light_dirty:                                          # edit landed mid-flight
        _light_dirty = false
        _light_begin(rect)                                    # restart from SCAN
    _light_advance()
    return

if _light_dirty:                                              # edit: immediate, no interval
    _light_dirty = false
    _light_begin(rect)
    _light_advance()
    return

if rect != _light_region and _light_frames_since_start >= LIGHT_MIN_INTERVAL:
    _light_begin(rect)                                        # region move: throttled
    _light_advance()
```

**State transition table** — every field that changes, and when:

| transition | trigger | fields written |
|---|---|---|
| IDLE → SCAN | edit (`_light_dirty`), or region move past `LIGHT_MIN_INTERVAL` | `_light_phase`, `_light_step=0`, `_light_work` (resize/fill), `_light_work_region`, `_light_frames_since_start=0`, `_light_work_usec=0`, `_light_dirty=false` |
| SCAN → SEED | `_light_step` reached `LIGHT_PHASE_FRAMES[SCAN]` | `_light_phase`, `_light_step=0`, `_sources` is now filled |
| SEED → FORWARD | ditto | `_light_phase`, `_light_step=0`, `_light_work` seeded |
| FORWARD → BACKWARD | ditto | `_light_phase`, `_light_step=0` |
| BACKWARD → IDLE | last strip done | **`_light_buf` ← `_light_work`**, `_light_region`, `_light_valid=true`, `light_rebuild_ms`, `light_rebuilds`, `_light_phase=IDLE`, then `_upload_light()` |
| any → SCAN | `_light_dirty` while in flight | as IDLE → SCAN; the in-flight work is discarded, `_light_buf` is untouched |

### 1.6 THE INVARIANT

> **The light texture uploads only at the `BACKWARD → IDLE` transition, after
> the second sweep's final strip. `_light_buf`, `_light_region`, `_light_tex`
> and the `light_tex` / `light_origin` / `light_size` shader uniforms are never
> written at any other point in the state machine.**

Consequences you must preserve:

- `light_at(x, z)` always answers from a complete map. It may be one rebuild
  stale; it is never half-swept.
- A region move mid-flight does **not** redirect the in-flight rebuild. The
  in-flight one finishes against `_light_work_region` and presents; the next
  one picks up the newer rect. `_light_region` therefore lags `_light_rect()`
  by up to `LIGHT_CHUNKS + LIGHT_MIN_INTERVAL` frames while walking, which is
  what `LIGHT_MARGIN` already exists to cover. If a torch visibly pops in at
  the screen edge while walking, raise `LIGHT_MARGIN` — do not shorten the
  rebuild.
- An edit restarts from `SCAN`. The player sees the dug tile's light change
  `LIGHT_CHUNKS` frames (~100 ms at 60 fps) later.

  **DECISION:** that latency is accepted for this task. The alternative — splat
  the edited cell's neighbourhood into `_light_buf` immediately and let the
  full sweep catch up — is a real improvement but it writes to the presented
  buffer, which is exactly what the invariant forbids, and it needs its own
  correctness argument. Defer it to a follow-up; do not implement it here.

### 1.7 Keep the shader unchanged

`TILE_SHADER_CODE` does not change in FEATURE A. The amortization is entirely
about *when* the CPU fills the texture.

---

# FEATURE B — the wall layer

A wall is a **backdrop** tile. It sits behind the foreground blocks and:

- does **not** collide — `Constants.is_solid()` is never consulted for walls,
  and `Player` / `PlayerMotion` are not touched by this task;
- does **not** stop torch light — propagation reads the block grid only;
- **does** block sunlight — air with a wall behind it gets no sun seed;
- is drawn at ~60 % of the equivalent block's brightness;
- can be dug independently of blocks (the data model supports it in this task;
  the mining interaction is deferred — see B1.5).

Walls exist only below the surface line, starting `WALL_TOP_GAP` tiles under
it so sunlight can still leak into the topsoil.

## STEP 2 — B1: the data model

### 2.1 DECISION — where wall data lives

**Recommended, and what you will implement:** mirror the existing split exactly.

- `WorldGrid.walls: PackedByteArray` — generation-time wall placement, same
  shape, same index, same `+1` encoding as `tiles`. **`0` = no wall.**
- `WorldData.wall_edits: Dictionary` — the player's wall delta, keyed
  `Vector3i(x, y, z)` exactly like `edits`.

Why: `WorldGrid` is already the generation-time store and `WorldData.edits` is
already the player delta. A wall is a second tile layer with identical access
patterns, so giving it a second sparse overlay *and* a second grid array is the
only arrangement that keeps `get_wall()` the same O(1) two-branch read that
`get_tile()` is. Any scheme where walls live inside the existing `tiles` array
(high bits, parallel ids in the same cell) breaks the `+1` encoding, breaks
`compute_hash()`'s meaning, and breaks the save format's int16 tile ids.

**Alternative, only if Step 0.9 shows the memory is unacceptable:** store a
1-bit "has wall" bitmask (`walls_bits: PackedByteArray`, `width * height / 8` =
6.5 MB medium / 12 MB massive) and derive the *material* on read from
`grid.layer_at(x, z)` plus the same rock line `p04_fill_columns` uses. That is
8× cheaper and legitimate — wall material is a pure function of position in the
recommended design anyway. It costs you the ability to place a one-off wall
material (the `iron_vein_wall` idea in B2) and it makes `get_wall()` a function
call instead of an array index. **Do not take this path unless memory forces
it, and say so in REPORT BACK if you do.**

### 2.2 `scripts/world/gen/world_grid.gd`

Add next to `tiles`:

```gdscript
var walls: PackedByteArray = PackedByteArray()
```

Add, mirroring `get_tile` / `set_tile` exactly (same bounds behaviour, same
`+1` encoding, `0` → `WALL_NONE`):

```gdscript
func get_wall(x: int, z: int) -> int
func set_wall(x: int, z: int, wall: int) -> void
```

`get_wall()` returns `Constants.WALL_NONE` (see B2) when out of bounds.

Add `ctx.update(walls)` to `compute_hash()`, immediately after
`ctx.update(tiles)`.

**This changes every world's hash**, so bump `WorldGenConfig.GEN_VERSION` from
`2` to `3` in the same commit. `tests/save_probe.gd` asserts
`pristine.grid.world_hash == world().grid.world_hash`, which still holds —
both sides regenerate under the new version. `tests/worldgen_probe.gd` check
`S3` asserts same-seed determinism, which also still holds.

### 2.3 `scripts/world/world_data.gd`

Add, mirroring the block API shape:

```gdscript
var _walls: PackedByteArray                  # cached copy of grid.walls, like _tiles
var wall_edits: Dictionary = {}              # Vector3i(x, y, z) -> wall id
signal wall_changed(x: int, y: int, z: int)

func get_wall(x: int, y: int, z: int) -> int
func dig_wall(x: int, y: int, z: int) -> bool
func place_wall(x: int, y: int, z: int, wall_id: int) -> bool
func load_wall_edits(saved: Dictionary) -> void
```

- `_walls = grid.walls` in `_init()`, next to `_tiles = grid.tiles`.
- `get_wall()` is `get_tile()` with `wall_edits` / `_walls`, returning
  `Constants.WALL_NONE` out of bounds in Z, and `WALL_NONE` outside
  `min_x..max_x` (**not** bedrock — the edge wall is a block, not a backdrop).
- `dig_wall()` returns false when there is no wall there; otherwise writes
  `Constants.WALL_NONE` into `wall_edits` and emits `wall_changed`.
- `place_wall()` returns false when a wall is already there; otherwise writes
  and emits.
- `load_wall_edits()` mirrors `load_edits()`: bulk assign, emit nothing.
- **`_invalidate_column()` is for the block grid's `top_z_cache` and must not
  be called from the wall functions.** A wall never changes
  `get_top_solid_z()`, which is the whole point of walls not being solid. Call
  it and you will silently corrupt the surface line.

### 2.4 Do not touch collision

Grep to prove it: `Constants.is_solid()` must have zero new call sites, and no
file under `scripts/entities/` changes in this task.

### 2.5 DECISION — saving wall edits

`scripts/core/save_manager.gd` writes `edits.bin` (`"VXED"` + version + count +
fixed-size records). `wall_edits` has no slot in that format.

**Recommended for this task: do not persist `wall_edits` yet.** This task
places walls at generation time only; `wall_edits` exists so the data model is
complete and so B4/B5 read through one API, but nothing in this task creates a
wall edit (mining walls is deferred). A save round-trip therefore loses nothing,
and `tests/save_probe.gd` holds its baseline untouched.

**Write the follow-up down** at the end of
`cline_tasks/ROADMAP_ADDITIONS.md` as one line: *"44d: wall mining + persist
`wall_edits` to a `walls.bin` sidecar (not `edits.bin` — the int16 tile record
has no spare field)."*

If you find yourself editing `save_manager.gd` in this task, you have gone out
of scope. Stop and report.

## STEP 3 — B2: wall tile ids and wall art

### 3.1 DECISION — a real `WALL_*` namespace with its own art

**Recommended, and what you will implement:** seven new tile ids, `70`–`76`,
each with its own 16×16 art in three variants.

| depth band (`WorldGenConfig.LAYER_*`) | wall | id | art basename | derived from |
|---|---|---|---|---|
| Topsoil | `T_DIRT_WALL` | 70 | `dirt_wall` | `dirt` |
| Stonebeds, above the split | `T_STONE_WALL` | 71 | `stone_wall` | `stone` |
| Stonebeds, below the split | `T_DARK_STONE_WALL` | 72 | `dark_stone_wall` | `dark_stone` |
| Crystal | `T_CRYSTAL_WALL` | 73 | `crystal_wall` | `crystal_rock` |
| Fungal | `T_FUNGAL_WALL` | 74 | `fungal_wall` | `fungal_rock` |
| Ash | `T_ASH_WALL` | 75 | `ash_wall` | `ash_stone` |
| The Mouth | `T_VOID_WALL` | 76 | `void_wall` | `voidstone` |

`70` is the next free id (`T_SPORE_BLOCK = 69`). **Never renumber.**

Plus one sentinel:

```gdscript
# A wall cell holds a T_*_WALL id. WALL_NONE encodes into WorldGrid.walls as
# 0, exactly as T_AIR does in tiles.
const WALL_NONE := T_AIR
```

**Why distinct ids and distinct art, and not the block art dimmed.**

The requirement pulls two ways: a wall must read as the **same material** as
the block in front of it, and as a **different surface**. Processing the block
image — dim it, blur it, desaturate it — satisfies the first and fails the
second, because the output keeps the block's exact silhouette. You get the
block's own cobbles, in the block's own pixels, showing through behind the
block. That reads as a rendering fault, not as a backdrop.

Two further things a multiply cannot fix:

1. **Blocks carry a lit cap.** `TileGenerator.TOP_BAND` gives every block a lit
   top strip, a body and a shaded base. That three-tone read is what makes a
   block look like it faces you. Nothing lights a wall's top edge. A multiply
   scales the lit cap down but keeps it, so dimmed blocks still read as blocks,
   just at night.
2. **Several of these materials glow.** `ash_stone` has magma veins and
   `voidstone` a bright purple glow, both baked into the art and both
   near-saturated. At 0.6× the *wall* still out-glows the *blocks* in front of
   it. A wall is the rock those veins were cut out of; it must emit nothing.

So the art is generated: the wall's **colours are sampled from the block**
(same material) and its **shapes are synthesised** (different surface). See
STEP 3B. The runtime multiply drops to `1.0` accordingly (3.3).

**Alternative, if you must ship without new art:** fall back to storing the
block id and multiplying at draw time (`WALL_SHADE := 0.60`). It is strictly
worse-looking and the three problems above all apply, but it is functional and
touches no asset. Only take it if STEP 3B fails, and say so loudly in
REPORT BACK.

### 3.2 `scripts/core/constants.gd`

- Seven `const T_*_WALL := 70..76` in id order, in their own commented block
  under `T_SPORE_BLOCK`, noting they are backdrop-only and never placed in
  `WorldGrid.tiles`.
- `const WALL_NONE := T_AIR`.
- A `PALETTES` entry per wall id, `top` and `side` **distinct** (the art is
  what draws; the palette is the procedural fallback and the debug exporter's
  colour table, and `p40_finalize` builds its `known[]` table from
  `PALETTES.keys()`).
- A `tile_name()` arm per wall id — `"Dirt Wall"`, `"Stone Wall"`, … The
  hover overlay reads it.
- **Add all seven to `is_solid()`'s false list.** A wall id must never be
  load-bearing. They only ever live in `WorldGrid.walls`, so in correct code
  `is_solid()` is never asked about one — which is exactly why the guard is
  worth a line: a future mis-wire that leaks a wall id into `tiles` then fails
  visibly instead of quietly growing collidable backdrop.
- **Do NOT add them to `WORLD_LAYER_TILES`.** `tests/cave_probe.gd` asserts
  that array is size 38 spanning ids 32–69. Walls are not layer blocks; they
  have no item, no drop and no pickaxe tier.

### 3.3 The render-time shade is now 1.0

```gdscript
# The backdrop read lives in the wall ART (see cline_tasks/art_tools/
# make_wall_tiles.py), which already lands at ~0.63 of its block's luminance —
# inside the 55-65% design band. This is a tuning knob only: raising it above
# 1.0 brightens walls, lowering it darkens them further. Do not set it to 0.60
# and double-darken; measured wall art x 0.60 lands near 0.38 and reads black.
const WALL_SHADE := 1.0

static func wall_shade(z: int) -> Color
```

`wall_shade(z)` returns `tile_shade(z)` with all three channels multiplied by
`WALL_SHADE`. Put it directly under `tile_shade()`. Keep the function even
though the constant is `1.0`: it is the one place to tune wall brightness, and
`_push_wall()` calls it unconditionally.

### 3.4 `scripts/world/tile_generator.gd`

**This file DOES change** (it did not under the rejected shortcut):

- Append the seven ids to `TYPES`, in id order, in their own commented block:
  *"Background walls (task 44c): ids 70-76. Never placed in WorldGrid.tiles;
  they live only in WorldGrid.walls and draw in the wall mesh pass."*
- Add seven `IMAGE_TILES` entries mapping each id to `"<basename>_16x16.png"`.
  `_variant_file()` finds `_v1` / `_v2` next to it automatically.

Nothing else in the file changes. The atlas grows on its own:
`WorldRenderer.TILE_COUNT` is a `static var` derived from
`TileGenerator.TYPES.size()`, and `_build_atlas()` sizes itself from it. You
get 16 merge masks × 3 variants per wall for free.

### 3.5 The two assertions that move

Both are value changes, **not** count changes — each probe's `PASS=` total is
unchanged, so the baselines in VERIFY still hold.

- `tests/cave_probe.gd`: `TYPES.size() == 69` → **`== 76`**, and its message
  string `"69 tile types generated"` → `"76 tile types generated"`.
- Nothing in `tests/tiles_probe.gd` changes, but it now covers 76 tiles and
  will fail unless STEP 3B's files are on disk and imported. It asserts
  `image_tile_count() == TYPES.size()`, every image is 16×16, and
  **variant 1 differs from variant 0** for every type.

`data/blocks_catalog.json` does **not** need wall entries. `tiles_probe` walks
the catalog to check its listed blocks have their variant files; it does not
require every `TYPES` entry to be catalogued.

## STEP 3B — the wall art

### 3B.1 The generator

`.clinerules`: *"New item art comes from `cline_tasks/art_tools/`, never
hand-edited."* The wall art follows that rule — it is generated from the block
art by a committed script, so it is reproducible, reviewable as a diff of
parameters, and regenerates if the source blocks are ever redrawn.

Add `cline_tasks/art_tools/make_wall_tiles.py` (supplied with this task).

```bash
python3 cline_tasks/art_tools/make_wall_tiles.py \
    --src assets/tiles/vortex \
    --out assets/tiles/vortex \
    --preview /tmp/wall_preview.png
```

It reads `<base>_16x16{,_v1,_v2}.png` for the seven source blocks and writes
21 files — 7 walls × 3 variants — into the same directory, matching the
existing naming convention exactly. It is deterministic: no RNG, same inputs
give identical bytes. It exits non-zero if a source is missing, if a source is
not 16×16, or if any wall's variant 1 came out identical to variant 0 (the
condition `tiles_probe` checks).

### 3B.2 How it works — two halves, pulling opposite ways

**Same material — the palette is sampled, never invented.**
The script reads the block's art, drops its vein pixels (`SAT_CUT`, anything
above 0.26 saturation is a magma seam or a glow, not rock), and samples four
tones at luminance percentiles of what is left. A fungal wall is built from
greens that are actually in `fungal_rock`; a crystal wall from
`crystal_rock`'s blues. Redraw a block and regenerate, and its wall follows.

The ramp is then **re-spaced**: four evenly separated luminances between its
own darkest and lightest, each tone keeping its sampled hue, floored at
`CONTRAST_MIN = 0.62` spread. This is not cosmetic. `dirt`'s rock pixels are so
close to one brown that all four percentiles land on the *same* luminance — a
sampled ramp with zero spread, and a wall that comes out a flat rectangle.
Re-spacing fixes the degenerate case; scaling the sampled values cannot,
because there is nothing to scale when every tone is the same point.
A trace of the material's vein hue (`VEIN_KEEP = 0.14`) tints the brightest
tone only, so ash keeps a hint of ember and void a hint of violet without
either one glowing.

**Different surface — the shapes are synthesised.**
Three octaves of tileable value noise (`OCTAVES`, cells 8 / 4 / 2 px, weighted
0.20 / 0.42 / 0.38) quantised onto the four tones. The weighting is
deliberately biased to the fine octaves: foreground blocks are chunky 4–6 px
cobbles with 1 px outlines, so a 2–4 px grain with no outlines reads as a
different surface at a glance while staying the same rock. `TOP_LIGHT = 0.07`
lifts one pixel where a tone sits on a darker one — the only nod to the
blocks' top-lit language, and at any real strength it starts rebuilding the
lit cap that 3.1 exists to avoid.

Tiling is seamless: the noise lattice indexes `% n`, so the field wraps at the
tile border. Walls cover whole screens; a pattern that did not wrap would show
a hard grid.

**Finish.** Desaturate `0.18`, tint toward cold slate `0.10` (aerial
perspective: distance costs chroma and goes cool), then normalise so mean
luminance is exactly `TARGET_RATIO = 0.60` of the source block's. Normalising
beats a hand-set multiply — every wall lands in the design band by
construction, and no material drifts when its block art is redrawn.

**Tuning.** Every number is a module constant. Most likely adjustments: a wall
that competes with its blocks wants `TARGET_RATIO` down; a wall that looks
flat or shows a visible 16 px seam between variants wants `CONTRAST_MIN` up —
with no texture to read, the eye picks up the difference in average tone
instead, which is what makes a seam visible. Never hand-edit a PNG.

### 3B.3 Verify the output before wiring it up

The script prints the table itself. On the supplied art every wall lands at
**0.60** of its source block's luminance — exactly `TARGET_RATIO`, by
construction, for all seven. Any row that is not 0.60 means you changed a
constant; paste the table in REPORT BACK either way.

All 21 outputs are fully opaque. That matters: `_fit_to_cell()` →
`_crop_and_scale()` calls `get_used_rect()`, and a fully-opaque 16×16 is
returned untouched, so no crop-and-rescale softening happens on the way into
the atlas.

### 3B.4 Import

Godot writes the `.import` sidecars; do not hand-write them.

```bash
godot --headless --import
```

Then commit the 21 PNGs **and** their 21 generated `.import` files, the same as
every other tile in `assets/tiles/vortex/`. Confirm with
`git status --porcelain assets/tiles/vortex | wc -l` → **42**.

### 3B.5 Look at it

Before moving on, boot and look. `tiles_probe` proves the files load; it
cannot tell you they look right.

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 400
```

Then run the game, dig a pocket into a hillside and confirm three things by
eye: the wall is obviously the same material as the rock around it; it is
obviously behind the blocks; and a field of it does not show a visible 16 px
grid. If any of the three fails, adjust a constant in 3B.2 and regenerate —
do not compensate in `WALL_SHADE`.

## STEP 4 — B3: the generation pass

**New file:** `scripts/world/gen/passes/p41_walls.gd`.

### 4.1 Registration and order

Append to `WorldGenerator.PASS_SCRIPTS`, **after** `p40_finalize.gd`:

```gdscript
	# Phase 11 — walls (task 44c). After finalize: it reads grid.top_solid.
	preload("res://scripts/world/gen/passes/p41_walls.gd"),
```

`p40_finalize.gd`'s header comment says *"Always the last pass."* **Update that
comment** — it is now the last *validation* pass, and `p41_walls` runs after it
because it consumes `grid.top_solid`, which finalize produces. The world hash is
still computed by `WorldGenerator` after every pass, so `walls` lands in it.

```gdscript
func _init() -> void:
	super("walls", 11)
```

`"walls"` is the frozen pass name. `tests/worldgen_probe.gd` gates checks on
`WorldGenerator.pass_names()`, so this name is load-bearing — do not change it
after this commit.

### 4.2 Numbers — all in `WorldGenConfig`, none in the pass

```gdscript
# --- Walls (task 44c) ---
# Tiles below the surface line where no wall is placed, so sunlight still
# leaks into the topsoil and a fresh hole in the ground is not instantly dark.
const WALL_TOP_GAP := 2
# An air cell gets a wall only if rock is this close on BOTH sides: a narrow
# carved tunnel reads as "rock was removed here", a wide cavern reads as open
# blackness. Terraria's own tell for natural cave vs. dug tunnel.
const WALL_ENCLOSE_RADIUS := 4
# Nothing below this gets a wall; bedrock is never dug.
const WALL_FLOOR_Z := BEDROCK_TOP + 1
```

### 4.3 THE PLACEMENT RULE — read this before writing the loop

**A wall is placed behind solid blocks as well as behind air.** Not only behind
air.

This is the single most important decision in FEATURE B, and the obvious
reading ("never place a wall where a block already sits") is wrong. If a solid
cell has no wall behind it, then the moment the player digs that block the cell
becomes air with no wall — and B5 makes it a sun-seeding cell. Digging a tunnel
into a hillside would punch visible daylight through solid rock. Every dug cell
must reveal the wall that was always behind it.

So the rule is:

> For every cell at `z` in `[WALL_FLOOR_Z, surface[cx] - WALL_TOP_GAP)`:
> place the depth band's `T_*_WALL` id from STEP 3.1's table, **whatever the
> block grid holds there**
> — *except* air cells that are not enclosed, which get `WALL_NONE`.
>
> For every cell at or above `surface[cx] - WALL_TOP_GAP`: `WALL_NONE`, always.

"Enclosed" = `_enclosed(grid, x, z)`: a solid tile within `WALL_ENCLOSE_RADIUS`
columns to the **left** at the same `z`, **and** a solid tile within
`WALL_ENCLOSE_RADIUS` columns to the **right** at the same `z`.

**DECISION:** horizontal-only enclosure. The design note also offers "or
below". A floor-only test makes every cavern floor grow a wall strip, which
reads as a dirty smear along the bottom of an otherwise open cave. Use the
two-sided horizontal test; if large caverns still show too much wall after you
look at a screenshot, lower `WALL_ENCLOSE_RADIUS`, do not add axes.

Use the **procedural surface line** `grid.surface[cx]`, not `grid.top_solid[cx]`.
`top_solid` is the highest non-air tile, which a ravine or a cave entrance drags
far below the real surface; keying off it would leave the whole ravine wall-free
down to its floor. Keying off `surface` and letting the enclosure test decide
gives the right answer for both: a ravine's open middle fails the test and stays
black, while its narrow lower reaches pass it and show rock.

### 4.4 The algorithm — and why it has to be this shape

Naive is 52 M GDScript loop iterations and will add seconds to generation. Two
mechanisms keep it cheap, both already proven in this codebase:

**Phase 1 — build each column from runs (copy `p04_fill_columns`).**
Cache one `PackedByteArray` of `HEIGHT` copies per wall material (`_runs`
dictionary, exactly as `p04` does), then build each column with `append_array()`
slices at the layer boundaries, and `out.append_array(col)` once per column.
The boundaries are the same ones `p04` reads — `grid.rock_line[cx]`,
`grid.layer_lines[1..4][cx]`, `SEA_LEVEL - STONEBEDS_SPLIT_DEPTH` — so the wall
material always matches the block layer at that row, which is the stated
requirement. Append `0` from `surface[cx] - WALL_TOP_GAP` to `height`. All of
this runs C++-side.

**Do not dither the wall layer boundaries.** `p04` dithers block boundaries over
`LINE_BLEND` tiles. The wall is at 60 % brightness behind the blocks; a dithered
boundary there is invisible and costs a per-tile loop over every blend band.
Use the hard line (`l1`, `l2`, `l3`, `l4` with no `± hb`). Say so in a comment.

**Phase 2 — clear open air, found with `PackedByteArray.find()`.**
Do **not** scan every cell. Per column, walk the air cells only:

```
cursor = col_base + WALL_FLOOR_Z
limit  = col_base + surface[cx] - WALL_TOP_GAP
loop:
    i = grid.tiles.find(0, cursor)      # next air byte, found C++-side
    if i < 0 or i >= limit: next column
    z = i - col_base
    if not _enclosed(grid, x, z): walls[i] = 0
    cursor = i + 1
```

`find()` skips every solid run at memcpy speed, so the GDScript loop body runs
only once per air cell below the surface — a few percent of the world, all of
it carved cave. `_enclosed()` reads at most `2 * WALL_ENCLOSE_RADIUS` = 8
neighbours and short-circuits on the first solid on each side.

Budget: **`p41_walls` must come in under 400 ms on a medium world.** Print
nothing from the pass; `WorldGenerator` already times and reports every pass via
`grid.pass_times_ms`. Paste the per-pass table from Step 0.8's re-run in
REPORT BACK and show the new row.

### 4.5 Determinism

`p41_walls` is a pure function of `grid.surface`, `grid.rock_line`,
`grid.layer_lines` and `grid.tiles`. It uses **no randomness at all** — no
`rng`, no `GenRng.hash3()`. It still calls `super("walls", 11)` so
`prepare()` seeds `rng` for free; just never read it. Write one comment saying
the pass is deterministic by construction, so a later reader does not "fix" the
missing rng usage.

## STEP 5 — B4: rendering

**File:** `scripts/world/world_renderer.gd`.

### 5.1 DECISION — no `wall_tex` shader uniform is needed

Step 0.3 shows `_draw()` calling `draw_mesh(mesh, _atlas)`: in a `canvas_item`
shader the texture is a **per-draw argument**, bound to `TEXTURE` for that call.
A second mesh can therefore be drawn with a different texture through the same
`ShaderMaterial`, with no new uniform and no second shader.

**Recommended, and what you will implement:** draw wall meshes with the
**existing `_atlas`**. STEP 3.4 puts the seven wall ids into
`TileGenerator.TYPES`, so `_build_atlas()` already laid down their 16 masks ×
3 variants alongside every block. One atlas, one shader, two meshes. Changes to
`TILE_SHADER_CODE`: **none**. No second `ImageTexture`, no `wall_tex` uniform,
no second atlas build cost.

Sanity-check this in Step 0.3's output: `_build_atlas()` sizes itself from
`TILE_COUNT + EXTRA_TILES.size()`, and `TILE_COUNT` is a `static var` reading
`TileGenerator.TYPES.size()`. Seven more types means the atlas grows by
7 × 16 × 3 = 336 cells on its own. Report the new atlas MB from the
`[Vortex] autotile atlas:` boot line, before and after.

### 5.2 Wall meshes

Add, mirroring the block mesh fields exactly:

```gdscript
# Vector2i(block_x, block_z) -> wall ArrayMesh, or null for a block with no
# walls. Same BLOCK x BLOCK tiling and the same keys as _blocks.
var _wall_blocks: Dictionary = {}
# How much of WorldData.wall_edits has been turned into invalidations.
var _wall_edits_seen: int = 0
```

New functions:

```gdscript
func _build_wall_block(key: Vector2i) -> ArrayMesh
func _push_wall(x: int, z: int, verts: PackedVector2Array, uvs: PackedVector2Array,
		colors: PackedColorArray, indices: PackedInt32Array) -> void
func _wall_mask_for(x: int, z: int, wall: int) -> int
func _poll_wall_edits() -> void
```

- `_build_wall_block(key)` is `_build_block(key)`'s shape: same `BLOCK` loop,
  same `_push_quad()`, returns `null` when `indices.is_empty()`.
- `_push_wall()` is `_push_plain()`'s shape with three differences: the id comes
  from `world.get_wall(x, 0, z)`; the colour is `Constants.wall_shade(z)`
  instead of `Constants.tile_shade(z)`; and it returns early on
  `Constants.WALL_NONE`. The id it gets is already a `T_*_WALL` id with its own
  atlas cells, so the UV lookup is the ordinary `_cell_uv` path — no remapping,
  no special case.
- `_wall_mask_for()` computes the 4-bit merge mask against the **wall** grid —
  `TileGenerator.connects(wall, world.get_wall(x, z ± 1 …))`. A wall must merge
  with its neighbouring walls, never with the blocks in front of it.
- **Do not run the smooth-block path (`_push_smooth`, `SMOOTH_BLOCKS`) on
  walls.** It exists to round the silhouette of foreground terrain; at 60 %
  brightness behind blocks it buys nothing and doubles the mesh cost. Plain
  quads only. Comment it.

### 5.3 DECISION — no wall tile buffer

`_tile_blocks` exists to batch block-tile reads. **Do not add a `_wall_tile_blocks`
parallel buffer.** Since task 14a the world is a flat `PackedByteArray`, so
`world.get_wall()` is one dictionary `has()` plus one array index — the same cost
as the buffer lookup it would replace, at zero extra memory and zero extra warm
time. Read `world.get_wall()` directly in `_push_wall()` and `_wall_mask_for()`.

**Alternative, if a profile shows wall mesh builds are hot:** add the buffer
later, mirroring `_tile_blocks` and its one-tile `RING`. Measure first; report
the number.

### 5.4 Invalidation

- `_invalidate_around(x, z)` already drops the 3×3 block neighbourhood from
  `_blocks` / `_tile_blocks` / `_warming` / `_warming_buf`. Add
  `_wall_blocks.erase(key)` to the same loop. One wall mesh and one block mesh
  are dropped together; that is correct and costs nothing extra.
- `_poll_wall_edits()` mirrors `_poll_edits()`: compares
  `world.wall_edits.size()` to `_wall_edits_seen`, clears `_wall_blocks` wholesale
  when the overlay shrank, calls `_invalidate_around()` per new key, and sets
  `_light_dirty = true` (a wall edit changes the sun seed — B5).
- Call `_poll_wall_edits()` from `_process()`, immediately after `_poll_edits()`.
- `redraw_all()` must also clear `_wall_blocks`.

### 5.5 The draw pass

In `_draw()`, over the **same** `screen` block range, draw walls **first**:

```
for bz, bx in screen:
    wall = _wall_blocks.get(Vector2i(bx, bz))
    if wall != null: draw_mesh(wall, _atlas)
for bz, bx in screen:
    mesh = _blocks.get(Vector2i(bx, bz))
    if mesh != null: draw_mesh(mesh, _atlas)
```

Two separate loops, not one loop drawing both per block. Within a single
`_draw()` the painter's order is call order, so interleaving would let block
`(0,0)` be overpainted by wall `(1,0)`. **Do not use `z_index`** — these are
draw calls inside one `CanvasItem`, not child nodes.

Build wall meshes in the same place and under the same budget as block meshes:
`_stream_blocks()` already walks the visible + `PREBUILD_MARGIN` range against
`PREBUILD_BUDGET_MS`. Add the wall build to that loop so a wall mesh is never
built outside the budget. Streaming must stay time-bounded; if the budget runs
out, a block is drawn with no wall behind it for a frame or two, which is the
correct degradation.

### 5.6 Lighting applies to walls unchanged

Wall meshes carry `Constants.wall_shade(z)` as vertex colour and are drawn with
the same `ShaderMaterial`, so the player falloff, the `light_tex` sample, the
dynamic lights and the view-band discard all apply to them exactly as to blocks.
Nothing to add. Confirm by reading `TILE_SHADER_CODE` — it reads `COLOR` and
`world_pos` only, both of which a wall mesh provides.

### 5.7 The headless CPU path

`_tile_color()` falls back to `_shade_for(x, z)` when `_material == null`
(headless, or a driver that refused the shader). Walls need the same fallback:
`_push_wall()` must use `Constants.wall_shade(z)` when `_material != null`, and
`_shade_for(x, z)` multiplied by `Constants.WALL_SHADE` when it is null. The
probes run headless; get this wrong and every wall check measures the wrong
brightness. With `WALL_SHADE = 1.0` the two paths currently agree, which is
easy to mistake for "it works" — write it as a real multiply anyway so the
constant stays live when someone tunes it.

## STEP 6 — B5: lighting integration

**File:** `scripts/world/world_renderer.gd`, inside `_scan_region()` (or
wherever task 44 put the sun seed — Step 0.2's output tells you).

### 6.1 The one-line change

The sky seed condition becomes:

```
if air and z >= top_solid_z and world.get_wall(x, 0, z) == Constants.WALL_NONE:
    seed with SUN_LEVEL
```

That is the entire lighting change. Write it as one added clause on the
existing condition, not as a restructure.

### 6.2 What must NOT change

- **The solid mask stays `Constants.is_solid(block)` only.** Walls do not
  participate in propagation. A torch behind a wall lights the wall's cell and
  spreads from it exactly as through open air. Any code that tests a wall when
  deciding whether light passes is a bug — grep your own diff for it.
- `_splat()` does not change. Emitters are block ids.
- `TILE_SHADER_CODE` does not change.
- The dynamic light array does not change.

### 6.3 Cost

One extra `get_wall()` per air cell at or above `top_solid_z`, during the `SEED`
phase only. That phase has a whole frame of the `LIGHT_CHUNKS` budget. Watch for
it in `light_rebuild_ms` and report the before/after.

---

## STEP 7 — Debug readout

In whatever surfaces `light_rebuild_ms` to the debug overlay (Step 0 will show
you; `scripts/ui/debug_menu.gd` and `scripts/main.gd` are the candidates), add
`light_frame_ms`, `light_rebuilds` and a wall-mesh count. If nothing currently
reads `light_rebuild_ms`, add nothing and say so — do not build an overlay this
task did not ask for.

---

## STEP 8 — Probes

**Extend `tests/lighting_probe.gd`. Do not create a new test file.** Use that
file's existing assert helper and its existing print/report shape — match what
Step 0.8 showed you, do not introduce a second convention.

Add exactly **12** checks. Keep the ids; they are referenced in REPORT BACK.

### Feature A — the amortized sweep

| id | check |
|---|---|
| A1 | `LIGHT_THROTTLE` no longer exists on `WorldRenderer` (reflect over the script's constant list, or assert `renderer.get("LIGHT_THROTTLE") == null`) |
| A2 | a rebuild started by `_light_dirty` reaches `LightPhase.IDLE` within `LIGHT_CHUNKS` frames, and `light_rebuilds` incremented by exactly 1 |
| A3 | **the amortized buffer equals the single-shot buffer.** Run `rebuild_light_sync(rect)` on one renderer, capture `_light_buf`; drive the state machine over `LIGHT_CHUNKS` frames on an identical renderer with the same rect; assert every float matches. This is the check that catches a mis-ordered strip. |
| A4 | `LIGHT_PHASE_FRAMES` sums to `LIGHT_CHUNKS` |
| A5 | no upload mid-rebuild: sample `_light_region` and the `light_size` shader param every frame of a rebuild; assert they change only on the frame `light_rebuilds` increments |

### Feature B — walls

| id | check |
|---|---|
| B1 | **walls exist below the surface, none above.** Over a column sample, every cell in `[WALL_FLOOR_Z, surface - WALL_TOP_GAP)` that is solid has a non-`WALL_NONE` wall; every cell `>= surface - WALL_TOP_GAP` has `WALL_NONE` |
| B2 | the `WALL_TOP_GAP` strip itself is wall-free in every sampled column |
| B3 | **wall behind a carved cave is the layer's material.** Find air cells with `cave_size_at() != CAVE_NONE` that pass the enclosure test, and assert the wall id equals STEP 3.1's `T_*_WALL` for that cell's `grid.layer_at()` |
| B4 | an unenclosed air cell (nothing solid within `WALL_ENCLOSE_RADIUS` on one side) has `WALL_NONE` |
| B5 | **light does not seed through a wall.** Take a surface-adjacent air cell at `z >= top_solid_z`, assert it is sunlit; `place_wall()` there, rebuild, assert its light dropped to below the sunlit level |
| B6 | walls are not solid: `world.get_top_solid_z(x, 0)` is unchanged after a `place_wall()` in that column, and `dig()` / `place()` on the block at that cell behave identically to before |
| B7 | `dig_wall()` then `get_wall()` returns `WALL_NONE`, emits `wall_changed` once, and leaves `get_tile()` at that cell untouched |

Checks B1–B4 need a generated world; reuse the `"test"` size and a fixed seed
the way `cave_probe.gd` does (`const SEED := …`, `const SIZE := "test"`), so the
probe stays seconds, not minutes.

For A3 and A5 you need a renderer without a full game scene. Follow whatever
`lighting_probe.gd` already does to get one — do **not** boot `main.tscn` for
these; `perf_walk.gd` is the suite's only scene-booting test and it should stay
that way.

---

## STEP 9 — Threshold bump

**File:** `cline_tasks/tools/run_tests.sh`.

From Step 0.8 you have `lighting_probe`'s baseline `PASS=N`. This task adds
exactly 12 checks, so the new threshold is **`N + 12`**. Edit the
`lighting_probe` threshold in `run_tests.sh` to that number and no other.

Paste in REPORT BACK: the baseline `N`, the new value `N + 12`, and the one-line
diff of `run_tests.sh`.

No other threshold moves. If any other probe's `PASS=` count changes, you broke
something — do **not** bump it to make the suite green. Find the regression.

---

## CONSTRAINTS

- GDScript 4.7, **tabs**, type every variable, `absf()` / `absi()` not `abs()`.
- No literals in `p41_walls.gd`. Generation numbers → `WorldGenConfig`. Tile ids
  → `Constants`.
- No `randf()` / `randi()` anywhere in generation.
- `"walls"` is frozen as the pass name from this commit on.
- **Never renumber a tile id.** This task adds none.
- Walls are never solid. `Constants.is_solid()` gains zero call sites. Nothing
  under `scripts/entities/` changes.
- Light is never baked into a mesh. Wall vertex colour is the depth shade times
  `WALL_SHADE`, nothing more.
- `_light_buf` is written in exactly one place: `_light_finish()`.
- `scripts/world/tile_generator.gd` changes in exactly two places: seven ids
  appended to `TYPES`, seven entries added to `IMAGE_TILES` (see 3.4). Nothing
  else in that file moves.
- Wall art is generated by `cline_tasks/art_tools/make_wall_tiles.py`. Never
  hand-edit a tile PNG, and never commit a wall PNG the script did not produce.
- Wall ids never enter `WorldGrid.tiles`, `Constants.WORLD_LAYER_TILES`,
  `ItemRegistry.TILE_ITEMS` or `data/blocks_catalog.json`.
- `scripts/core/save_manager.gd` does not change (see 2.5).
- Do not refactor anything this task did not name. Surgical edits only.
- Do not add a feature that was not asked for. In particular: no wall-mining
  UI, no wall items, no wall recipes, no wall placement tool. The data model
  supports them; this task does not build them.

---

## VERIFY

Run every one of these and paste the tail of each. **Every probe must hold its
baseline from Step 0.8 except `lighting_probe`, which must be `N + 12`.**

```bash
godot --headless --import

godot --headless -s res://tests/lighting_probe.gd      # PASS=N+12  FAIL=0
godot --headless -s res://tests/worldgen_probe.gd      # baseline, FAIL=0
godot --headless -s res://tests/cave_probe.gd          # baseline, FAIL=0 (TYPES.size assertion now 76)
godot --headless -s res://tests/save_probe.gd          # baseline, FAIL=0
godot --headless -s res://tests/gameplay_probe.gd      # baseline, FAIL=0
godot --headless -s res://tests/tiles_probe.gd         # baseline, FAIL=0 (now covers 76 tiles / 228 PNGs)
godot --headless -s res://tests/smooth_probe.gd        # baseline, FAIL=0
godot --headless -s res://tests/ui_probe.gd            # baseline, FAIL=0
godot --headless -s res://tests/boss_probe.gd          # baseline, FAIL=0
godot --headless -s res://tests/character_probe.gd     # baseline, FAIL=0
godot --headless -s res://tests/creation_probe.gd      # baseline, FAIL=0
godot --headless -s res://tests/rig_probe.gd           # baseline, FAIL=0
godot --headless -s res://tests/player_rig_probe.gd    # baseline, FAIL=0
godot --headless -s res://tests/anim_probe.gd          # baseline, FAIL=0
godot --headless -s res://tests/combat_probe_a.gd      # baseline, FAIL=0
godot --headless -s res://tests/combat_probe_b.gd      # baseline, FAIL=0
godot --headless -s res://tests/combat_probe_c.gd      # baseline, FAIL=0
godot --headless -s res://tests/weapons_probe.gd       # baseline, FAIL=0
godot --headless -s res://tests/weapon_fx_probe.gd     # baseline, FAIL=0
godot --headless -s res://tests/renown_probe.gd        # baseline, FAIL=0
godot --headless -s res://tests/renown_combat_probe.gd # baseline, FAIL=0
godot --headless -s res://tests/renown_hud_probe.gd    # baseline, FAIL=0
godot --headless -s res://tests/renown_screen_probe.gd # baseline, FAIL=0

godot --headless -s res://tests/perf_walk.gd           # PERF PASS (p99 < 16.7 ms)
godot --headless --path . res://scenes/main.tscn --quit-after 400   # no SCRIPT ERROR

GODOT=godot bash cline_tasks/tools/run_tests.sh        # ALL GREEN
```

`tiles_probe` and `cave_probe` are the gate for STEP 3B. Both keep their
`PASS=` baseline — STEP 3.5 changes an assertion's *value*, not the count — so
a changed count there means you added or dropped a check and must explain it.

If `run_tests.sh` also runs `armor_probe`, `race_probe` or `boss_shots`, run
those too and hold their baselines. Step 0.8's `cat` tells you the real list —
that list wins over this one.

**`perf_walk` is the gate for FEATURE A.** The whole point of amortizing is that
p99 frame time improves or holds. Paste the full `avg / p95 / p99 / worst /
frames over 16.7 ms` line from before and after, from the same machine in the
same session. A p99 that got *worse* means the state machine is doing more than
one strip per frame, or wall meshes are being built outside
`PREBUILD_BUDGET_MS`.

Also paste the `[WorldGen]` per-pass timing table, showing the new `walls` row
against the budget in 4.4.

---

## COMMIT

One commit, after the whole suite is green:

```
Task 44c: amortized light sweep + world walls
```

---

## REPORT BACK

Paste, in this order:

1. **Step 0 output, raw.** Every command from 0.1 through 0.9, unedited and
   unsummarised. Call out explicitly what 0.1's DECISION resolved to.
2. **Decisions taken.** For each of these, which branch you took and why:
   - B1 data model — full `walls: PackedByteArray`, or the bitmask fallback?
   - B2 ids — the `WALL_*` namespace with generated art, or the no-art
     fallback of 3.1? (If the fallback: why STEP 3B failed.)
   - B4 texture — existing `_atlas`, or a second atlas?
   - 1.2 — the final `LIGHT_PHASE_FRAMES` table and `LIGHT_CHUNKS`.
3. **Probe table.** Every probe, baseline `PASS=` from Step 0.8 → final
   `PASS=`, plus `FAIL=` for each. `lighting_probe` must read `N → N + 12`.
4. **The 12 new checks**, by id (A1–A5, B1–B7), each ok or FAIL.
5. **`run_tests.sh` diff** — the baseline `N`, the new `N + 12`, the one-line
   diff.
6. **`perf_walk` numbers**, before and after, the full report line both times,
   and the `PERF PASS` / `PERF FAIL` verdict.
7. **Generation timing** — the `[WorldGen]` per-pass table with the `walls` row,
   and total `gen_ms` before vs. after, for a `medium` world.
8. **Memory** — the `walls` array size you measured for `medium`.
9. **Wall art.** The generator's stdout (21 filenames); the luminance table
   from 3B.3 re-measured on your output (all seven should read 0.60); the
   `[Vortex] autotile atlas:` boot line before and after, with the MB delta;
   `git status --porcelain assets/tiles/vortex | wc -l` = 42; and a screenshot
   of a dug pocket showing wall behind blocks (3B.5).
10. **`git status` before the commit and after**, plus `git diff --stat`.
    `scripts/core/save_manager.gd` must not appear in it;
    `scripts/world/tile_generator.gd` must appear with a small diff (3.4 only).
11. **Anything you could not do**, and the exact blocker. Do not paper over it
    by relaxing a threshold.

---

## ORDER

1. Step 0 — investigate, paste raw output, resolve the 0.1 DECISION. **Stop
   here if task 44 is missing.**
2. Step 2 — B1 data model: `WorldGrid.walls`, `WorldData` wall API, hash,
   `GEN_VERSION` bump.
3. Step 3B — the wall art **first**: run the generator, `--import`, eyeball
   the preview. Art before ids: adding ids to `TYPES` without the files on
   disk red-lights `tiles_probe` and you will be debugging a missing-asset
   error instead of looking at your walls.
4. Step 3 — B2 ids: the seven `T_*_WALL` constants, palettes, names,
   `is_solid()` guard, `WALL_NONE`, `WALL_SHADE`, `wall_shade()`, the
   `TYPES` / `IMAGE_TILES` entries, and the `cave_probe` 69 -> 76 bump. Run
   `tiles_probe` and `cave_probe`; both green before going on.
5. Step 4 — B3 the `p41_walls` pass and its registration. Run `worldgen_probe`
   and `cave_probe`; both must still be at baseline with walls generating.
6. Step 5 — B4 rendering: wall meshes, invalidation, the two-loop draw pass.
   Boot 400 frames and look at a screenshot before going on.
7. Step 1 — FEATURE A: the light state machine, `LIGHT_THROTTLE` retired.
   Run `perf_walk` here, before the sun-seed change, so a p99 regression is
   attributable.
8. Step 6 — B5: the one-line sun-seed change.
9. Step 7 — debug readout, if there is one to extend.
10. Step 8 — the 12 probe checks in `tests/lighting_probe.gd`.
11. Step 9 — the threshold bump.
12. VERIFY — the full suite, `perf_walk`, 400-frame boot.
13. COMMIT.
14. REPORT BACK.
