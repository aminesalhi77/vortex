# FIX 12 — atlas seams at fractional zoom, and a mostly-empty atlas

Self-contained. You do not need to read any other file in this pack.

If `01_walls_above_surface.md`'s Step 0.2 probe found **no** wall above the
surface and **no** tile above the surface at the reported columns, this file is
where B1's remaining explanation lives: an un-inset atlas UV at fractional zoom
samples the neighbouring cell's art.

---

## CONTEXT

### Defect 1 — terrain UVs have no inset; piece UVs do

The smooth-block path insets its UVs by a fraction of a pixel on every side:

```gdscript
# scripts/world/world_renderer.gd:675-683
func _piece_uv(bid: String, r: Rect2i) -> Rect2:
	var o: Vector2i = _piece_origin[bid]
	var inset := 0.02
	return Rect2(
		(float(o.x + r.position.x) + inset) / float(_atlas_size.x),
		(float(o.y + r.position.y) + inset) / float(_atlas_size.y),
		(float(r.size.x) - 2.0 * inset) / float(_atlas_size.x),
		(float(r.size.y) - 2.0 * inset) / float(_atlas_size.y),
	)
```

The comment on it says why: *"pulled in by a hair so nearest sampling at a
fractional zoom never picks up the neighbouring piece."*

The terrain path does not:

```gdscript
# scripts/world/world_renderer.gd:717-724
func _uv_of(tile: int, mask: int, variant: int) -> Rect2:
	var origin: Vector2i = _cell_origin(tile, mask, variant)
	return Rect2(
		float(origin.x) / float(_atlas_size.x),
		float(origin.y) / float(_atlas_size.y),
		float(TILE_W) / float(_atlas_size.x),
		float(TILE_H) / float(_atlas_size.y),
	)
```

Exact cell boundaries. Every block quad, **and every wall quad** — `_push_wall()`
(line 1182) goes through the same `_cell_uv` table — samples right up to the
edge of its atlas cell.

The project renders with nearest filtering
(`project.godot`: `textures/canvas_textures/default_texture_filter=0`) and the
shader declares `filter_nearest` on the light texture. At a camera zoom that is
not an integer multiple — `world_renderer.gd:979` mentions "~35 tiles at zoom
1.3" — a 16 px cell maps to 20.8 screen pixels, so a quad's outermost sample
lands within half a texel of the boundary and rounds into the **next cell**.
Cells are laid out `idx % ATLAS_COLS` across and `idx / ATLAS_COLS` down with no
gutter (`_cell_origin()`, line 710-714), so the neighbouring cell is a different
merge mask of the same tile, a different jitter variant, or — at every 32nd cell
— a completely different tile type.

The visible result is a one-pixel fringe of the wrong art along tile edges. On a
cell whose atlas neighbour happens to be a strongly coloured material it reads as
a thin coloured line; against a dark background a fringe of
`T_VOID_WALL` (`(0.450, 0.330, 0.560)`, bright purple) or `T_WELL_STONE`
(`(0.352, 0.273, 0.514)`) is the sort of thing that gets reported as "a purple
column".

**The `02` light floor made this far more visible than it should have been**: at
`player_light_min = 0.5` nothing on screen was ever dark, so a fringe that
should be lost in the black of a cave was lit at half brightness everywhere.

### Defect 2 — the atlas is mostly empty, and `ATLAS_COLS` is why

```gdscript
# scripts/world/world_renderer.gd:49-54, 453-467
const ATLAS_COLS := 32
...
var slots: int = TILE_COUNT + EXTRA_TILES.size()
var total: int = slots * CELLS_PER_TILE
var rows: int = int(ceil(float(total) / float(ATLAS_COLS)))
var sheets: Dictionary = _load_piece_sheets() if SMOOTH_BLOCKS else {}
var sheet_rows: int = int(ceil(float(sheets.size()) / float(PIECE_SHEETS_PER_ROW)))
var atlas_w: int = maxi(cell * ATLAS_COLS, PIECE_SHEET.x * mini(sheets.size(), PIECE_SHEETS_PER_ROW))
var img := Image.create(atlas_w, cell * rows + PIECE_SHEET.y * sheet_rows, false, Image.FORMAT_RGBA8)
```

With `TYPES.size()` at 96 today: `slots = 97`, `CELLS_PER_TILE = 16 * 3 = 48`,
`total = 4656`, `rows = 146`. `PIECE_SHEET` is `256 × 240` and
`PIECE_SHEETS_PER_ROW` is `8`, and `assets/tiles/smooth/` holds well over eight
sheets — so `atlas_w = max(16 * 32, 256 * 8) = max(512, 2048) = 2048`.

But `_cell_origin()` hardcodes 32 columns:

```gdscript
return Vector2i((idx % ATLAS_COLS) * TILE_W, (idx / ATLAS_COLS) * TILE_H)
```

so every terrain cell is written in the **leftmost 512 px** of a 2048 px image.
`_uv_of()` uses the same formula, so the UVs are consistent and nothing renders
wrong — but three quarters of the terrain region of the atlas is transparent
padding that still costs VRAM. The boot line reports it:

```
[Vortex] autotile atlas: 4656 cells (2048x...) ... MB in ... ms
```

and `autotile_atlas_mb` (line 507) is computed as `w * h * 4`, so the number the
debug overlay shows is roughly **four times** what the cells need.

**Why it matters.** Defect 1 is a visible artefact at the zoom the game actually
ships at, and it is a plausible reading of the reported purple columns. Defect 2
is pure waste on a texture that is uploaded once and lives for the session.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The two paths, in the tree

```bash
sed -n '44,60p'    scripts/world/world_renderer.gd
sed -n '94,100p'   scripts/world/world_renderer.gd
sed -n '450,515p'  scripts/world/world_renderer.gd
sed -n '653,726p'  scripts/world/world_renderer.gd
sed -n '1278,1296p' scripts/world/world_renderer.gd
sed -n '1168,1202p' scripts/world/world_renderer.gd
grep -n "default_texture_filter\|zoom" project.godot scripts/main.gd scripts/entities/player.gd | head
ls assets/tiles/smooth/ | wc -l
ls assets/tiles/smooth/ | head -5
```

### 0.2 — Measure the atlas

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 300 2>&1 | grep "autotile atlas"
```

Paste the line. Note the reported cells, dimensions and MB — that is the
before figure.

Then write `res://tests/tmp_f12_probe.gd`, run it, paste, delete:

```gdscript
extends SceneTree

# Throwaway: atlas geometry and UV adjacency, without booting the game.
func _init() -> void:
	TileGenerator.build()
	var types: int = TileGenerator.TYPES.size()
	var cells_per: int = TileGenerator.MASK_COUNT * 3
	var slots: int = types + 1               # + the torch in EXTRA_TILES
	var total: int = slots * cells_per
	print("TYPES.size()=%d  CELLS_PER_TILE=%d  slots=%d  total cells=%d" % [
		types, cells_per, slots, total])
	print("ATLAS_COLS=%d -> rows=%d, terrain region = %d x %d px" % [
		WorldRenderer.ATLAS_COLS, int(ceil(float(total) / float(WorldRenderer.ATLAS_COLS))),
		WorldRenderer.ATLAS_COLS * Constants.TILE_W,
		int(ceil(float(total) / float(WorldRenderer.ATLAS_COLS))) * Constants.TILE_H])
	# Which tile ends up next to which, at a row boundary — these are the pairs
	# that bleed into each other.
	print("--- cells that sit at a row edge (idx %% ATLAS_COLS == 31) ---")
	var shown: int = 0
	for i in range(WorldRenderer.ATLAS_COLS - 1, total, WorldRenderer.ATLAS_COLS):
		var ti: int = i / cells_per
		var tj: int = (i + 1) / cells_per
		if ti == tj or shown >= 12:
			continue
		var a: int = TileGenerator.TYPES[ti] if ti < types else Constants.T_TORCH
		var b: int = TileGenerator.TYPES[tj] if tj < types else Constants.T_TORCH
		print("  cell %d: %s | %s" % [i, Constants.tile_name(a), Constants.tile_name(b)])
		shown += 1
	quit()
```

```bash
godot --headless -s res://tests/tmp_f12_probe.gd 2>&1 | tail -25
rm tests/tmp_f12_probe.gd
```

### 0.3 — See the seams

Launch the game. Set the camera to a **non-integer** zoom if the debug menu
allows it (`1.3` is the value `world_renderer.gd:979` cites); otherwise just play
at the default. Then:

1. Stand in a large field of one material — deep stone or dirt, 30+ tiles — and
   look closely at the grid lines between tiles. A one-pixel fringe along tile
   edges is the artefact.
2. Find a boundary between two strongly different materials and look along it.
3. Go somewhere with walls behind blocks (any dug pocket underground) and look
   at the wall tiles' edges.

Screenshot each at native resolution — **do not scale the screenshot**, or the
one-pixel fringe disappears. Zoom in afterwards in an image viewer.

### 0.4 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/tiles_probe.gd  2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/smooth_probe.gd 2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/cave_probe.gd   2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/perf_walk.gd    2>&1 | tail -8 || echo "probe missing"
```

---

## STEP 1 — IMPLEMENT: terrain UVs get the same inset as piece UVs

**File:** `scripts/world/world_renderer.gd`, `_uv_of()` line 717.

Use the same `0.02` texel inset `_piece_uv()` already uses, and name it once so
the two paths cannot drift apart.

Add beside `ATLAS_COLS` (line 51):

```gdscript
# Texels pulled in on every side of an atlas cell's UV rect. Nearest sampling at
# a fractional camera zoom (the game ships around 1.3) puts a quad's outermost
# sample within half a texel of the cell boundary, where it rounds into the
# NEXT cell — a different merge mask, a different jitter, or at every
# ATLAS_COLS'th cell a different tile type entirely. That reads as a one-pixel
# fringe of foreign art along every tile edge. _piece_uv() has always done this;
# the terrain path did not.
const UV_INSET := 0.02
```

and replace `_uv_of()`:

```gdscript
func _uv_of(tile: int, mask: int, variant: int) -> Rect2:
	var origin: Vector2i = _cell_origin(tile, mask, variant)
	return Rect2(
		(float(origin.x) + UV_INSET) / float(_atlas_size.x),
		(float(origin.y) + UV_INSET) / float(_atlas_size.y),
		(float(TILE_W) - 2.0 * UV_INSET) / float(_atlas_size.x),
		(float(TILE_H) - 2.0 * UV_INSET) / float(_atlas_size.y),
	)
```

Then make `_piece_uv()` (line 675) use the shared constant instead of its own
local — replace `var inset := 0.02` with nothing and the four `inset` references
with `UV_INSET`:

```gdscript
func _piece_uv(bid: String, r: Rect2i) -> Rect2:
	var o: Vector2i = _piece_origin[bid]
	return Rect2(
		(float(o.x + r.position.x) + UV_INSET) / float(_atlas_size.x),
		(float(o.y + r.position.y) + UV_INSET) / float(_atlas_size.y),
		(float(r.size.x) - 2.0 * UV_INSET) / float(_atlas_size.x),
		(float(r.size.y) - 2.0 * UV_INSET) / float(_atlas_size.y),
	)
```

`_cell_uv` is populated once in `_build_atlas()` (lines 495-502) by calling
`_uv_of()`, so every block and wall quad picks this up with no further change.
`_atlas` is built once per session, so the cost is zero.

**If a one-pixel fringe is still visible after this**, the inset is too small for
your zoom. Raise `UV_INSET` to `0.1` and look again; do **not** go past `0.25`,
which at 16 px cells starts visibly cropping the art. Report the value you
settled on.

### 1.1 — The real fix for the same class of bug, if you want to go further

An inset hides the symptom; a one-texel transparent gutter between cells removes
the cause. That means changing `_cell_origin()` to space cells by `TILE_W + 2`
and `TILE_H + 2`, writing each cell at a `+1, +1` offset, and growing the atlas
by roughly 12 %. It also means `tiles_probe` and `smooth_probe` may assert on
atlas geometry.

**Do not do this in the same commit.** Note it in REPORT BACK as a follow-up, do
the inset now, and raise the gutter as its own task if the fringe persists at
`UV_INSET = 0.1`.

---

## STEP 2 — IMPLEMENT: the atlas stops wasting three quarters of its width

**File:** `scripts/world/world_renderer.gd`, `_build_atlas()` line 453.

`ATLAS_COLS` is fixed at 32 while `atlas_w` grows to fit the piece sheets, so
terrain cells use the leftmost 512 px of a 2048 px image. Derive the column count
from the width the atlas actually has.

### 2.1 — `ATLAS_COLS` becomes a runtime value

Replace the constant at line 51:

```gdscript
# Atlas layout: one atlas slot per tile type x 16 merge masks x 3 jitters, each a
# single 16x16 cell. Columns are chosen in _build_atlas() from the width the
# atlas ends up with — the piece sheets can force it far wider than 32 cells,
# and laying terrain out at a fixed 32 wide left three quarters of the image
# transparent while still paying for it in VRAM. A static var rather than a
# const because it is decided at build time; nothing reads it before
# _build_atlas() has run.
static var ATLAS_COLS: int = 32
```

and set it in `_build_atlas()`, immediately after `atlas_w` is computed and
**before** `rows`, `img` or `_atlas_size` are used:

```gdscript
	var sheets: Dictionary = _load_piece_sheets() if SMOOTH_BLOCKS else {}
	var sheet_rows: int = int(ceil(float(sheets.size()) / float(PIECE_SHEETS_PER_ROW)))
	var atlas_w: int = maxi(cell * 32, PIECE_SHEET.x * mini(sheets.size(), PIECE_SHEETS_PER_ROW))
	# Terrain cells fill the whole width the piece sheets already forced on us.
	ATLAS_COLS = atlas_w / cell
	var rows: int = int(ceil(float(total) / float(ATLAS_COLS)))
	var img := Image.create(atlas_w, cell * rows + PIECE_SHEET.y * sheet_rows, false, Image.FORMAT_RGBA8)
```

Note `cell * 32` in the `maxi()` — the literal 32 is the **minimum** width, and
it has to stay a literal there because `ATLAS_COLS` is what the line computes.

`_cell_origin()` and `_uv_of()` both read `ATLAS_COLS`, and `_cell_uv` is
populated after `_atlas_size` is set, so both the write and the read use the
same value. **The only ordering requirement is that `ATLAS_COLS` is assigned
before the first `_cell_origin()` call** (line 488) — the snippet above does
that.

With 2048 px of width: `ATLAS_COLS = 128`, `rows = ceil(4656 / 128) = 37`,
terrain region `2048 × 592` instead of `512 × 2336`. Same cell count, a quarter
of the pixels, and `autotile_atlas_mb` finally reports something meaningful.

### 2.2 — The atlas size report

`autotile_atlas_mb` (line 507) is `w * h * 4` for the whole image, which includes
the piece-sheet region. Keep it — it is the honest VRAM figure — but say what it
covers:

```gdscript
	# The atlas is the whole autotile cache plus the smooth-block piece sheets,
	# so its byte size is the number worth reporting: width * height * 4 for
	# RGBA8. Terrain cells are ATLAS_COLS wide, derived from the width above.
	var mb: float = float(_atlas_size.x * _atlas_size.y * 4) / (1024.0 * 1024.0)
	autotile_build_ms = ms
	autotile_atlas_mb = mb
	autotile_cells = total
	print("[Vortex] autotile atlas: %d cells in %d cols (%dx%d) %.1f MB in %.1f ms" % [
		total, ATLAS_COLS, _atlas_size.x, _atlas_size.y, mb, ms,
	])
```

---

## CONSTRAINTS

- **Do not change `CELLS_PER_TILE`, `VARIANT_COUNT`, `MASK_COUNT`,
  `TileGenerator.MASK_COUNT`, `PIECE_SHEET` or `PIECE_SHEETS_PER_ROW`.**
- **Do not add, remove or reorder anything in `TileGenerator.TYPES`,
  `IMAGE_TILES` or `WorldRenderer.EXTRA_TILES`.** The atlas index of a tile is
  `TYPES.find(tile)` (`_atlas_tile_index()`, line 700-707), so reordering
  silently repoints every cell.
- **Do not renumber a tile id.**
- **Do not change `_cell_key()`, `_cell_index()` or `_atlas_tile_index()`.**
- **Do not add a one-texel gutter in this commit** (see STEP 1.1).
- **Do not change `_fit_to_cell()`, `_crop_and_scale()`, `_bleed_border_alpha()`,
  `_seed_border()` or `_nearest_opaque()`.** The border bleed is what closes the
  transparent margin *inside* a cell; this fix is about sampling *across* cell
  boundaries, and the two are independent.
- **Do not change `project.godot`'s `default_texture_filter`.** Nearest is
  correct for 16 px pixel art; switching to linear would soften every tile,
  which is what `_crop_and_scale()`'s comment rules out.
- **Do not change the smooth-block path** beyond `_piece_uv()`'s one shared
  constant: `_push_smooth()`, `SmoothRules`, `_mark_interior()`, `quarter_rect`,
  `strip_rect`, `fill_rect` all stay.
- **Do not touch** the light engine, the shader string, `player_light_min`,
  `SkyLayer`, the wall layer's data, any generation pass, combat, armor, bosses,
  renown, movement, audio or any UI. No generated output changes;
  `GEN_VERSION` stays as it is.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the atlas geometry changed and the cell count did not

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 300 2>&1 | grep "autotile atlas"
```

Paste it against Step 0.2's. Required: the **same cell count**, a new column
count (128 with the current piece-sheet set), a much shorter image, and a
smaller MB figure. A changed cell count means you touched `TYPES` or
`CELLS_PER_TILE`.

### V2 — every cell still resolves

Write, run, paste, delete:

```gdscript
extends SceneTree

# Every (tile, mask, variant) must have a UV, and no two cells may overlap.
func _init() -> void:
	var r := WorldRenderer.new()
	r._build_atlas()
	var seen: Dictionary = {}
	var missing: int = 0
	var overlap: int = 0
	var all: Array = TileGenerator.TYPES.duplicate()
	all.append(Constants.T_TORCH)
	for t: int in all:
		for m in TileGenerator.MASK_COUNT:
			for v in 3:
				var uv: Variant = r._cell_uv.get(r._cell_key(t, m, v))
				if t == Constants.T_TORCH and (m != 0 or v != 0):
					continue          # the torch has one cell only
				if uv == null:
					missing += 1
					continue
				var o: Vector2i = r._cell_origin(t, m, v)
				if seen.has(o):
					overlap += 1
					print("OVERLAP at %s: %s and %s" % [o, seen[o], [t, m, v]])
				seen[o] = [t, m, v]
	print("cells=%d  missing UVs=%d  overlaps=%d  atlas=%s  ATLAS_COLS=%d" % [
		seen.size(), missing, overlap, r._atlas_size, WorldRenderer.ATLAS_COLS])
	quit()
```

Required: `missing UVs=0`, `overlaps=0`, and `cells` equal to
`TYPES.size() * 48 + 1`.

### V3 — the UV rects are inside their cells

Add and paste:

```gdscript
	# Every UV rect must sit strictly inside its cell, by UV_INSET texels.
	var bad: int = 0
	for t2: int in TileGenerator.TYPES:
		var uv2: Rect2 = r._cell_uv[r._cell_key(t2, 0, 0)]
		var o2: Vector2i = r._cell_origin(t2, 0, 0)
		var left: float = uv2.position.x * float(r._atlas_size.x)
		var right: float = (uv2.position.x + uv2.size.x) * float(r._atlas_size.x)
		if left < float(o2.x) + 0.001 or right > float(o2.x + Constants.TILE_W) - 0.001:
			bad += 1
	print("UV rects not inset: %d (expect 0)" % bad)
```

Required: `0`.

### V4 — frame cost and build cost

```bash
godot --headless -s res://tests/perf_walk.gd 2>&1 | tail -8
```

Paste against Step 0.4's. Required: `PERF PASS`, `p99` at or below baseline.
Neither step touches a per-frame path — the atlas is built once — so a change
means something else moved. Also paste the `in X ms` figure from V1's boot line
against Step 0.2's: a shorter image should build marginally faster.

### V5 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/tiles_probe.gd  2>&1 | tail -10
godot --headless -s res://tests/smooth_probe.gd 2>&1 | tail -10
godot --headless -s res://tests/cave_probe.gd   2>&1 | tail -8
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh 2>&1 | tail -30
```

All at their Step 0.4 baselines, `FAIL=0`. **`tiles_probe` and `smooth_probe`
are the ones to watch** — if either asserts atlas dimensions or a cell origin,
STEP 2 moves it. If one fails, paste the assertion and the two values and
**report back before changing the probe**: a probe that pins atlas geometry is a
legitimate reason to drop STEP 2 and keep only STEP 1, and that is the call to
make rather than editing the assertion. If `tests/` is absent, say so.

### V6 — manual, at native resolution. This is the check that matters.

Repeat Step 0.3's three shots **at the same zoom, same resolution, unscaled**,
and compare them zoomed in afterwards.

1. **A large field of one material.** No one-pixel fringe along tile edges.
2. **A boundary between two materials.** The join is the autotile merge, with no
   third colour fringing it.
3. **Walls behind blocks underground.** No fringe on the wall tiles, and in
   particular no purple edging. If `02_underground_darkness.md` is in, the walls
   are dim and the absence of a bright fringe is obvious.
4. **Zoom in and out through fractional values while standing still.** No
   shimmering edge that appears and disappears with zoom.
5. **Smooth-block corners** — a rounded outside corner where dirt meets air. The
   piece path already had the inset, so this must look **exactly** as it did
   before.

Paste the three before/after pairs.

---

## COMMIT

One commit, after V1-V6 are clean:

```
Inset terrain atlas UVs, and lay the atlas out at its real width

_piece_uv() has always pulled its UV rect in by 0.02 texels on every side,
because nearest sampling at a fractional camera zoom puts a quad's outermost
sample within half a texel of the cell boundary, where it rounds into the next
cell. _uv_of() — which every block quad and every wall quad goes through —
used exact cell boundaries, so tile edges fringed with the neighbouring cell's
art: a different merge mask, a different jitter, or at every ATLAS_COLS'th cell
a different tile type. Both paths now share one UV_INSET.

ATLAS_COLS was a const 32 while atlas_w grows to max(512, 256 * sheets) to fit
the smooth-block piece sheets — 2048 px with the current set. Terrain cells were
therefore written into the leftmost quarter of the image and three quarters of
it was transparent padding that still cost VRAM, and autotile_atlas_mb reported
about four times what the cells need. ATLAS_COLS is now derived from the width
the atlas actually has: same cell count, a quarter of the pixels.

A one-texel transparent gutter between cells would remove the cause rather than
the symptom; it changes atlas geometry enough to want its own task.

GEN_VERSION unchanged.
```

---

## REPORT BACK

1. Step 0.1 output, raw — the two UV functions side by side.
2. Step 0.2's boot line and the probe output, including the row-edge tile pairs.
3. Step 0.3's three before screenshots, unscaled.
4. V1's boot line against Step 0.2's: cells, cols, dimensions, MB, build ms.
5. V2's `missing UVs / overlaps / cells` line.
6. V3's `UV rects not inset: 0`.
7. V4's two `perf_walk` report lines.
8. V5's probe table, baseline → final. **If `tiles_probe` or `smooth_probe`
   asserts atlas geometry, paste it and say whether you kept STEP 2.** Or an
   explicit statement that `tests/` is absent.
9. V6's three before/after pairs, and the `UV_INSET` value you settled on
   (`0.02`, or `0.1` if the fringe persisted).
10. Whether you recommend the one-texel gutter follow-up, and why.
11. `git diff --stat`. Expect exactly one file:
    `scripts/world/world_renderer.gd`. **`project.godot`,
    `scripts/world/tile_generator.gd` and `scripts/world/smooth_rules.gd` must
    not appear.**
12. Anything you could not do, and the exact blocker.
