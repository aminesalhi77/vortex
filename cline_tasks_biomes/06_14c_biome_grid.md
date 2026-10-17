# Task 14c-06 — The biome grid and `WorldData.biome_at(x, z)`

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 1 of 14c.** **Needs:** 09, 04, 01.
**One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §6.2. Every runtime question "which biome is this?" (music, background, enemy pool, weather, ice/mud/low gravity) is answered by one O(1) lookup in a coarse grid built during generation.

**Facts about the tree this pack was written against** (Oct 14 snapshot, Godot 4.7.2, verified by running it):

| Item | Value in the real tree |
|---|---|
| World | 4,000 tall, `SEA_LEVEL` 3600, widths test 2,400 / small 9,000 / medium 13,000 / large 17,000 / massive 24,000 |
| Surface range | `WorldGenConfig.SURFACE_MIN` 3555 … `SURFACE_MAX` 3770 (= `Constants.MIN_SURFACE_Z` / `MAX_SURFACE_Z`) |
| Deep layer lines | depth below 3600: Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock (`WorldGenConfig.LAYER_DEPTHS`) |
| Pipeline | `scripts/world/gen/world_generator.gd` `PASS_SCRIPTS`; pass names are seeds (frozen); `GenRng.pass_seed(world_seed, pass_name)` per pass |
| `GEN_VERSION` | 5 before this pack, 6 after (bumped once, in task 09) |
| Tile ids | 0–96 used (walls 90–96). Block ids must stay ≤ 126: `WorldRenderer` packs 9 block ids × 7 bits into one int (`SMOOTH_KEY_BITS`), so 127 aliases air. Walls never enter that path. |
| Walls | 7 exist (90–96: dirt, stone, dark_stone, crystal, fungal, ash, void). The "arena walls 97–106" mentioned in the brief do **not** exist. |
| Missing paths | `cline_tasks/tools/run_tests.sh`, `cline_tasks/art_tools/` (incl. `make_wall_tiles.py`, `proto/biome_layout_proto.py`), the three layout prototype PNGs, `addons/` (MCP editor plugins). This pack ships its own runner (`cline_tasks_biomes/run_tests_biomes.sh`) and art script. |

| Item | Format |
|---|---|
| `WorldGrid.biome` (exists) | `PackedByteArray`, one surface-biome num per **column** (written by `biome_layout`) |
| `WorldGrid.biome_cells` (new) | `PackedByteArray`, one byte per **4 × 4-tile cell** (`BIOME_CELL`), column-major like `tiles`: `index = cx * cell_h + cz`, `cx = (x − min_x) / 4`, `cz = z / 4`. Value = biome num, 255 (`BIOME_NONE`) = unpainted. Medium: 3,250 × 1,000 = 3.25 MB |
| `WorldGrid.biome_at(x, z)` (new) | grid read, `BIOME_NONE` out of range or with no grid |
| `WorldData.biome_at(x, z)` / `biome_id_at(x, z)` (new) | the public API (num / string id, `""` for none). Measured 0.65–0.74 µs a call |
| Save | **nothing new**: `WorldData` regenerates the grid from seed + size + `GEN_VERSION` on every load, exactly like the tiles; player edits stay in the sparse overlay |

### What 14c paints (pass `biome_grid`, `p07_biome_grid.gd`)
- Every cell from the topsoil floor (`layer_lines[0]`, surface − 120) up to Space's `z_min` (3880): the column's surface biome. Near a border the cells follow the same z-wobble as the strata (`plans["biome_layout"]["wobble"]`), so the grid border is never straight either.
- Every cell at or above 3880: Space.
- Below the topsoil floor: `BIOME_NONE`. **Until 14d** paints the deep layers, callers fall back to the layer (`WorldData.layer_at`), exactly the 14a behaviour.
- Sky islands paint their own cells when they are stamped (task 05).

It reads only the frame (surface, layer lines, `grid.biome`), never tiles, and builds each cell column from runs (C++ appends): ~20 ms on Medium.

### The enemy-spawner hook (do NOT change the spawner here)
`scripts/combat/enemy_spawner.gd` already has `BIOME_POOLS` (biome name → enemy ids) and `_biome_for(tx, ty)`, which maps the **layer** to a pool name. Once this grid exists, `_biome_for` can ask `world.biome_at(tx, -ty)` and use the biome's `enemy_pool` (biomes.json). Task 18 (14l) does that upgrade; nothing here touches the spawner.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "var biome\|func layer_at\|func surface_at\|compute_hash" scripts/world/gen/world_grid.gd
grep -n "func surface_biome_at\|func _pick_biome\|func layer_at" scripts/world/world_data.gd
grep -n "BIOME_CELL\|BIOME_NONE\|BIOME_BORDER_WOBBLE" scripts/world/gen/worldgen_config.gd
grep -n "p06_biome_layout\|p03_layer_lines" scripts/world/gen/world_generator.gd
grep -n "_biome_for\|BIOME_POOLS" scripts/combat/enemy_spawner.gd | head -4
```

---

## STEP 1 — `scripts/world/gen/world_grid.gd`

(a) After `var layer_lines: Array[PackedInt32Array] = []`:
```gdscript

# Biome grid (tasks 14c/14d): one byte per BIOME_CELL x BIOME_CELL block of
# tiles, value = biome num (data/biomes.json), BIOME_NONE where no biome has
# been painted. Column-major like tiles: index = cx * cell_h + cz, with
# cx = (x - min_x) / CELL and cz = z / CELL. Rebuilt with the world from the
# seed; never saved. `biome` (above) stays the per-COLUMN surface biome.
var biome_cells: PackedByteArray = PackedByteArray()
var cell_w: int = 0
var cell_h: int = 0
```
(b) Before `func cave_category(`:
```gdscript
# Biome num at a tile, from the grid; BIOME_NONE when nothing is painted there
# (or the grid has not been built, e.g. a run with biome_grid switched off).
func biome_at(x: int, z: int) -> int:
	if biome_cells.is_empty() or not in_bounds(x, z):
		return WorldGenConfig.BIOME_NONE
	return biome_cells[((x - min_x) / WorldGenConfig.BIOME_CELL) * cell_h + z / WorldGenConfig.BIOME_CELL]
```
`compute_hash()` is **not** changed (the world hash stays tiles/meta/walls/frame); the biome grid has its own determinism check (biome_probe B9).

## STEP 2 — `scripts/world/world_data.gd`

Before the comment `# Kept for SkyLayer, which reads it for the surface background.`:
```gdscript
# Biome num at a tile (data/biomes.json "num", task 14c), O(1) from the 4 x 4
# biome grid. WorldGenConfig.BIOME_NONE where nothing is painted (below the
# topsoil until task 14d). Music, backgrounds, enemy pools, weather and the
# runtime effects of task 14l read this.
func biome_at(x: int, z: int) -> int:
	return grid.biome_at(x, z)


# The biome's string id ("frostreach"), or "" for BIOME_NONE.
func biome_id_at(x: int, z: int) -> String:
	var n := biome_at(x, z)
	if n == WorldGenConfig.BIOME_NONE:
		return ""
	return BiomeData.id_of(n)
```

## STEP 3 — Create `scripts/world/gen/passes/p07_biome_grid.gd`

```gdscript
extends GenPass

# Pass 07 · Phase 2 · biome_grid  (PLANNER, task 14c)
# Allocates WorldGrid.biome_cells (one byte per 4 x 4 tiles, value = biome
# num, BIOME_NONE = unpainted) and paints what 14c knows:
#   - every cell from the topsoil floor up to the sky is its column's surface
#     biome (the topsoil strata and the air above the ground: what the player
#     stands in on the surface);
#   - every cell at or above Space's z_min is Space.
# Sky islands paint their own cells when pass sky_islands stamps them; 14d's
# passes paint the deep layers (roots, regions, pockets, set pieces, rifts).
# Below the topsoil floor stays BIOME_NONE until 14d, and WorldData.biome_at()
# then falls back to the layer (the 14a behaviour).
#
# Reads only the frame (surface, layer lines, grid.biome), never tiles. Built
# from runs per cell column (C++ appends), so it costs a few milliseconds.

var _runs: Dictionary = {}		# num -> PackedByteArray of cell_h copies


func _init() -> void:
	super("biome_grid", 2)


func run(grid: WorldGrid) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	grid.cell_w = (grid.width + cell - 1) / cell
	grid.cell_h = (grid.height + cell - 1) / cell
	var space_e := BiomeData.by_id("space")
	var space_num := int(space_e.get("num", WorldGenConfig.BIOME_NONE))
	var space_z := int((space_e.get("sky", {}) as Dictionary).get("z_min", grid.height))
	var space_cz := space_z / cell
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	var wob: PackedInt32Array = layout.get("wobble", PackedInt32Array())
	var reach := int(WorldGenConfig.BIOME_BORDER_WOBBLE) + cell
	var out := PackedByteArray()
	for ccx in grid.cell_w:
		var cx := mini(ccx * cell + cell / 2, grid.width - 1)
		var floor_cz := int(grid.layer_lines[0][cx]) / cell
		var own := int(grid.biome[cx])
		var col := PackedByteArray()
		var cz := 0
		cz = _run(col, cz, floor_cz + 1, WorldGenConfig.BIOME_NONE, grid.cell_h)
		var near := not wob.is_empty() and (int(grid.biome[maxi(cx - reach, 0)]) != own \
			or int(grid.biome[mini(cx + reach, grid.width - 1)]) != own)
		if near:
			# Near a border the cells follow the same z-wobble as the strata.
			while cz < space_cz:
				var z := mini(cz * cell + cell / 2, grid.height - 1)
				col.append(int(grid.biome[clampi(cx - wob[z], 0, grid.width - 1)]))
				cz += 1
		else:
			cz = _run(col, cz, space_cz, own, grid.cell_h)
		_run(col, cz, grid.cell_h, space_num, grid.cell_h)
		out.append_array(col)
	grid.biome_cells = out


func _run(col: PackedByteArray, cz: int, until: int, num: int, h: int) -> int:
	until = mini(until, h)
	if until <= cz:
		return cz
	if not _runs.has(num):
		var src := PackedByteArray()
		src.resize(h)
		src.fill(num)
		_runs[num] = src
	var src2: PackedByteArray = _runs[num]
	col.append_array(src2.slice(0, until - cz))
	return until
```

## STEP 4 — Register it after `layer_lines` (it needs the topsoil floor), before `fill_columns`

```gdscript
	preload("res://scripts/world/gen/passes/p03_layer_lines.gd"),
	# Task 14c: the 4 x 4 biome grid, from the frame only (before any tiles).
	preload("res://scripts/world/gen/passes/p07_biome_grid.gd"),
	preload("res://scripts/world/gen/passes/p04_fill_columns.gd"),
```

## CONSTRAINTS

- Tabs, not spaces, in GDScript and Python. Type every GDScript variable; `absf()` / `absi()`; warnings are errors.
- World generation: no `randf()` / `randi()`. Each pass uses its own `rng` / `GenRng.sub_seed(seed, k)` / `GenRng.hash3`. Pass names are frozen once shipped (they are seeds).
- A planner never reads `grid.tiles`. Stampers may.
- Never renumber a tile id, wall id, item id or biome `num`. Append only.
- Block (non-wall) tile ids stay ≤ `Constants.MAX_BLOCK_ID` (126).
- Biomes convert only `data/biomes.json` → `"convertible"` tiles (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits, liquids, well stone, bedrock and air are never replaced; boss arenas and Wells are never touched.
- Save format unchanged: the biome grid is rebuilt with the world from the seed; nothing new is saved.
- Do not touch combat, armor, bosses, renown, weapons, character creation, enemy animations, the wall-mining code, the cave carver's algorithm, ore logic, boss rooms, wells, entrances or the enemy spawner beyond the hooks named in this file.
- Do not lower any probe threshold. Where a probe line changes, this file says exactly which line and why.
- Never `sleep` in a command. Never edit `.godot/`.
- After adding a file with a new `class_name`, run `godot --headless --path . --import` once, or every script that uses the class fails to parse.
- Do not name a GDScript method `_set`, `_get`, `_init` (with arguments), `_notification` or any other `Object` virtual: `_set(a, b, c...)` fails with "function signature doesn't match the parent".

## VERIFY

```bash
godot --headless --path . --import
GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh worldgen_probe save_probe
```
- At the phase-1 check (after task 08): biome_probe **B9** (identical grid hash twice), **B17** (`biome_at` answers each span's biome at its surface, < 5 µs a call), **B18** (border wobble), **B20** (debug map) ok.
- worldgen 34 / 0, save 86 / 0 (no save change).

## COMMIT

```
Biomes 14c-06: biome grid (4x4 cells) and WorldData.biome_at / biome_id_at
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
