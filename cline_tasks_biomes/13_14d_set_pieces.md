# Task 14d-13 — Set pieces: the boss arenas' and the Wells' own biomes

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c, tasks 10, 11. **One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §4.4.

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

### Reconciling the design with the real tree
The design "reserves rectangles" for 10 boss arenas + the Nine Wells + the Hum Rifts. **The arenas and the Wells already exist**: `p13_cave_plan` plans 11 arenas (`WorldGenConfig.BOSS_ROOMS`) and the 9 Wells; `p18_boss_rooms` and `p19_wells` carve them. Biomes must not move, re-reserve or overwrite them. So this pass **reads** their positions from `plans["cave_plan"]` and only **labels** them:

| Set piece (num) | Real arena (`WorldGenConfig.BOSS_ROOMS`) | Arena depth | Host region | Label size | Boss |
|---|---|---|---|---|---|
| Throne of the Buried King (46) | `buried_king` (throne) | 540 | stoneworks, bone_pits | 180 × 80 | The Buried King (main 1) |
| Iron Forge (47) | `iron_congregation` (forge) | 400 | old_mines | 160 × 70 | The Iron Congregation (optional) |
| Choir Sanctum (48) | `the_choir` (choir) | 1200 | singing_hollows | 220 × 110 | The Choir (main 2) |
| Forgotten Vault (49) | `forgotten_king` (secret) | 1320 | shardfields | 130 × 60 | Forgotten King of Crystal (optional) |
| The Drowned Sea (50) | `drowned_choir_below` (flooded) | 1040 | prism_lakes | 800 × 170 | The Drowned Choir-Below (optional) |
| Rotmother's Hive (51) | `the_rotmother` (rot) | 2160 | rot_marsh | 220 × 120 | The Rotmother (main 3) |
| Hive Mother's Nest (52) | `hive_mother` (hive) | 1760 | chitin_hive | 150 × 80 | Hive Mother (optional) |
| Keeper's Bridge (53) | `mouths_keeper` (bridge) | 3080 | magma_sea | 400 × 120 | The Mouth's Keeper (main 4) |
| Singed Chamber (54) | `singed_one` (magma) | 2920 | magma_sea, cinder_wastes | 170 × 90 | The Singed One (optional) |
| The Throat (55) | `the_mouth` (final) | 3560 | silent_expanse | 320 × 160 | The Mouth (main 5) |
| The Nine Wells (56) | the 9 Wells (`cave_plan` wells) | surface → Stonebeds floor | — | shaft ± 8 | — |
| Hum Rifts (57) | — (task 14) | Stonebeds floor → The Mouth | — | [20, 30] wide | — |

| Design said | Real tree | This pack |
|---|---|---|
| 10 boss set pieces | 11 arenas (also `first_visitor`, depth 3440) | 10 set pieces as designed; The First Visitor's arena keeps the Silent Expanse label (the design lists it as "The Mouth, special") |
| Depths per the design's layer table | Real arena depths (`BOSS_ROOMS`, ×0.4 of the spec) | Real depths; every arena is already in the layer its host region belongs to |
| The Drowned Sea: an 800 × 170 sea at the Crystal/Fungal boundary | `drowned_choir_below`, a flooded arena 120 × 40 at depth 1040 (mid-Crystal) | The 800 × 170 label is centred on that arena, host Prism Lakes; 14f floods it |
| Stonebeds set pieces "under a Verdant stretch, never inside a root" | Arena x comes from `cave_plan`'s seeded slots, independent of biomes | **Not enforced** (it would mean moving arenas). A root never converts inside an arena anyway. |
| Nine Wells at the top of the Mouth | Wells are shafts from the surface to the **Stonebeds floor** (`p19_wells`, decision D4) | Labelled where they are; the Hum Rifts (task 14) continue from a Well's bottom down to The Mouth |

### What the pass does (`set_pieces`, `p13a_set_pieces.gd`)
1. For every set piece with a `boss_room`: a rectangle centred on the arena, `size` from biomes.json but at least the arena + 10 on each side; painted with the set piece's num.
2. Its **host region** (first `host` listed) is pulled around it: cells within `SET_PIECE_HALO` (120 × 40) of the rectangle that are regions **of the same layer** become the host (roots and other set pieces are left). So The Choir always sings in a Singing Hollows.
3. Each Well's shaft (x ± `half_width` 8, from the bottom chamber to above the posts) becomes The Nine Wells.
4. `biome_convert` never converts inside a set-piece cell; `p41_walls` keeps the layer's wall inside every rectangle (task 10). **Arenas and Wells are tile-for-tile what 14e made** (B30).

Ore bias note: the ore passes run before `cave_plan`, so they see the region map *before* the halos (a halo is at most 120 tiles each side; the bias still applies to the bulk of every region).

---

## STEP 0 — INVESTIGATE

```bash
grep -n "BOSS_ROOMS" -A13 scripts/world/gen/worldgen_config.gd | head -16
grep -n "func _boss_rooms\|func _wells" -A3 scripts/world/gen/passes/p13_cave_plan.gd
grep -n "SET_PIECE_HALO\|WELL_BOTTOM_ROOM\|WELL_PILLAR_HEIGHT" scripts/world/gen/worldgen_config.gd
grep -n "protect" scripts/world/gen/passes/p22_biome_convert.gd | head -3
```
Expected: 11 `BOSS_ROOMS` rows `[id, depth, half_w, half_h, kind]`; cave_plan rows `[id, x, z_floor, half_w, half_h, kind]` and wells `[x, bottom_z, seed]`.

---

## STEP 1 — Create `scripts/world/gen/passes/p13a_set_pieces.gd`

```gdscript
extends GenPass

# Pass 13a · Phase 4 · set_pieces  (PLANNER, task 14d)
# Gives the boss arenas and the Nine Wells their own biome, without moving or
# carving anything: the arenas and the wells are built by the existing passes
# (cave_plan plans them; boss_rooms and wells carve them). This pass reads
# their positions from plans["cave_plan"] and
#   - paints each set piece's rectangle (data/biomes.json size, at least the
#     arena plus 20) with the set piece's biome, centred on the arena;
#   - pulls the set piece's HOST region around it: cells of the same layer's
#     regions within SET_PIECE_HALO of the rectangle become the first host
#     listed (Choir Sanctum sits in Singing Hollows, Rotmother's Hive in a Rot
#     Marsh...), roots excepted;
#   - paints each Well's shaft (x +- half_width, from its bottom to the surface)
#     as The Nine Wells.
# biome_convert never converts inside a set piece, so arenas and wells keep
# exactly the rock their passes gave them ("biomes must not overwrite boss
# rooms").
#
# Writes plans["set_pieces"] = {"rects": [[num, x0, z0, x1, z1, boss_room_id]...],
#   "wells": [[x0, z0, x1, z1]...]}. Reads the cave plan + frame, never tiles.


func _init() -> void:
	super("set_pieces", 4)


func run(grid: WorldGrid) -> void:
	if grid.biome_cells.is_empty() or not grid.plans.has("cave_plan"):
		return
	var cave: Dictionary = grid.plans["cave_plan"]
	var rooms := {}
	for b: Array in cave.get("boss_rooms", []):
		rooms[str(b[0])] = b
	var region_nums := {}
	for e: Dictionary in BiomeData.of_kind("region"):
		region_nums[int(e["num"])] = str((e["region"] as Dictionary)["layer"])
	var rects: Array = []
	for e: Dictionary in BiomeData.of_kind("set_piece"):
		var sp: Dictionary = e["set_piece"]
		if not sp.has("boss_room"):
			continue
		var room_id := str(sp["boss_room"])
		if not rooms.has(room_id):
			continue
		var b: Array = rooms[room_id]
		var x := int(b[1])
		var half_w := int(b[3])
		var half_h := int(b[4])
		var zc := int(b[2]) + half_h
		var size: Array = sp["size"]
		var hw := maxi(int(size[0]) / 2, half_w + 10)
		var hh := maxi(int(size[1]) / 2, half_h + 10)
		var rect := [int(e["num"]), x - hw, zc - hh, x + hw, zc + hh, room_id]
		rects.append(rect)
		# The host region around it (first host listed), regions only.
		var hosts: Array = sp.get("host", [])
		if not hosts.is_empty() and BiomeData.has(str(hosts[0])):
			var host := BiomeData.num_of(str(hosts[0]))
			var layer := str((BiomeData.by_num(host)["region"] as Dictionary)["layer"])
			_paint(grid, x - hw - WorldGenConfig.SET_PIECE_HALO.x, zc - hh - WorldGenConfig.SET_PIECE_HALO.y,
				x + hw + WorldGenConfig.SET_PIECE_HALO.x, zc + hh + WorldGenConfig.SET_PIECE_HALO.y, host, region_nums, layer)
	for rect: Array in rects:
		_paint(grid, int(rect[1]), int(rect[2]), int(rect[3]), int(rect[4]), int(rect[0]), {}, "")
	var wells: Array = []
	var wells_e := BiomeData.by_id("nine_wells")
	if not wells_e.is_empty():
		var wh := int((wells_e["set_piece"] as Dictionary).get("half_width", 8))
		for w: Array in cave.get("wells", []):
			var wx := int(w[0])
			var top := grid.surface_at(wx) + WorldGenConfig.WELL_PILLAR_HEIGHT + 2
			var r2 := [wx - wh, int(w[1]) - WorldGenConfig.WELL_BOTTOM_ROOM.y, wx + wh, top]
			wells.append(r2)
			_paint(grid, int(r2[0]), int(r2[1]), int(r2[2]), int(r2[3]), int(wells_e["num"]), {}, "")
	grid.plans["set_pieces"] = {"rects": rects, "wells": wells}


# Paint a tile rectangle into the grid. With `only` non-empty, only cells whose
# current num is a region of layer `layer` are repainted (the host halo).
static func _paint(grid: WorldGrid, x0: int, z0: int, x1: int, z1: int, num: int, only: Dictionary, layer: String) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	for ccx in range(maxi((x0 - grid.min_x) / cell, 0), mini((x1 - grid.min_x) / cell + 1, grid.cell_w)):
		for ccz in range(maxi(z0 / cell, 0), mini(z1 / cell + 1, grid.cell_h)):
			var i := ccx * grid.cell_h + ccz
			if not only.is_empty():
				var cur := int(grid.biome_cells[i])
				if not only.has(cur) or str(only[cur]) != layer:
					continue
			grid.biome_cells[i] = num
```

## STEP 2 — Register it right after `cave_plan`

```gdscript
	preload("res://scripts/world/gen/passes/p13_cave_plan.gd"),
	# Task 14d: set pieces, Hum Rifts and pockets read the cave plan (arenas,
	# wells) and paint the biome grid before any worm reads its cave style.
	preload("res://scripts/world/gen/passes/p13a_set_pieces.gd"),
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
BIOME_MIN=28 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe worldgen_probe lighting_probe
```
- biome_probe **B26** (10 set pieces + 9 Wells, once each, no overlaps, inside their host) and **B30** (every set-piece tile identical with `biome_convert` on and off: "0 of ~110,000 cells differ") ok.
- worldgen 34 / 0: W28 (11 arenas on solid floors), W29 (Mouth chamber, sealed room), W29c (wells) unchanged.

## COMMIT

```
Biomes 14d-13: set_pieces pass (arena and Well biomes, host-region halos)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
