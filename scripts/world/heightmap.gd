class_name Heightmap
extends RefCounted

# ============================================================
#	Heightmap — terrain height + tile type generation
# ============================================================

var width: int
var height: int

var tile_grid: PackedInt32Array
var height_grid: PackedInt32Array
var biome_grid: PackedInt32Array
var is_road: PackedByteArray

var base_noise: FastNoiseLite
var detail_noise: FastNoiseLite
var mountain_noise: FastNoiseLite
var road_noise: FastNoiseLite
var biome_temp_noise: FastNoiseLite
var biome_humid_noise: FastNoiseLite


func _init(w: int, h: int, seed_val: int) -> void:
	width = w
	height = h
	_setup_noise(seed_val)
	_generate()


func _setup_noise(seed_val: int) -> void:
	base_noise = FastNoiseLite.new()
	base_noise.seed = seed_val + 1
	base_noise.frequency = 0.018
	base_noise.fractal_octaves = 4
	base_noise.fractal_lacunarity = 2.0
	base_noise.fractal_gain = 0.5

	detail_noise = FastNoiseLite.new()
	detail_noise.seed = seed_val + 2
	detail_noise.frequency = 0.09
	detail_noise.fractal_octaves = 2

	mountain_noise = FastNoiseLite.new()
	mountain_noise.seed = seed_val + 3
	mountain_noise.frequency = 0.012
	mountain_noise.fractal_octaves = 3
	mountain_noise.fractal_gain = 0.6

	road_noise = FastNoiseLite.new()
	road_noise.seed = seed_val + 4
	road_noise.frequency = 0.03
	road_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	road_noise.fractal_octaves = 1

	biome_temp_noise = FastNoiseLite.new()
	biome_temp_noise.seed = seed_val + 5
	biome_temp_noise.frequency = 0.006
	biome_temp_noise.fractal_octaves = 2

	biome_humid_noise = FastNoiseLite.new()
	biome_humid_noise.seed = seed_val + 6
	biome_humid_noise.frequency = 0.008
	biome_humid_noise.fractal_octaves = 2


func _generate() -> void:
	var total := width * height
	tile_grid.resize(total)
	height_grid.resize(total)
	biome_grid.resize(total)
	is_road.resize(total)

	for y in height:
		for x in width:
			var i := _idx(x, y)
			_generate_column(x, y, i)


func _generate_column(x: int, y: int, i: int) -> void:
	var fx := float(x)
	var fy := float(y)

	var base_raw := base_noise.get_noise_2d(fx, fy)
	var base := (base_raw * 0.5 + 0.5) * 6.0 + 3.0

	var mnt_raw := mountain_noise.get_noise_2d(fx, fy)
	var mountain_mask := 1.0 - absf(mnt_raw)
	mountain_mask = smoothstep(0.55, 0.92, mountain_mask)

	var mountain_h := mountain_mask * float(Constants.MAX_HEIGHT - 2)

	var detail := detail_noise.get_noise_2d(fx, fy) * 0.8

	var h_f := base + mountain_h + detail
	var h := int(round(h_f))
	h = clampi(h, Constants.MIN_HEIGHT, Constants.MAX_HEIGHT)

	var temp := biome_temp_noise.get_noise_2d(fx, fy)
	var humid := biome_humid_noise.get_noise_2d(fx, fy)
	var biome := _pick_biome(temp, humid)

	var tile := _tile_from_biome_and_height(biome, h)

	var road_raw := road_noise.get_noise_2d(fx, fy)
	var on_road := false
	if h <= 8 and absf(road_raw) < 0.035 and mountain_mask < 0.4:
		on_road = true
		tile = Constants.T_ROAD
		h = mini(h, 7)

	if h <= 2 and mountain_mask < 0.2:
		tile = Constants.T_WATER

	if h >= 12:
		tile = Constants.T_SNOW
	elif h >= 10 and tile != Constants.T_ROAD:
		tile = Constants.T_ROCK

	tile_grid[i] = tile
	height_grid[i] = h
	biome_grid[i] = biome
	is_road[i] = 1 if on_road else 0


func _pick_biome(temp: float, humid: float) -> int:
	if temp < -0.35:
		return 3
	if temp > 0.30 and humid < -0.15:
		return 2
	if humid > 0.08:
		return 1
	return 0


func _tile_from_biome_and_height(biome: int, h: int) -> int:
	if h >= 12:
		return Constants.T_SNOW
	if h >= 10:
		return Constants.T_ROCK
	match biome:
		0:
			return Constants.T_GRASS
		1:
			return Constants.T_GRASS
		2:
			return Constants.T_SAND
		3:
			return Constants.T_SNOW
	return Constants.T_GRASS


# ============================================================
#	Public access
# ============================================================

func _idx(x: int, y: int) -> int:
	return y * width + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < width and y >= 0 and y < height


func get_tile(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return Constants.T_AIR
	return tile_grid[_idx(x, y)]


func get_height(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return 0
	return height_grid[_idx(x, y)]


func get_biome(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return 0
	return biome_grid[_idx(x, y)]


func set_tile(x: int, y: int, t: int) -> void:
	if not in_bounds(x, y):
		return
	tile_grid[_idx(x, y)] = t


func set_height(x: int, y: int, h: int) -> void:
	if not in_bounds(x, y):
		return
	height_grid[_idx(x, y)] = clampi(h, Constants.MIN_HEIGHT, Constants.MAX_HEIGHT)


func height_px(x: int, y: int) -> float:
	return float(get_height(x, y)) * float(Constants.TILE_ELEV)


func find_spawn() -> Vector2i:
	var cx := width >> 1
	var cy := height >> 1
	var best := Vector2i(cx, cy)
	var best_score := 999999
	for radius in range(0, 12):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dy) != radius:
					continue
				var x := cx + dx
				var y := cy + dy
				if not in_bounds(x, y):
					continue
				var t := get_tile(x, y)
				if t == Constants.T_WATER:
					continue
				var h := get_height(x, y)
				var dist_from_mid: int = absi(dx) + absi(dy)
				var score: int = dist_from_mid * 3 + absi(h - 5) * 2
				if score < best_score:
					best_score = score
					best = Vector2i(x, y)
	return best