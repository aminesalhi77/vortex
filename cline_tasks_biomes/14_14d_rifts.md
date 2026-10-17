# Task 14d-14 — Hum Rifts

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c, tasks 10, 11 (and 13 so rifts respect arenas). **One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §4.4: "2–5 glowing violet cracks … the Vortex leaking upward … the natural candidate for the spreading 'evil' biome later".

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

**Reconciled with the tree:** the Wells end at the **Stonebeds floor** (`p19_wells`: `bottom = layer_lines[1] + 12`), not at the top of the Mouth as the design assumed. So a rift **starts at the bottom of a Well** (`RIFT_START_GAP` 6 under its bottom chamber) and runs straight down through every region to the **top of The Mouth** (`layer_lines[4]`). Same idea: the Wells are where the Vortex leaks up.

| Item | Value (biomes.json `hum_rifts.set_piece`) |
|---|---|
| Count | test 1, small 2, medium 3, large 4, massive 5 (capped by the 9 Wells); which Wells: seeded shuffle |
| Width | 20–30 |
| Path | x(z) = well x + noise(z) × 90 (period 260), eased in over the first `RIFT_EASE` (150) tiles so a rift leaves its Well straight down. `rift_x()` is the one definition (planner, stamper, probe) |
| Blocks | inside the rift's cells, convertible rock becomes voidstone 35% / void_crystal 10% (veins; the rest stays host rock) |
| Grid | painted over regions and roots, **never** over a boss set piece |
| Later | `"spreads"` stays false; a later pack may make rifts the seed of the spreading biome |

---

## STEP 0 — INVESTIGATE

```bash
grep -n "func _wells" -A12 scripts/world/gen/passes/p13_cave_plan.gd
grep -n "WELL_BOTTOM_ROOM\|RIFT_" scripts/world/gen/worldgen_config.gd
grep -n "RIFTS\.\|_rifts" scripts/world/gen/passes/p22_biome_convert.gd | head -4
```

---

## STEP 1 — Create `scripts/world/gen/passes/p13b_hum_rifts.gd`

(If task 10 created it as a dependency of `p22`, check it matches.)

```gdscript
extends GenPass

# Pass 13b · Phase 4 · hum_rifts  (PLANNER, task 14d)
# The Vortex leaking upward (14_biomes_UPDATED.md section 4.4): 2/3/4/5 glowing
# violet cracks (by world size, data/biomes.json "hum_rifts") that leave the
# bottom of a Well (the Wells end at the Stonebeds floor in this tree) and run
# straight down through every region to the top of The Mouth, 20-30 wide,
# wobbling +-90. Which Wells get one is drawn from the seed.
#
# Writes plans["hum_rifts"] = {"rifts": [[well_index, x_well, z_top, z_bottom,
# half_width, seed]...]} and paints the rift cells (over regions and roots,
# never over a set piece). biome_convert threads voidstone / void_crystal veins
# through the rock inside them. rift_x() is the one definition of the path, so
# the planner, the stamper and the probe agree on every z.


func _init() -> void:
	super("hum_rifts", 4)


static func rift_noise(rift: Array) -> FastNoiseLite:
	var e := BiomeData.by_id("hum_rifts")
	var n := FastNoiseLite.new()
	n.seed = GenRng.noise_seed(int(rift[5]), 1)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / float((e["set_piece"] as Dictionary)["wobble_period"])
	n.fractal_octaves = 2
	return n


# Centre x of a rift at z (z_bottom <= z <= z_top).
static func rift_x(rift: Array, z: int, n: FastNoiseLite) -> int:
	var e := BiomeData.by_id("hum_rifts")
	var wobble := float((e["set_piece"] as Dictionary)["wobble"])
	var ease := clampf(float(int(rift[2]) - z) / WorldGenConfig.RIFT_EASE, 0.0, 1.0)
	return int(rift[1]) + roundi(n.get_noise_1d(float(z)) * wobble * ease)


func run(grid: WorldGrid) -> void:
	var e := BiomeData.by_id("hum_rifts")
	if e.is_empty() or grid.biome_cells.is_empty() or not grid.plans.has("cave_plan"):
		return
	var sp: Dictionary = e["set_piece"]
	var wells: Array = grid.plans["cave_plan"].get("wells", [])
	var count := mini(BiomeData.count_for(e, grid.size_name), wells.size())
	var order: Array[int] = []
	for i in wells.size():
		order.append(i)
	var r := RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(seed, 1)
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t := order[i]
		order[i] = order[j]
		order[j] = t
	var wr: Array = sp["width"]
	var rifts: Array = []
	var protect := {}
	for se: Dictionary in BiomeData.of_kind("set_piece"):
		if (se["set_piece"] as Dictionary).has("boss_room"):
			protect[int(se["num"])] = true
	for k in count:
		var wi := order[k]
		var w: Array = wells[wi]
		var x := int(w[0])
		var top := int(w[1]) - WorldGenConfig.WELL_BOTTOM_ROOM.y - WorldGenConfig.RIFT_START_GAP
		var bottom: int = grid.layer_lines[grid.layer_lines.size() - 1][x + grid.half_width]
		var half := r.randi_range(int(wr[0]), int(wr[1])) / 2
		var rift := [wi, x, top, bottom, half, GenRng.sub_seed(seed, 100 + wi)]
		rifts.append(rift)
		_paint(grid, rift, int(e["num"]), protect)
	grid.plans["hum_rifts"] = {"rifts": rifts}


static func _paint(grid: WorldGrid, rift: Array, num: int, protect: Dictionary) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	var n := rift_noise(rift)
	var half := int(rift[4])
	for ccz in range(maxi(int(rift[3]) / cell, 0), mini(int(rift[2]) / cell + 1, grid.cell_h)):
		var z := ccz * cell + cell / 2
		var xc := rift_x(rift, z, n)
		for ccx in range(maxi((xc - half - grid.min_x) / cell, 0), mini((xc + half - grid.min_x) / cell + 1, grid.cell_w)):
			var i := ccx * grid.cell_h + ccz
			if protect.has(int(grid.biome_cells[i])):
				continue
			grid.biome_cells[i] = num
```

## STEP 2 — Register it after `set_pieces`, before `layer_pockets`

```gdscript
	preload("res://scripts/world/gen/passes/p13a_set_pieces.gd"),
	preload("res://scripts/world/gen/passes/p13b_hum_rifts.gd"),
	preload("res://scripts/world/gen/passes/p13c_layer_pockets.gd"),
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
BIOME_MIN=29 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe ore_probe worldgen_probe
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium
```
- biome_probe **B27** ("3 Hum Rifts (want 3), each from a Well's bottom down to The Mouth, continuous" on Medium; 2 on Small).
- The map: violet lines from three of the white Well shafts down to the Mouth.

## COMMIT

```
Biomes 14d-14: hum_rifts pass (void veins from a Well's bottom to The Mouth)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
