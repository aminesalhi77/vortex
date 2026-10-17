extends GenPass

# Pass 08a · Phase 2 · biome_roots  (PLANNER, task 14d)
# A cave biome under every surface biome (14_biomes_UPDATED.md section 3). Each
# surface span with a root gets one, from data/biomes.json ("kind": "root"):
#   column   centred on the span, half width = span half * width_mult, edges
#            wobbling +-wobble with depth; full width down to `bottom` (depth
#            below SEA_LEVEL), then narrowing linearly to nothing at `taper`
#   ellipse  (Buried Halls) width = span * width_mult + extra_width, centred at
#            center_depth, `height` tall
#   shore    (Tidecaves) the half of the ocean span next to the land
#   topsoil  (Rootways, under Verdant) the topsoil below the rock line
# Every root starts at its column's rock line (under the surface strata), so the
# soil keeps its surface biome. Roots paint over the regions: "root biomes win".
# Where two roots meet, the cell goes to the one whose centre is nearer
# (relative to its half width).
#
# Writes:
#   plans["biome_roots"] = {"roots": [[num, kind, x0, x1, centre, half, seed]...],
#     "lo": PackedInt32Array, "hi": PackedInt32Array}   (per CELL column: the
#     lowest and highest cell any root painted, -1 if none) so biome_convert
#     and walls never scan a whole column.
# Reads only the frame and the surface spans, never tiles.

const KIND_CODES := {"column": 0, "ellipse": 1, "shore": 2, "topsoil": 3}


func _init() -> void:
	super("biome_roots", 2)


func run(grid: WorldGrid) -> void:
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	if layout.is_empty() or grid.biome_cells.is_empty():
		return
	var cell := WorldGenConfig.BIOME_CELL
	var roots: Array = []
	var spans: Array = layout["spans"]
	for i in spans.size():
		var s: Array = spans[i]
		var e := BiomeData.by_num(int(s[0]))
		var rid := str(e.get("root", ""))
		if rid.is_empty() or not BiomeData.has(rid):
			continue
		var re := BiomeData.by_id(rid)
		var rd: Dictionary = re["root"]
		var x0 := int(s[1])
		var x1 := int(s[2])
		var kind := str(rd["shape"])
		var centre := (x0 + x1) / 2
		var half := float(x1 - x0 + 1) * 0.5 * float(rd["width_mult"])
		if kind == "ellipse":
			half += float(rd.get("extra_width", 0)) * 0.5
		elif kind == "shore":
			# The half of the ocean next to the land.
			var w := float(x1 - x0 + 1) * float(rd["width_mult"])
			half = w * 0.5
			centre = (x1 - roundi(half)) if x0 <= grid.min_x else (x0 + roundi(half))
		roots.append([int(re["num"]), int(KIND_CODES[kind]), x0, x1, centre, roundi(half), GenRng.sub_seed(seed, i)])

	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	lo.resize(grid.cell_w)
	hi.resize(grid.cell_w)
	lo.fill(-1)
	hi.fill(-1)
	var is_root := PackedByteArray()
	is_root.resize(256)
	for e2: Dictionary in BiomeData.of_kind("root"):
		is_root[int(e2["num"])] = 1
	var noises: Array[FastNoiseLite] = []
	for r: Array in roots:
		noises.append(root_noise(r))
	for k in roots.size():
		_paint_root(grid, roots, noises, k, lo, hi, is_root)
	grid.plans["biome_roots"] = {"roots": roots, "lo": lo, "hi": hi}


static func root_noise(r: Array) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = GenRng.noise_seed(int(r[6]), 1)
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / WorldGenConfig.ROOT_WOBBLE_PERIOD
	n.fractal_octaves = 2
	return n


# Paint root k row by row: its width at a cell row is computed once, then the
# row is one x range. Where a cell already holds another root, the root whose
# centre is nearer (relative to its own width at that depth) keeps it.
func _paint_root(grid: WorldGrid, roots: Array, noises: Array[FastNoiseLite], k: int,
		lo: PackedInt32Array, hi: PackedInt32Array, is_root: PackedByteArray) -> void:
	var cell := WorldGenConfig.BIOME_CELL
	var r: Array = roots[k]
	var num := int(r[0])
	var kind := int(r[1])
	var centre := int(r[4])
	var rd: Dictionary = BiomeData.by_num(num)["root"]
	var n: FastNoiseLite = noises[k]
	if kind == 3:
		# Rootways: Verdant's own topsoil below the rock line, only under columns
		# whose surface biome is the parent, so it never spills next door.
		var parent := BiomeData.num_of(str(rd["parent"]))
		for ccx in range(maxi((int(r[2]) - grid.min_x) / cell, 0), mini((int(r[3]) - grid.min_x) / cell, grid.cell_w - 1) + 1):
			var cx := mini(ccx * cell + cell / 2, grid.width - 1)
			if int(grid.biome[cx]) != parent:
				continue
			for cz in range(int(grid.layer_lines[0][cx]) / cell + 1, int(grid.rock_line[cx]) / cell):
				_paint_cell(grid, ccx, cz, num, lo, hi)
		return
	var deepest := maxf(float(rd["taper"]), float(rd["bottom"]))
	if kind == 1:
		deepest = float(rd["center_depth"]) + float(rd["height"]) * 0.5
	var low_cz := maxi((WorldGenConfig.SEA_LEVEL - roundi(deepest)) / cell, 1)
	var top_cz := (WorldGenConfig.SEA_LEVEL + WorldGenConfig.SURFACE_MAX) / cell
	for cz in range(low_cz, mini(top_cz, grid.cell_h)):
		var z := cz * cell + cell / 2
		var d := float(WorldGenConfig.SEA_LEVEL - z)
		var hw := _row_half(r, rd, n, d)
		if hw <= 0.0:
			continue
		var ccx0 := maxi((centre - roundi(hw) - grid.min_x) / cell, 0)
		var ccx1 := mini((centre + roundi(hw) - grid.min_x) / cell, grid.cell_w - 1)
		for ccx in range(ccx0, ccx1 + 1):
			var x := grid.min_x + ccx * cell + cell / 2
			if absf(float(x - centre)) > hw:
				continue
			# Under the surface strata only: the root starts at the rock line.
			if z >= int(grid.rock_line[mini(ccx * cell + cell / 2, grid.width - 1)]):
				continue
			var i := ccx * grid.cell_h + cz
			var cur := int(grid.biome_cells[i])
			if is_root[cur] == 1 and cur != num:
				var mine := absf(float(x - centre)) / hw
				if _nearest_rel(roots, noises, cur, x, d) <= mine:
					continue
			_paint_cell(grid, ccx, cz, num, lo, hi)


# Half width of root r on the row at depth d (0 = not on this row).
static func _row_half(r: Array, rd: Dictionary, n: FastNoiseLite, d: float) -> float:
	var half := float(r[5])
	var wob := 1.0 + float(rd.get("wobble", 0.0)) * n.get_noise_1d(d)
	if int(r[1]) == 1:
		var dz := (d - float(rd["center_depth"])) / (float(rd["height"]) * 0.5)
		if absf(dz) >= 1.0:
			return 0.0
		return half * wob * sqrt(1.0 - dz * dz)
	var bottom := float(rd["bottom"])
	var taper := maxf(float(rd["taper"]), bottom + 1.0)
	if d <= bottom:
		return half * wob
	if d >= taper:
		return 0.0
	return half * wob * (1.0 - (d - bottom) / (taper - bottom))


# The smallest |x - centre| / half among the roots with biome num `num` (the
# one that holds a contested cell).
static func _nearest_rel(roots: Array, noises: Array[FastNoiseLite], num: int, x: int, d: float) -> float:
	var best := 1e9
	for k in roots.size():
		var r: Array = roots[k]
		if int(r[0]) != num:
			continue
		var hw := _row_half(r, BiomeData.by_num(num)["root"], noises[k], d)
		if hw > 0.0:
			best = minf(best, absf(float(x - int(r[4]))) / hw)
	return best


static func _paint_cell(grid: WorldGrid, ccx: int, cz: int, num: int, lo: PackedInt32Array, hi: PackedInt32Array) -> void:
	grid.biome_cells[ccx * grid.cell_h + cz] = num
	if lo[ccx] < 0 or cz < lo[ccx]:
		lo[ccx] = cz
	if cz > hi[ccx]:
		hi[ccx] = cz
