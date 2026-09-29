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
var min_edit_z_cache: Dictionary = {}	# Vector2i → int (lowest z ever edited in this column)
var edit_bounds_cache: Dictionary = {}	# Vector2i → bool (column has any edit at all)
var surface_tile_cache: Dictionary = {}	# Vector2i → int
var entrance_cache: Dictionary = {}		# Vector2i → bool
var vein_def_cache: Dictionary = {}		# Vector3i(region_x, region_y, ore) → {anchor, shape} or null

# Sparse overlay of everything the player has changed.
# Key = Vector3i(x, y, z), Value = tile id.
var edits: Dictionary = {}

# Noise sources — deterministic from seed
var surface_noise: FastNoiseLite
var biome_temp_noise: FastNoiseLite
var biome_humid_noise: FastNoiseLite
var cave_noise: FastNoiseLite
var cave_warp_noise: FastNoiseLite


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

	# The main cave field. Domain warping in cave_warp_noise breaks up the
	# straight-walled look of a raw simplex isosurface.
	cave_noise = FastNoiseLite.new()
	cave_noise.seed = seed_value + 4
	cave_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave_noise.frequency = 0.055
	cave_noise.fractal_octaves = 2
	cave_noise.fractal_gain = 0.5

	cave_warp_noise = FastNoiseLite.new()
	cave_warp_noise.seed = seed_value + 5
	cave_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave_warp_noise.frequency = 0.020
	cave_warp_noise.fractal_octaves = 1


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

	# A cave entrance punches a shaft through the surface layer only. The cheap
	# depth test comes first: it rejects ~99% of tiles before the entrance test
	# (which itself samples noise) ever runs.
	if from_surface <= Constants.CAVE_ENTRANCE_DEPTH and _is_entrance_column(x, y, surf):
		return Constants.T_AIR

	if from_surface == 0:
		return _surface_tile(x, y, surf)
	if from_surface <= Constants.CAVE_SURFACE_CAP:
		return Constants.T_DIRT
	if from_surface <= Constants.LAYER_DIRT_THICKNESS:
		return Constants.T_DIRT
	if from_surface <= Constants.LAYER_DIRT_THICKNESS + Constants.LAYER_GRAVEL_THICKNESS:
		return Constants.T_CAVE_GRAVEL if _hash(x, y, z, 17) < 0.5 else Constants.T_STONE

	# Below the layers: cave air, then ore veins, then depth-tinted stone.
	if _is_cave_air(x, y, z, surf):
		return Constants.T_AIR

	var ore := _check_ore(x, y, z, surf)
	if ore != Constants.T_AIR:
		return ore

	return _depth_stone(x, y, z, surf)


func _surface_tile(x: int, y: int, surf: int) -> int:
	# Memoized: the entrance test and the top-solid scan both ask for the same
	# column's surface tile, and _pick_biome costs two 2D noise samples.
	var key := Vector2i(x, y)
	if surface_tile_cache.has(key):
		return surface_tile_cache[key]
	var tile := _compute_surface_tile(x, y, surf)
	surface_tile_cache[key] = tile
	return tile


func _compute_surface_tile(x: int, y: int, surf: int) -> int:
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


func _check_ore(x: int, y: int, z: int, surf: int) -> int:
	# Only one ore can own a tile, so walk the bands by depth and let the first
	# band that contains this depth AND hosts a vein covering the cell win.
	var depth := surf - z
	for ore_key: Variant in Constants.ORE_BANDS:
		var band: Dictionary = Constants.ORE_BANDS[ore_key]
		if depth < int(band["depth_min"]) or depth > int(band["depth_max"]):
			continue
		var ore: int = int(ore_key)
		if _ore_vein_at(x, y, z, ore, int(band["salt"])):
			return ore
	return Constants.T_AIR


# A vein is a fixed set of cell offsets around a deterministic anchor per
# (region, ore). Membership is a dictionary lookup, so clusters land as tight
# 3-8 tile blobs instead of the isolated specks a per-tile probability gives.
func _ore_vein_at(x: int, y: int, z: int, ore: int, salt: int) -> bool:
	var rs: int = int(Constants.ORE_REGION_SIZE)
	var region_x := int(floor(float(x) / float(rs)))
	var region_y := int(floor(float(y) / float(rs)))
	# A vein never spans more than ORE_VEIN_REACH tiles, so a 3x3 region
	# neighbourhood is enough to catch one crossing a region border.
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var def: Variant = _vein_def(region_x + ox, region_y + oy, ore, salt)
			if def == null:
				continue
			var info: Dictionary = def
			var anchor: Vector3i = info["anchor"]
			var offset := Vector3i(x - anchor.x, y - anchor.y, z - anchor.z)
			if absi(offset.z) > Constants.ORE_VEIN_REACH:
				continue
			var shape: Dictionary = info["shape"]
			if shape.has(offset):
				return true
	return false


# Deterministic vein definition for one ore in one region, or null when the
# region hosts none. Memoized: every tile in the region asks for the same one.
func _vein_def(region_x: int, region_y: int, ore: int, salt: int) -> Variant:
	var key := Vector3i(region_x, region_y, ore)
	if vein_def_cache.has(key):
		return vein_def_cache[key]
	var result: Variant = null
	var band: Dictionary = Constants.ORE_BANDS[ore]
	if _hash(region_x, region_y, 0, salt) < float(band["chance"]):
		var rs: int = int(Constants.ORE_REGION_SIZE)
		var depth_min: int = int(band["depth_min"])
		var depth_max: int = int(band["depth_max"])
		var ax := region_x * rs + int(_hash(region_x, region_y, 1, salt) * float(rs))
		var ay := region_y * rs + int(_hash(region_x, region_y, 2, salt) * float(rs))
		var span := depth_max - depth_min
		var depth := depth_min + int(_hash(region_x, region_y, 3, salt) * float(span + 1))
		var anchor := Vector3i(ax, ay, get_surface_z(ax, ay) - depth)
		result = { "anchor": anchor, "shape": _vein_shape(anchor, _vein_size(anchor, salt), salt) }
	vein_def_cache[key] = result
	return result


# How many tiles this vein occupies.
func _vein_size(anchor: Vector3i, salt: int) -> int:
	var h := _hash(anchor.x, anchor.y, anchor.z, salt + 7)
	var span := int(Constants.ORE_VEIN_MAX_SIZE - Constants.ORE_VEIN_MIN_SIZE + 1)
	return int(Constants.ORE_VEIN_MIN_SIZE) + int(h * float(span))


# The offsets that make up this vein: the `size` cells closest to the anchor,
# ties broken by hash so the blob is lumpy rather than a perfect sphere.
func _vein_shape(anchor: Vector3i, size: int, salt: int) -> Dictionary:
	var reach: int = int(Constants.ORE_VEIN_REACH)
	var offsets: Array[Vector3i] = []
	for dz in range(-reach, reach + 1):
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				offsets.append(Vector3i(dx, dy, dz))
	offsets.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		var da := a.x * a.x + a.y * a.y + a.z * a.z
		var db := b.x * b.x + b.y * b.y + b.z * b.z
		if da != db:
			return da < db
		return _hash(a.x, a.y, a.z, salt + 11) < _hash(b.x, b.y, b.z, salt + 11)
	)
	var shape: Dictionary = {}
	for i in mini(size, offsets.size()):
		shape[offsets[i]] = true
	return shape


# ===========================================================
#	Caves
# ===========================================================

# |noise| under the threshold carves air. The warp offset makes the field drift
# and coil instead of following the raw noise grid; vertical compression below
# 1.0 stretches chambers sideways so they read as rooms, not bubbles.
func _is_cave_air(x: int, y: int, z: int, surf: int) -> bool:
	if z <= 4:
		return false
	if surf - z < Constants.CAVE_SURFACE_CAP:
		return false
	var warp: float = cave_warp_noise.get_noise_3d(float(x), float(z), float(y)) \
		* float(Constants.CAVE_WARP_AMPLITUDE)
	var c: float = cave_noise.get_noise_3d(
		float(x) + warp,
		float(z) * float(Constants.CAVE_VERTICAL_COMPRESS),
		float(y) + warp
	)
	return absf(c) < float(Constants.CAVE_THRESHOLD)


# Depth-tinted cave stone plus the decorative bands and ceiling moss. Only
# called for solid tiles below the gravel layer, never for cave air.
func _depth_stone(x: int, y: int, z: int, surf: int) -> int:
	var depth := surf - z
	if depth < Constants.CAVE_STONE_START_DEPTH:
		return Constants.T_STONE

	# Lava pools sit at the very bottom and are unbreakable, so they win first.
	if depth >= Constants.CAVE_LAVA_DEPTH_MIN and depth <= Constants.CAVE_LAVA_DEPTH_MAX:
		if _cluster_roll(x, y, z, 31) < Constants.CAVE_LAVA_CHANCE:
			return Constants.T_LAVA

	if depth >= Constants.CAVE_MUSHROOM_DEPTH_MIN and depth <= Constants.CAVE_MUSHROOM_DEPTH_MAX:
		if _cluster_roll(x, y, z, 41) < Constants.CAVE_MUSHROOM_CHANCE:
			return Constants.T_GLOW_MUSHROOM

	if depth >= Constants.CAVE_CRYSTAL_DEPTH_MIN and depth <= Constants.CAVE_CRYSTAL_DEPTH_MAX:
		if _cluster_roll(x, y, z, 51) < Constants.CAVE_CRYSTAL_CHANCE:
			return Constants.T_CRYSTAL_FORMATION

	# Moss hangs off a cave ceiling: a solid tile with open air directly above.
	# The hash runs first so only the winning tiles pay for the extra air probes.
	if Constants.CAVE_CEILING_MOSS and _hash(x, y, z, 61) < Constants.CAVE_CEILING_MOSS_CHANCE:
		if _has_cave_ceiling(x, y, z, surf):
			return Constants.T_MOSS_STONE

	if depth >= Constants.CAVE_DEEP_DEPTH:
		return Constants.T_DEEP_STONE
	return Constants.T_DARK_STONE


# Chance is constant across a coarse 3D cell, so a low per-tile percentage
# lands as small visible clusters instead of single scattered tiles.
func _cluster_roll(x: int, y: int, z: int, salt: int) -> float:
	var cell := Vector3i(
		int(floor(float(x) * 0.34)),
		int(floor(float(y) * 0.34)),
		int(floor(float(z) * 0.5))
	)
	return _hash(cell.x, cell.y, cell.z, salt)


# Two tiles of moss run down from the lip, so a thick cave floor still reads as
# overgrown without a second noise sample for every tile.
func _has_cave_ceiling(x: int, y: int, z: int, surf: int) -> bool:
	for step in range(1, 3):
		var above := z + step
		if above > surf:
			continue
		if _is_cave_air(x, y, above, surf):
			return true
	return false


# A cave entrance is a deterministic ~5% of grass columns, kept away from spawn
# and only where a cave actually runs close under the surface.
func _is_entrance_column(x: int, y: int, surf: int) -> bool:
	# Memoized: the shaft spans several tiles, and every one of them asks.
	var key := Vector2i(x, y)
	if entrance_cache.has(key):
		return entrance_cache[key]
	var result := _compute_is_entrance(x, y, surf)
	entrance_cache[key] = result
	return result


func _compute_is_entrance(x: int, y: int, surf: int) -> bool:
	if _hash(x, y, 0, 71) >= Constants.CAVE_ENTRANCE_CHANCE:
		return false
	var guard: int = int(Constants.CAVE_ENTRANCE_ORIGIN_GUARD)
	if absi(x) < guard and absi(y) < guard:
		return false
	if _surface_tile(x, y, surf) != Constants.T_GRASS:
		return false
	var probe := surf - Constants.CAVE_ENTRANCE_DEPTH - 2
	if probe <= 4:
		return false
	return _is_cave_air(x, y, probe, surf)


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

	# The scan has to run DOWN from above the surface, not up from it: a dug
	# shaft, a cave roof, or a removed overhang all leave the topmost solid tile
	# below the procedural surface. Only an edit above the surface can raise it.
	var top := surf
	if edit_bounds_cache.has(key):
		var max_e: int = max_edit_z_cache.get(key, -1)
		if max_e > top:
			top = max_e

	var result := 3	# top bedrock tile; a column dug to bedrock stands here
	for z in range(top, 3, -1):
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
	edit_bounds_cache[key] = true
	var cur_max: int = max_edit_z_cache.get(key, -1)
	if z > cur_max:
		max_edit_z_cache[key] = z
	var cur_min: int = min_edit_z_cache.get(key, DEPTH)
	if z < cur_min:
		min_edit_z_cache[key] = z


# Read-only view of a column's edit bounds, for diagnostics.
func get_edit_bounds(x: int, y: int) -> Vector2i:
	var key := Vector2i(x, y)
	return Vector2i(
		int(min_edit_z_cache.get(key, DEPTH)),
		int(max_edit_z_cache.get(key, -1))
	)


func has_edits(x: int, y: int) -> bool:
	return edit_bounds_cache.has(Vector2i(x, y))


# Vein anchor for one (region, ore) pair, or null when the region hosts none.
# Exposed so generation density can be measured without re-deriving the region
# map, and so tooling can show where a vein actually sits.
func get_vein_anchor(region_x: int, region_y: int, ore: int) -> Variant:
	var band: Dictionary = Constants.ORE_BANDS[ore]
	var def: Variant = _vein_def(region_x, region_y, ore, int(band["salt"]))
	if def == null:
		return null
	var info: Dictionary = def
	var anchor: Vector3i = info["anchor"]
	return anchor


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