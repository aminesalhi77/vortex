class_name WorldData
extends RefCounted

# ============================================================
#	World data — infinite procedural world
# ============================================================
#	The world is a PURE FUNCTION of (x, y, z) and a seed.
#	Anything the player has changed is stored in a sparse overlay.
#
#	Consequences:
#	  - Infinite in X and Y (any integer coordinate works)
#	  - Z is bounded [0, DEPTH)
#	  - Memory usage scales with player edits, not world size
#	  - Same seed → same world, always
# ============================================================

const DEPTH := 1024
var depth: int = DEPTH

var seed_value: int

# Per-column memoized caches. Each entry is 8-12 bytes.
var surface_cache: Dictionary = {}		# Vector2i → int
var top_z_cache: Dictionary = {}		# Vector2i → int
var max_edit_z_cache: Dictionary = {}	# Vector2i → int (highest z ever edited in this column)

# Sparse overlay of everything the player has changed.
# Key = Vector3i(x, y, z), Value = tile id.
var edits: Dictionary = {}

# Noise sources — deterministic from seed
var surface_noise: FastNoiseLite
var biome_temp_noise: FastNoiseLite
var biome_humid_noise: FastNoiseLite


func _init(seed_val: int) -> void:
	seed_value = seed_val
	_setup_noise()


func _setup_noise() -> void:
	surface_noise = FastNoiseLite.new()
	surface_noise.seed = seed_value + 1
	surface_noise.frequency = 0.020
	surface_noise.fractal_octaves = 4
	surface_noise.fractal_gain = 0.5

	biome_temp_noise = FastNoiseLite.new()
	biome_temp_noise.seed = seed_value + 2
	biome_temp_noise.frequency = 0.006
	biome_temp_noise.fractal_octaves = 2

	biome_humid_noise = FastNoiseLite.new()
	biome_humid_noise.seed = seed_value + 3
	biome_humid_noise.frequency = 0.008
	biome_humid_noise.fractal_octaves = 2


# ============================================================
#	Surface height
# ============================================================

func get_surface_z(x: int, y: int) -> int:
	var key := Vector2i(x, y)
	if surface_cache.has(key):
		return surface_cache[key]
	var z := _compute_surface_z(x, y)
	surface_cache[key] = z
	return z


func _compute_surface_z(x: int, y: int) -> int:
	var raw := surface_noise.get_noise_2d(float(x), float(y))
	var t := raw * 0.5 + 0.5
	var z := int(lerpf(
		float(Constants.MIN_SURFACE_Z),
		float(Constants.MAX_SURFACE_Z),
		t,
	))
	return clampi(z, Constants.MIN_SURFACE_Z, Constants.MAX_SURFACE_Z)


# ============================================================
#	Tile access — the heart of the world
# ============================================================

func get_tile(x: int, y: int, z: int) -> int:
	# Edits first — player changes override procedural
	var ekey := Vector3i(x, y, z)
	if edits.has(ekey):
		return edits[ekey]
	return _compute_procedural(x, y, z)


func _compute_procedural(x: int, y: int, z: int) -> int:
	if z < 0 or z >= DEPTH:
		return Constants.T_AIR
	if z < 4:
		return Constants.T_BEDROCK

	var surf := get_surface_z(x, y)
	if z > surf:
		return Constants.T_AIR

	var from_surface := surf - z
	if from_surface == 0:
		return _surface_tile(x, y, surf)
	if from_surface <= Constants.LAYER_DIRT_THICKNESS:
		return Constants.T_DIRT
	if from_surface <= Constants.LAYER_DIRT_THICKNESS + Constants.LAYER_GRAVEL_THICKNESS:
		return Constants.T_GRAVEL if _hash(x, y, z, 17) < 0.5 else Constants.T_STONE

	# Below the layers — stone with ore veins
	var ore := _check_ore(x, y, z)
	if ore != Constants.T_AIR:
		return ore
	return Constants.T_STONE


func _surface_tile(x: int, y: int, surf: int) -> int:
	if surf >= 930:
		return Constants.T_SNOW
	if surf >= 925:
		return Constants.T_ROCK
	var biome := _pick_biome(x, y)
	match biome:
		0: return Constants.T_GRASS
		1: return Constants.T_GRASS
		2: return Constants.T_SAND
		3: return Constants.T_SNOW
	return Constants.T_GRASS


func _pick_biome(x: int, y: int) -> int:
	var temp := biome_temp_noise.get_noise_2d(float(x), float(y))
	var humid := biome_humid_noise.get_noise_2d(float(x), float(y))
	if temp < -0.35: return 3
	if temp > 0.30 and humid < -0.15: return 2
	if humid > 0.08: return 1
	return 0


func _check_ore(x: int, y: int, z: int) -> int:
	if z >= 860 and z <= 890 and _hash(x, y, z, 100) < 0.030: return Constants.T_COPPER
	if z >= 780 and z <= 860 and _hash(x, y, z, 200) < 0.025: return Constants.T_IRON
	if z >= 620 and z <= 780 and _hash(x, y, z, 300) < 0.012: return Constants.T_GOLD
	if z >= 300 and z <= 620 and _hash(x, y, z, 400) < 0.008: return Constants.T_CRYSTAL
	if z >= 100 and z <= 300 and _hash(x, y, z, 500) < 0.006: return Constants.T_OBSIDIAN
	return Constants.T_AIR


# Deterministic per-tile hash — always same answer for same input
func _hash(x: int, y: int, z: int, salt: int) -> float:
	var h: int = (x * 374761393) ^ (y * 668265263) ^ (z * 1274126177) ^ salt
	h = (h ^ (h >> 13)) * 1103515245
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0


# ============================================================
#	Top tile of a column (used by renderer)
# ============================================================

func get_top_solid_z(x: int, y: int) -> int:
	var key := Vector2i(x, y)
	if top_z_cache.has(key):
		return top_z_cache[key]

	var surf := get_surface_z(x, y)
	var result := surf

	# Check if any edit put a solid tile ABOVE the procedural surface
	var max_e: int = max_edit_z_cache.get(key, -1)
	if max_e > surf:
		for z in range(max_e, surf, -1):
			if get_tile(x, y, z) != Constants.T_AIR:
				result = z
				break

	top_z_cache[key] = result
	return result


# ============================================================
#	Dig / place
# ============================================================

func dig(x: int, y: int, z: int) -> bool:
	if z < 0 or z >= DEPTH:
		return false
	var t := get_tile(x, y, z)
	if t == Constants.T_AIR:
		return false
	if not Constants.is_breakable(t):
		return false
	edits[Vector3i(x, y, z)] = Constants.T_AIR
	_invalidate_column(x, y, z)
	return true


func place(x: int, y: int, z: int, tile_id: int) -> bool:
	if z < 0 or z >= DEPTH:
		return false
	if get_tile(x, y, z) != Constants.T_AIR:
		return false
	edits[Vector3i(x, y, z)] = tile_id
	_invalidate_column(x, y, z)
	return true


func _invalidate_column(x: int, y: int, z: int) -> void:
	var key := Vector2i(x, y)
	top_z_cache.erase(key)
	var cur: int = max_edit_z_cache.get(key, -1)
	if z > cur:
		max_edit_z_cache[key] = z


# ============================================================
#	Infinite world — always in bounds
# ============================================================

func in_xy(_x: int, _y: int) -> bool:
	return true


# ============================================================
#	Spawn — always at a reasonable surface near origin
# ============================================================

func find_spawn() -> Vector3i:
	# Search outward from (0, 0) for a good surface tile
	for radius in range(0, 20):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dy) != radius:
					continue
				var tz := get_top_solid_z(dx, dy)
				var top_tile := get_tile(dx, dy, tz)
				if top_tile == Constants.T_AIR:
					continue
				if top_tile == Constants.T_WATER:
					continue
				return Vector3i(dx, dy, tz + 1)
	return Vector3i(0, 0, Constants.MIN_SURFACE_Z + 1)