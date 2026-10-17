# Task 14c-03 — Each surface biome's own layers (strata), its walls, and the sea

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Phase 2 of 14c.** **Needs:** 09, 04, 01, 06, 07, 08, and 02 (heights).
**One Cline chat.** Plan mode first (4 files).

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §2.2 (strata table) and §2.3 rule 6 (wobbling borders, 24-tile blend).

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

### Decision: a conversion pass after the caves, not an edit of `p04_fill_columns`

The brief asked to *extend `p04_fill_columns`*. The real tree argues against it, and this task does what the project's own design already planned (`cline_tasks/WORLDGEN_PIPELINE.md` decision **D6** "biomes are filled, not skinned … Ores, caves and liquids are left alone", pass 21 `biome_fill`):

| If strata were written in `p04` | Measured consequence |
|---|---|
| The ore passes run after `p04` and place ore **only in host rock** (`data/ore_bands.json` `layers.topsoil.host = [T_STONE]`; `topsoil_pockets` hosts dirt + stone) | No coal, copper, fossil, salt or amber in the topsoil of Dunes, Frostreach, Mirefen, Crags or the Coast (≈ 55% of every world) |
| `ore_probe` **OR07** forbids ore on sand, hardened sand, snow, ice, mud | Extending the host lists to the new strata would fail OR07 |
| `ore_probe` **OR28** wants salt within 350 tiles of the world edges | The edges are now ocean sand: no salt host there |

So `p04_fill_columns` is **unchanged** and a new column pass `biome_strata` (file `p21_biome_strata.gd`, the slot WORLDGEN_PIPELINE.md reserved) runs **after the caves and ore passes**, converting only grass, dirt and stone in the topsoil. Caves keep their shape, every ore and deposit stays where 14b put it, and the result is the same strata table.

### The strata (data/biomes.json `strata`, depths below the local surface)
The existing frame keeps deciding *where* bands are: soil = dirt down to the 55–85 rock line (14a decision D5), stone = stone from the rock line to the topsoil floor (surface − 120).

| Biome | top (grass →) | soil: dirt within `soil_depth` | subsoil: dirt below | stone (rock line → topsoil floor) | pockets | cave skin |
|---|---|---|---|---|---|---|
| Verdant | grass 85% / **flower_grass** 15% | dirt (10) | dirt | stone | clay/gravel/rock 10% in subsoil | moss_stone 50% |
| Wildwood | grass | dirt (12) | dirt | stone 85 / moss_stone 15 | mud/gravel 12% in subsoil | moss_stone 60% |
| Dunes | dune_sand | sand (12) | sandstone | hardened_sand | sand 15% in subsoil | — |
| Frostreach | snow | snow (6) | ice 60 / snow 40 | ice_stone 70 / slate 30 | ice lenses 8% in stone | — |
| Mirefen | swamp_grass | mud (10) | clay | slate 60 / stone 40 | water 5% in soil | — |
| Crag | rock (snow above +90) | gravel (4) | rock | granite 65 / stone 35 | **cracked_stone** / marble 10% in stone | — |
| Coast | sand | sand (20) | sandstone | stone 70 / limestone 30 | gravel 8% in subsoil | — |

"Cave skin" = stone touching cave air (the design's "moss_stone near caves"). Pockets are chunky 3 × 3 cells. Coast and Mirefen columns lower than `SEA_LEVEL` fill with **still water** up to 3600 (14f adds flowing water later); without it the Coast is a dry 44-deep pit.

Borders: a tile's biome is the column biome at `x − wobble[z] + d`, `wobble` from `plans["biome_layout"]` (shared with the grid), `d` a dither offset across `BIOME_BLEND` (24). Columns farther than wobble + blend from a border skip all of that.

Speed: one visit per topsoil tile (~1.7 M on Medium), flat arrays only, 32 column strips on `WorkerThreadPool` exactly like `CaveCarver.carve_discs` (strip copied out, converted, joined in order; neighbour reads go to the untouched `grid.tiles`, so threaded == single-threaded). Measured: 0.5–0.6 s on Medium on a 2-core VM.

### Walls
`p41_walls` gets the topsoil's two bands from the surface biome (`walls.soil` for [rock line, surface − gap), `walls.stone` for (topsoil floor, rock line)). Verdant keeps dirt/stone, so spawn is byte-identical to 44c. Walls are not dithered (p41's rule).

### Probe lines this changes (no threshold moves)
`cave_probe` measures top-Z, digs to bedrock and places blocks at fixed columns of a **Test** world. On a Test world x −1000 and x 1100 are now ocean (still water cannot be dug or built in), and the column scan at x 300–699 crosses a Mirefen pond. Following the probe's own precedent (it already skips entrance columns since 14e and well posts since FIX 01), STEP 4 skips columns under still water and moves the two dig/place spots onto dry land inside the spawn Verdant (x −150, x 150), which is Verdant on every size.

---

## STEP 0 — INVESTIGATE

```bash
sed -n 1,40p scripts/world/gen/passes/p04_fill_columns.gd
grep -n "host" data/ore_bands.json | head -12
grep -n "OR07\|OR28" tests/ore_probe.gd | head -4
sed -n 20,60p scripts/world/gen/passes/p41_walls.gd
grep -n "bx := -1000\|px := 1100\|entrances_skipped += 1" tests/cave_probe.gd
grep -n "p25_pocket_rocks\|p26_exposed_ore" scripts/world/gen/world_generator.gd
```
Expected: p04 writes grass/dirt/stone runs; topsoil host is `T_STONE`; OR07 lists sand/snow/mud/ice as forbidden; p41's topsoil runs end with `T_STONE_WALL` to the rock line and `T_DIRT_WALL` above; the two cave_probe spots at −1000 and 1100.

---

## STEP 1 — Create `scripts/world/gen/passes/p21_biome_strata.gd`

```gdscript
extends GenPass

# Pass 21 · Phase 5 · biome_strata  (COLUMN pass, task 14c)
# Gives every surface biome its own layers down to the topsoil floor
# (14_biomes_UPDATED.md section 2.2), by CONVERTING what fill_columns laid:
#   grass (the surface tile)      -> the biome's top mix (snow above a Crag's snow line)
#   dirt within soil_depth        -> soil mix
#   dirt below that               -> subsoil mix   (dirt reaches the 55-85 rock line)
#   stone above the topsoil floor -> stone mix
#   + pockets (chunky 3 x 3 cells) in one band, + a "cave skin" mix on stone
#     that touches cave air (Verdant / Wildwood moss).
# Air (caves), ores, gems, deposits and liquids are never touched, so it runs
# after every carve and after the ore passes: caves keep their shape and every
# ore 14b placed stays put (WORLDGEN_PIPELINE.md D6, "biomes are filled, not
# skinned"; this is that document's pass 21 "biome_fill").
#
# Borders: a tile's biome is the surface biome of column x - wobble[z] + d,
# with wobble from plans["biome_layout"] (shared with biome_grid) and d a
# dither offset across the BIOME_BLEND zone: a border is never a straight line
# and two biomes dither into each other. Columns farther than wobble + blend
# from any border skip all of that.
#
# Coast and Mirefen columns lower than SEA_LEVEL fill with still water up to it.
#
# Speed: one GDScript visit per topsoil tile (~1.7 M on Medium), so the loop
# reads only flat arrays and locals, never a Dictionary.

var _dither := PackedByteArray()		# 256 x 256 bytes from this pass's rng


func _init() -> void:
	super("biome_strata", 5)


func run(grid: WorldGrid) -> void:
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	if layout.is_empty():
		return
	_dither.resize(65536)
	for i in 65536:
		_dither[i] = rng.randi() & 0xFF

	# Per surface biome num, flat arrays.
	var top: Array[PackedInt32Array] = []
	var soil: Array[PackedInt32Array] = []
	var sub: Array[PackedInt32Array] = []
	var stn: Array[PackedInt32Array] = []
	var pock: Array[PackedInt32Array] = []
	var skin: Array[PackedInt32Array] = []
	for arr: Array in [top, soil, sub, stn, pock, skin]:
		arr.resize(256)
	var soil_d := PackedInt32Array()
	var p_band := PackedInt32Array()		# 0 none, 1 soil, 2 subsoil, 3 stone
	var p_thr := PackedInt32Array()		# a pocket where the cell's dither byte < this
	var snow_cap := PackedInt32Array()
	var sea := PackedByteArray()
	soil_d.resize(256)
	p_band.resize(256)
	p_thr.resize(256)
	snow_cap.resize(256)
	sea.resize(256)
	for e: Dictionary in BiomeData.of_kind("surface"):
		var n := int(e["num"])
		var t := _tables(e)
		top[n] = t["top"]
		soil[n] = t["soil"]
		sub[n] = t["subsoil"]
		stn[n] = t["stone"]
		pock[n] = t["pockets"]
		skin[n] = t["skin"]
		soil_d[n] = int(t["soil_depth"])
		p_band[n] = ["", "soil", "subsoil", "stone"].find(str(t["pocket_band"]))
		p_thr[n] = roundi(float(t["pocket_share"]) * 256.0)
		snow_cap[n] = int(t["snow_cap"])
		sea[n] = 1 if bool(t["sea_fill"]) else 0

	var ctx := Ctx.new()
	ctx.top = top
	ctx.soil = soil
	ctx.sub = sub
	ctx.stn = stn
	ctx.pock = pock
	ctx.skin = skin
	ctx.soil_d = soil_d
	ctx.p_band = p_band
	ctx.p_thr = p_thr
	ctx.snow_cap = snow_cap
	ctx.sea = sea
	ctx.wob = layout["wobble"]
	ctx.dither = _dither

	# Column strips, each copied out, converted privately and joined back in
	# order (CaveCarver's pattern: no shared writes). Reads of neighbouring
	# columns (the cave-skin test) go to the untouched grid.tiles, so threaded
	# and single-threaded runs give the same world.
	var strips := CaveCarver.STRIPS
	var strip_w := int(ceil(float(grid.width) / float(strips)))
	var parts: Array[PackedByteArray] = []
	parts.resize(strips)
	var job := func(sidx: int) -> void:
		var c0 := sidx * strip_w
		var c1 := mini(c0 + strip_w, grid.width)
		if c0 >= c1:
			parts[sidx] = PackedByteArray()
			return
		var part := grid.tiles.slice(c0 * grid.height, c1 * grid.height)
		_strip(grid, ctx, part, c0, c1)
		parts[sidx] = part
	if CaveCarver.threads_enabled:
		var id := WorkerThreadPool.add_group_task(job, strips, -1, true, "biome strata strips")
		WorkerThreadPool.wait_for_group_task_completion(id)
	else:
		for sidx in strips:
			job.call(sidx)
	var out := PackedByteArray()
	for part: PackedByteArray in parts:
		out.append_array(part)
	grid.tiles = out


class Ctx:
	var top: Array[PackedInt32Array] = []
	var soil: Array[PackedInt32Array] = []
	var sub: Array[PackedInt32Array] = []
	var stn: Array[PackedInt32Array] = []
	var pock: Array[PackedInt32Array] = []
	var skin: Array[PackedInt32Array] = []
	var soil_d := PackedInt32Array()
	var p_band := PackedInt32Array()
	var p_thr := PackedInt32Array()
	var snow_cap := PackedInt32Array()
	var sea := PackedByteArray()
	var wob := PackedInt32Array()
	var dither := PackedByteArray()


# Converts columns c0..c1-1 inside `part` (their private copy; index
# (cx - c0) * height + z).
static func _strip(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int) -> void:
	var src := grid.tiles		# read-only here: neighbour columns for the skin test
	var dither := ctx.dither
	var wob := ctx.wob
	var reach := int(WorldGenConfig.BIOME_BORDER_WOBBLE) + WorldGenConfig.BIOME_BLEND / 2 + 1
	var h := grid.height
	var size := src.size()
	var grass := Constants.T_GRASS + 1
	var dirt := Constants.T_DIRT + 1
	var stone := Constants.T_STONE + 1
	var water := WorldGenConfig.SEA_FILL_TILE + 1
	var blend := WorldGenConfig.BIOME_BLEND
	var half_blend := blend / 2
	var sea_level := WorldGenConfig.SEA_LEVEL
	for cx in range(c0, c1):
		var x := cx - grid.half_width
		var surf: int = grid.surface[cx]
		var floor_z: int = grid.layer_lines[0][cx]
		var own: int = grid.biome[cx]
		var near := int(grid.biome[maxi(cx - reach, 0)]) != own \
			or int(grid.biome[mini(cx + reach, grid.width - 1)]) != own
		var gbase := cx * h
		var lbase := (cx - c0) * h
		var row := (x & 0xFF) << 8
		var xr := (x * 7) & 0xFF
		var px := (x + 30000) / 3
		var b := own
		var l_top: PackedInt32Array = ctx.top[b]
		var l_soil: PackedInt32Array = ctx.soil[b]
		var l_sub: PackedInt32Array = ctx.sub[b]
		var l_stn: PackedInt32Array = ctx.stn[b]
		var l_pock: PackedInt32Array = ctx.pock[b]
		var l_skin: PackedInt32Array = ctx.skin[b]
		var sd := ctx.soil_d[b]
		var pb := ctx.p_band[b]
		var pt := ctx.p_thr[b]
		var cap := ctx.snow_cap[b]
		for z in range(maxi(floor_z + 1, 1), mini(surf + 1, h)):
			var v: int = part[lbase + z]
			if v != dirt and v != stone and v != grass:
				continue
			if near:
				var d := int(dither[row | (z & 0xFF)]) * blend / 256 - half_blend
				var nb: int = grid.biome[clampi(cx - wob[z] + d, 0, grid.width - 1)]
				if nb != b:
					b = nb
					l_top = ctx.top[b]
					l_soil = ctx.soil[b]
					l_sub = ctx.sub[b]
					l_stn = ctx.stn[b]
					l_pock = ctx.pock[b]
					l_skin = ctx.skin[b]
					sd = ctx.soil_d[b]
					pb = ctx.p_band[b]
					pt = ctx.p_thr[b]
					cap = ctx.snow_cap[b]
			var pick := int(dither[((xr + z) & 0xFF) << 8 | ((z * 13 + x) & 0xFF)])
			var iz := z / 3
			var pocket := pt > 0 and int(dither[((px * 31 + iz * 17) & 0xFF) << 8 | ((iz * 29 + px * 11) & 0xFF)]) < pt
			var out := -1
			if v == grass:
				out = l_top[pick]
				if cap > 0 and surf - sea_level > cap:
					out = Constants.T_SNOW
			elif v == dirt:
				if surf - z <= sd:
					out = l_pock[pick] if pocket and pb == 1 else l_soil[pick]
				else:
					out = l_pock[pick] if pocket and pb == 2 else l_sub[pick]
			else:
				out = l_stn[pick]
				if pocket and pb == 3:
					out = l_pock[pick]
				elif not l_skin.is_empty():
					var gi := gbase + z
					if src[gi + 1] == 0 or src[gi - 1] == 0 or (gi >= h and src[gi - h] == 0) \
							or (gi + h < size and src[gi + h] == 0):
						var sk: int = l_skin[pick]
						if sk >= 0:
							out = sk
			if out >= 0:
				part[lbase + z] = out + 1
		# Still water over a low coast / mire floor, up to SEA_LEVEL.
		if ctx.sea[own] == 1 and surf < sea_level:
			for z2 in range(surf + 1, sea_level + 1):
				if part[lbase + z2] == 0:
					part[lbase + z2] = water


func _tables(e: Dictionary) -> Dictionary:
	var st: Dictionary = e["strata"]
	var pk: Dictionary = st.get("pockets", {})
	var skin: Array = st.get("cave_skin", [])
	var skin_lut := PackedInt32Array()
	if not skin.is_empty():
		# The skin mix's weights are its share; the rest stays the stone mix
		# (T_AIR resolves to -1 = "no change").
		var total := 0.0
		for m: Variant in skin:
			total += float((m as Array)[1])
		var padded: Array = skin.duplicate()
		if total < 1.0:
			padded.append(["T_AIR", 1.0 - total])
		skin_lut = BiomeData.mix_lut(padded)
	return {
		"top": BiomeData.mix_lut(st["top"]),
		"soil_depth": int(st["soil_depth"]),
		"soil": BiomeData.mix_lut(st["soil"]),
		"subsoil": BiomeData.mix_lut(st["subsoil"]),
		"stone": BiomeData.mix_lut(st["stone"]),
		"pocket_band": str(pk.get("band", "")),
		"pocket_share": float(pk.get("share", 0.0)),
		"pockets": BiomeData.mix_lut(pk.get("tiles", [["T_DIRT", 1.0]])),
		"skin": skin_lut,
		"snow_cap": int((e["terrain"] as Dictionary).get("snow_cap", 0)),
		"sea_fill": bool((e.get("liquids", {}) as Dictionary).get("sea_fill", false)),
	}
```

## STEP 2 — Register it after `pocket_rocks`, before `exposed_ore`

```gdscript
	preload("res://scripts/world/gen/passes/p25_pocket_rocks.gd"),
	# Phase 5 — surface biome strata (task 14c). After every carve and every ore
	# pass: it converts dirt/stone/grass only, so caves and ores are untouched.
	preload("res://scripts/world/gen/passes/p21_biome_strata.gd"),
	# Phase 6 — exposed ore. ...
	preload("res://scripts/world/gen/passes/p26_exposed_ore.gd"),
```
(`worldgen_probe` W31 checks `bedrock < topsoil_pockets < ore_bands < gems < cave_plan, surface_tunnels < pocket_rocks < finalize`; still true.)

## STEP 3 — Biome walls in the topsoil (`scripts/world/gen/passes/p41_walls.gd`)

Three edits (task 10 adds the deep layers later; these lines are its anchors).

(a) Under `var _runs: Dictionary = {}`:
```gdscript
# Task 14c: surface biome num -> [soil wall, stone wall]. Verdant (and every
# column of a world without biome_layout, where grid.biome is all 0) keeps
# T_DIRT_WALL / T_STONE_WALL, so those columns are byte-identical to 44c.
var _biome_walls: Dictionary = {}
```

(b) In `run()`, after `var split_z := WC.SEA_LEVEL - WC.STONEBEDS_SPLIT_DEPTH` add `_load_biome_walls()`, and replace the two topsoil runs
```gdscript
		z = _run(col, z, rock, Constants.T_STONE_WALL)		# [split_z, rock) Stonebeds above split
		z = _run(col, z, surf - WC.WALL_TOP_GAP, Constants.T_DIRT_WALL)	# [rock, surf - gap) Topsoil
```
with
```gdscript
		# Task 14c: the topsoil's two bands take their surface biome's walls.
		var bw: PackedInt32Array = _biome_walls.get(int(grid.biome[cx]), PackedInt32Array([Constants.T_DIRT_WALL, Constants.T_STONE_WALL]))
		var l0: int = grid.layer_lines[0][cx]
		z = _run(col, z, l0 + 1, Constants.T_STONE_WALL)		# [split_z, topsoil floor] Stonebeds above split
		z = _run(col, z, rock, bw[1])							# (topsoil floor, rock) biome stone band
		z = _run(col, z, surf - WC.WALL_TOP_GAP, bw[0])			# [rock, surf - gap) biome soil band
```

(c) At the end of the file:
```gdscript
# Task 14c: each surface biome's natural walls (data/biomes.json "walls").
func _load_biome_walls() -> void:
	_biome_walls.clear()
	for e: Dictionary in BiomeData.of_kind("surface"):
		var w: Dictionary = e.get("walls", {})
		var soil := BiomeData.tile(str(w.get("soil", "T_DIRT_WALL")))
		var stone := BiomeData.tile(str(w.get("stone", "T_STONE_WALL")))
		_biome_walls[int(e["num"])] = PackedInt32Array([soil, stone])
```
Surface walls used: Verdant dirt/stone, Wildwood dirt/moss_stone, Dunes sandstone/hardened_sand, Frostreach snow/ice_stone, Mirefen mud/slate, Crag granite/granite, Coast sandstone/limestone (all from task 09).

## STEP 4 — `tests/cave_probe.gd`: dry land for the API checks

(a) In `_measure_top_z`, after the entrance skip:
```gdscript
		if world.get_tile(x, 0, surf) == Constants.T_AIR:
			entrances_skipped += 1
			continue
		# Task 14c: a coast or mire column under still water reports the water
		# as its top tile, like a well post above ground.
		if world.get_tile(x, 0, surf + 1) == Constants.T_WATER:
			entrances_skipped += 1
			continue
```
(b) `var bx := -1000 + i` →
```gdscript
		# Task 14c: inside the spawn Verdant on every size (x -400..399): the old
		# x -1000 is the ocean on a Test world, and water cannot be dug.
		var bx := -150 + i
```
(c) `var px := 1100` → `var px := 150		# task 14c: dry land (x 1100 is the ocean on a Test world)`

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
BIOME_MIN=18 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh worldgen_probe ore_probe cave_probe lighting_probe biome_probe
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium --tiles
```
- worldgen 34 / 0, ore 28 / 1 (OR26 pre-existing), cave 125 / 0, lighting 18 / 0.
- biome_probe: **B11** (sea holds water), **B12** (top tile ≥ 95%), **B13** (bands ≥ 95%), **B14** (topsoil walls) ok; **B19** budget still < 2,500 ms.
- In `tiles_vael_medium_top.png`: sand over sandstone over hardened sand in the Dunes, snow/ice over dark ice stone in Frostreach, mud/clay/slate in Mirefen, water at both edges, borders that wander.

## COMMIT

```
Biomes 14c-03: biome_strata pass (topsoil per biome, sea fill), topsoil biome walls, cave_probe API checks on dry land
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
