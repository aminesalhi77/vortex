# FIX 03 — the sky renders black above ground (B3)

Self-contained. You do not need to read any other file in this pack.

---

## CONTEXT

**The report.** Surface-level air should be `SUN_LEVEL = 1.0`, full daylight.
It renders black. Suspected causes were the sun seed not firing, the light map
not uploading to the texture, or the shader not sampling the light texture.

**All three are wrong**, and the first thing to understand is why they could
never have been right: **air draws no geometry at all.**
`WorldRenderer._push_tile()` (`world_renderer.gd:1265-1274`) returns without
pushing a quad when `tile == Constants.T_AIR`, in both the interior and the
smooth path. There is no mesh for the sky, so there is nothing for `light_tex`
to brighten. The sun seed in `_seed_region()` is doing its job — it lights the
**grass and the blocks**, which is visible and correct — but the empty sky above
them is painted by an entirely different node: `SkyLayer`.

So B3 is a `SkyLayer` bug, and there are two independent causes, both of which
must be fixed or the sky stays black.

### Cause 1 — the procedural sky is painted in world space

`scripts/world/sky_layer.gd:1-9` opens with:

```gdscript
class_name SkyLayer
extends Node2D
# Painted in screen space, not world space, so the sun holds still while the
# player walks.
```

That is not what happens. `SkyLayer` is a plain `Node2D`, and `main.gd:163-165`
adds it as a child of `Main`, which `scenes/main.tscn` declares as a `Node2D`:

```gdscript
# scripts/main.gd:162-165
sky = SkyLayer.new()
sky.name = "SkyLayer"
add_child(sky)
```

A `Node2D` in the default canvas layer is transformed by the `Camera2D`. Its
`_draw()` is in **world** coordinates. And `_draw()` paints at the node's own
origin:

```gdscript
# scripts/world/sky_layer.gd:405-442
func _draw() -> void:
	if _proc_alpha <= 0.0:
		return
	_draw_gradient()        # draw_texture_rect(tex, Rect2(0, 0, _width, _height * 0.75), ...)
	_draw_sun()             # centre = Vector2(_width * 0.78, _height * 0.18)
	_draw_clouds()
```

`_width` / `_height` come from `get_viewport().get_visible_rect().size`
(`sky_layer.gd:195-197`), so the gradient is a `1152 × 486` rect **at world
origin** — tiles `x = 0 … 72`, `z = 0 … -30`. The player stands near
`z = 3600`, i.e. screen `y ≈ -57,600`. The gradient, the sun and all eight
clouds are drawn roughly 57,600 px below the player and are never on screen.
`z_index = -100` (`sky_layer.gd:105`) does not help: `z_index` orders siblings,
it does not change the coordinate space.

The `_bg_root` child **is** a real `CanvasLayer` (`sky_layer.gd:146-150`,
`layer = BG_CANVAS_LAYER = -50`), so the biome `TextureRect`s inside it *are*
screen-space and correctly placed. Only the hand-drawn fallback is in the wrong
space.

### Cause 2 — all ten painterly backgrounds are missing from the tree

```gdscript
# scripts/world/sky_layer.gd:52-63
const BIOME_FILES := {
	"verdant_hills": "res://assets/reference/backgrounds/biome_01_verdant_hills.jpeg",
	... ten entries ...
}
```

`assets/reference/` **does not exist**. `assets/` holds `fonts`, `items`,
`shaders`, `sprites`, `tiles`, `ui`, `weapons` and nothing else. So
`_load_backgrounds()` (`sky_layer.gd:118-139`) records all ten as missing and
prints, at boot:

```
[SkyLayer] MISSING background 'verdant_hills' (res://assets/reference/backgrounds/biome_01_verdant_hills.jpeg) — using procedural sky
... x10 ...
[SkyLayer] 10/10 backgrounds missing: verdant_hills, forest, desert, tundra, topsoil, stonebeds, crystal, fungal, ash, mouth
```

`_update_background()` then computes `has_art = false`, `art = 0.0`, and
`_proc_alpha = _visibility * 1.0` (`sky_layer.gd:272-277`) — it correctly hands
over to the procedural sky, which Cause 1 has painted off-screen.

### What is left on screen

`_void_fill` (`sky_layer.gd:151-156`): an opaque `ColorRect` filled with
`UNDERGROUND_VOID = Color(0.020, 0.020, 0.031)` — `#050508` — anchored
`PRESET_FULL_RECT` inside `CanvasLayer -50`. It is never hidden, never faded and
never resized away. With both `_back` and `_front` invisible (no texture) and the
procedural sky off in the basement, `#050508` is the entire backdrop above
ground. **That is the black sky.**

Note that `RenderingServer.set_default_clear_color(Constants.SKY_COLOR)`
(`main.gd:85`) sets a dark blue-grey `(0.16, 0.22, 0.34)` clear colour, but
`_void_fill` is drawn over it, so it never shows either.

**Why it matters.** Above ground is where the player starts, and a black sky
makes the whole game read as broken on first launch. It also makes B1's purple
posts and B2's flat lighting look far worse than they are.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The two causes, in the tree

```bash
sed -n '1,10p'     scripts/world/sky_layer.gd
sed -n '100,115p'  scripts/world/sky_layer.gd
sed -n '26,45p'    scripts/world/sky_layer.gd
sed -n '52,66p'    scripts/world/sky_layer.gd
sed -n '116,160p'  scripts/world/sky_layer.gd
sed -n '246,280p'  scripts/world/sky_layer.gd
sed -n '400,445p'  scripts/world/sky_layer.gd
sed -n '158,172p'  scripts/main.gd
sed -n '444,455p'  scripts/main.gd
head -8 scenes/main.tscn
ls -la assets/
ls -la assets/reference/backgrounds/ 2>/dev/null || echo "MISSING assets/reference/backgrounds/"
```

### 0.2 — DECISION: are the background images recoverable?

`ls assets/reference/backgrounds/` above answers this. Then:

```bash
git log --oneline -- assets/reference 2>/dev/null | head
git log --diff-filter=D --name-only --oneline 2>/dev/null | grep -i "biome_0" | head
```

- **Directory present with ten `.jpeg` files** — only Cause 1 applies. Do STEP 1
  and STEP 3; skip STEP 2.
- **Absent, and git shows them deleted or never committed** — both causes apply.
  Do STEP 1, STEP 2 and STEP 3. STEP 2 makes the procedural sky a first-class
  fallback rather than a silent one; it does **not** invent art.
- **Absent, and you can restore them from a backup or another branch** — restore
  them, run `godot --headless --import`, then do STEP 1 and STEP 3 only, and say
  in REPORT BACK where they came from.

**Do not generate, download or draw replacement background images.** A missing
asset is a missing asset; the fix is a correct fallback plus an honest log line.

### 0.3 — See the bug

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 300 2>&1 | grep -i "skylayer" | head -15
```

Paste the `[SkyLayer] … missing` lines. Then launch for real, stand on the
surface, and screenshot the black sky. That screenshot is the "before".

---

## STEP 1 — IMPLEMENT: move the procedural sky into screen space

**File:** `scripts/world/sky_layer.gd`.

The procedural sky must be painted by a `Control` **inside** `_bg_root` (the
existing `CanvasLayer` at `-50`), ordered **after** `_void_fill` and **before**
the two biome `TextureRect`s — it is the fill behind partially faded art, which
is exactly what `_update_background()`'s comment at line 272-274 already says it
is.

### 1.1 — A tiny inner Control that owns the painting

Add this nested class at the top of the file, directly under the constants and
before `var _textures: Dictionary` (line 83). It carries no logic of its own:
the owning `SkyLayer` sets `alpha` and the three draw helpers stay where they
are, reached through `owner_layer`.

```gdscript
# The procedural sky is painted by this Control, which lives inside _bg_root —
# a real CanvasLayer — so it is in SCREEN space. SkyLayer itself is a Node2D in
# the default canvas layer: its own _draw() is in WORLD coordinates and landed
# ~57,600 px below the player, which is why the sky read black (bug B3).
class ProcSky extends Control:
	var owner_layer: SkyLayer = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if owner_layer == null:
			return
		owner_layer.paint_procedural(self)
```

### 1.2 — Build it, between the void fill and the plates

Add a field beside `_void_fill` (line 86):

```gdscript
var _proc_sky: ProcSky = null
```

and in `_build_background_layer()` (line 146), insert it **after**
`_bg_root.add_child(_void_fill)` and **before** `_back` and `_front` are made:

```gdscript
	_bg_root.add_child(_void_fill)
	_proc_sky = ProcSky.new()
	_proc_sky.name = "ProcSky"
	_proc_sky.owner_layer = self
	_bg_root.add_child(_proc_sky)
	_back = _make_bg_rect("Back")
	_front = _make_bg_rect("Front")
```

Child order inside a `CanvasLayer` is the paint order, so this puts the
gradient over the void fill and under the biome plates. Do **not** set
`z_index` on any of them.

### 1.3 — Repoint the painting

`_draw()` on `SkyLayer` itself must stop drawing. Replace it (line 405) with:

```gdscript
# SkyLayer is a Node2D in the default canvas layer, so anything drawn here is in
# WORLD space and ends up wherever world origin happens to be — which is how the
# sky came to be painted ~57,600 px below the player (bug B3). The procedural sky
# is painted by the ProcSky Control inside _bg_root instead; see
# paint_procedural(). Nothing is drawn here on purpose.
func _draw() -> void:
	return


# Called by ProcSky._draw(), in SCREEN coordinates. `into` supplies the canvas
# and its size; the three helpers below draw onto it.
func paint_procedural(into: Control) -> void:
	if _proc_alpha <= 0.0:
		return
	_width = into.size.x
	_height = into.size.y
	_draw_gradient(into)
	_draw_sun(into)
	_draw_clouds(into)
```

Then change the three helpers to draw onto `into` instead of onto `self`. Only
the receiver of each draw call changes — every coordinate, colour and alpha stays
exactly as it is:

- `_draw_gradient()` (line 414) becomes
  `func _draw_gradient(into: Control) -> void:` and its single
  `draw_texture_rect(...)` becomes `into.draw_texture_rect(...)`.
- `_draw_sun()` (line 436) becomes `func _draw_sun(into: Control) -> void:`;
  its `draw_texture_rect(...)` and both `draw_circle(...)` calls become
  `into.draw_texture_rect(...)` / `into.draw_circle(...)`.
- `_draw_clouds()` (line 464) becomes
  `func _draw_clouds(into: Control) -> void:`; its `draw_circle(...)` becomes
  `into.draw_circle(...)`.

### 1.4 — Redraw the right node

Four places call `queue_redraw()` meaning "repaint the sky". They currently
repaint the `Node2D`, which draws nothing after 1.3. Each must also poke
`_proc_sky`. Add a one-line helper beside `set_visibility()`:

```gdscript
# Repaint the procedural sky. SkyLayer's own _draw() is a no-op (see 1.3), so a
# bare queue_redraw() on this node repaints nothing.
func _redraw_proc() -> void:
	if _proc_sky != null:
		_proc_sky.queue_redraw()
```

and call it immediately after each existing `queue_redraw()` in:

- `_on_resize()` (line 199)
- `set_visibility()` (line 222)
- `_process()` (line 229)
- `_update_background()` (line 278)

Leave the existing `queue_redraw()` calls in place — they are harmless and
`_on_resize()` still needs the node's own notification. Do not add
`queue_redraw()` anywhere new.

### 1.5 — `_on_resize()` must size the Control, not just the fields

`_on_resize()` (line 192) reads the viewport into `_width` / `_height`. The
`ProcSky` Control is `PRESET_FULL_RECT` inside a `CanvasLayer`, so Godot sizes
it against the viewport automatically and `paint_procedural()` reads
`into.size`. Nothing to add — but **do not delete** the `_width` / `_height`
assignment in `_on_resize()`: `_build_clouds()` and the cloud drift in
`_process()` (line 227) both read `_width`.

---

## STEP 2 — IMPLEMENT: an honest fallback for the missing art

Only if Step 0.2 says the ten `.jpeg` files are absent.

**File:** `scripts/world/sky_layer.gd`.

Two problems with the current fallback. First, underground the procedural sky is
faded out by `_visibility` (`main.gd:446-451`, `HIDE_DEPTH = 14`), so below 14
tiles the backdrop is `_void_fill`'s flat `#050508` for the remaining 3,586
tiles of world — no depth cue at all. Second, the ten-line MISSING spam at every
boot buries real errors.

### 2.1 — The void fill follows depth instead of being one flat colour

`Constants` already has the curve this needs and nothing calls it any more:
`background_color_for_z()` (`constants.gd:803-810`) blends `CAVE_BG_DEEP` →
`CAVE_BG_MID` → `SKY_COLOR` over `BG_FADE_BOTTOM_Z … BG_FADE_TOP_Z`. Use it.

In `_update_background()` (line 246), after the `_proc_alpha` assignment at line
276, add:

```gdscript
	# With the painterly plates absent the void fill IS the backdrop, so it
	# follows depth instead of sitting at one flat near-black. Constants'
	# background_color_for_z() is the existing curve for exactly this
	# (CAVE_BG_DEEP -> CAVE_BG_MID -> SKY_COLOR).
	if _void_fill != null:
		_void_fill.color = Constants.background_color_for_z(pz) if _textures.is_empty() \
			else UNDERGROUND_VOID
```

`pz` is already in scope (line 255). When the art is restored the fill goes back
to `UNDERGROUND_VOID` on its own, so this needs no undoing later.

### 2.2 — One log line, not eleven

Replace the per-file `print()` in `_load_backgrounds()` (lines 129-130) with
nothing — the summary at lines 135-139 already names every missing file. Keep
both summary branches. The result is one line at boot instead of eleven.

```gdscript
		if tex == null:
			_missing.append(name)
		else:
			_textures[name] = tex
			print("[SkyLayer] loaded background '%s' %dx%d" % [
				name, tex.get_width(), tex.get_height()])
```

and change the summary (line 135) to say what the consequence is:

```gdscript
	if not _missing.is_empty():
		push_warning("[SkyLayer] %d/%d painterly backgrounds missing (%s) — procedural sky + depth-graded void fill in use. Expected under %s" % [
			_missing.size(), BIOME_FILES.size(), ", ".join(_missing),
			"res://assets/reference/backgrounds/"])
```

`push_warning` rather than `print`: a missing asset belongs in the warning
channel, where the next person actually sees it.

---

## STEP 3 — IMPLEMENT: stop the clouds re-rolling every session

**File:** `scripts/world/sky_layer.gd`, `_build_clouds()` (line 231).

`randf()` and `randf_range()` here are the **global** RNG, so every launch gets
a different cloud layout. Nothing else in the project does that — `main_menu.gd`
seeds its own backdrop RNG with `9` (`main_menu.gd:36-38`) for exactly this
reason. Rendering is not bound by the worldgen determinism rule, but a sky that
reshuffles on every boot makes screenshot comparison and visual regression
checks useless, and this fix is three lines.

```gdscript
# A fixed seed, so the cloud layout is the same in every session and a
# screenshot comparison means something. main_menu.gd's backdrop does the same.
const CLOUD_SEED := 20441


func _build_clouds() -> void:
	_clouds.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = CLOUD_SEED
	for i in CLOUD_COUNT:
		var puffs: int = CLOUD_MIN_PUFFS + (i % (CLOUD_MAX_PUFFS - CLOUD_MIN_PUFFS + 1))
		var shapes: Array = []
		for p in puffs:
			shapes.append({
				"ox": rng.randf_range(-46.0, 46.0),
				"oy": rng.randf_range(-13.0, 13.0),
				"r": rng.randf_range(17.0, 31.0),
			})
		_clouds.append({
			"fx": rng.randf(),
			"fy": rng.randf_range(0.08, 0.44),
			"scale": rng.randf_range(0.75, 1.35),
			"shapes": shapes,
		})
```

Only the RNG source changes. Every range, every key and `CLOUD_COUNT` stay as
they are.

---

## CONSTRAINTS

- **Do not touch the light engine.** `_update_light`, `_light_begin`,
  `_light_advance`, `_light_finish`, `_scan_region`, `_seed_region`,
  `_sweep_forward`, `_sweep_backward`, `_pull_into`, `_upload_light`,
  `_light_rect`, `SUN_LEVEL`, `AIR_FALLOFF`, `SOLID_FALLOFF`, `LIGHT_MARGIN`,
  `LIGHT_CHUNKS`, `LIGHT_MIN_INTERVAL`, `LIGHT_PHASE_FRAMES` — none of them are
  involved. The sun seed is correct; air simply has no mesh for it to light.
- **Do not touch `TILE_SHADER_CODE`**, `player_light_min`,
  `player_light_radius`, `LIGHT_MIN`, `LIGHT_RADIUS`, `Constants.tile_shade()`
  or `depth_darken()`.
- **Do not touch `WorldRenderer` at all.** This fix is `sky_layer.gd` only,
  plus the two `Constants` lookups it already has access to.
- **Do not reparent `SkyLayer` itself, and do not change `main.gd`.** Making
  `SkyLayer` a `CanvasLayer` would break `_resolve_owner()`
  (`sky_layer.gd:176-190`, which reads `player` and `world` off `get_parent()`),
  `main.gd:449-451`'s `sky.set_visibility(...)`, and `main.gd:685`'s
  `sky.current_biome(...)`. The fix is a screen-space child, not a new parent.
- **Do not change** `BG_CANVAS_LAYER`, `UNDERGROUND_VOID`, `HIDE_DEPTH`,
  `PARALLAX`, `BG_OVERSCAN`, `FADE_SPEED`, `CROSSFADE_TIME`, `SURFACE_BAND_DEPTH`,
  `DEPTH_BANDS`, `DEPTH_BAND_ART`, `SKY_TOP`, `SKY_HORIZON`, `SUN_RADIUS`,
  `SUN_GLOW`, `CLOUD_COLOR` or `CLOUD_SPEED`.
- **Do not change** `_begin_crossfade()`, `_apply_crossfade()`, `_set_tex()`,
  `_layout_backgrounds()`, `_fit_rect()`, `current_biome()`, `depth_at()` or
  `_target_strength()`. The crossfade machinery is correct and is only idle
  because the art is absent.
- **Do not generate, download, paint or commit replacement background images.**
- **Do not touch** generation, the wall layer, `GEN_VERSION`, combat, armor,
  bosses, renown, movement, audio, crafting or any UI. This fix changes no
  generated output; `GEN_VERSION` stays at `4`.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the procedural sky is on screen

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 300 2>&1 | grep -i "skylayer\|error" | head -15
```

Required: one `[SkyLayer] … missing` warning (STEP 2.2) instead of eleven lines,
and no new `SCRIPT ERROR`.

### V2 — prove the paint rect is where the camera is

Temporarily add to `paint_procedural()`, right after the `_proc_alpha` guard:

```gdscript
	if not _logged_proc:
		_logged_proc = true
		print("[B3] proc sky canvas rect = %s  alpha=%.2f" % [into.get_global_rect(), _proc_alpha])
```

with `var _logged_proc: bool = false` beside the other vars, then:

```bash
godot --headless --path . res://scenes/main.tscn --quit-after 240 2>&1 | grep "\[B3\]"
```

Required: a rect at or near `[P: (0, 0), S: (1152, 648)]` — viewport-sized at
the screen origin — and `alpha` greater than `0`. Before the fix, `SkyLayer`'s
`_draw()` painted the same size rect but in world space; the point of this check
is that the Control reports a **screen** rect. **Remove the print and the flag
before committing.**

### V3 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/ui_probe.gd       2>&1 | tail -8
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/perf_walk.gd      2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at baseline, `FAIL=0`. `perf_walk` must hold its `p99`: this moves one
`_draw()` between nodes and adds no per-frame work. If `tests/` is absent on
your machine, say so explicitly.

### V4 — manual, in game. This is the check that matters.

1. **Surface, daytime.** Blue-to-warm gradient across the top three quarters of
   the screen, a sun disk with a glow in the upper right, eight drifting clouds.
   Compare against the Step 0.3 "before" screenshot.
2. **Walk left and right 200 tiles.** The sun does **not** move. The clouds
   drift at their own `CLOUD_SPEED` and nothing jumps when the camera crosses
   `x = 0`.
3. **Resize the window.** The gradient and sun re-lay out to the new viewport;
   no clipped edge, no stale rect.
4. **Dig down 20 tiles.** The sky fades out over the first 14 tiles
   (`HIDE_DEPTH`) and the backdrop becomes the graded void. With STEP 2 in, keep
   descending to ~600 and ~2,000 tiles: the void visibly darkens rather than
   sitting at one flat colour.
5. **Restart the game twice.** The cloud layout is identical all three times
   (STEP 3).

Paste screenshots of (1), (4) at 600 tiles deep, and the two restarts from (5).

---

## COMMIT

One commit, after V1-V4 are clean:

```
Fix B3: paint the procedural sky in screen space, not world space

SkyLayer is a Node2D child of the Main Node2D, so its _draw() was in WORLD
coordinates and the gradient, sun and clouds were painted at world origin —
roughly 57,600 px below a player standing on the surface. Its own header
claimed screen space; that never happened. The painting now lives in a ProcSky
Control inside _bg_root (the existing CanvasLayer at -50), ordered above the
void fill and below the biome plates, and SkyLayer._draw() is an explicit no-op.

All ten painterly biome backgrounds are missing from the tree
(assets/reference/backgrounds/ does not exist), so the only thing on screen
above ground was _void_fill's opaque #050508. The fallback is now honest: one
push_warning instead of eleven prints, and the void fill follows
Constants.background_color_for_z() while the art is absent.

Cloud layout is seeded from CLOUD_SEED instead of the global RNG, so the sky is
the same in every session.

The light engine is untouched: the sun seed was always correct — air pushes no
quad, so SkyLayer, not light_tex, paints the sky.

GEN_VERSION unchanged (4).
```

---

## REPORT BACK

1. Step 0.1 output, raw — in particular `head -8 scenes/main.tscn` showing
   `Main` is a `Node2D`, and the `ls assets/` listing.
2. **Step 0.2's DECISION**: are the ten `.jpeg` files present, absent, or
   restored? If restored, from where.
3. Step 0.3's "before" screenshot and the eleven `[SkyLayer]` lines.
4. V1's single warning line.
5. V2's `[B3] proc sky canvas rect = …` line.
6. V3's probe table, baseline → final, plus both `perf_walk` report lines; or
   an explicit statement that `tests/` is absent.
7. The four V4 screenshots.
8. `git diff --stat`. Expect exactly one file:
   `scripts/world/sky_layer.gd`. **`scripts/main.gd`, `scenes/main.tscn` and
   `scripts/world/world_renderer.gd` must not appear.** No temporary print
   survives.
9. Anything you could not do, and the exact blocker.
