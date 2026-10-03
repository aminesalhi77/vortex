extends GenPass

# Pass 02 · Phase 1 · heightmap
# Surface Z per column: rolling hills (+-25), rare mountains (up to +170) and
# valleys (down to -45), and a flat 13-tile spawn at x = 0 that eases into the
# hills. 1D noise, sampled once per column.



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
	_add_features(grid, height, crags, true, features)
	_add_features(grid, height, crags, false, features)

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
	grid.plans["heightmap"] = {"flat_z": WorldGenConfig.SEA_LEVEL + int(flat), "features": features}


# Mountains (up) or valleys (down). Feature i uses its own sub-seed, so the
# count can change without moving the others. Kept away from spawn.
func _add_features(grid: WorldGrid, height: PackedFloat32Array, crags: FastNoiseLite, mountains: bool, features: Array) -> void:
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
			if absi(cx_feat) - half > WorldGenConfig.SPAWN_FEATURE_GUARD:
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
