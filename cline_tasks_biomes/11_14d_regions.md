# Task 14d-11 — The 22 regional biomes of the deep layers

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** 14c, task 10 (it ships `biome_convert`, which stamps the region features, and the deep walls). **One Cline chat.**

---

## CONTEXT

Design: `14_biomes_UPDATED.md` §4.1–4.2.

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

**Layer bands are the real tree's** (the design's §1 numbers were a proposal "only where 14a has nothing"): Stonebeds 120–600, Crystal 600–1,400, Fungal 1,400–2,400, Ash 2,400–3,200, The Mouth 3,200–bedrock, each wiggled ±12 (`layer_lines`).

### How the deep layers are divided (pass `underground_regions`, `p08_underground_regions.gd`)
- Each of the 5 deep layers has an **upper and a lower band**, split at mid-depth ± `REGION_SPLIT_WOBBLE` (45) of 1D noise.
- Each band is partitioned left-to-right **on its own sub-seed**, so upper and lower regions never line up (a staggered patchwork).
- Walk left to right: weighted kind (never the previous one), width from its scaled range, the last span takes what is left (a sliver at the edge joins it).
- Medium and larger: every kind appears at least once per band (a span of the default, or another kind that appears twice, is swapped, never next to the same kind).
- Region borders wobble ±`REGION_BORDER_WOBBLE` (40) with z: a cell's region is `cols[x − wobble[z]]`.
- Every cell below the topsoil floor gets a region. Roots (task 10, the next pass in the list) paint over them: "root biomes win".
- Reads only config, biomes.json and the frame. ~260 ms on Medium.

### The regions (data/biomes.json, kind "region")

| Layer | Region (num) | Default | Weight | Width (Medium) | Features | Wall | Cave style | Ore bias |
|---|---|---|---|---|---|---|---|---|
| stonebeds | Stoneworks (16) | yes | 3.0 | [500, 1100] | blobs slate 6/100k r[4, 9]; blobs cobblestone 4/100k r[3, 6]; blobs cave_gravel 5/100k r[3, 6]; blobs cracked_stone 5/100k r[3, 7] | — | standard | copper ×1.0, iron ×1.0, coal ×1.0 |
| stonebeds | Old Mines (17) |  | 2.0 | [400, 800] | blobs cobblestone 10/100k r[4, 8]; blobs cave_gravel 8/100k r[3, 6] | cobblestone_wall | straight_shafts | coal ×2.0, iron ×2.0 |
| stonebeds | Silkveil Nests (18) |  | 1.5 | [300, 600] | blobs dark_stone 14/100k r[5, 10]; blobs slate 6/100k r[3, 7] | slate_wall | many_small | — |
| stonebeds | Bone Pits (19) |  | 1.0 | [250, 500] | blobs limestone 12/100k r[5, 10]; blobs cracked_stone 8/100k r[3, 7] | limestone_wall | sunken_pits | bone_block ×2.5, fossil ×1.0 |
| stonebeds | Echo Chasms (20) |  | 1.0 | [250, 450] | blobs slate 12/100k r[5, 11]; blobs granite 8/100k r[4, 9] | slate_wall | vertical_chasms | iron ×1.3, silver ×1.3 |
| crystal | Shardfields (21) | yes | 3.0 | [500, 1100] | blobs dark_stone 4/100k r[3, 7] | — | standard | crystal ×1.0, gold ×1.0 |
| crystal | Amethyst Deeps (22) |  | 2.0 | [400, 900] | geodes geode+amethyst 6/100k r[5, 10] | — | round_chambers | amethyst ×2.5, geode ×2.0 |
| crystal | Prism Lakes (23) |  | 1.5 | [400, 800] | blobs glowing_quartz 4/100k r[2, 5] | — | wide_flat | diamond ×1.5 |
| crystal | Singing Hollows (24) |  | 1.5 | [400, 800] | blobs glowing_quartz 6/100k r[3, 6] | — | tall_vaults | resonance ×2.0 |
| fungal | Mycelial Wastes (25) | yes | 3.0 | [500, 1100] | blobs spore_soil 4/100k r[4, 8]; blobs mycelium 3/100k r[3, 6]; blobs deep_stone 3/100k r[4, 8] | — | standard | sporesteel ×1.0 |
| fungal | Glowcap Forest (26) |  | 2.0 | [500, 1000] | blobs spore_soil 10/100k r[5, 10]; blobs glow_mushroom 3/100k r[1, 2] | — | tall_open | — |
| fungal | Rot Marsh (27) |  | 1.5 | [400, 800] | blobs mud 12/100k r[5, 10]; blobs spore_soil 6/100k r[4, 8]; blobs mycelium 4/100k r[3, 6] | mud_wall | low_flooded | — |
| fungal | Chitin Hive (28) |  | 1.0 | [400, 700] | blobs spore_block 14/100k r[4, 9] | — | honeycomb | amber ×2.0 |
| ash | Cinder Wastes (29) | yes | 3.0 | [500, 1100] | blobs ash 6/100k r[4, 9] | — | standard | obsidian ×1.0 |
| ash | Basalt Colonnade (30) |  | 2.0 | [400, 800] | columns basalt 60/1000 w[2, 4] h[20, 70]; blobs basalt 4/100k r[4, 8] | basalwall | standard | — |
| ash | Magma Sea (31) |  | 1.5 | [500, 1000] | blobs magma_rock 10/100k r[4, 9]; blobs obsidian_block 5/100k r[3, 7] | obsidian_wall | wide_flat | emberite ×1.5 |
| ash | Charred Forest (32) |  | 1.5 | [300, 600] | blobs ash 14/100k r[5, 10] | — | tall_open | — |
| ash | Forge Ruins (33) |  | 1.0 | [300, 600] | blobs obsidian_block 8/100k r[3, 7]; blobs basalt 6/100k r[3, 7] | obsidian_wall | standard | emberite ×2.0 |
| ash | Obsidian Spires (34) |  | 1.0 | [300, 500] | columns obsidian_block 45/1000 w[1, 3] h[15, 50]; blobs basalt 4/100k r[3, 6] | obsidian_wall | vertical_chasms | obsidian ×1.5 |
| mouth | Silent Expanse (35) | yes | 2.5 | [500, 1100] | — (host rock) | — | standard | vortexium ×1.0 |
| mouth | Impossible Gardens (36) |  | 1.5 | [400, 800] | blobs impossible 8/100k r[3, 7] | — | standard | — |
| mouth | Void Reefs (37) |  | 1.5 | [400, 800] | columns void_crystal 30/1000 w[1, 2] h[6, 20]; blobs void_crystal 6/100k r[2, 5] | — | standard | — |

### Why regions are features, not a whole-layer conversion
Converting every tile of every deep layer is ~45 M GDScript visits on Medium (≈ 5 s), and would wipe out the layer's host rock that ores, W7 and OR25 rely on. So a region is its host rock plus its **signature features**, planned here and stamped by `biome_convert`:
- `blobs` — a disc of `tile` in convertible rock (`per_100k` per 100,000 tiles of band area, radius range);
- `geodes` — a ring of `tile` around a core of `core` (Amethyst Deeps: geode shell, amethyst core; the gem queue keeps a host-rock seam between them so they never touch, OR08);
- `columns` — a pillar of `tile` grown up from a cave floor **through cave air**, `per_1000` columns (Basalt Colonnade, Obsidian Spires, Void Reefs): it is visible, because it stands in the caverns. Never inside a reserved room (`META_ROOM`).
Defaults carry few features (Silent Expanse none), so a deep layer stays mostly host rock; the measured default share per band is 25–60% (B24).

Things that are **not** blocks here, and belong to later tasks: webs (Silkveil, 14g), mine supports, carts and lanterns (Old Mines, 14g/14j), giant mushrooms (Glowcap, 14g), burnt trees (Charred Forest, 14g), ruins (Bone Pits, Singing Hollows, Forge Ruins, Marble Vaults: 14j), lakes/lava/sludge (14f). Their biomes.json `lore`/`hazards` name them.

---

## STEP 0 — INVESTIGATE

```bash
grep -n "LAYER_DEPTHS\|LAYER_STONEBEDS\|LAYER_MOUTH" scripts/world/gen/worldgen_config.gd | head -5
grep -n "REGION_" scripts/world/gen/worldgen_config.gd
grep -n "p08a_biome_roots\|p07_biome_grid" scripts/world/gen/world_generator.gd
grep -n "_features\|REGIONS" scripts/world/gen/passes/p22_biome_convert.gd | head -5
python3 -c "import json;print([b['id'] for b in json.load(open('data/biomes.json'))['biomes'] if b['kind']=='region'])"
```

---

## STEP 1 — Create `scripts/world/gen/passes/p08_underground_regions.gd`

(If task 10 already created it as a dependency of `p22`, check it matches and move on.)

```gdscript
extends GenPass

# Pass 08 · Phase 2 · underground_regions  (PLANNER, task 14d)
# Splits every deep layer (Stonebeds, Crystal, Fungal, Ash, The Mouth) into an
# upper and a lower band (split at mid-depth +- REGION_SPLIT_WOBBLE of noise),
# and each band, on its own sub-seed, into a left-to-right patchwork of regional
# biomes (14_biomes_UPDATED.md section 4.1), so upper and lower regions never
# line up. Kinds come from data/biomes.json ("kind": "region"): weight, width
# range (Medium tiles, scaled), and one default per layer. The same kind never
# sits twice in a row, and on Medium and larger every kind appears at least once.
#
# Writes:
#   plans["underground_regions"] = {
#     "bands": [{layer, lower, spans: [[num, x0, x1]...], cols: PackedByteArray
#                (region num per column), wobble: PackedInt32Array (per z)}...],
#     "split": [PackedInt32Array per layer: the band split Z per column],
#     "features": [[type, tile, core, x, z, size_a, size_b, region num, seed]...] }
#   WorldGrid.biome_cells below the topsoil floor (every cell gets a region).
# Roots (biome_roots, the next pass) paint over these: "root biomes win".
# A cell's region is cols[x - wobble[z]]: borders are never straight.
#
# Features are the regions' signature blocks, stamped later by biome_convert:
#   blobs   a disc of `tile` in convertible rock (region rock mixes)
#   geodes  a ring of `tile` around a core of `core`
#   columns a pillar of `tile` grown up from a cave floor through cave air
#           (Basalt Colonnade, Obsidian Spires, Void Reefs)
# Default regions carry few features, so each deep layer stays mostly host rock.
#
# Reads only config, biomes.json and the frame (layer lines), never tiles.

const TYPE_BLOBS := 0
const TYPE_GEODES := 1
const TYPE_COLUMNS := 2
const LAYERS: Array[int] = [WorldGenConfig.LAYER_STONEBEDS, WorldGenConfig.LAYER_CRYSTAL,
	WorldGenConfig.LAYER_FUNGAL, WorldGenConfig.LAYER_ASH, WorldGenConfig.LAYER_MOUTH]

var _runs: Dictionary = {}


func _init() -> void:
	super("underground_regions", 2)


func _rng(group: int, i: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(GenRng.sub_seed(seed, group), i)
	return r


# Top / bottom Z of a deep layer at column index cx (bottom exclusive).
static func layer_span(grid: WorldGrid, layer: int, cx: int) -> Vector2i:
	var i := layer - WorldGenConfig.LAYER_STONEBEDS
	var top: int = grid.layer_lines[i][cx]
	var bottom: int = WorldGenConfig.BEDROCK_TOP + 1
	if i + 1 < grid.layer_lines.size():
		bottom = grid.layer_lines[i + 1][cx]
	return Vector2i(bottom, top)


func run(grid: WorldGrid) -> void:
	var scale := BiomeData.width_scale(grid.width)
	var big_world := grid.width >= WorldGenConfig.SIZES["medium"]
	var bands: Array = []
	var splits: Array = []
	var features: Array = []
	for li in LAYERS.size():
		var layer := LAYERS[li]
		var kinds: Array[Dictionary] = []
		for e: Dictionary in BiomeData.of_kind("region"):
			if str((e["region"] as Dictionary)["layer"]) == WorldGenConfig.LAYER_NAMES[layer]:
				kinds.append(e)
		# The split between the upper and the lower band, per column.
		var split_n := make_noise(100 + li, WorldGenConfig.REGION_SPLIT_PERIOD, 2)
		var split := PackedInt32Array()
		split.resize(grid.width)
		for cx in grid.width:
			var ls := layer_span(grid, layer, cx)
			var mid := (ls.x + ls.y) / 2
			split[cx] = mid + roundi(split_n.get_noise_1d(float(cx - grid.half_width)) * WorldGenConfig.REGION_SPLIT_WOBBLE)
		splits.append(split)
		for lower in [false, true]:
			var bi := li * 2 + (1 if lower else 0)
			var spans := _partition(grid, kinds, scale, big_world, _rng(1, bi))
			var cols := PackedByteArray()
			cols.resize(grid.width)
			for s: Array in spans:
				for x in range(int(s[1]), int(s[2]) + 1):
					cols[x + grid.half_width] = int(s[0])
			var wob_n := make_noise(200 + bi, WorldGenConfig.REGION_BORDER_PERIOD, 2)
			var wob := PackedInt32Array()
			wob.resize(grid.height)
			for z in grid.height:
				wob[z] = roundi(wob_n.get_noise_1d(float(z)) * WorldGenConfig.REGION_BORDER_WOBBLE)
			bands.append({"layer": layer, "lower": lower, "spans": spans, "cols": cols, "wobble": wob})
			_plan_features(grid, layer, lower, split, spans, features, _rng(2, bi))
	grid.plans["underground_regions"] = {"bands": bands, "split": splits, "features": features}
	_paint(grid, bands, splits)


# One band's patchwork: walk left to right, weighted kind (never the previous
# one), width from its scaled range; the last span takes what is left.
func _partition(grid: WorldGrid, kinds: Array[Dictionary], scale: float, big_world: bool, r: RandomNumberGenerator) -> Array:
	var spans: Array = []
	var x := grid.min_x
	var prev := -1
	while x <= grid.max_x:
		var total := 0.0
		for e: Dictionary in kinds:
			if int(e["num"]) != prev:
				total += float((e["region"] as Dictionary)["weight"])
		var pick := r.randf() * total
		var chosen: Dictionary = kinds[0]
		for e: Dictionary in kinds:
			if int(e["num"]) == prev:
				continue
			pick -= float((e["region"] as Dictionary)["weight"])
			chosen = e
			if pick <= 0.0:
				break
		var wr: Array = (chosen["region"] as Dictionary)["width"]
		var w := r.randi_range(maxi(roundi(float(wr[0]) * scale), 8), maxi(roundi(float(wr[1]) * scale), 8))
		var x1 := mini(x + w - 1, grid.max_x)
		if grid.max_x - x1 < roundi(float(wr[0]) * scale) / 2:
			x1 = grid.max_x		# a sliver at the world edge joins this span
		spans.append([int(chosen["num"]), x, x1])
		prev = int(chosen["num"])
		x = x1 + 1
	# Medium and larger: every kind at least once. Replace a span whose
	# neighbours are not that kind (the default's spans first, it has most).
	if big_world:
		for e: Dictionary in kinds:
			var num := int(e["num"])
			var have := false
			for s: Array in spans:
				if int(s[0]) == num:
					have = true
			if have:
				continue
			for pass_i in 2:
				var done := false
				for k in range(spans.size()):
					var cur := int(spans[k][0])
					var cur_e := BiomeData.by_num(cur)
					var is_default := bool((cur_e["region"] as Dictionary)["default"])
					if pass_i == 0 and not is_default:
						continue
					if _count(spans, cur) < 2:
						continue
					if (k > 0 and int(spans[k - 1][0]) == num) or (k + 1 < spans.size() and int(spans[k + 1][0]) == num):
						continue
					spans[k][0] = num
					done = true
					break
				if done:
					break
	return spans


static func _count(spans: Array, num: int) -> int:
	var c := 0
	for s: Array in spans:
		if int(s[0]) == num:
			c += 1
	return c


# The region's signature features, planned per span: counts from biomes.json
# (blobs/geodes per 100,000 tiles of the band, columns per 1,000 columns).
func _plan_features(grid: WorldGrid, layer: int, lower: bool, split: PackedInt32Array, spans: Array,
		out: Array, r: RandomNumberGenerator) -> void:
	for s: Array in spans:
		var e := BiomeData.by_num(int(s[0]))
		var reg: Dictionary = e["region"]
		var x0 := int(s[1])
		var x1 := int(s[2])
		var w := x1 - x0 + 1
		var mid_cx := (x0 + x1) / 2 + grid.half_width
		var ls := layer_span(grid, layer, mid_cx)
		var band_h: int = (split[mid_cx] - ls.x) if lower else (ls.y - split[mid_cx])
		for f: Variant in reg["features"]:
			var fd: Dictionary = f
			var type_name := str(fd["type"])
			var n := 0
			if type_name == "columns":
				n = roundi(float(w) / 1000.0 * float(fd["per_1000"]))
			else:
				n = roundi(float(w) * float(maxi(band_h, 1)) / 100000.0 * float(fd["per_100k"]))
			var tile := BiomeData.tile(str(fd["tile"]))
			var core := BiomeData.tile(str(fd.get("core", fd["tile"])))
			for k in n:
				var x := r.randi_range(x0, x1)
				var cx := x + grid.half_width
				var ls2 := layer_span(grid, layer, cx)
				var lo: int = ls2.x if lower else split[cx]
				var hi: int = split[cx] if lower else ls2.y
				if hi - lo < 12:
					continue
				var z := r.randi_range(lo + 4, hi - 4)
				var a := 0
				var b := 0
				match type_name:
					"columns":
						var wr: Array = fd["width"]
						var hr: Array = fd["height"]
						a = r.randi_range(int(wr[0]), int(wr[1]))
						b = r.randi_range(int(hr[0]), int(hr[1]))
					_:
						var rr: Array = fd["radius"]
						a = r.randi_range(int(rr[0]), int(rr[1]))
						b = a
				var code := TYPE_BLOBS
				if type_name == "geodes":
					code = TYPE_GEODES
				elif type_name == "columns":
					code = TYPE_COLUMNS
				out.append([code, tile, core, x, z, a, b, int(s[0]), GenRng.sub_seed(seed, out.size() + 1)])


# Paint every cell below the topsoil floor with its region. Built per cell
# column from runs; only the cells near a region border are decided one by one.
func _paint(grid: WorldGrid, bands: Array, splits: Array) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	var reach := int(WorldGenConfig.REGION_BORDER_WOBBLE) + cell
	# Distance from each column to the nearest span border, per band.
	var edge: Array[PackedInt32Array] = []
	for band: Dictionary in bands:
		edge.append(_edge_distance(grid, band["spans"]))
	var out := PackedByteArray()
	for ccx in grid.cell_w:
		var cx := mini(ccx * cell + cell / 2, grid.width - 1)
		var floor_cz := int(grid.layer_lines[0][cx]) / cell
		var col := PackedByteArray()
		var cz := 0
		# Bottom to top: Mouth lower, Mouth upper, Ash lower, ..., Stonebeds upper.
		for li in range(LAYERS.size() - 1, -1, -1):
			var layer := LAYERS[li]
			var ls := layer_span(grid, layer, cx)
			var split: PackedInt32Array = splits[li]
			for lower in [true, false]:
				var bi := li * 2 + (1 if lower else 0)
				var band: Dictionary = bands[bi]
				var top_z: int = split[cx] if lower else ls.y
				var until := mini(top_z / cell, floor_cz + 1)
				if li == 0 and not lower:
					until = floor_cz + 1		# Stonebeds upper reaches the topsoil floor
				if until <= cz:
					continue
				var cols: PackedByteArray = band["cols"]
				if (edge[bi] as PackedInt32Array)[cx] > reach:
					cz = _run(col, cz, until, int(cols[cx]), grid.cell_h)
				else:
					var wob: PackedInt32Array = band["wobble"]
					while cz < until:
						var z := mini(cz * cell + cell / 2, grid.height - 1)
						col.append(int(cols[clampi(cx - wob[z], 0, grid.width - 1)]))
						cz += 1
		var base := ccx * grid.cell_h
		col.append_array(grid.biome_cells.slice(base + cz, base + grid.cell_h))
		out.append_array(col)
	grid.biome_cells = out


static func _edge_distance(grid: WorldGrid, spans: Array) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(grid.width)
	for s: Array in spans:
		var x0 := int(s[1])
		var x1 := int(s[2])
		for x in range(x0, x1 + 1):
			var left := x - x0 if x0 > grid.min_x else 1 << 20
			var right := x1 - x if x1 < grid.max_x else 1 << 20
			d[x + grid.half_width] = mini(left, right)
	return d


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

## STEP 2 — Register it **before** `biome_roots`

```gdscript
	preload("res://scripts/world/gen/passes/p07_biome_grid.gd"),
	# Task 14d: underground regions, then the roots over them ("roots win").
	# Both read only the frame, and run before the ore passes so ore_bias can
	# read the biome grid.
	preload("res://scripts/world/gen/passes/p08_underground_regions.gd"),
	preload("res://scripts/world/gen/passes/p08a_biome_roots.gd"),
```

## STEP 3 — Nothing else

`biome_convert` (task 10) already stamps `plans["underground_regions"]["features"]`, `p41_walls` (task 10) already reads the bands for region walls, and `lighting_probe` B3 (task 10) already mirrors them.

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
BIOME_MIN=25 GODOT=godot bash cline_tasks_biomes/run_tests_biomes.sh biome_probe worldgen_probe ore_probe lighting_probe cave_probe
godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium
```
- biome_probe **25 / 0**: + B23 (bands covered, every kind, widths, no kind twice in a row), B24 (default 25–60% per band).
- worldgen 34 / 0 (W23 cave volume unchanged: pillars fill a little cave air, still inside every band), ore 28 / 1 (OR08 single-type components), lighting 18 / 0, cave 125 / 0.
- The map: every deep layer is a two-row staggered patchwork.

## COMMIT

```
Biomes 14d-11: underground_regions pass (22 regional biomes, upper/lower bands, features)
```

## REPORT BACK

1. STEP 0 output, raw.
2. Every file created or changed, one line each.
3. Every verification command and its raw last 30 lines.
4. The probe table, baseline → now.
5. `git log -1 --format="%H %s"` and `git status --porcelain`.
6. Anything you could not do, with the exact error. If a STEP 0 check disagrees with this file, stop there and report it instead of improvising.
