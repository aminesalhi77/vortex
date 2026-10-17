extends GenPass

# Pass 02 · Phase 1 · heightmap
# Surface Z per column: rolling hills (+-25), rare mountains (up to +170) and
# valleys (down to -45), and a flat 13-tile spawn at x = 0 that eases into the
# hills. 1D noise, sampled once per column.
#
# Task 14c: when biome_layout has run, each column's height comes from its
# surface biome's terrain shape in data/biomes.json ("hills", "flat", "dunes",
# "ridged" = Greyspire Crags, "coast" = the sea floor), and two neighbouring
# biomes blend over BIOME_HEIGHT_BLEND columns, so a Crag rises out of the hills
# instead of standing like a wall. The Crags replace 14a's random mountains;
# valleys stay, but only wholly inside a Verdant span. Crag and Coast spans are
# recorded in plan.features exactly like 14a's mountains, because W4 holds every
# other column within +-HILL_AMPLITUDE. With biome_layout switched off this pass
# is exactly the 14a heightmap.



func _init() -> void:
	super("heightmap", 1)


func run(grid: WorldGrid) -> void:
	var hills := make_noise(1, WorldGenConfig.HILL_PERIOD, 3)
	var bumps := make_noise(2, WorldGenConfig.HILL_DETAIL_PERIOD, 2)
	var crags := make_noise(3, 24.0, 2)

	var height := PackedFloat32Array()
	height.resize(grid.width)
	for cx in grid.width:
		var x := cx - grid.half_width
		var h := hills.get_noise_1d(float(x)) * (1.0 - WorldGenConfig.HILL_DETAIL_SHARE) \
			+ bumps.get_noise_1d(float(x)) * WorldGenConfig.HILL_DETAIL_SHARE
		height[cx] = h * WorldGenConfig.HILL_AMPLITUDE

	var features: Array = []
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	if layout.is_empty():
		_add_features(grid, height, crags, true, features)
		_add_features(grid, height, crags, false, features)
	else:
		_biome_heights(grid, height, hills, bumps, crags, layout["spans"], features)
		_add_features(grid, height, crags, false, features, BiomeData.num_of(WorldGenConfig.BIOME_VALLEY_HOST))

	# Flat spawn: x -6..+6 share the height at x = 0, then ease back into the
	# hills over SPAWN_BLEND tiles on each side.
	var flat: float = roundf(height[grid.half_width])
	for cx in grid.width:
		var ax := absi(cx - grid.half_width)
		if ax <= WorldGenConfig.SPAWN_FLAT_HALF:
			height[cx] = flat
		elif ax < WorldGenConfig.SPAWN_FLAT_HALF + WorldGenConfig.SPAWN_BLEND:
			var t := float(ax - WorldGenConfig.SPAWN_FLAT_HALF) / float(WorldGenConfig.SPAWN_BLEND)
			t = t * t * (3.0 - 2.0 * t)
			height[cx] = lerpf(flat, height[cx], t)

	for cx in grid.width:
		grid.surface[cx] = clampi(WorldGenConfig.SEA_LEVEL + roundi(height[cx]), WorldGenConfig.SURFACE_MIN, WorldGenConfig.SURFACE_MAX)

	# features: [centre x, half width, height (+ mountain / - valley)]
	# "biomes": true marks a heightmap shaped by surface biome (task 14c).
	grid.plans["heightmap"] = {"flat_z": WorldGenConfig.SEA_LEVEL + int(flat), "features": features, "biomes": not layout.is_empty()}


# Mountains (up) or valleys (down). Feature i uses its own sub-seed, so the
# count can change without moving the others. Kept away from spawn.
func _add_features(grid: WorldGrid, height: PackedFloat32Array, crags: FastNoiseLite, mountains: bool, features: Array, only_biome: int = -1) -> void:
	var per_1000: float = WorldGenConfig.MOUNTAINS_PER_1000 if mountains else WorldGenConfig.VALLEYS_PER_1000
	var count := roundi(float(grid.width) / 1000.0 * per_1000)
	var salt := 100 if mountains else 200
	for i in count:
		var r := RandomNumberGenerator.new()
		r.seed = GenRng.sub_seed(seed, salt + i)
		var w: int
		var amount: float
		if mountains:
			w = r.randi_range(WorldGenConfig.MOUNTAIN_WIDTH_MIN, WorldGenConfig.MOUNTAIN_WIDTH_MAX)
			amount = float(r.randi_range(WorldGenConfig.MOUNTAIN_HEIGHT_MIN, WorldGenConfig.MOUNTAIN_HEIGHT_MAX))
		else:
			w = r.randi_range(WorldGenConfig.VALLEY_WIDTH_MIN, WorldGenConfig.VALLEY_WIDTH_MAX)
			amount = -float(r.randi_range(WorldGenConfig.VALLEY_DEPTH_MIN, WorldGenConfig.VALLEY_DEPTH_MAX))
		var half := w / 2
		var lo := grid.min_x + half + 1
		var hi := grid.max_x - half - 1
		var cx_feat := 0
		var placed := false
		for attempt in 8:
			cx_feat = r.randi_range(lo, hi)
			if absi(cx_feat) - half > WorldGenConfig.SPAWN_FEATURE_GUARD \
					and (only_biome < 0 or _all_biome(grid, cx_feat - half, cx_feat + half, only_biome)):
				placed = true
				break
		if not placed:
			continue
		features.append([cx_feat, half, int(amount)])
		for x in range(cx_feat - half, cx_feat + half + 1):
			var t := float(x - cx_feat) / float(half)
			var bump := (1.0 - t * t)
			bump *= bump
			var shape := amount * bump
			if mountains:
				# Crags only near the top, so slopes stay walkable.
				shape += crags.get_noise_1d(float(x)) * 10.0 * bump * bump
			height[x + grid.half_width] += shape


# True when every column in [x0, x1] has surface biome `num` (task 14c: valleys
# only inside Verdant).
static func _all_biome(grid: WorldGrid, x0: int, x1: int, num: int) -> bool:
	for x in range(x0, x1 + 1):
		if not grid.in_x(x) or int(grid.biome[x + grid.half_width]) != num:
			return false
	return true


# ============================================================
#	Task 14c: heights from the surface biome
# ============================================================

func _biome_heights(grid: WorldGrid, height: PackedFloat32Array, hills: FastNoiseLite, bumps: FastNoiseLite,
		crags: FastNoiseLite, spans: Array, features: Array) -> void:
	var hb := WorldGenConfig.BIOME_HEIGHT_BLEND / 2
	for i in spans.size():
		var s: Array = spans[i]
		var e := BiomeData.by_num(int(s[0]))
		for x in range(int(s[1]), int(s[2]) + 1):
			height[x + grid.half_width] = _shape(e, x, int(s[1]), int(s[2]), grid, hills, bumps, crags)
	# Blend across every border: left biome's shape eases into the right one's.
	for i in range(spans.size() - 1):
		var a: Array = spans[i]
		var b: Array = spans[i + 1]
		var ea := BiomeData.by_num(int(a[0]))
		var eb := BiomeData.by_num(int(b[0]))
		var xb := int(b[1])
		for x in range(maxi(xb - hb, grid.min_x), mini(xb + hb, grid.max_x + 1)):
			var t := smoothstep(float(xb - hb), float(xb + hb), float(x))
			var ha := _shape(ea, x, int(a[1]), int(a[2]), grid, hills, bumps, crags)
			var hbv := _shape(eb, x, int(b[1]), int(b[2]), grid, hills, bumps, crags)
			height[x + grid.half_width] = lerpf(ha, hbv, t)
	# A Crag or Coast span is recorded as a 14a-style feature [centre x, half
	# width, height], covering exactly the columns (blend included) whose height
	# leaves +-HILL_AMPLITUDE. W4 then counts the rest as hills, and the feature
	# share stays as small as the terrain allows.
	for s2: Array in spans:
		var e2 := BiomeData.by_num(int(s2[0]))
		var ter: Dictionary = e2["terrain"]
		if not WorldGenConfig.BIOME_FEATURE_SHAPES.has(str(ter["shape"])):
			continue
		var lo := 1 << 30
		var hi := -(1 << 30)
		for x in range(maxi(int(s2[1]) - hb, grid.min_x), mini(int(s2[2]) + hb, grid.max_x) + 1):
			if absf(height[x + grid.half_width]) > WorldGenConfig.HILL_AMPLITUDE:
				lo = mini(lo, x)
				hi = maxi(hi, x)
		if hi >= lo:
			features.append([(lo + hi) / 2, (hi - lo + 1) / 2 + 1, roundi(float(ter["base"]))])


# One biome's surface height (tiles above SEA_LEVEL) at column x, for a span
# x0..x1. Evaluated outside the span too (for the blend); envelope shapes
# fall to zero at their span's edges.
func _shape(e: Dictionary, x: int, x0: int, x1: int, grid: WorldGrid,
		hills: FastNoiseLite, bumps: FastNoiseLite, crags: FastNoiseLite) -> float:
	var ter: Dictionary = e["terrain"]
	var shape := str(ter["shape"])
	var base := float(ter["base"])
	var amp := float(ter["amp"])
	var period := maxf(float(ter.get("period", WorldGenConfig.HILL_PERIOD)), 1.0)
	var k := WorldGenConfig.HILL_PERIOD / period
	var fx := float(x) * k
	var n := hills.get_noise_1d(fx) * (1.0 - WorldGenConfig.HILL_DETAIL_SHARE) \
		+ bumps.get_noise_1d(fx) * WorldGenConfig.HILL_DETAIL_SHARE
	var amp_cap := WorldGenConfig.HILL_AMPLITUDE
	match shape:
		"flat", "hills":
			return clampf(base + amp * n, -amp_cap, amp_cap)
		"dunes":
			return clampf(base + amp * (0.6 - absf(n) * 1.2), -amp_cap, amp_cap)
		"ridged":
			var t := clampf(float(x - x0) / float(maxi(x1 - x0, 1)), 0.0, 1.0)
			var env := pow(sin(PI * t), 0.6)
			# Two or three broad ridges per massif, not a field of needles.
			var r := 1.0 - absf(hills.get_noise_1d(fx * 0.55 + 7919.0))
			r *= r
			return (base + amp * r) * env + crags.get_noise_1d(float(x)) * 10.0 * env * env
		"coast":
			# 0 at the land edge of the span, 1 at the world edge.
			var w := float(maxi(x1 - x0, 1))
			var t2 := float(x1 - x) / w if x0 <= grid.min_x else float(x - x0) / w
			t2 = clampf(t2, 0.0, 1.0)
			return base * smoothstep(0.0, 0.6, t2) + bumps.get_noise_1d(float(x)) * 2.0
	return base + amp * n
