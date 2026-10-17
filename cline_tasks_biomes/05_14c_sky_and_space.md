# Task 14c-05 — Sky islands and Space

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 3 of 14c.** **Needs:** 09 (the sky blocks 100–106), 04, 01, 02 (heights: islands keep clear of the ground), 06 (grid: islands paint their cells).
**One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §5. The sky is Z 3600–4000 above the average surface; this task fills it with:

| Zone | Content | Rules (biomes.json `sky_islands` / `space`) |
|---|---|---|
| Sky islands, tops in Z 3700–3840 | `aether_grass` skin, 3 rows of `aether_soil`, a `skystone` core and rounded underside | 2 / 5 / 8 / 11 / 15 islands (test/small/medium/large/massive), spread evenly over the **land** (never above an ocean span, ≥ 360 from the edges), ±200 jitter, widths 40–90, 10–22 thick, ≥ 150 apart, bottom ≥ 40 above the highest ground under it (an island over a Crag steps sideways). Every 3rd island: a small shrine (9-wide `skystone_brick` floor, two brick posts with `starbrass_plate` caps and lintel, a `sunglass` lamp). ~40%: a `rain_cloud` basin 7–11 wide, 2 deep (14f fills it with water). |
| Space, Z ≥ 3880 | Empty; ~0.6 drifting `skystone` shards per 1,000 columns, 3–8 tiles each | Low gravity is runtime (task 18). |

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

### Blocks this needs, all new tile ids from task 09 (art already in `assets/tiles/vortex/`)
`T_AETHER_GRASS` 100, `T_AETHER_SOIL` 101, `T_SKYSTONE` 102, `T_SKYSTONE_BRICK` 103, `T_STARBRASS_PLATE` 104, `T_SUNGLASS` 105 (emits light, `TileGenerator.EMISSION`), `T_RAIN_CLOUD` 106. Without ids the islands could not be placed at all.

### Things that stay correct with islands in the sky (checked)
- `p40_finalize` and `WorldData.get_top_solid_z()` scan down from `surface + ABOVE_SURFACE_HEADROOM` (16): islands ≥ 100 tiles up are never mistaken for the ground (spawn, trees, top-Z).
- `p41_walls` places no wall above `surface − WALL_TOP_GAP`: islands have no backdrop walls.
- `ore_probe` OR06 (no ore above the surface): islands carry no ore. Sunstone's sky veins (D14b-8) stay deferred to 14j.
- The pass writes only into air cells.

The plan (positions, sizes, flags) is decided from config + frame (surface, biome spans) only, then stamped; each island has its own sub-seed. Island cells are painted Sky Islands (num 7) in the biome grid; every cell from `space.z_min` up is Space (num 8, painted by task 06).

---

## STEP 0 — INVESTIGATE

```bash
grep -n "T_AETHER_GRASS\|T_SKYSTONE \|T_SUNGLASS\|T_RAIN_CLOUD" scripts/core/constants.gd
grep -n "T_SUNGLASS" scripts/world/tile_generator.gd
grep -n "ABOVE_SURFACE_HEADROOM\|SKY_ISLAND_CLEARANCE" scripts/world/gen/worldgen_config.gd
grep -n "surface + WorldGenConfig.ABOVE_SURFACE_HEADROOM\|ABOVE_SURFACE_HEADROOM" scripts/world/gen/passes/p40_finalize.gd scripts/world/world_data.gd
python3 -c "import json;d={b['id']:b for b in json.load(open('data/biomes.json'))['biomes']};print(d['sky_islands']['sky']['count'], d['space']['sky']['z_min'])"
```

---

## STEP 1 — Create `scripts/world/gen/passes/p36_sky_islands.gd`

```gdscript
extends GenPass

# Pass 36 · Phase 9 · sky_islands  (PLANNER + STAMPER, task 14c)
# Floating islands in the Sky band and drifting shards in Space
# (14_biomes_UPDATED.md section 5; numbers in data/biomes.json, entries
# "sky_islands" and "space").
#
# Islands: count per world size, spread evenly over the LAND (never above an
# ocean span) with +-jitter, >= min_gap apart, widths 40-90, tops inside
# z 3700-3840, bottoms >= SKY_ISLAND_CLEARANCE above the highest ground under
# them (an island over a Crag moves sideways, never into the mountain).
# Each island: aether_grass skin, aether_soil, a skystone core and underside.
# Every 3rd island carries a small skystone_brick shrine with starbrass_plate
# trim and a sunglass lamp (the lamp is EMISSION in TileGenerator); some get a
# rain_cloud basin (14f fills it with water).
# Space: a few 3-8 tile skystone shards above space.z_min.
#
# The plan (positions, sizes, flags) is decided from config + frame only
# (surface, biome spans), then stamped; only cells that are air are written.
# The island cells are painted Sky Islands in WorldGrid.biome_cells.

const G_ISLANDS := 1
const G_SHARDS := 2


func _init() -> void:
	super("sky_islands", 9)


func _rng(group: int, i: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(GenRng.sub_seed(seed, group), i)
	return r


func run(grid: WorldGrid) -> void:
	var isl_e := BiomeData.by_id("sky_islands")
	var sp_e := BiomeData.by_id("space")
	if isl_e.is_empty():
		return
	var sky: Dictionary = isl_e["sky"]
	var plan := {"islands": _plan_islands(grid, isl_e), "shards": _plan_shards(grid, sp_e)}
	grid.plans["sky_islands"] = plan
	var blocks: Dictionary = sky["blocks"]
	var num := int(isl_e["num"])
	for isl: Array in plan["islands"]:
		_stamp_island(grid, isl, blocks, num)
	if not sp_e.is_empty():
		var shard_tile := BiomeData.tile(str((sp_e["sky"] as Dictionary)["block"]))
		for sh: Array in plan["shards"]:
			_stamp_shard(grid, sh, shard_tile)


# [x_centre, half_width, top_z, thickness, shrine 0/1, pool 0/1, seed]
func _plan_islands(grid: WorldGrid, e: Dictionary) -> Array:
	var sky: Dictionary = e["sky"]
	var count := BiomeData.count_for(e, grid.size_name)
	var zr: Array = sky["z"]
	var z_lo := int(zr[0])
	var z_hi := int(zr[1])
	var wr: Array = sky["width"]
	var tr: Array = sky["thickness"]
	var gap := int(sky["min_gap"])
	var jitter := int(sky["jitter"])
	var margin := int(sky["edge_margin"])
	var shrine_every := maxi(int(sky["shrine_every"]), 1)
	var pool_chance := float(sky["pool_chance"])
	var land := _land_columns(grid, margin)
	var out: Array = []
	if count <= 0 or land.size() < 2:
		return out
	var slot := float(land.size()) / float(count)
	for i in count:
		var r := _rng(G_ISLANDS, i)
		var half := r.randi_range(int(wr[0]), int(wr[1])) / 2
		var thick := r.randi_range(int(tr[0]), int(tr[1]))
		var k := clampi(roundi(slot * (float(i) + 0.5)) + r.randi_range(-jitter, jitter), half, land.size() - 1 - half)
		var placed := false
		# Try the slot, then step sideways (over land only) until it fits.
		for attempt in 24:
			# 0, +37, -37, +74, -74, ... columns of land from the slot.
			var off := ((attempt + 1) / 2) * 37 * (1 if attempt % 2 == 1 else -1)
			var kk := clampi(k + off, half, land.size() - 1 - half)
			var x := int(land[kk])
			if int(land[kk - half]) != x - half or int(land[kk + half]) != x + half:
				continue		# the island would straddle an ocean or the world edge
			var far := true
			for o: Array in out:
				if absi(int(o[0]) - x) < int(o[1]) + half + gap:
					far = false
					break
			if not far:
				continue
			var ground := WorldGenConfig.SEA_LEVEL
			for xx in range(x - half, x + half + 1):
				ground = maxi(ground, grid.surface[xx + grid.half_width])
			var top_min := ground + WorldGenConfig.SKY_ISLAND_CLEARANCE + thick
			var top := r.randi_range(maxi(z_lo + thick, top_min), maxi(z_hi, top_min))
			if top > z_hi:
				continue
			out.append([x, half, top, thick, 1 if i % shrine_every == shrine_every - 1 else 0,
				1 if r.randf() < pool_chance else 0, GenRng.sub_seed(seed, 1000 + i)])
			placed = true
			break
		if not placed:
			push_warning("[WorldGen] sky_islands: island %d found no room (seed %d)" % [i, grid.seed_value])
	return out


# Columns that are land (not an ocean span) and at least `margin` from either
# world edge, in x order.
func _land_columns(grid: WorldGrid, margin: int) -> PackedInt32Array:
	var ocean := BiomeData.num_of("ocean")
	var out := PackedInt32Array()
	for cx in range(margin, grid.width - margin):
		if int(grid.biome[cx]) != ocean:
			out.append(cx - grid.half_width)
	return out


# [x, z, tiles, seed]
func _plan_shards(grid: WorldGrid, e: Dictionary) -> Array:
	var out: Array = []
	if e.is_empty():
		return out
	var sp: Dictionary = e["sky"]
	var n := roundi(float(grid.width) / 1000.0 * float(sp["shards_per_1000"]))
	var sr: Array = sp["shard_size"]
	var margin := int(sp["edge_margin"])
	for i in n:
		var r := _rng(G_SHARDS, i)
		out.append([r.randi_range(grid.min_x + margin, grid.max_x - margin),
			r.randi_range(int(sp["z_min"]) + 8, grid.height - 6),
			r.randi_range(int(sr[0]), int(sr[1])), GenRng.sub_seed(seed, 5000 + i)])
	return out


func _stamp_island(grid: WorldGrid, isl: Array, blocks: Dictionary, num: int) -> void:
	var x0 := int(isl[0])
	var half := int(isl[1])
	var top := int(isl[2])
	var thick := int(isl[3])
	var r := RandomNumberGenerator.new()
	r.seed = int(isl[6])
	var grass := BiomeData.tile(str(blocks["top"]))
	var soil := BiomeData.tile(str(blocks["soil"]))
	var core := BiomeData.tile(str(blocks["core"]))
	var bump := FastNoiseLite.new()
	bump.seed = GenRng.noise_seed(int(isl[6]), 1)
	bump.frequency = 1.0 / 14.0
	var tops := PackedInt32Array()
	for dx in range(-half, half + 1):
		var u := float(dx) / float(maxi(half, 1))
		var curve := 1.0 - u * u
		var t := top - roundi((1.0 - curve) * 3.0) + roundi(bump.get_noise_1d(float(x0 + dx)) * 1.5)
		var bottom := top - roundi(float(thick) * pow(maxf(curve, 0.0), 0.7)) - roundi(absf(bump.get_noise_1d(float(x0 + dx) * 2.3)) * 3.0)
		bottom = mini(bottom, t - 2)
		tops.append(t)
		var x := x0 + dx
		for z in range(bottom, t + 1):
			var tile := core
			if z == t:
				tile = grass
			elif t - z <= 3:
				tile = soil
			_set_air(grid, x, z, tile)
	# A rain-cloud basin, 7-11 wide, 2 deep, lined with rain_cloud.
	if int(isl[5]) == 1 and half >= 18:
		var bw := r.randi_range(3, 5)
		var bx := x0 + r.randi_range(-half / 3, half / 3)
		if int(isl[4]) == 1:
			bx = x0 - half / 2		# keep clear of the shrine at the centre
		var pool := BiomeData.tile(str(blocks["pool"]))
		for dx2 in range(-bw, bw + 1):
			var xx := bx + dx2
			var tz := int(tops[xx - x0 + half])
			grid.set_tile(xx, tz, Constants.T_AIR)
			grid.set_tile(xx, tz - 1, Constants.T_AIR)
			grid.set_tile(xx, tz - 2, pool)
		grid.set_tile(bx - bw - 1, int(tops[bx - bw - 1 - x0 + half]) - 1, pool)
		grid.set_tile(bx + bw + 1, int(tops[bx + bw + 1 - x0 + half]) - 1, pool)
	# A shrine: a 9-wide skystone_brick floor, two posts with starbrass caps, a
	# sunglass lamp on a lintel between them.
	if int(isl[4]) == 1:
		var brick := BiomeData.tile(str(blocks["shrine"]))
		var trim := BiomeData.tile(str(blocks["trim"]))
		var lamp := BiomeData.tile(str(blocks["lamp"]))
		var fz := int(tops[half]) + 1
		for dx3 in range(-4, 5):
			grid.set_tile(x0 + dx3, fz, brick)
		for px: int in [x0 - 3, x0 + 3]:
			for k in range(1, 5):
				grid.set_tile(px, fz + k, brick)
			grid.set_tile(px, fz + 5, trim)
		for dx4 in range(-2, 3):
			grid.set_tile(x0 + dx4, fz + 5, trim)
		grid.set_tile(x0, fz + 6, lamp)
	_paint(grid, x0 - half, top - thick - 4, x0 + half, top + 8, num)


func _stamp_shard(grid: WorldGrid, sh: Array, tile: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(sh[3])
	var x := int(sh[0])
	var z := int(sh[1])
	for i in int(sh[2]):
		_set_air(grid, x, z, tile)
		match r.randi_range(0, 3):
			0: x += 1
			1: x -= 1
			2: z += 1
			_: z -= 1


static func _set_air(grid: WorldGrid, x: int, z: int, tile: int) -> void:
	if grid.in_bounds(x, z) and grid.get_tile(x, z) == Constants.T_AIR:
		grid.set_tile(x, z, tile)


# Paint a tile rectangle into the biome grid.
static func _paint(grid: WorldGrid, x0: int, z0: int, x1: int, z1: int, num: int) -> void:
	if grid.biome_cells.is_empty():
		return
	var cell := WorldGenConfig.BIOME_CELL
	for ccx in range(maxi((x0 - grid.min_x) / cell, 0), mini((x1 - grid.min_x) / cell + 1, grid.cell_w)):
		for ccz in range(maxi(z0 / cell, 0), mini(z1 / cell + 1, grid.cell_h)):
			grid.biome_cells[ccx * grid.cell_h + ccz] = num
```

## STEP 2 — Register it after `exposed_ore`, before `finalize`

```gdscript
	preload("res://scripts/world/gen/passes/p26_exposed_ore.gd"),
	# Phase 9 — sky islands and space shards (task 14c). Before finalize so its
	# validation sees them.
	preload("res://scripts/world/gen/passes/p36_sky_islands.gd"),
	# Phase 11 — final validation (task 14i). ...
	preload("res://scripts/world/gen/passes/p40_finalize.gd"),
```
(File number 36 is WORLDGEN_PIPELINE.md's `sky_islands` slot, 36d.)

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
BIOME_MIN=20 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe worldgen_probe ore_probe cave_probe
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium --tiles
```
- biome_probe **B15** ("5 sky islands (want 5) … over land, ≥ 150 apart, clear of the ground") and **B16** (shards above 3880, every cell above it Space) ok. With phases 1–3 in: **PASS=20** (B21–B30 SKIP until 14d).
- worldgen 34 / 0, ore 28 / 1, cave 125 / 0 unchanged.
- In game: fly up from spawn (debug ghost mode) — islands with blue-green grass; a shrine lamp glows.

## COMMIT

```
Biomes 14c-05: sky islands (shrines, rain-cloud basins) and Space shards
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
