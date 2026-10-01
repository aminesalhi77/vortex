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

# Derived, not a second literal: this used to hardcode 1024 as well, so the two
# constants could silently disagree and the real Z bound (every check below goes
# through DEPTH) would stop matching Constants.WORLD_DEPTH.
const DEPTH := Constants.WORLD_DEPTH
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
var chest_column_cache: Dictionary = {}	# Vector2i → chest floor cell or null
var region_vein_cache: Dictionary = {}		# Vector3i(region_x, region_y, ore) → the region's vein definitions

# Sparse overlay of everything the player has changed.
# Key = Vector3i(x, y, z), Value = tile id.
var edits: Dictionary = {}

# Object state (a chest's opened flag, and later any other placed object) lives
# beside the tile overlay rather than inside it: get_tile() hands an `edits`
# value straight back as a tile id, so a non-tile sentinel stored there would
# render as an unknown block.
var object_state: Dictionary = {}

# Emitted after dig() or place() changes a tile, so the renderer can rebuild
# only the block that changed instead of the whole screen.
signal tile_changed(x: int, y: int, z: int)

# Cache of generated (procedural) tiles. Generating one tile samples several
# noise fields (~10 us), and the renderer asks for every tile 5 times (itself +
# 4 neighbours for autotiling), so caching is the biggest single speed-up.
# Safe because _compute_procedural() never reads `edits`.
const CACHE_COLS := 16
const CACHE_MAX_BLOCKS := 2048	# 2048 x 16 KB = 32 MB, then the cache resets
var _proc_cache: Dictionary = {}	# Vector2i(x >> 4, y) -> TileColumnCache


# One block of CACHE_COLS columns x DEPTH levels. Stored as tile_id + 2 so 0
# means "not generated yet". Writes go through this class because a
# PackedByteArray copied out of a Dictionary is copy-on-write.
class TileColumnCache:
	var data: PackedByteArray

	func _init(size: int) -> void:
		data.resize(size)

	func at(i: int) -> int:
		return data[i]

	func put(i: int, v: int) -> void:
		data[i] = v


# Noise sources — deterministic from seed
var surface_noise: FastNoiseLite
var biome_temp_noise: FastNoiseLite
var biome_humid_noise: FastNoiseLite
var cave_pocket_noise: FastNoiseLite
var cave_tunnel_noise: FastNoiseLite
var cave_chamber_noise: FastNoiseLite
var cave_cavern_noise: FastNoiseLite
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
	cave_tunnel_noise = FastNoiseLite.new()
	cave_tunnel_noise.seed = seed_value + 4
	cave_tunnel_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave_tunnel_noise.frequency = Constants.CAVE_TUNNEL_FREQ
	cave_tunnel_noise.fractal_octaves = 2
	cave_tunnel_noise.fractal_gain = 0.5

	cave_pocket_noise = FastNoiseLite.new()
	cave_pocket_noise.seed = seed_value + 6
	cave_pocket_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave_pocket_noise.frequency = Constants.CAVE_POCKET_FREQ
	cave_pocket_noise.fractal_octaves = 1

	# Chambers and caverns are both wide and rare: a low frequency to space them
	# out, a high threshold so only the field's core opens into a room.
	cave_chamber_noise = FastNoiseLite.new()
	cave_chamber_noise.seed = seed_value + 7
	cave_chamber_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave_chamber_noise.frequency = Constants.CAVE_CHAMBER_FREQ
	cave_chamber_noise.fractal_octaves = 2
	cave_chamber_noise.fractal_gain = 0.5

	cave_cavern_noise = FastNoiseLite.new()
	cave_cavern_noise.seed = seed_value + 8
	cave_cavern_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cave_cavern_noise.frequency = Constants.CAVE_CAVERN_FREQ
	cave_cavern_noise.fractal_octaves = 1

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
	return _cached_procedural(x, y, z)


func _cached_procedural(x: int, y: int, z: int) -> int:
	if z < 0 or z >= DEPTH:
		return Constants.T_AIR
	var bx: int = x >> 4
	var key := Vector2i(bx, y)
	var block: TileColumnCache = _proc_cache.get(key)
	if block == null:
		if _proc_cache.size() >= CACHE_MAX_BLOCKS:
			_proc_cache.clear()
		block = TileColumnCache.new(CACHE_COLS * DEPTH)
		_proc_cache[key] = block
	var idx: int = (x - (bx << 4)) * DEPTH + z
	var v: int = block.at(idx)
	if v != 0:
		return v - 2
	var t: int = _compute_procedural(x, y, z)
	block.put(idx, t + 2)
	return t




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

	# Below the layers: cave air (or whatever fills it), then ore, then
	# depth-tinted stone.
	var category := _cave_category(x, y, z, surf)
	if category != Constants.CAVE_NONE:
		return _cave_fill(x, y, z, surf, category)

	var ore := _check_ore(x, y, z, surf)
	if ore != Constants.T_AIR:
		if _exposed_ore(x, y, z):
			return Constants.exposed_variant(ore)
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
		if _vein_hit(x, y, z, ore, int(band["salt"])):
			return ore
	return Constants.T_AIR


# A region hosts an exact number of veins per ore, so a band's density comes
# from the constants rather than from a per-tile probability. Each vein is a
# fixed set of cell offsets around a deterministic anchor and membership is a
# dictionary lookup, so clusters land as tight blobs of the designed size
# instead of the isolated specks a per-tile roll gives.
func _vein_hit(x: int, y: int, z: int, ore: int, salt: int) -> bool:
	var rs: int = int(Constants.ORE_REGION_SIZE)
	var reach: int = int(Constants.ORE_VEIN_REACH)
	# A vein reaches at most ORE_VEIN_REACH tiles from its anchor, so only the
	# regions that window overlaps can own one. That is a 2x2 neighbourhood at
	# worst, not the 3x3 a full walk would touch.
	var rx_lo := int(floor(float(x - reach) / float(rs)))
	var rx_hi := int(floor(float(x + reach) / float(rs)))
	var ry_lo := int(floor(float(y - reach) / float(rs)))
	var ry_hi := int(floor(float(y + reach) / float(rs)))
	for ry in range(ry_lo, ry_hi + 1):
		for rx in range(rx_lo, rx_hi + 1):
			for def_v: Variant in _region_veins(rx, ry, ore, salt):
				var info: Dictionary = def_v
				var anchor: Vector3i = info["anchor"]
				var dz := z - anchor.z
				if absi(dz) > reach:
					continue
				var shape: Dictionary = info["shape"]
				if shape.has(Vector3i(x - anchor.x, y - anchor.y, dz)):
					return true
	return false


# The whole vein list for one (region, ore), memoized: a region has
# ORE_BANDS[ore]["veins"] veins of that ore, and every tile in the region asks
# for the same list.
func _region_veins(region_x: int, region_y: int, ore: int, salt: int) -> Array:
	var key := Vector3i(region_x, region_y, ore)
	if region_vein_cache.has(key):
		return region_vein_cache[key]

	var built: Array = []
	var band: Dictionary = Constants.ORE_BANDS[ore]
	var rs: int = int(Constants.ORE_REGION_SIZE)
	var reach: int = int(Constants.ORE_VEIN_REACH)
	var count: int = int(band["veins"])
	var depth_min: int = int(band["depth_min"])
	var depth_max: int = int(band["depth_max"])
	var span: int = depth_max - depth_min
	# Anchors land on a lattice wider than two vein reaches, so two veins can
	# never touch even across a region border: every ore blob the world makes
	# is exactly one vein of the size its band allows. The slots are shuffled
	# per region so the pattern still reads as scattered, not as a grid.
	var lattice := 2 * reach + 1
	var steps := maxi(rs / lattice, 1)
	var slots: Array[Vector2i] = []
	for ly in steps:
		for lx in steps:
			slots.append(Vector2i(lx, ly))
	slots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var ka: float = _hash(region_x, region_y, a.x + a.y * steps, salt + 3)
		var kb: float = _hash(region_x, region_y, b.x + b.y * steps, salt + 3)
		return ka < kb
	)
	for v in count:
		var hd := _hash(region_x, region_y, 3 + v * 4, salt)
		var slot: Vector2i = slots[v % slots.size()]
		var ax := region_x * rs + slot.x * lattice
		var ay := region_y * rs + slot.y * lattice
		var depth := depth_min + int(hd * float(span + 1))
		var anchor := Vector3i(ax, ay, get_surface_z(ax, ay) - depth)
		built.append({
			"anchor": anchor,
			"shape": _vein_shape(anchor, _vein_size(anchor, band, salt + v * 17), salt + v * 17),
		})
	region_vein_cache[key] = built
	return built


# How many tiles this vein occupies, inside the size range its band allows.
func _vein_size(anchor: Vector3i, band: Dictionary, salt: int) -> int:
	var lo: int = int(band["size_min"])
	var hi: int = int(band["size_max"])
	var h := _hash(anchor.x, anchor.y, anchor.z, salt + 7)
	return lo + int(h * float(hi - lo + 1))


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

# Public tag for a cell: solid, or which of the four systems carved it. Phase 8
# enemies read this to pick spawns; nothing in rendering needs it. This is the
# occupancy answer, not the raw field: it stays in step with get_tile(), which
# still hands the layer pass and the entrance shafts cells the cave field has no
# say over.
func cave_size_at(x: int, y: int, z: int) -> int:
	if z <= 4 or z >= DEPTH:
		return Constants.CAVE_NONE
	var surf := get_surface_z(x, y)
	if z > surf:
		return Constants.CAVE_NONE
	var depth := surf - z
	# An entrance is the one carved cell above the layers, and it reads as a
	# tunnel because that is what it is — a way in.
	if depth <= Constants.CAVE_ENTRANCE_DEPTH and _is_entrance_column(x, y, surf):
		return Constants.CAVE_TUNNEL
	if depth < Constants.CAVE_SURFACE_CAP:
		return Constants.CAVE_NONE
	if depth <= Constants.LAYER_DIRT_THICKNESS + Constants.LAYER_GRAVEL_THICKNESS:
		return Constants.CAVE_NONE
	return _cave_category(x, y, z, surf)


# |noise| under a system's threshold opens that system up. Systems are tested
# biggest first with a depth gate on the two deep ones, so a tile inside both a
# tunnel and a cavern reports the cavern, and the coarse fields are never even
# sampled near the surface. The warp offset makes the fields drift and coil
# instead of following the raw noise grid; vertical compression below 1.0
# stretches rooms sideways so they read as rooms, not bubbles.
func _cave_category(x: int, y: int, z: int, surf: int) -> int:
	if z <= 4 or z >= DEPTH:
		return Constants.CAVE_NONE
	if z > surf:
		return Constants.CAVE_NONE
	var depth := surf - z
	if depth < Constants.CAVE_SURFACE_CAP:
		return Constants.CAVE_NONE

	var vz := float(z) * float(Constants.CAVE_VERTICAL_COMPRESS)

	if depth > Constants.CAVE_CAVERN_MIN_DEPTH:
		var cav := cave_cavern_noise.get_noise_3d(float(x), vz, float(y))
		if absf(cav) < float(Constants.CAVE_CAVERN_THRESHOLD):
			return Constants.CAVE_CAVERN

	var warp: float = cave_warp_noise.get_noise_3d(float(x), float(z), float(y)) \
		* float(Constants.CAVE_WARP_AMPLITUDE)

	if depth > Constants.CAVE_CHAMBER_MIN_DEPTH:
		var chamber := cave_chamber_noise.get_noise_3d(float(x), vz, float(y))
		if absf(chamber) < float(Constants.CAVE_CHAMBER_THRESHOLD):
			return Constants.CAVE_CHAMBER

	var tunnel := cave_tunnel_noise.get_noise_3d(float(x) + warp, vz, float(y) + warp)
	if absf(tunnel) < float(Constants.CAVE_TUNNEL_THRESHOLD):
		return Constants.CAVE_TUNNEL

	var pocket := cave_pocket_noise.get_noise_3d(float(x) + warp, vz, float(y))
	if absf(pocket) < float(Constants.CAVE_POCKET_THRESHOLD):
		return Constants.CAVE_POCKET

	return Constants.CAVE_NONE


# What actually occupies a carved cell: usually air, but a rich chamber fills
# part of itself and a deep chamber or cavern can hold a pool on its floor.
func _cave_fill(x: int, y: int, z: int, surf: int, category: int) -> int:
	var depth := surf - z
	if category == Constants.CAVE_CHAMBER:
		var cluster := _cluster_tile(x, y, z, depth)
		if cluster != Constants.T_AIR:
			return cluster
	if category == Constants.CAVE_CHAMBER or category == Constants.CAVE_CAVERN:
		if _is_lake_cell(x, y, z, depth):
			return Constants.T_WATER
	return Constants.T_AIR


# A rich chamber grows a patch of crystal or fungus. The patch extents are one
# draw for the whole coarse cell, so the room fills with a single coherent blob
# instead of a per-tile sprinkle. The ore ratio inside the patch is what makes
# the room worth mining: a 4x4 to 6x6 patch lands roughly 15-25 crystal ore.
func _cluster_tile(x: int, y: int, z: int, depth: int) -> int:
	var band := Constants.T_AIR
	if depth >= Constants.CAVE_CRYSTAL_DEPTH_MIN and depth <= Constants.CAVE_CRYSTAL_DEPTH_MAX:
		band = Constants.T_CRYSTAL
	elif depth >= Constants.CAVE_MUSHROOM_DEPTH_MIN and depth <= Constants.CAVE_MUSHROOM_DEPTH_MAX:
		band = Constants.T_GLOW_MUSHROOM
	if band == Constants.T_AIR:
		return Constants.T_AIR

	var cell := _chamber_cell(x, y, z)
	if _hash(cell.x, cell.y, cell.z, 87) >= Constants.CAVE_CLUSTER_CHANCE:
		return Constants.T_AIR

	# The cluster lies on the chamber floor and stays one layer thick: a plate of
	# crystal to walk over, not a cube buried in the middle of the room.
	var surf := get_surface_z(x, y)
	if _cave_category(x, y, z - 1, surf) != Constants.CAVE_NONE:
		return Constants.T_AIR

	# Plates tile the plane at 4x4-6x6, so a plate is always whole wherever the
	# room's floor happens to sit inside the chamber cell instead of being
	# clipped to a fragment by the room's edge. Only every other block is
	# plated, so the block beside a plate never carries one: two plates can
	# meet at a corner but never edge-to-edge, and each stays the single
	# deposit its yield is designed around.
	var n := 4 + int(_hash(cell.x, cell.y, cell.z, 88) * 3.0)
	var bx := int(floor(float(x) / float(n)))
	var by := int(floor(float(y) / float(n)))
	if posmod(bx + by, 2) != 0:
		return Constants.T_AIR
	if _hash(bx, by, cell.z, 89) >= Constants.CAVE_CLUSTER_PLATE_SHARE:
		return Constants.T_AIR

	if band == Constants.T_GLOW_MUSHROOM:
		return Constants.T_GLOW_MUSHROOM
	if _hash(x, y, z, 90) < Constants.CAVE_CLUSTER_ORE_RATIO:
		return Constants.T_CRYSTAL
	return Constants.T_CRYSTAL_FORMATION


# Water sits on the floor of a deep chamber or cavern, one or two tiles up from
# it. "The cell below is not carved" is the floor test — asking _cave_category
# rather than get_tile() matters, because get_tile() would recurse down the
# whole column underneath looking for a floor of its own.
func _is_lake_cell(x: int, y: int, z: int, depth: int) -> bool:
	if depth < Constants.CAVE_LAKE_DEPTH_MIN or depth > Constants.CAVE_LAKE_DEPTH_MAX:
		return false
	var cell := _chamber_cell(x, y, z)
	if _hash(cell.x, cell.y, cell.z, 91) >= Constants.CAVE_LAKE_CHANCE:
		return false
	var surf := get_surface_z(x, y)
	if _cave_category(x, y, z - 1, surf) == Constants.CAVE_NONE:
		return true
	if _hash(cell.x, cell.y, cell.z, 92) >= Constants.CAVE_LAKE_DEEP_CHANCE:
		return false
	return _cave_category(x, y, z - 2, surf) == Constants.CAVE_NONE


func _chamber_cell(x: int, y: int, z: int) -> Vector3i:
	var c: int = int(Constants.CAVE_CELL)
	return Vector3i(
		int(floor(float(x) / float(c))),
		int(floor(float(y) / float(c))),
		int(floor(float(z) / float(c)))
	)


# A vein cut open shows itself: if any of the six neighbours is a carved cell
# the tile takes the exposed variant. Only ever asked about a tile that already
# owns a vein, so those six probes are paid for by ore alone.
func _exposed_ore(x: int, y: int, z: int) -> bool:
	var dirs: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
		Vector3i(0, 1, 0), Vector3i(0, -1, 0),
		Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	]
	for d: Vector3i in dirs:
		var nx := x + d.x
		var ny := y + d.y
		var nz := z + d.z
		if nz <= 4 or nz >= DEPTH:
			continue
		var nsurf := get_surface_z(nx, ny)
		if nz > nsurf:
			continue
		var depth := nsurf - nz
		if depth <= Constants.LAYER_DIRT_THICKNESS + Constants.LAYER_GRAVEL_THICKNESS:
			continue
		if _cave_category(nx, ny, nz, nsurf) != Constants.CAVE_NONE:
			return true
	return false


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
		var depth := surf - above
		if depth <= Constants.LAYER_DIRT_THICKNESS + Constants.LAYER_GRAVEL_THICKNESS:
			continue
		if _cave_category(x, y, above, surf) != Constants.CAVE_NONE:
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
	# The raw field, not cave_size_at: this probe deliberately looks at a depth
	# the layer pass still owns, to ask whether a cave runs close under the
	# surface here.
	return _cave_category(x, y, probe, surf) != Constants.CAVE_NONE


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
	tile_changed.emit(x, y, z)
	return true


func place(x: int, y: int, z: int, tile_id: int) -> bool:
	if z < 0 or z >= DEPTH:
		return false
	if get_tile(x, y, z) != Constants.T_AIR:
		return false
	edits[Vector3i(x, y, z)] = tile_id
	_invalidate_column(x, y, z)
	tile_changed.emit(x, y, z)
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


# Every vein anchor for one (region, ore) pair. Exposed so generation density can
# be measured without re-deriving the region map, and so tooling can show where
# veins actually sit.
func get_vein_anchors(region_x: int, region_y: int, ore: int) -> Array[Vector3i]:
	var anchors: Array[Vector3i] = []
	var band: Dictionary = Constants.ORE_BANDS[ore]
	for def_v: Variant in _region_veins(region_x, region_y, ore, int(band["salt"])):
		var info: Dictionary = def_v
		var anchor: Vector3i = info["anchor"]
		anchors.append(anchor)
	return anchors


# The region's first vein of this ore, or null when it hosts none.
func get_vein_anchor(region_x: int, region_y: int, ore: int) -> Variant:
	var anchors: Array[Vector3i] = get_vein_anchors(region_x, region_y, ore)
	if anchors.is_empty():
		return null
	return anchors[0]


# ============================================================
#	Infinite world — always in bounds
# ============================================================

# ===========================================================
#	Treasure chambers
# ===========================================================

# The chest for a column, or null when there is none. Rolled once per chamber
# cell and memoized by XY cell, so the spawner can ask every 30 frames and every
# ask after the first is a dictionary lookup.
func _chest_in_column(cell_x: int, cell_y: int) -> Variant:
	var key := Vector2i(cell_x, cell_y)
	if chest_column_cache.has(key):
		return chest_column_cache[key]

	var result: Variant = null
	var c: int = int(Constants.CAVE_CELL)
	var px := cell_x * c + c / 2
	var py := cell_y * c + c / 2
	var surf := get_surface_z(px, py)
	var z := surf - Constants.CAVE_CHAMBER_MIN_DEPTH - 1
	while z > 5:
		if _cave_category(px, py, z, surf) == Constants.CAVE_CHAMBER:
			break
		z -= 1
	if z > 5:
		# Drop to the chamber floor so the chest stands on it, not mid-air.
		while z > 6 and _cave_category(px, py, z - 1, surf) == Constants.CAVE_CHAMBER:
			z -= 1
		var cell := _chamber_cell(px, py, z)
		if _hash(cell.x, cell.y, cell.z, 93) < Constants.CAVE_CHEST_CHANCE:
			result = Vector3i(px, py, z)
	chest_column_cache[key] = result
	return result


func is_treasure_chest(x: int, y: int, z: int) -> bool:
	var c: int = int(Constants.CAVE_CELL)
	var spot: Variant = _chest_in_column(
		int(floor(float(x) / float(c))),
		int(floor(float(y) / float(c)))
	)
	if spot == null:
		return false
	var cell: Vector3i = spot
	return cell.x == x and cell.y == y and cell.z == z


# Every chest whose chamber center falls inside the given column box. The box is
# inclusive, and a chest is returned at most once however wide the box is.
func treasure_chests_in_region(x0: int, y0: int, x1: int, y1: int) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	var lo_x := mini(x0, x1)
	var hi_x := maxi(x0, x1)
	var lo_y := mini(y0, y1)
	var hi_y := maxi(y0, y1)
	var c: int = int(Constants.CAVE_CELL)
	var cx0 := int(floor(float(lo_x) / float(c)))
	var cx1 := int(floor(float(hi_x) / float(c)))
	var cy0 := int(floor(float(lo_y) / float(c)))
	var cy1 := int(floor(float(hi_y) / float(c)))
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var spot: Variant = _chest_in_column(cx, cy)
			if spot == null:
				continue
			var cell: Vector3i = spot
			if cell.x >= lo_x and cell.x <= hi_x and cell.y >= lo_y and cell.y <= hi_y:
				found.append(cell)
	return found


func set_chest_opened(cell: Vector3i) -> void:
	object_state[cell] = Constants.CAVE_CHEST_OPENED


func is_chest_opened(cell: Vector3i) -> bool:
	return int(object_state.get(cell, 0)) == Constants.CAVE_CHEST_OPENED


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