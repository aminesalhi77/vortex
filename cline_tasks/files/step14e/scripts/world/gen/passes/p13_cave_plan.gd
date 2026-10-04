extends GenPass

# Pass 13 · Phase 4 · cave_plan  (PLANNER)
# Decides every cave feature before any is carved: worms, small holes, canals,
# ravines, rooms, boss arenas, wells, entrances, surface tunnels.
# Reads only config + frame (surface, layer lines), never tiles, so the plan
# is the same whatever ran before it (determinism rule 5).
# Each feature group has its own sub-seed, and feature i inside a group has its
# own sub-sub-seed, so changing one count never moves any other feature.
# The stamper passes 14-20 and 09 carve what is written here.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("cave_plan", 4)


func run(grid: WorldGrid) -> void:
	var plan := {}
	plan["worms"] = _worms(grid, false)
	plan["topsoil_worms"] = _worms(grid, true)
	plan["holes"] = _holes(grid)
	plan["canals"] = _canals(grid)
	plan["ravines"] = _ravines(grid)
	plan["rooms"] = _rooms(grid)
	plan["boss_rooms"] = _boss_rooms(grid)
	plan["wells"] = _wells(grid)
	plan["entrances"] = _entrances(grid, plan["wells"])
	plan["surface_tunnels"] = _surface_tunnels(grid)
	grid.plans["cave_plan"] = plan


func _rng(group: int, i: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = GenRng.sub_seed(GenRng.sub_seed(seed, group), i)
	return r


func _feature_seed(group: int, i: int) -> int:
	return GenRng.sub_seed(GenRng.sub_seed(seed, group), 100000 + i)


func _per_1000(grid: WorldGrid, rate: float) -> int:
	return maxi(roundi(float(grid.width) / 1000.0 * rate), 1)


# Layer band (flat Z range) with a margin, for layers below the topsoil.
func _band(layer: int, margin: int) -> Vector2i:
	var i := layer - C.LAYER_STONEBEDS
	var top_depth: int = C.LAYER_DEPTHS[i]
	var bottom_depth: int = C.LAYER_DEPTHS[i + 1] if i + 1 < C.LAYER_DEPTHS.size() else C.SEA_LEVEL - C.CARVE_FLOOR_Z
	return Vector2i(C.SEA_LEVEL - bottom_depth + margin, C.SEA_LEVEL - top_depth - margin)


# [x, z, length, seed]
func _worms(grid: WorldGrid, topsoil: bool) -> Array:
	var out: Array = []
	var group := 2 if topsoil else 1
	var depth_span := float(C.TOPSOIL_DEPTH) if topsoil else float(C.SEA_LEVEL - C.TOPSOIL_DEPTH - C.CARVE_FLOOR_Z)
	var n := int(float(grid.width) * depth_span / C.WORM_AREA * (C.TOPSOIL_WORM_SHARE if topsoil else 1.0))
	var density := FastNoiseLite.new()
	density.seed = GenRng.noise_seed(seed, 60 + group)
	density.frequency = 1.0
	density.fractal_octaves = 2
	# Draw extra candidates and keep each with the local density, so the
	# average count stays n while caves bunch into regions.
	var candidates := int(float(n) / 0.55)
	for i in candidates:
		var r := _rng(group, i)
		var x := r.randi_range(grid.min_x + 10, grid.max_x - 10)
		var surf: int = grid.surface[x + grid.half_width]
		var z: int
		if topsoil:
			z = r.randi_range(surf - C.TOPSOIL_DEPTH + 5, surf - C.CAVE_COVER_MIN - 6)
		else:
			z = r.randi_range(C.CARVE_FLOOR_Z + 20, grid.layer_lines[0][x + grid.half_width] - 5)
		var d := density.get_noise_2d(float(x) / C.CAVE_DENSITY_PERIOD.x, float(z) / C.CAVE_DENSITY_PERIOD.y)
		var keep := maxf(smoothstep(C.CAVE_DENSITY_EDGES.x, C.CAVE_DENSITY_EDGES.y, d), C.CAVE_DENSITY_FLOOR)
		if r.randf() >= keep:
			continue
		out.append([x, z, r.randi_range(C.WORM_LENGTH_MIN, C.WORM_LENGTH_MAX), _feature_seed(group, i)])
	return out


# [x, z, radius*100, steps, seed]
func _holes(grid: WorldGrid) -> Array:
	var out: Array = []
	var n := int(float(grid.width) * float(C.SEA_LEVEL - C.HOLE_MIN_DEPTH - C.CARVE_FLOOR_Z) / C.HOLE_AREA)
	for i in n:
		var r := _rng(3, i)
		var x := r.randi_range(grid.min_x + 5, grid.max_x - 5)
		var surf: int = grid.surface[x + grid.half_width]
		var z := r.randi_range(C.CARVE_FLOOR_Z + 6, surf - C.HOLE_MIN_DEPTH)
		out.append([x, z, int(r.randf_range(C.HOLE_RADIUS.x, C.HOLE_RADIUS.y) * 100.0),
			r.randi_range(1, C.HOLE_STEPS_MAX), _feature_seed(3, i)])
	return out


# {x0, layer, river, lava, center: PackedInt32Array, half: PackedInt32Array}
func _canals(grid: WorldGrid) -> Array:
	var out: Array = []
	var n := _per_1000(grid, C.CANALS_PER_1000)
	var layers: Array = C.CANAL_LAYERS.keys()
	layers.sort()
	for i in n:
		var r := _rng(4, i)
		var pick := r.randf()
		var layer: int = layers[0]
		for l: int in layers:
			pick -= float(C.CANAL_LAYERS[l])
			if pick <= 0.0:
				layer = l
				break
		var length := mini(r.randi_range(C.CANAL_LENGTH.x, C.CANAL_LENGTH.y), grid.width - 200)
		var x0 := r.randi_range(grid.min_x + 100, grid.max_x - 100 - length)
		var band := _band(layer, 30)
		var zc := r.randi_range(band.x, band.y)
		var drift := r.randf_range(C.CANAL_DRIFT.x, C.CANAL_DRIFT.y)
		var path_n := FastNoiseLite.new()
		path_n.seed = GenRng.noise_seed(_feature_seed(4, i), 1)
		path_n.frequency = 1.0 / C.CANAL_DRIFT_PERIOD
		path_n.fractal_octaves = 2
		var height_n := FastNoiseLite.new()
		height_n.seed = GenRng.noise_seed(_feature_seed(4, i), 2)
		height_n.frequency = 1.0 / 40.0
		var center := PackedInt32Array()
		var half := PackedInt32Array()
		center.resize(length)
		half.resize(length)
		for k in length:
			var x := x0 + k
			center[k] = clampi(zc + roundi(path_n.get_noise_1d(float(x)) * drift), band.x - 20, band.y + 20)
			var hh := lerpf(C.CANAL_HALF_HEIGHT.x, C.CANAL_HALF_HEIGHT.y, height_n.get_noise_1d(float(x)) * 0.5 + 0.5)
			var edge := minf(float(k), float(length - 1 - k)) / 25.0
			half[k] = maxi(roundi(hh * minf(edge, 1.0)), 1)
		var lava := layer == C.LAYER_ASH
		var river := not lava and (layer == C.LAYER_STONEBEDS or layer == C.LAYER_CRYSTAL) and r.randf() < C.CANAL_RIVER_SHARE
		out.append({"x0": x0, "layer": layer, "river": river, "lava": lava, "center": center, "half": half})
	return out


# [x, depth, half_width*100, seed]
func _ravines(grid: WorldGrid) -> Array:
	var out: Array = []
	var n := _per_1000(grid, C.RAVINES_PER_1000)
	for i in n:
		var r := _rng(5, i)
		var x := 0
		for attempt in 20:
			x = r.randi_range(grid.min_x + 300, grid.max_x - 300)
			if absi(x) >= C.RAVINE_SPAWN_GUARD:
				break
		out.append([x, r.randi_range(C.RAVINE_DEPTH.x, C.RAVINE_DEPTH.y),
			int(r.randf_range(C.RAVINE_HALF_WIDTH.x, C.RAVINE_HALF_WIDTH.y) * 100.0), _feature_seed(5, i)])
	return out


# [kind, x, z, half_w, roof, floor, category, seed]
func _rooms(grid: WorldGrid) -> Array:
	var out: Array = []
	var kinds: Array = C.ROOMS.keys()
	kinds.sort()
	for kind_i in kinds.size():
		var kind: String = kinds[kind_i]
		var def: Dictionary = C.ROOMS[kind]
		var n := _per_1000(grid, float(def["per_1000"]))
		var group := 10 + kind_i
		for i in n:
			var r := _rng(group, i)
			var half_w := r.randi_range(def["half_w"].x, def["half_w"].y)
			half_w = mini(half_w, grid.width / 3)
			var roof := r.randi_range(def["roof"].x, def["roof"].y)
			var floor := maxi(int(float(roof) * float(def["floor"])), 3)
			var band := _band(int(def["layer"]), C.ROOM_LAYER_MARGIN)
			var z := r.randi_range(band.x + floor, maxi(band.y - roof, band.x + floor))
			var x := r.randi_range(grid.min_x + half_w + 20, grid.max_x - half_w - 20)
			out.append([kind, x, z, half_w, roof, floor, int(def["cat"]), _feature_seed(group, i)])
	return out


# [id, x, z_floor, half_w, half_h, kind]
func _boss_rooms(grid: WorldGrid) -> Array:
	var out: Array = []
	for i in C.BOSS_ROOMS.size():
		var b: Array = C.BOSS_ROOMS[i]
		var r := _rng(20, i)
		var depth: int = b[1]
		var half_w: int = b[2]
		var half_h: int = b[3]
		var z_floor := C.SEA_LEVEL - depth - half_h
		var x := 0
		if b[4] == "final":
			x = r.randi_range(-60, 60)	# The Mouth waits right under where you start
		else:
			var lo := grid.min_x + C.BOSS_EDGE_MARGIN + half_w
			var hi := grid.max_x - C.BOSS_EDGE_MARGIN - half_w
			for attempt in 60:
				x = r.randi_range(lo, hi)
				if absi(x) - half_w < C.BOSS_SPAWN_GUARD:
					continue
				var clear := true
				for o: Array in out:
					var dz := absi((int(o[2]) + int(o[4])) - (z_floor + half_h))
					if dz < int(o[4]) + half_h + C.BOSS_GAP and absi(int(o[1]) - x) < int(o[3]) + half_w + C.BOSS_GAP:
						clear = false
						break
				if clear:
					break
		out.append([b[0], x, z_floor, half_w, half_h, b[4]])
	return out


# [x, bottom_z, seed]
func _wells(grid: WorldGrid) -> Array:
	var out: Array = []
	var span := grid.width - 2 * C.WELL_EDGE_MARGIN
	var slot := float(span) / float(C.WELL_COUNT)
	for i in C.WELL_COUNT:
		var r := _rng(30, i)
		var x := grid.min_x + C.WELL_EDGE_MARGIN + roundi(slot * (float(i) + 0.5) + r.randf_range(-0.25, 0.25) * slot)
		if absi(x) < C.WELL_SPAWN_GUARD:
			x = C.WELL_SPAWN_GUARD if x >= 0 else -C.WELL_SPAWN_GUARD
		var bottom: int = grid.layer_lines[1][x + grid.half_width] + 12
		out.append([x, bottom, _feature_seed(30, i)])
	return out


# [x, length, seed]
func _entrances(grid: WorldGrid, wells: Array) -> Array:
	var out: Array = []
	var i := 0
	var x_slot := grid.min_x + 200
	while x_slot < grid.max_x - 200:
		var r := _rng(40, i)
		var x := x_slot + r.randi_range(-C.ENTRANCE_JITTER, C.ENTRANCE_JITTER)
		var ok := absi(x) >= C.ENTRANCE_GUARD and x > grid.min_x + 150 and x < grid.max_x - 150
		for w: Array in wells:
			if absi(int(w[0]) - x) < 40:
				ok = false
		if ok:
			out.append([x, r.randi_range(C.ENTRANCE_DEPTH.x, C.ENTRANCE_DEPTH.y), _feature_seed(40, i)])
		x_slot += C.ENTRANCE_SPACING
		i += 1
	return out


# [x, z, length, breach, seed]
func _surface_tunnels(grid: WorldGrid) -> Array:
	var out: Array = []
	var n := _per_1000(grid, C.SURFACE_TUNNELS_PER_1000)
	for i in n:
		var r := _rng(50, i)
		var x := r.randi_range(grid.min_x + 60, grid.max_x - 60)
		if absi(x) < C.SAFE_ZONE_HALF + 40:
			continue
		var surf: int = grid.surface[x + grid.half_width]
		out.append([x, surf - r.randi_range(C.SURFACE_TUNNEL_DEPTH.x, C.SURFACE_TUNNEL_DEPTH.y),
			r.randi_range(C.SURFACE_TUNNEL_LENGTH.x, C.SURFACE_TUNNEL_LENGTH.y),
			1 if r.randf() < C.SURFACE_TUNNEL_BREACH else 0, _feature_seed(50, i)])
	return out
