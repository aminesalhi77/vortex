# FIX 10 — dead code, dead constants and stale comments

Self-contained. You do not need to read any other file in this pack, but see
the ORDER note under CONSTRAINTS: **apply this one last**, because three other
fix files bring one of the items below back to life.

---

## CONTEXT

The brief (D6) asks for dead code: unused constants, functions no longer called,
leftover test helpers, and mismatches between the Task 44c spec and the current
code. Every item below was found with an exhaustive grep over `scripts/`, and
the reference count is given so you can re-derive it.

### A — Unreferenced constants

| Symbol | Where | Refs outside its own declaration |
|---|---|---|
| `CULL_NEAR_DEPTH` | `world_renderer.gd:64` | 0 |
| `CULL_DEEP_DEPTH` | `world_renderer.gd:65` | 0 |
| `CULL_DEEP_HEADROOM` | `world_renderer.gd:68` | 0 |
| `Constants.MAP_W` / `MAP_H` | `constants.gd:9-10` | 0 |
| `Constants.TILE_ELEV` | `constants.gd:32` | 0 — already marked DEPRECATED |
| `Constants.VIEW_MARGIN` | `constants.gd:42` | 0 |
| `Constants.SUN_DIR` | `constants.gd:181` | 0 |
| `Constants.SUN_INTENSITY` | `constants.gd:183` | 0 |
| `Constants.CAVE_DARKEN` | `constants.gd:186` | 0 |
| `Constants.CAVE_BG_MID` | `constants.gd:193` | 0 directly |
| `Constants.BG_FADE_TOP_Z` / `BG_FADE_BOTTOM_Z` | `constants.gd:191-192` | 0 directly |
| `Constants.MAX_SURFACE_Z` | `constants.gd:21` | 0 |
| `Constants.BEDROCK_Z` | `constants.gd:22` | 0 |

`CULL_SURFACE_HEADROOM` and `CULL_MID_HEADROOM` **are** referenced, but only by
`maxi(CULL_SURFACE_HEADROOM, CULL_MID_HEADROOM)` at `world_renderer.gd:357`,
where both are `60`, so the expression is a constant `60` dressed as a decision.
`Constants.MIN_SURFACE_Z` has one real consumer (`tree_layer.gd:325`) and stays.
`Constants.LOAD_RADIUS_X` / `_Y` are used by `chunk_manager.gd:83-84` and stay.

### B — Unreferenced functions

| Function | Where | Refs | Note |
|---|---|---|---|
| `Constants.iso_to_screen()` | `constants.gd:779` | 0 | DEPRECATED stub returning `Vector2.ZERO` |
| `Constants.screen_to_iso()` | `constants.gd:784` | 0 | DEPRECATED stub returning `Vector2.ZERO` |
| `Constants.apply_top_sun()` | `constants.gd:816` | 0 | DEPRECATED pass-through |
| `Constants.apply_side_sun()` | `constants.gd:841` | 0 | the isometric side face; there is no side face in a flat 2D view |
| `Constants.has_palette()` | `constants.gd:600` | 0 | |
| `Constants.exposed_variant()` + `EXPOSED_FOR_ORE` | `constants.gd:339-349` | 0 | **see ORDER** — `05_ores_verify.md` gives this its first call site |
| `WorldRenderer.rebuild_light()` | `world_renderer.gd:1622` | 0 | a one-line wrapper over `rebuild_light_sync()`, kept "so nothing external breaks"; nothing external calls either |
| `WorldRenderer._draw_background()` | `world_renderer.gd:1703` | 0 | a `return`-only stub with a 13-line comment explaining a bug it used to cause |
| `WorldData.load_wall_edits()` | `world_data.gd:295` | 0 | **keep** — Task 44c §2.5 defers the `walls.bin` sidecar on purpose; the data model is meant to be complete |
| `WorldData.get_edit_bounds()` | `world_data.gd:245` | 0 | **keep** — documented as "for diagnostics" |

`_surface_z` (`world_renderer.gd:73`) is **write-only**: assigned at line 336 and
passed to `cull_top_for(surface_z, player_z)` at line 337, which then never reads
the parameter — `cull_top_for` computes from `player_z` and the camera only. So
both the field and the parameter are dead, and `world.get_surface_z()` is being
called every frame for nothing.

### C — Stale comments that will mislead the next reader

1. `constants.gd:76-80` — *"Deliberately NOT in `TileGenerator.TYPES`: cave_probe
   asserts that list holds exactly 31 types"*. `TYPES.size()` is **96** today
   (29 originals + 2 built + 38 layer blocks + 20 ores/gems + 7 walls). The
   reason `T_TORCH` is excluded is still valid (it is a prop with its own atlas
   cell, `world_renderer.gd:203`), but the number is three features out of date.
2. `world_renderer.gd:202` — *"The torch is here because cave_probe asserts an
   exact `TYPES.size()`"*. Same stale reasoning.
3. `world_renderer.gd:168-171` — *"`LIGHT_THROTTLE` is retired"*. Correct, and
   the symbol is gone; the comment is archaeology about a symbol that no longer
   exists anywhere in the tree.
4. `main.gd:444-446` — *"the void colour from `background_color_for_z()` takes
   over"*. `main.gd` does not call it and neither does anything else.
   **See ORDER** — `03_sky_seed.md` STEP 2.1 gives it a real call site.
5. `world_renderer.gd:1690-1702` — a 13-line comment on `_draw_background()`
   explaining a bug that function used to cause. Worth keeping as a note, worth
   moving out of a dead function.
6. `world_data.gd:48-49` — *"Task 44c places walls at generation only and does
   not yet create wall edits"*. Still true. **Keep.**
7. Task 44c's own file table says the seven wall ids are "70-76"
   (`cline_tasks/tasks/44c_walls_and_light_amortization.md:34`) and §3.1's
   surrounding text says "Next free id is 70". They are **90-96**
   (`constants.gd:158-164`) because task 14b took 70-89 first. Same file's
   `tests/cave_probe.gd` row says `TYPES.size()` goes "69 -> 76"; it is 96.

**Why it matters.** None of this changes a pixel. It matters because every one of
these is a trap: a dead constant looks like a knob to tune, a `maxi(60, 60)`
looks like a decision, a stale `TYPES.size()` assertion number sends you to fix
a probe that is already right, and a write-only `_surface_z` makes
`get_surface_z()` look load-bearing in the cull path.

---

## STEP 0 — INVESTIGATE (no code yet)

**Re-derive every reference count yourself.** Paste the raw output. If any of my
counts is wrong for your tree, that item is off the list.

```bash
for s in CULL_NEAR_DEPTH CULL_DEEP_DEPTH CULL_DEEP_HEADROOM CULL_SURFACE_HEADROOM CULL_MID_HEADROOM; do
  echo "== $s"; grep -rn --include=*.gd "$s" scripts/; done

for s in MAP_W MAP_H TILE_ELEV VIEW_MARGIN SUN_DIR SUN_INTENSITY CAVE_DARKEN \
         CAVE_BG_MID CAVE_BG_DEEP BG_FADE_TOP_Z BG_FADE_BOTTOM_Z MAX_SURFACE_Z \
         MIN_SURFACE_Z BEDROCK_Z LOAD_RADIUS_X LOAD_RADIUS_Y; do
  echo "== $s"; grep -rn --include=*.gd "Constants.$s" scripts/; done

for f in iso_to_screen screen_to_iso apply_top_sun apply_side_sun has_palette \
         exposed_variant EXPOSED_FOR_ORE background_color_for_z; do
  echo "== $f"; grep -rn --include=*.gd "$f" scripts/ | grep -v "^scripts/core/constants.gd"; done

echo "== rebuild_light";       grep -rn --include=*.gd "rebuild_light" scripts/
echo "== _draw_background";    grep -rn --include=*.gd "_draw_background" scripts/
echo "== _surface_z";          grep -rn --include=*.gd "_surface_z\|cull_top_for" scripts/
echo "== load_wall_edits";     grep -rn --include=*.gd "load_wall_edits" scripts/
echo "== get_edit_bounds";     grep -rn --include=*.gd "get_edit_bounds" scripts/
echo "== LIGHT_THROTTLE";      grep -rn --include=*.gd "LIGHT_THROTTLE" scripts/ || echo "absent, as the comment says"
echo "== TYPES.size";          grep -rn --include=*.gd "TYPES.size()" scripts/
echo "== pause_menu leftovers"; grep -n "_button_style\|_panel_style" scripts/ui/pause_menu.gd

# Also search the docs, so a deletion does not orphan a reference
grep -rn "apply_side_sun\|apply_top_sun\|iso_to_screen\|CAVE_DARKEN\|SUN_INTENSITY\|TILE_ELEV" \
  cline_tasks/ docs/ .clinerules *.md 2>/dev/null | head -20
```

### 0.1 — Which other fixes have already landed?

```bash
git log --oneline -15
grep -n "exposed_variant" scripts/world/gen/passes/p26_exposed_ore.gd 2>/dev/null && echo "05_ores_verify IS APPLIED"
grep -n "background_color_for_z" scripts/world/sky_layer.gd 2>/dev/null && echo "03_sky_seed IS APPLIED"
grep -n "ABOVE_SURFACE_HEADROOM" scripts/world/gen/worldgen_config.gd 2>/dev/null && echo "01_walls_above_surface IS APPLIED"
```

### 0.2 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
GODOT=godot bash cline_tasks/tools/run_tests.sh 2>&1 | tail -30 || echo "run_tests.sh missing"
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -ci "script error"
```

---

## STEP 1 — IMPLEMENT: the cull band stops pretending

**File:** `scripts/world/world_renderer.gd`.

### 1.1 — The constants (lines 60-73)

Replace the whole block:

```gdscript
# --- Underground visibility cull ---
# The band is a pair of shader uniforms: everything outside it is discarded per
# pixel in TILE_SHADER_CODE. The top of the band follows the camera (so the sky
# and the landscape above stop being drawn once the player is properly
# underground) and the bottom is a fixed headroom below the player.
#
# CULL_NEAR_DEPTH, CULL_DEEP_DEPTH, CULL_DEEP_HEADROOM and a separate
# surface/mid headroom pair all existed for a three-tier version of this cull
# that was never built: cull_top_for() took maxi(CULL_SURFACE_HEADROOM,
# CULL_MID_HEADROOM) of two constants that were both 60, and the other three
# had no references at all.
const CULL_HEADROOM := 60
const CULL_BELOW := 60
```

### 1.2 — `set_view_z()` and `cull_top_for()` (lines 331-370)

`_surface_z` is written and never read, and `cull_top_for`'s first parameter is
ignored. Remove both, and delete `var _surface_z: int = 0` from line 73 (already
gone if you replaced the whole block in 1.1).

```gdscript
func set_view_z(player_z: int, _underground: bool = false) -> void:
	# The band is a property of the player's own depth and the camera, not of
	# the world: the camera lags, and a band derived from it alone would leave
	# the screen empty mid-fall.
	var new_max: int = cull_top_for(player_z)
	var new_min: int = cull_bottom_for(player_z)
	new_max = mini(new_max, world.depth - 1)
	new_min = maxi(new_min, 0)
	if new_min > new_max:
		new_min = new_max
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		# The band is only two shader uniforms now, so moving it costs nothing:
		# no block is invalidated and nothing is rebuilt.


# Topmost level drawn for a player standing at player_z: a fixed headroom above
# them, or the top of the camera's own view, whichever is higher. The local
# surface is deliberately NOT consulted — the previous signature took a
# surface_z and never read it, and WorldData.get_surface_z() was being called
# every frame to feed a dead parameter.
func cull_top_for(player_z: int) -> int:
	var result: int = player_z + CULL_HEADROOM
	var cam := _camera()
	if cam != null:
		var half: float = get_viewport_rect().size.y * 0.5 / cam.zoom.y
		var top_y: float = cam.get_screen_center_position().y - half
		var camera_top_tile: int = int(floor(-top_y / float(TILE_H)))
		result = maxi(result, camera_top_tile + 2)
	return result
```

`cull_bottom_for()` (line 369) is unchanged.

**`cull_top_for()` is public and may have a probe call site.** Step 0's grep
tells you. If a probe calls it with two arguments, **keep the two-argument
signature** with the first parameter named `_surface_z` so the unused-parameter
warning stays silenced, and say so in REPORT BACK — a probe is not a thing to
break for a tidy-up.

### 1.3 — Delete the two dead functions (lines 1618-1623 and 1690-1704)

`rebuild_light()` (line 1622): delete the function and its comment.
`rebuild_light_sync()` immediately below it is the real entry point and is
called by `_update_light()` and by probes.

`_draw_background()` (line 1703): delete the function. **Move its comment**,
which is a genuinely useful piece of history, to just above `_draw()` (line
1669), trimmed:

```gdscript
# ============================================================
#	Draw
# ============================================================
# No backdrop is painted here. It used to fill the underground canvas with
# Constants.CAVE_BG_DEEP, and because that happened in the default canvas layer
# at z_index -10 while SkyLayer's plates sit on CanvasLayer -50, it painted OVER
# every painterly background: cave air showed a flat dark blue box instead of
# the biome plate. SkyLayer owns the backdrop now — its BackgroundLayer carries
# an opaque UNDERGROUND_VOID ColorRect under the plates. Do not reintroduce a
# backdrop fill here.

func _draw() -> void:
```

### 1.4 — The `LIGHT_THROTTLE` archaeology (lines 167-171)

```gdscript
# --- Amortized light sweep (task 44c) ---
# A full rebuild is spread across LIGHT_CHUNKS frames instead of blocking one
# frame for ~29 ms. There is nothing left to throttle once the work is amortized
# — a throttle would only add a stale window on top of the LIGHT_CHUNKS-frame
# one. The phases get a fixed share of the frames from the table below.
```

### 1.5 — The stale `TYPES.size()` comment (lines 201-203)

```gdscript
# Extra atlas cells beyond TYPES: props drawn on their own, not terrain. The
# torch is here rather than in TileGenerator.TYPES because it is a prop standing
# in a tile square, not a block of terrain: it must never autotile with the wall
# behind it, it is not solid, and it gets a single atlas cell instead of 16
# masks x 3 variants.
const EXTRA_TILES: Array = [Constants.T_TORCH]
```

---

## STEP 2 — IMPLEMENT: `Constants` loses what nothing uses

**File:** `scripts/core/constants.gd`.

Delete, each with its comment block. Re-check each against Step 0's counts
first; delete only the ones that came back with zero references.

| Delete | Lines |
|---|---|
| `MAP_W`, `MAP_H` | 9-10 |
| `MAX_SURFACE_Z` | 21 |
| `BEDROCK_Z` | 22 |
| `TILE_ELEV` and its DEPRECATED comment | 30-32 |
| `VIEW_MARGIN` | 42 |
| `SUN_DIR`, `SUN_INTENSITY`, `CAVE_DARKEN` | 181, 183, 186 |
| `iso_to_screen()` and its comment | 777-781 |
| `screen_to_iso()` and its comment | 783-786 |
| `apply_top_sun()` and its comment | 813-818 |
| `apply_side_sun()` | 841-846 |
| `has_palette()` | 600-602 |

**Keep**, and say why in REPORT BACK:

- `MIN_SURFACE_Z` — `tree_layer.gd:325`.
- `LOAD_RADIUS_X` / `_Y`, `CHUNK_X` / `_Y` / `_Z` — `chunk_manager.gd`.
- `SUN_COLOR`, `AMBIENT_TINT`, `SKY_COLOR` — referenced (`SKY_COLOR` 13 times,
  `AMBIENT_TINT` 4).
- `top_color()`, `side_color()`, `tile_shade()`, `depth_darken()`,
  `wall_shade()`, `WALL_SHADE`, `is_solid()`, `is_breakable()`, `hardness()`,
  `min_tier()`, `tool_kind_for()`, `tile_name()`, `tile_id()`, `TILE_BY_NAME`,
  `screen_to_tile()`, `tile_to_screen()`, `tile_rect()` — all live.
- `CAVE_BG_MID`, `CAVE_BG_DEEP`, `BG_FADE_TOP_Z`, `BG_FADE_BOTTOM_Z` and
  `background_color_for_z()` — **see ORDER.** Only delete these if
  `03_sky_seed.md` has **not** been applied and you have decided it never will
  be. Otherwise keep all five; that fix uses `background_color_for_z()` as the
  graded void fill.
- `EXPOSED_FOR_ORE` and `exposed_variant()` — **see ORDER.** Only delete if
  `05_ores_verify.md` has not been applied and never will be. Deleting them
  would also orphan the five `T_*_EXPOSED` ids' palettes, hardness, tiers and
  item mappings, which `item_registry.gd:45-49` and `bosses.gd:27-30` both read.
  **Default: keep.**

### 2.1 — The stale torch comment (lines 76-81)

```gdscript
# A placeable light source. Deliberately NOT in TileGenerator.TYPES: a torch is
# a prop drawn on top of the world mesh rather than a block of terrain, so it
# gets a single atlas cell (see WorldRenderer.EXTRA_TILES) instead of the 16
# masks x 3 variants every terrain type carries. Ids are appended and never
# renumbered, so the building blocks below start after it instead of reusing 29.
const T_TORCH := 29
```

The old text claimed `cave_probe` asserts exactly 31 types; `TYPES.size()` is
96.

---

## STEP 3 — IMPLEMENT: `pause_menu.gd`'s leftover helpers

**File:** `scripts/ui/pause_menu.gd`.

`pause_menu.gd:56` sets `theme = UITheme.theme()` and line 58 uses
`UITheme.box("panel", 10.0)` — the screen was converted to the kit. But
`_button_style()` (line 109) and `_panel_style()` (line 120) survived the
conversion, build `StyleBoxFlat`s, and have **zero callers**. They are dead and
they are a standing `.clinerules:151` violation ("No `StyleBoxFlat`, no
hard-coded colors") that the next person will copy.

Confirm with Step 0's grep, then delete both functions.

---

## STEP 4 — IMPLEMENT: the 44c spec's stale id numbers

**File:** `cline_tasks/tasks/44c_walls_and_light_amortization.md`.

A shipped task file is a record of what was done, so **do not rewrite it**. Add
one correction block at the very top, under the title, so nobody reads the stale
numbers as current:

```markdown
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
```

---

## CONSTRAINTS

### ORDER — read this first

**Apply this file LAST.** Three items on the delete list are brought back to
life by other fixes in this pack:

| Item | Revived by |
|---|---|
| `Constants.exposed_variant()`, `EXPOSED_FOR_ORE` | `05_ores_verify.md` STEP 3 |
| `Constants.background_color_for_z()`, `CAVE_BG_MID`, `CAVE_BG_DEEP`, `BG_FADE_TOP_Z`, `BG_FADE_BOTTOM_Z` | `03_sky_seed.md` STEP 2.1 |
| `p40_finalize`'s `top_solid` array (adjacent code) | `09_top_solid_dead_and_misdocumented.md` STEP 3 |

Step 0.1 tells you which have landed. **When in doubt, keep the symbol.** A dead
constant costs nothing; deleting one another fix needs costs a broken build.

- **Deleting code must change no behaviour.** Everything in STEP 1-3 has zero
  callers or is a provably constant expression (`maxi(60, 60)`). If a deletion
  changes `world_hash`, a probe count, or a pixel, you deleted something live —
  revert it and report.
- **Do not delete** `WorldData.load_wall_edits()`, `dig_wall()`, `place_wall()`,
  the `wall_changed` signal or `WorldData.get_edit_bounds()`. Task 44c §2.5
  deliberately shipped a complete wall data model with the save sidecar deferred,
  and `get_edit_bounds()` is documented as a diagnostic.
- **Do not delete** `Constants.SUN_COLOR`, `AMBIENT_TINT`, `SKY_COLOR`,
  `MIN_SURFACE_Z`, `LOAD_RADIUS_*`, `CHUNK_*`, `DARKNESS_*`, `LIGHT_FULL_Z`,
  `WALL_SHADE`, `INF`, `TIER_NAMES`, `CAVE_*` category constants, `NAME` or
  `VERSION`.
- **Do not delete any tile id, and never renumber one.** The id space is
  append-only. The five `T_*_EXPOSED` ids stay even if nothing places them yet.
- **Do not touch `PALETTES`, `HARDNESS`, `MIN_TIER`, `TILE_BY_NAME`,
  `WORLD_LAYER_TILES`, `TileGenerator.TYPES` or `IMAGE_TILES`.**
  `p40_finalize` builds its validation table from `PALETTES.keys()`
  (`p40_finalize.gd:35`), so removing a palette entry fails the world.
- **Do not change** the light engine, the shader, the wall layer, any generation
  pass's behaviour, `SkyLayer`, combat, armor, bosses, renown, movement, audio,
  inventory or crafting.
- **Do not rewrite `cline_tasks/tasks/44c_walls_and_light_amortization.md`** or
  any other shipped task file. STEP 4 adds a block at the top; it changes nothing
  below it.
- **`GEN_VERSION` stays at `4`** (or at whatever an earlier fix in your session
  set it to). This file changes no generated output.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — nothing live was deleted

```bash
godot --headless --import 2>&1 | grep -i "error" | head -20
godot --headless --path . res://scenes/main.tscn --quit-after 400 2>&1 | grep -i "script error\|not declared\|invalid call\|identifier" | head -20
```

Required: no new error, and in particular no `Identifier "X" not declared in the
current scope` — that is the signature of deleting something that was in use.

### V2 — the world is byte-identical

```bash
cat > tests/tmp_f10_probe.gd <<'EOF'
extends SceneTree
func _init() -> void:
    var grid: WorldGrid = WorldGenerator.new().generate(12345, "medium")
    print("hash = %s   bad_cells = %d   gen_ms = %d" % [grid.world_hash, grid.bad_cells, grid.gen_ms])
    quit()
EOF
godot --headless -s res://tests/tmp_f10_probe.gd 2>&1 | tail -4
rm tests/tmp_f10_probe.gd
```

Run it **before and after** and paste both. The `hash` must match character for
character. (If `09` landed in the same session, that file already proved this
for its own change; run it again here anyway.)

### V3 — the deletions are actually gone, and the keepers are not

```bash
for s in CULL_NEAR_DEPTH CULL_DEEP_DEPTH CULL_DEEP_HEADROOM MAP_W MAP_H TILE_ELEV \
         VIEW_MARGIN SUN_DIR SUN_INTENSITY CAVE_DARKEN MAX_SURFACE_Z BEDROCK_Z \
         iso_to_screen screen_to_iso apply_top_sun apply_side_sun has_palette \
         rebuild_light _draw_background _surface_z _button_style _panel_style; do
  printf "%-22s " "$s"; grep -rc --include=*.gd "$s" scripts/ | awk -F: '{s+=$2} END {print s}'; done

echo "--- must still exist ---"
for s in MIN_SURFACE_Z LOAD_RADIUS_X SKY_COLOR AMBIENT_TINT SUN_COLOR \
         exposed_variant background_color_for_z load_wall_edits get_edit_bounds \
         rebuild_light_sync tile_shade wall_shade; do
  printf "%-22s " "$s"; grep -rc --include=*.gd "$s" scripts/ | awk -F: '{s+=$2} END {print s}'; done

grep -rn "StyleBoxFlat" scripts/ui/pause_menu.gd || echo "pause_menu CLEAN"
grep -n "exactly 31 types\|asserts an exact TYPES.size()" scripts/ || echo "stale TYPES comments CLEAN"
```

First list: all zero (or, for `rebuild_light`, only the
`rebuild_light_sync` matches — check the context). Second list: all non-zero.

### V4 — the real probes, if they exist

```bash
godot --headless -s res://tests/worldgen_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/cave_probe.gd     2>&1 | tail -8
godot --headless -s res://tests/lighting_probe.gd 2>&1 | tail -8
godot --headless -s res://tests/ui_probe.gd       2>&1 | tail -8
godot --headless -s res://tests/tiles_probe.gd    2>&1 | tail -8
godot --headless -s res://tests/perf_walk.gd      2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

**Every probe at its Step 0.2 baseline, `FAIL=0`.** A deletion fix that moves a
probe count has deleted something live. If `cull_top_for` has a two-argument
probe call site, this is where it shows up — restore the signature as STEP 1.2
describes rather than editing the probe. If `tests/` is absent, say so.

### V5 — manual, in game

The cull band is the only behaviour anywhere near this fix, and STEP 1 touches
it, so check it properly:

1. Stand on the surface: the sky and the landscape are drawn normally.
2. Dig down 10 tiles and look up: the band's top follows the camera, the
   surface above is culled, there is no window of daylight hanging overhead.
3. Jump off a high ledge and fall: the screen stays populated the whole way
   down — no empty frames while the camera catches up. This is the case
   `set_view_z`'s comment warns about and the one STEP 1.2 could break.
4. Dig down 200, 1,000 and 2,500 tiles: ground above and below the player is
   drawn, nothing pops.
5. Zoom the camera in and out if the debug menu allows it; the band tracks.

Paste screenshots of (2) and (3).

---

## COMMIT

One commit, after V1-V5 are clean:

```
Remove dead code and correct stale comments

Constants: MAP_W/MAP_H, MAX_SURFACE_Z, BEDROCK_Z, TILE_ELEV, VIEW_MARGIN,
SUN_DIR, SUN_INTENSITY, CAVE_DARKEN, iso_to_screen(), screen_to_iso(),
apply_top_sun(), apply_side_sun() and has_palette() had zero references.

WorldRenderer: CULL_NEAR_DEPTH, CULL_DEEP_DEPTH and CULL_DEEP_HEADROOM had zero
references, and cull_top_for() took maxi(CULL_SURFACE_HEADROOM,
CULL_MID_HEADROOM) of two constants that were both 60 — a constant dressed as a
decision, now one CULL_HEADROOM. _surface_z was written every frame from
world.get_surface_z() and passed to cull_top_for(), which never read the
parameter; both are gone. rebuild_light() was a wrapper over
rebuild_light_sync() with no callers on either, and _draw_background() was a
return-only stub; its comment, which is real history worth keeping, moved to
_draw().

pause_menu.gd: _button_style() and _panel_style() survived the screen's
conversion to UITheme with zero callers, and were a standing .clinerules
violation the next person would have copied.

Comments: the "cave_probe asserts exactly 31 types" note in Constants and
WorldRenderer predates 14a, 14b and 44c — TYPES.size() is 96. The LIGHT_THROTTLE
note refers to a symbol no longer in the tree. 44c's task file carries a
correction block for its stale wall id range (70-76 -> 90-96) and TYPES count.

World hash is byte-identical and every probe holds its baseline.
GEN_VERSION unchanged.
```

---

## REPORT BACK

1. Step 0's full reference-count output, raw. **Call out any count that differs
   from this file's table** — that item comes off the list.
2. Step 0.1: which other fixes in this pack have already landed, and therefore
   which three ORDER items you kept.
3. V2's two `hash` lines, before and after. They must match.
4. V3's two lists.
5. V4's full probe table, baseline → final. **If any count moved, say which and
   revert the deletion that caused it before committing.**
6. V5's two screenshots and a yes/no on its five points.
7. A list of **everything you chose to keep and why** — especially
   `exposed_variant`, `background_color_for_z` and the five `T_*_EXPOSED` ids.
8. `git diff --stat`. Expect at most four files:
   `scripts/world/world_renderer.gd`,
   `scripts/core/constants.gd`,
   `scripts/ui/pause_menu.gd`,
   `cline_tasks/tasks/44c_walls_and_light_amortization.md`.
9. Anything you could not do, and the exact blocker.
