class_name CaveCarver
extends RefCounted

# ============================================================
#	Shared carving for every cave pass (task 14e)
# ============================================================
#	The world is column-major, so the natural unit is a vertical SPAN of one
#	column. A disc is a set of spans, a room is one span per column, a worm is
#	a chain of discs. Spans are written 8 bytes at a time (encode_s64), which
#	is what makes ~7,000 worms on a Medium world affordable in GDScript.
#
#	Every carve:
#	  - leaves `cover` tiles of rock under the surface (entrances pass -1)
#	  - never enters the spawn safe zone near the surface
#	  - never touches the bottom CARVE_FLOOR_Z rows or the outermost columns
#	  - sets meta to (category | META_CARVED), so cave_size_at() can answer
#	Carving only ever writes air: it never reads tiles, so a worm's path
#	depends on its seed alone (determinism rule 5).
# ============================================================

const C := preload("res://scripts/world/gen/worldgen_config.gd")


# Air from z0 to z1 (inclusive) in column x. Returns tiles opened.
# TUNNEL spans are widened to CAVE_MIN_TUNNEL_HEIGHT so a main route is always
# tall enough to stand in, even where the cover limit shaves the ceiling: the
# span grows downward (into rock), never up through the cover.
static func span(grid: WorldGrid, x: int, z0: int, z1: int, category: int, cover: int = C.CAVE_COVER_MIN) -> int:
	if x <= grid.min_x + 1 or x >= grid.max_x - 1:
		return 0
	var cx := x + grid.half_width
	var surf: int = grid.surface[cx]
	var top := surf - cover
	if absi(x) <= C.SAFE_ZONE_HALF:
		top = mini(top, surf - C.SAFE_ZONE_DEPTH)
	z1 = mini(mini(z1, top), grid.height - 1)
	z0 = maxi(z0, C.CARVE_FLOOR_Z)
	if category == Constants.CAVE_TUNNEL and z1 - z0 + 1 < C.CAVE_MIN_TUNNEL_HEIGHT:
		# Grow down, not up: the ceiling must keep its rock cover.
		z0 = maxi(z0 - (C.CAVE_MIN_TUNNEL_HEIGHT - (z1 - z0 + 1)), C.CARVE_FLOOR_Z)
	if z1 < z0:
		return 0
	var m := category | WorldGrid.META_CARVED
	var pattern := m * 0x0101010101010101
	var i := cx * grid.height + z0
	var end := cx * grid.height + z1 + 1
	while end - i >= 8:
		grid.tiles.encode_s64(i, 0)
		grid.meta.encode_s64(i, pattern)
		i += 8
	while i < end:
		grid.tiles[i] = 0
		grid.meta[i] = m
		i += 1
	return z1 - z0 + 1


# clip_lo/clip_hi (inclusive x range) let threaded carving keep each worker
# inside its own strip of columns.
static func disc(grid: WorldGrid, fx: float, fz: float, r: float, category: int, cover: int = C.CAVE_COVER_MIN,
		clip_lo: int = 1, clip_hi: int = 0) -> void:
	var ri := int(ceil(r))
	var cx := roundi(fx)
	var cz := roundi(fz)
	var r2 := r * r
	if cover != C.CAVE_COVER_MIN:
		for dx in range(-ri, ri + 1):
			var d2 := r2 - float(dx * dx)
			if d2 < 0.0:
				continue
			var half := int(sqrt(d2))
			span(grid, cx + dx, cz - half, cz + half, category, cover)
		return
	# Fast path for the common cover: the per-column ceiling is precomputed
	# once per world (top_limits), and the span writes are inlined, because a
	# Medium world opens a few million spans and every call costs.
	var limits := top_limits(grid)
	var h := grid.height
	var m := category | WorldGrid.META_CARVED
	var pattern := m * 0x0101010101010101
	var tall := category == Constants.CAVE_TUNNEL
	var lo_x := grid.min_x + 2
	var hi_x := grid.max_x - 2
	if clip_hi >= clip_lo:
		lo_x = maxi(lo_x, clip_lo)
		hi_x = mini(hi_x, clip_hi)
	for dx in range(-ri, ri + 1):
		var x := cx + dx
		if x < lo_x or x > hi_x:
			continue
		var d2 := r2 - float(dx * dx)
		if d2 < 0.0:
			continue
		var half := int(sqrt(d2))
		var col := x + grid.half_width
		var z0 := maxi(cz - half, C.CARVE_FLOOR_Z)
		var z1 := mini(cz + half, limits[col])
		if tall and z1 - z0 + 1 < C.CAVE_MIN_TUNNEL_HEIGHT:
			z0 = maxi(z0 - (C.CAVE_MIN_TUNNEL_HEIGHT - (z1 - z0 + 1)), C.CARVE_FLOOR_Z)
		if z1 < z0:
			continue
		var i := col * h + z0
		var end := col * h + z1 + 1
		while end - i >= 8:
			grid.tiles.encode_s64(i, 0)
			grid.meta.encode_s64(i, pattern)
			i += 8
		while i < end:
			grid.tiles[i] = 0
			grid.meta[i] = m
			i += 1


# Highest Z a normal carve may open in each column: surface - CAVE_COVER_MIN,
# lower inside the spawn safe zone. Built once per world and cached on the grid.
static func top_limits(grid: WorldGrid) -> PackedInt32Array:
	if grid.carve_limits.size() == grid.width:
		return grid.carve_limits
	var lim := PackedInt32Array()
	lim.resize(grid.width)
	for col in grid.width:
		var x := col - grid.half_width
		var top: int = grid.surface[col] - C.CAVE_COVER_MIN
		if absi(x) <= C.SAFE_ZONE_HALF:
			top = mini(top, grid.surface[col] - C.SAFE_ZONE_DEPTH)
		lim[col] = mini(top, grid.height - 1)
	grid.carve_limits = lim
	return lim


# A TileRunner worm. `seed` drives the whole path; nothing it carves is read
# back. The radius follows the layer the worm is in, so a tunnel that dives
# from Stonebeds into the Crystal Caverns widens on the way.
# vertical_damp < 1 flattens the path; down_bias pulls it downward (entrances).
static func worm(grid: WorldGrid, x: float, z: float, length: float, seed: int, category: int,
		cover: int = C.CAVE_COVER_MIN, vertical_damp: float = C.WORM_VERTICAL_DAMP,
		down_bias: float = 0.0, radius_override: Vector2 = Vector2.ZERO, branch_chance: float = 0.0,
		radius_scale: float = 1.0, sink: PackedFloat32Array = PackedFloat32Array(), use_sink: bool = false) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var branches := 0
	var ang := r.randf() * TAU
	var vx := cos(ang)
	var vz := sin(ang) * vertical_damp - down_bias
	var travelled := 0.0
	var rad := -1.0
	while travelled < length:
		var xi := roundi(x)
		var zi := roundi(z)
		if xi <= grid.min_x + 2 or xi >= grid.max_x - 2 or zi <= C.CARVE_FLOOR_Z + 2 or zi >= grid.height - 2:
			return
		var rr: Vector2 = radius_override
		if rr == Vector2.ZERO:
			rr = C.WORM_RADIUS.get(grid.layer_at(xi, zi), Vector2(3.0, 6.0))
		rr *= radius_scale
		if rad < 0.0:
			rad = r.randf_range(rr.x, rr.y)
		# The radius drifts slowly inside the current layer's range.
		rad = clampf(rad + r.randf_range(-0.6, 0.6), rr.x, rr.y)
		if use_sink:
			sink.append(x)
			sink.append(z)
			sink.append(rad)
		else:
			disc(grid, x, z, rad, category, cover)
		# Branches turn single tunnels into networks. A branch is a thinner,
		# shorter worm with its own sub-seed, so it never shifts this path.
		if branch_chance > 0.0 and r.randf() < branch_chance:
			branches += 1
			worm(grid, x, z, length * r.randf_range(0.2, 0.5), GenRng.sub_seed(seed, branches), category,
				cover, vertical_damp, down_bias, radius_override, 0.0, radius_scale * 0.75, sink, use_sink)
		var step := maxf(1.0, rad * C.WORM_STEP_SHARE)
		x += vx * step
		z += vz * step
		travelled += step
		vx += r.randf_range(-C.WORM_TURN, C.WORM_TURN)
		vz += r.randf_range(-C.WORM_TURN, C.WORM_TURN) * vertical_damp - down_bias * 0.3
		var n := sqrt(vx * vx + vz * vz)
		if n > 1.0:
			vx /= n
			vz /= n
		# Keep a minimum heading so a worm never stalls in place.
		if n < 0.3:
			vx += 0.3 if vx >= 0.0 else -0.3


# A room: one span per column, roof and floor following an ellipse with a
# jagged rim. `superness` > 2 flattens the ends into a long hall.
# Returns the number of tiles opened.
static func room(grid: WorldGrid, cx: int, cz: int, half_w: int, roof: int, floor: int, category: int,
		rim: FastNoiseLite, rim_share: float = C.ROOM_RIM_NOISE, superness: float = 2.0) -> int:
	var opened := 0
	for x in range(cx - half_w, cx + half_w + 1):
		var t := absf(float(x - cx)) / float(half_w)
		var shape := pow(maxf(1.0 - pow(t, superness), 0.0), 1.0 / superness)
		var jag_top := 1.0 + rim.get_noise_2d(float(x), 0.0) * rim_share
		var jag_bot := 1.0 + rim.get_noise_2d(float(x), 500.0) * rim_share
		var up := int(float(roof) * shape * jag_top)
		var down := int(float(floor) * shape * jag_bot)
		if up + down <= 0:
			continue
		opened += span(grid, x, cz - down, cz + up, category)
	return opened


# Fill a column span back with solid rock (sealed rooms, shells) and clear its
# cave category. Ignores cover: only used inside reserved rooms.
static func fill(grid: WorldGrid, x: int, z0: int, z1: int, tile: int) -> void:
	if not grid.in_x(x):
		return
	var cx := x + grid.half_width
	z0 = maxi(z0, C.CARVE_FLOOR_Z)
	z1 = mini(z1, grid.height - 1)
	for z in range(z0, z1 + 1):
		var i := cx * grid.height + z
		grid.tiles[i] = tile + 1
		grid.meta[i] = 0


# ------------------------------------------------------------
#	Threaded worms
# ------------------------------------------------------------
# Many worms at once: every path is walked first (one thread, cheap), giving a
# list of discs; the world is then cut into vertical strips and the strips are
# carved in parallel. The grid is column-major, so a strip is one contiguous
# block of memory and no two workers ever write the same byte. Carving only
# writes "air + this category", so the result does not depend on which strip
# finishes first: worldgen_probe W29f proves threaded == single-threaded.

const STRIPS := 32


# worms: [x, z, length, seed] rows. Same arguments as worm() otherwise.
# Tests switch this off to prove threaded and single-threaded carving match.
static var threads_enabled: bool = C.CAVE_THREADS


static func worms(grid: WorldGrid, list: Array, category: int, length_scale: float, branch_chance: float) -> void:
	var threaded := threads_enabled
	var t0 := Time.get_ticks_usec()
	var discs := PackedFloat32Array()
	for w: Array in list:
		worm(grid, float(w[0]), float(w[1]), float(w[2]) * length_scale, int(w[3]), category,
			C.CAVE_COVER_MIN, C.WORM_VERTICAL_DAMP, 0.0, Vector2.ZERO, branch_chance, 1.0, discs, true)
	carve_discs(grid, discs, category, t0)


# Carve a flat list of discs (x, z, r triples) with the normal cover, strip by
# strip on worker threads. Used by worms() and small_holes.
static func carve_discs(grid: WorldGrid, discs: PackedFloat32Array, category: int, t0: int = 0) -> void:
	var threaded := threads_enabled
	top_limits(grid)		# build the shared cache before any worker reads it
	var strip_w := int(ceil(float(grid.width) / float(STRIPS)))
	var buckets: Array[PackedInt32Array] = []
	for i in STRIPS:
		buckets.append(PackedInt32Array())
	for d in range(0, discs.size(), 3):
		var x := discs[d]
		var r := discs[d + 2]
		# A disc covers columns round(x) +- ceil(r), i.e. at most x +- (r + 1.5).
		var s0 := clampi(int(floor((x - r - 2.0 - float(grid.min_x)) / float(strip_w))), 0, STRIPS - 1)
		var s1 := clampi(int(floor((x + r + 2.0 - float(grid.min_x)) / float(strip_w))), 0, STRIPS - 1)
		for s in range(s0, s1 + 1):
			buckets[s].append(d)
	# Each strip is copied out, carved privately (no shared writes, so no
	# contention and no races), and the strips are joined back in order.
	var limits := grid.carve_limits
	var holders: Array[StripResult] = []
	for i in STRIPS:
		holders.append(StripResult.new())
	var job := func(s: int) -> void:
		var lo := grid.min_x + s * strip_w
		var hi := mini(lo + strip_w - 1, grid.max_x)
		if lo > hi:
			return
		var a := (lo + grid.half_width) * grid.height
		var b := (hi + grid.half_width + 1) * grid.height
		var tk := grid.tiles.slice(a, b)
		var mk := grid.meta.slice(a, b)
		_carve_strip(tk, mk, lo, hi, grid, limits, discs, buckets[s], category)
		holders[s].tiles = tk
		holders[s].meta = mk
	var t1 := Time.get_ticks_usec()
	if threaded:
		var id := WorkerThreadPool.add_group_task(job, STRIPS, -1, true, "cave strips")
		WorkerThreadPool.wait_for_group_task_completion(id)
	else:
		for s in STRIPS:
			job.call(s)
	var tiles := PackedByteArray()
	var meta := PackedByteArray()
	for hld: StripResult in holders:
		tiles.append_array(hld.tiles)
		meta.append_array(hld.meta)
	grid.tiles = tiles
	grid.meta = meta
	if OS.has_environment("VORTEX_GEN_TIMING"):
		print("    %d discs, paths %d ms, carving %d ms (threaded %s)" % [
			discs.size() / 3, (t1 - t0) / 1000 if t0 > 0 else 0, (Time.get_ticks_usec() - t1) / 1000, threaded])


class StripResult:
	var tiles := PackedByteArray()
	var meta := PackedByteArray()


# Carve every disc of one strip into that strip's private copy. Columns lo..hi;
# index = (x - lo) * height + z inside the copy.
static func _carve_strip(tiles: PackedByteArray, meta: PackedByteArray, lo: int, hi: int, grid: WorldGrid,
		limits: PackedInt32Array, discs: PackedFloat32Array, idx: PackedInt32Array, category: int) -> void:
	var h := grid.height
	var m := category | WorldGrid.META_CARVED
	var pattern := m * 0x0101010101010101
	var tall := category == Constants.CAVE_TUNNEL
	var lo_x := maxi(grid.min_x + 2, lo)
	var hi_x := mini(grid.max_x - 2, hi)
	var half_w := grid.half_width
	for d: int in idx:
		var r := discs[d + 2]
		var ri := int(ceil(r))
		var cx := roundi(discs[d])
		var cz := roundi(discs[d + 1])
		var r2 := r * r
		for x in range(maxi(cx - ri, lo_x), mini(cx + ri, hi_x) + 1):
			var dx := x - cx
			var d2 := r2 - float(dx * dx)
			if d2 < 0.0:
				continue
			var half := int(sqrt(d2))
			var z0 := maxi(cz - half, C.CARVE_FLOOR_Z)
			var z1 := mini(cz + half, limits[x + half_w])
			if tall and z1 - z0 + 1 < C.CAVE_MIN_TUNNEL_HEIGHT:
				z0 = maxi(z0 - (C.CAVE_MIN_TUNNEL_HEIGHT - (z1 - z0 + 1)), C.CARVE_FLOOR_Z)
			if z1 < z0:
				continue
			var i := (x - lo) * h + z0
			var end := (x - lo) * h + z1 + 1
			while end - i >= 8:
				tiles.encode_s64(i, 0)
				meta.encode_s64(i, pattern)
				i += 8
			while i < end:
				tiles[i] = 0
				meta[i] = m
				i += 1
