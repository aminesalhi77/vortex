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
