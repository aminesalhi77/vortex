# Task 14d-12 — The 8 pocket biomes

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c, tasks 10 (biome_convert stamps pockets) and 11. Tasks 13/14 come after; once they are registered (before this pass in the pipeline) pockets avoid their set pieces and rifts automatically. **One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §4.3.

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

Pass `layer_pockets` (`p13c_layer_pockets.gd`): ellipses 80–160 × 44–80 tiles, `round(world width / 2600 × per_2600)` of each kind (Medium: 5 each, Small: 3, Test: 1), ≥ `min_gap` (300) from any other pocket of the same layer (overlapping in z), kept `POCKET_LAYER_MARGIN` (12) inside their layer, **never inside a root, a set piece or a Hum Rift** (centre and 8 rim points checked on the grid; then the ellipse is painted over region cells only, so anything the rim points missed keeps its cells). `POCKET_TRIES` (40) attempts each; a pocket that finds no room is dropped. It runs after `cave_plan`, `set_pieces` and `hum_rifts` so it can see them.

| Pocket (num) | Layer | Shell | Core | Liquid (14f) | Wall |
|---|---|---|---|---|---|
| Marble Vaults (38) | stonebeds | marble 100% | marble 85%, limestone 15% | — | marble_wall |
| Limestone Grottos (39) | stonebeds | limestone 100% | limestone 100% | water | limestone_wall |
| Geode Halls (40) | crystal | geode 100% | amethyst 100% | — | — |
| Quartz Gardens (41) | crystal | glowing_quartz 70%, crystal_rock 30% | glowing_quartz 60%, crystal_formation 40% | — | — |
| Spore Groves (42) | fungal | spore_block 100% | spore_block 80%, glow_mushroom 20% | — | — |
| Mycelium Lakes (43) | fungal | mycelium 100% | mycelium 70%, spore_soil 30% | water | — |
| Basalt Pools (44) | ash | basalt 100% | basalt 100% | hot_water | basalwall |
| Magma Pockets (45) | ash | magma_rock 100% | magma_rock 80%, obsidian_block 20% | lava | obsidian_wall |

`biome_convert` (task 10) stamps them: shell on the outer 28% of the ellipse (`SHELL` 0.72), core inside, convertible rock only, and only cells that still hold the pocket's num. Gem-class blocks (geode, amethyst, glowing quartz) go through the gem queue (OR08). Liquids are recorded for 14f, not placed.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "POCKET_" scripts/world/gen/worldgen_config.gd
grep -n "_pockets\|layer_pockets" scripts/world/gen/passes/p22_biome_convert.gd scripts/world/gen/passes/p41_walls.gd | head
grep -n "p13_cave_plan\|p13a\|p13b" scripts/world/gen/world_generator.gd
```

---

## STEP 1 — Create `scripts/world/gen/passes/p13c_layer_pockets.gd`

```gdscript
extends GenPass

# Pass 13c · Phase 4 · layer_pockets  (PLANNER, task 14d)
# Small mini-biomes inside the deep layers (14_biomes_UPDATED.md section 4.3):
# ellipses 80-160 x 44-80 tiles, ~1 per 2,600 tiles of world width per kind,
# >= min_gap from any other pocket of the same layer, never inside a root, a
# set piece or a Hum Rift (checked on the biome grid: centre and 8 rim points).
# Kinds and blocks come from data/biomes.json ("kind": "pocket"); their shell
# and core blocks are stamped by biome_convert; their liquid (water, hot water,
# lava) is recorded for task 14f.
#
# Writes plans["layer_pockets"] = {"pockets": [[num, x, z, half_w, half_h, seed]...]}
# and paints the ellipses into WorldGrid.biome_cells. Runs after set_pieces and
# hum_rifts so it can avoid them. Reads the frame and the grid, never tiles.

const LAYER := preload("res://scripts/world/gen/passes/p08_underground_regions.gd")


func _init() -> void:
	super("layer_pockets", 4)


func run(grid: WorldGrid) -> void:
	if grid.biome_cells.is_empty():
		return
	var blocked := {}
	for kind: String in ["root", "set_piece"]:
		for e: Dictionary in BiomeData.of_kind(kind):
			blocked[int(e["num"])] = true
	var placed: Array = []
	var pi := 0
	for e: Dictionary in BiomeData.of_kind("pocket"):
		var pk: Dictionary = e["pocket"]
		var layer := WorldGenConfig.LAYER_NAMES.find(str(pk["layer"]))
		var n := maxi(roundi(float(grid.width) / 2600.0 * float(pk["per_2600"])), 1)
		var size: Array = pk["size"]
		for k in n:
			var r := RandomNumberGenerator.new()
			r.seed = GenRng.sub_seed(GenRng.sub_seed(seed, int(e["num"])), k)
			pi += 1
			for attempt in WorldGenConfig.POCKET_TRIES:
				var hw := r.randi_range(int(size[0][0]), int(size[0][1])) / 2
				var hh := r.randi_range(int(size[1][0]), int(size[1][1])) / 2
				var x := r.randi_range(grid.min_x + hw + 50, grid.max_x - hw - 50)
				var cx := x + grid.half_width
				var ls: Vector2i = LAYER.layer_span(grid, layer, cx)
				var lo := ls.x + hh + WorldGenConfig.POCKET_LAYER_MARGIN
				var hi := ls.y - hh - WorldGenConfig.POCKET_LAYER_MARGIN
				if hi <= lo:
					continue
				var z := r.randi_range(lo, hi)
				if not _clear(grid, x, z, hw, hh, blocked):
					continue
				var far := true
				for p: Array in placed:
					if int(p[6]) == layer and absi(int(p[1]) - x) < int(pk["min_gap"]) + hw + int(p[3]):
						far = false
						break
				if not far:
					continue
				placed.append([int(e["num"]), x, z, hw, hh, GenRng.sub_seed(seed, 9000 + pi), layer])
				_paint(grid, x, z, hw, hh, int(e["num"]), blocked)
				break
	var out: Array = []
	for p2: Array in placed:
		out.append(p2.slice(0, 6))
	grid.plans["layer_pockets"] = {"pockets": out}


static func _clear(grid: WorldGrid, x: int, z: int, hw: int, hh: int, blocked: Dictionary) -> bool:
	for p: Vector2i in [Vector2i(0, 0), Vector2i(hw, 0), Vector2i(-hw, 0), Vector2i(0, hh), Vector2i(0, -hh),
			Vector2i(hw * 7 / 10, hh * 7 / 10), Vector2i(-hw * 7 / 10, hh * 7 / 10),
			Vector2i(hw * 7 / 10, -hh * 7 / 10), Vector2i(-hw * 7 / 10, -hh * 7 / 10)]:
		var n := grid.biome_at(x + p.x, z + p.y)
		if blocked.has(n) or n == BiomeData.num_of("hum_rifts"):
			return false
	return true


# Paints the ellipse over region cells only: a root, set piece or rift the
# rim points missed keeps its cells (and biome_convert only converts cells that
# hold the pocket's num).
static func _paint(grid: WorldGrid, x: int, z: int, hw: int, hh: int, num: int, blocked: Dictionary) -> void:
	var rift := BiomeData.num_of("hum_rifts")
	var cell := WorldGenConfig.BIOME_CELL
	for ccx in range(maxi((x - hw - grid.min_x) / cell, 0), mini((x + hw - grid.min_x) / cell + 1, grid.cell_w)):
		var px := grid.min_x + ccx * cell + cell / 2
		var u := float(px - x) / float(hw)
		for ccz in range(maxi((z - hh) / cell, 0), mini((z + hh) / cell + 1, grid.cell_h)):
			var v := float(ccz * cell + cell / 2 - z) / float(hh)
			var i := ccx * grid.cell_h + ccz
			var cur := int(grid.biome_cells[i])
			if u * u + v * v <= 1.0 and not blocked.has(cur) and cur != rift:
				grid.biome_cells[i] = num
```

## STEP 2 — Register it after `cave_plan` (and after `set_pieces` / `hum_rifts` when they exist)

```gdscript
	preload("res://scripts/world/gen/passes/p13_cave_plan.gd"),
	preload("res://scripts/world/gen/passes/p13a_set_pieces.gd"),
	preload("res://scripts/world/gen/passes/p13b_hum_rifts.gd"),
	preload("res://scripts/world/gen/passes/p13c_layer_pockets.gd"),
	preload("res://scripts/world/gen/passes/p14_small_holes.gd"),
```
(Leave out the lines of passes not yet built.)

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
BIOME_MIN=26 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe ore_probe worldgen_probe lighting_probe
```
- biome_probe **B25** ok ("N pockets, every kind present (8 of 8) …"). 26 / 0 if 10–11 are in and 13/14 are not.
- ore 28 / 1 (OR04 gem layers: Geode Halls / Quartz Gardens are in the Crystal layer; OR08 single-type).

## COMMIT

```
Biomes 14d-12: layer_pockets pass (8 pocket biomes)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
