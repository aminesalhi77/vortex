extends GenPass

# Pass 22 · Phase 6 · biome_convert  (STAMPER, task 14d)
# Turns the underground biome plans into blocks, after every carve, every ore
# pass and the pocket rocks (WORLDGEN_PIPELINE.md D6: biomes convert dirt,
# stone and pocket rock; ores, caves and liquids are left alone):
#   roots    every convertible tile of a root cell -> the root's block mix; in
#            the taper (below `bottom`) the chance falls to 0 at `taper`, so a
#            root dithers into the layer under it
#   pockets  shell mix on the rim (outer 28% of the ellipse), core mix inside
#   rifts    voidstone / void_crystal veins through the rock of a Hum Rift
#   regions  their planned features: blobs and geodes in convertible rock,
#            columns (pillars) grown up from a cave floor through cave air
# "Convertible" is data/biomes.json "convertible" (host rocks, plain soil, the
# 14b pocket rocks). Set pieces (boss arenas, the Nine Wells) are never touched.
#
# Like biome_strata: column strips copied out, converted on WorkerThreadPool and
# joined back in order. Every read of the grid (biome cells, meta, neighbours)
# goes to arrays no thread writes, so threaded == single-threaded.

const REGIONS := preload("res://scripts/world/gen/passes/p08_underground_regions.gd")
# Hum Rifts removed: stubs so the file still compiles without p13b_hum_rifts.gd.
static func rift_noise(_rf: Array) -> float:
	return 0.0
static func rift_x(_rf: Array, _z: int, _n2: float) -> int:
	return 0
const SHELL := 0.72		# ellipse "radius^2" beyond which a pocket cell is shell

var _dither := PackedByteArray()


func _init() -> void:
	super("biome_convert", 6)


class Ctx:
	var dither := PackedByteArray()
	var conv := PackedByteArray()				# 256, by tile + 1
	var protect := PackedByteArray()			# 256, by biome num: 1 = never convert
	var root_lut: Array[PackedInt32Array] = []	# by biome num, empty = not a converting root
	var root_bottom := PackedInt32Array()		# by biome num: depth where the taper starts
	var root_taper := PackedInt32Array()		# by biome num: depth where it ends
	var lo := PackedInt32Array()				# per cell column: lowest root cell, -1 none
	var hi := PackedInt32Array()
	var pockets: Array = []					# [num, x, z, hw, hh, shell lut, core lut]
	var rifts: Array = []						# [num, z_top, z_bottom, half, xs (PackedInt32Array per z)]
	var rift_lut := PackedInt32Array()
	var features: Array = []					# regions plan rows
	var pocket_b: Array[PackedInt32Array] = []	# per strip: pocket indices
	var rift_b: Array[PackedInt32Array] = []
	var feat_b: Array[PackedInt32Array] = []
	# Ore/gem-class outputs (glowing quartz, amethyst, geode...) are not written
	# by the strips: they are queued and placed serially after the join, each
	# only where no 4-neighbour is a different ore or gem, so every ore/gem
	# component stays a single type (ore_probe OR08).
	var gem := PackedByteArray()					# 256, by tile + 1
	var queued: Array[PackedInt32Array] = []		# per strip: [global index, tile]...


func run(grid: WorldGrid) -> void:
	if grid.biome_cells.is_empty():
		return
	_dither.resize(65536)
	for i in 65536:
		_dither[i] = rng.randi() & 0xFF
	var ctx := Ctx.new()
	ctx.dither = _dither
	ctx.conv = BiomeData.convertible()
	ctx.protect.resize(256)
	for e: Dictionary in BiomeData.of_kind("set_piece"):
		var sp: Dictionary = e["set_piece"]
		if not sp.has("rifts"):
			ctx.protect[int(e["num"])] = 1
	ctx.root_lut.resize(256)
	ctx.root_bottom.resize(256)
	ctx.root_taper.resize(256)
	for e2: Dictionary in BiomeData.of_kind("root"):
		var rd: Dictionary = e2["root"]
		var n := int(e2["num"])
		ctx.root_lut[n] = BiomeData.mix_lut(rd["blocks"])
		ctx.root_bottom[n] = int(rd["bottom"])
		ctx.root_taper[n] = maxi(int(rd["taper"]), int(rd["bottom"]) + 1)
	var roots: Dictionary = grid.plans.get("biome_roots", {})
	ctx.lo = roots.get("lo", PackedInt32Array())
	ctx.hi = roots.get("hi", PackedInt32Array())

	for p: Array in (grid.plans.get("layer_pockets", {}) as Dictionary).get("pockets", []):
		var pk: Dictionary = BiomeData.by_num(int(p[0]))["pocket"]
		ctx.pockets.append([int(p[0]), int(p[1]), int(p[2]), int(p[3]), int(p[4]),
			BiomeData.mix_lut(pk["shell"]), BiomeData.mix_lut(pk["core"])])
	var rifts_e := BiomeData.by_id("hum_rifts")
	if not rifts_e.is_empty():
		var veins: Array = ((rifts_e["set_piece"] as Dictionary)["veins"] as Array).duplicate()
		var share := 0.0
		for v: Variant in veins:
			share += float((v as Array)[1])
		if share < 1.0:
			veins.append(["T_AIR", 1.0 - share])
		ctx.rift_lut = BiomeData.mix_lut(veins)
		for rf: Array in (grid.plans.get("hum_rifts", {}) as Dictionary).get("rifts", []):
			var n2 := rift_noise(rf)
			var xs := PackedInt32Array()
			for z in range(int(rf[3]), int(rf[2]) + 1):
				xs.append(rift_x(rf, z, n2))
			ctx.rifts.append([int(rifts_e["num"]), int(rf[2]), int(rf[3]), int(rf[4]), xs])
	ctx.features = (grid.plans.get("underground_regions", {}) as Dictionary).get("features", [])
	ctx.gem.resize(256)
	for t in 255:
		if OreConfig.is_ore_gem(t):
			ctx.gem[t + 1] = 1

	# Strips and buckets (a feature goes to every strip its box touches).
	var strips := CaveCarver.STRIPS
	var strip_w := int(ceil(float(grid.width) / float(strips)))
	for s in strips:
		ctx.queued.append(PackedInt32Array())
		ctx.pocket_b.append(PackedInt32Array())
		ctx.rift_b.append(PackedInt32Array())
		ctx.feat_b.append(PackedInt32Array())
	for i in ctx.pockets.size():
		var p2: Array = ctx.pockets[i]
		_bucket(ctx.pocket_b, grid, int(p2[1]) - int(p2[3]), int(p2[1]) + int(p2[3]), strip_w, i)
	for i in ctx.rifts.size():
		var rf2: Array = ctx.rifts[i]
		var xs2: PackedInt32Array = rf2[4]
		var mn := 1 << 30
		var mx := -(1 << 30)
		for v2: int in xs2:
			mn = mini(mn, v2)
			mx = maxi(mx, v2)
		_bucket(ctx.rift_b, grid, mn - int(rf2[3]), mx + int(rf2[3]), strip_w, i)
	for i in ctx.features.size():
		var f: Array = ctx.features[i]
		var reach := maxi(int(f[5]), int(f[6])) + 2
		_bucket(ctx.feat_b, grid, int(f[3]) - reach, int(f[3]) + reach, strip_w, i)

	var parts: Array[PackedByteArray] = []
	parts.resize(strips)
	var job := func(sidx: int) -> void:
		var c0 := sidx * strip_w
		var c1 := mini(c0 + strip_w, grid.width)
		if c0 >= c1:
			parts[sidx] = PackedByteArray()
			return
		var part := grid.tiles.slice(c0 * grid.height, c1 * grid.height)
		_roots(grid, ctx, part, c0, c1)
		_pockets(grid, ctx, part, c0, c1, ctx.pocket_b[sidx], ctx.queued[sidx])
		_rifts(grid, ctx, part, c0, c1, ctx.rift_b[sidx])
		_features(grid, ctx, part, c0, c1, ctx.feat_b[sidx], ctx.queued[sidx])
		parts[sidx] = part
	if CaveCarver.threads_enabled:
		var id := WorkerThreadPool.add_group_task(job, strips, -1, true, "biome convert strips")
		WorkerThreadPool.wait_for_group_task_completion(id)
	else:
		for sidx in strips:
			job.call(sidx)
	var out := PackedByteArray()
	for part: PackedByteArray in parts:
		out.append_array(part)
	_place_queued(grid, ctx, out)
	grid.tiles = out


# The queued ore/gem-class cells, in strip order (deterministic), each written
# only if it is still convertible and no 4-neighbour is a different ore/gem.
static func _place_queued(grid: WorldGrid, ctx: Ctx, tiles: PackedByteArray) -> void:
	var h := grid.height
	var size := tiles.size()
	for q: PackedInt32Array in ctx.queued:
		for k in range(0, q.size(), 2):
			var gi := q[k]
			var t1 := q[k + 1] + 1
			if ctx.conv[tiles[gi]] == 0:
				continue
			var ok := true
			for n: int in [gi - 1, gi + 1, gi - h, gi + h]:
				if n < 0 or n >= size:
					continue
				var nv := tiles[n]
				if nv != t1 and ctx.gem[nv] == 1:
					ok = false
					break
			if ok:
				tiles[gi] = t1


static func _bucket(b: Array[PackedInt32Array], grid: WorldGrid, x0: int, x1: int, strip_w: int, i: int) -> void:
	var s0 := clampi((x0 - grid.min_x) / strip_w, 0, b.size() - 1)
	var s1 := clampi((x1 - grid.min_x) / strip_w, 0, b.size() - 1)
	for s in range(s0, s1 + 1):
		b[s].append(i)


# Root cells: every convertible tile. Walks each column's root cells as runs of
# one root, so the inner loop is a read, a table lookup and a write; only the
# rows below the root's `bottom` pay for the taper test.
static func _roots(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int) -> void:
	if ctx.lo.is_empty():
		return
	var cell := WorldGenConfig.BIOME_CELL
	var h := grid.height
	var cells := grid.biome_cells
	var ch := grid.cell_h
	var conv := ctx.conv
	var dither := ctx.dither
	var sea := WorldGenConfig.SEA_LEVEL
	for cx in range(c0, c1):
		var ccx := cx / cell
		var lo := ctx.lo[ccx]
		if lo < 0:
			continue
		var hi := ctx.hi[ccx]
		var lbase := (cx - c0) * h
		var x := cx - grid.half_width
		var row := (x & 0xFF) << 8
		var cbase := ccx * ch
		# A root's label starts at the rock line, its blocks at the topsoil
		# floor: the topsoil keeps its surface biome's strata (biome_strata).
		var top_z: int = grid.layer_lines[0][cx] + 1
		var cz := lo
		while cz <= hi:
			var num := int(cells[cbase + cz])
			var run_end := cz + 1
			while run_end <= hi and int(cells[cbase + run_end]) == num:
				run_end += 1
			var lut: PackedInt32Array = ctx.root_lut[num]
			if not lut.is_empty():
				var bottom := ctx.root_bottom[num]
				var taper := ctx.root_taper[num]
				var z0 := cz * cell
				var z1 := mini(mini(run_end * cell, h), top_z)
				# Rows above `bottom` (depth) convert outright.
				var z_full := maxi(z0, sea - bottom)
				for z in range(z_full, z1):
					var i := lbase + z
					var v: int = part[i]
					if conv[v] != 0:
						part[i] = lut[dither[row | (z & 0xFF)]] + 1
				# Taper rows: keep the host rock with a chance that grows to 1.
				for z in range(z0, mini(z_full, z1)):
					var i2 := lbase + z
					var v2: int = part[i2]
					if conv[v2] == 0:
						continue
					var keep := (sea - z - bottom) * 256 / (taper - bottom)
					if int(dither[((z * 7 + x) & 0xFF) << 8 | ((x * 3 + z) & 0xFF)]) >= keep:
						part[i2] = lut[dither[row | (z & 0xFF)]] + 1
			cz = run_end


static func _pockets(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int, idx: PackedInt32Array,
		queue: PackedInt32Array) -> void:
	var h := grid.height
	var conv := ctx.conv
	var dither := ctx.dither
	for k: int in idx:
		var p: Array = ctx.pockets[k]
		var px := int(p[1])
		var pz := int(p[2])
		var hw := float(p[3])
		var hh := float(p[4])
		var shell: PackedInt32Array = p[5]
		var core: PackedInt32Array = p[6]
		var x0 := maxi(px - int(hw), grid.min_x + c0)
		var x1 := mini(px + int(hw), grid.min_x + c1 - 1)
		for x in range(x0, x1 + 1):
			var u := float(x - px) / hw
			var rem := 1.0 - u * u
			if rem <= 0.0:
				continue
			var dz := int(hh * sqrt(rem))
			var cx := x + grid.half_width
			var lbase := (cx - c0) * h
			var cbase := (cx / WorldGenConfig.BIOME_CELL) * grid.cell_h
			for z in range(maxi(pz - dz, 1), mini(pz + dz, h - 1) + 1):
				var i := lbase + z
				if conv[part[i]] == 0 or int(grid.biome_cells[cbase + z / WorldGenConfig.BIOME_CELL]) != int(p[0]):
					continue
				var v := float(z - pz) / hh
				var pick := int(dither[((x & 0xFF) << 8) | (z & 0xFF)])
				var t := shell[pick] if u * u + v * v > SHELL else core[pick]
				if ctx.gem[t + 1] == 1:
					queue.append(cx * h + z)
					queue.append(t)
				else:
					part[i] = t + 1


static func _rifts(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int, idx: PackedInt32Array) -> void:
	var h := grid.height
	var cell := WorldGenConfig.BIOME_CELL
	var conv := ctx.conv
	var dither := ctx.dither
	var lut := ctx.rift_lut
	for k: int in idx:
		var rf: Array = ctx.rifts[k]
		var num := int(rf[0])
		var top := int(rf[1])
		var bottom := int(rf[2])
		var half := int(rf[3])
		var xs: PackedInt32Array = rf[4]
		for z in range(bottom, top + 1):
			var xc: int = xs[z - bottom]
			for x in range(maxi(xc - half, grid.min_x + c0), mini(xc + half, grid.min_x + c1 - 1) + 1):
				var cx := x + grid.half_width
				if int(grid.biome_cells[(cx / cell) * grid.cell_h + z / cell]) != num:
					continue
				var i := (cx - c0) * h + z
				if conv[part[i]] == 0:
					continue
				var t: int = lut[int(dither[((x * 5 + z) & 0xFF) << 8 | ((z * 3 + x) & 0xFF)])]
				if t >= 0:
					part[i] = t + 1


static func _features(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int, idx: PackedInt32Array,
		queue: PackedInt32Array) -> void:
	var h := grid.height
	var cell := WorldGenConfig.BIOME_CELL
	var conv := ctx.conv
	var lo_x := grid.min_x + c0
	var hi_x := grid.min_x + c1 - 1
	for k: int in idx:
		var f: Array = ctx.features[k]
		var code := int(f[0])
		var tile := int(f[1]) + 1
		var core := int(f[2]) + 1
		var fx := int(f[3])
		var fz := int(f[4])
		var a := int(f[5])
		var b := int(f[6])
		var num := int(f[7])
		# The feature belongs to its region: skip it once a root, pocket, set
		# piece or rift has taken that cell.
		if grid.biome_at(fx, fz) != num:
			continue
		if code == REGIONS.TYPE_COLUMNS:
			_column(grid, part, c0, lo_x, hi_x, fx, fz, a, b, tile, num)
			continue
		var r2 := float(a * a)
		var inner := float((a - 2) * (a - 2))
		for x in range(maxi(fx - a, lo_x), mini(fx + a, hi_x) + 1):
			var dx := x - fx
			var rem := r2 - float(dx * dx)
			if rem < 0.0:
				continue
			var dz := int(sqrt(rem))
			var gcx := x + grid.half_width
			var lbase := (gcx - c0) * h
			var cbase := (gcx / cell) * grid.cell_h
			for z in range(maxi(fz - dz, 1), mini(fz + dz, h - 1) + 1):
				var i := lbase + z
				# Only the feature's own region: never into a root, pocket, rift or
				# set piece next door.
				if conv[part[i]] == 0 or int(grid.biome_cells[cbase + z / cell]) != num:
					continue
				var d2 := float(dx * dx + (z - fz) * (z - fz))
				var t1 := core if (code == REGIONS.TYPE_GEODES and d2 < inner) else tile
				if ctx.gem[t1] == 1:
					queue.append(gcx * h + z)
					queue.append(t1 - 1)
				else:
					part[i] = t1


# A pillar `w` wide: find the cave floor under (x, z) (within `ht` tiles), then
# fill cave air upward until rock or `ht` tiles. Never inside a reserved room.
static func _column(grid: WorldGrid, part: PackedByteArray, c0: int, lo_x: int, hi_x: int,
		fx: int, fz: int, w: int, ht: int, tile: int, num: int) -> void:
	var h := grid.height
	var cx := fx + grid.half_width
	if grid.tiles[cx * h + fz] != 0:
		return		# planned inside rock: nothing to grow in
	var floor_z := fz
	while floor_z > fz - ht and floor_z > 4 and grid.tiles[cx * h + floor_z - 1] == 0:
		floor_z -= 1
	if floor_z <= fz - ht or floor_z <= 4:
		return		# no floor close enough
	for x in range(maxi(fx - w / 2, lo_x), mini(fx - w / 2 + w - 1, hi_x) + 1):
		var gcx := x + grid.half_width
		var lbase := (gcx - c0) * h
		for z in range(floor_z, mini(floor_z + ht, h - 1)):
			var gi := gcx * h + z
			if grid.tiles[gi] != 0 and z > floor_z:
				break
			if (grid.meta[gi] & WorldGrid.META_ROOM) != 0:
				break
			if grid.biome_at(x, z) != num:
				break
			if part[lbase + z] == 0:
				part[lbase + z] = tile
