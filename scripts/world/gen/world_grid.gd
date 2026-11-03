class_name WorldGrid
extends RefCounted

# ============================================================
#	The generated world: flat arrays, never one object per tile.
# ============================================================
#	tiles  one byte per cell, value = tile id + 1 (0 = air). Column-major:
#	       index = (x + half_width) * height + z, so a whole column is one
#	       contiguous run and the fill pass can build it with C++ appends.
#	meta   same shape. Bits 0-2 cave category (Constants.CAVE_*), bit 3 room
#	       reserved, bit 4 carved by any cave pass.
#	frame  per-column data the planners read: surface Z, biome id, the five
#	       deep layer lines, the topsoil rock line.
#	Generation writes here; WorldData reads it (and keeps player edits in its
#	own sparse overlay on top).
# ============================================================

const META_CAVE_MASK := 0x07
const META_ROOM := 0x08
const META_CARVED := 0x10
# Structures pack: a cell written by a structure pass (wall, floor or interior
# air). Lets later systems tell a built ruin from natural rock.
const META_STRUCTURE := 0x20

var seed_value: int = 0
var size_name: String = ""
var width: int = 0
var height: int = 0
var half_width: int = 0
var min_x: int = 0				# leftmost column (inclusive)
var max_x: int = 0				# rightmost column (inclusive)

var tiles: PackedByteArray = PackedByteArray()
var meta: PackedByteArray = PackedByteArray()
# Background walls (task 44c): one byte per cell, same column-major index and
# same +1 encoding as tiles. 0 = WALL_NONE (no wall). Filled by p41_walls.
var walls: PackedByteArray = PackedByteArray()

# Frame, indexed by column index (x + half_width).
var surface: PackedInt32Array = PackedInt32Array()
var biome: PackedByteArray = PackedByteArray()
var rock_line: PackedInt32Array = PackedInt32Array()		# Z of the topsoil rock line
var top_solid: PackedInt32Array = PackedInt32Array()		# highest non-air tile (pass finalize)
var carve_limits: PackedInt32Array = PackedInt32Array()	# CaveCarver.top_limits() cache
var layer_lines: Array[PackedInt32Array] = []				# 5 arrays of boundary Z

# Biome grid (tasks 14c/14d): one byte per BIOME_CELL x BIOME_CELL block of
# tiles, value = biome num (data/biomes.json), BIOME_NONE where no biome has
# been painted. Column-major like tiles: index = cx * cell_h + cz, with
# cx = (x - min_x) / CELL and cz = z / CELL. Rebuilt with the world from the
# seed; never saved. `biome` (above) stays the per-COLUMN surface biome.
var biome_cells: PackedByteArray = PackedByteArray()
var cell_w: int = 0
var cell_h: int = 0

# Plans and records (filled by later tasks).
var plans: Dictionary = {}			# pass name -> plan data
var plan_hashes: Dictionary = {}	# pass name -> sha256 hex
var rooms: Array = []
var props: Array = []
var chests: Array[Vector3i] = []
# Structures pack. chest_tags: Vector3i chest cell -> {"pool": loot pool id in
# data/structure_loot.json, "lock": item id needed to open, or ""}. A chest
# without a tag keeps TreasureChest's own pool. structures: one record per
# placed structure (id, style, rect, enemies...) for probes, StructureGuards
# and the debug map. Neither is saved: both are regenerated from the seed.
var chest_tags: Dictionary = {}
var chest_loot: Dictionary = {}
var structures: Array = []
var spawn: Vector3i = Vector3i.ZERO
var safe_zone: Rect2i = Rect2i()

# Bookkeeping from the generator.
var pass_times_ms: Dictionary = {}
var pass_order: Array[String] = []
var gen_ms: int = 0
var world_hash: String = ""
var bad_cells: int = 0			# sampled validation result (pass finalize)

# Ore pass bookkeeping (task 14b): placed counts, host histogram and rejects per
# ore id. Deliberately NOT part of the world hash — it is a report, not state.
var ore_stats: Dictionary = {}
# Every placed ore/gem cell as [x, z, tile] triples, for the ore layout hash.
var ore_layout: PackedInt32Array = PackedInt32Array()
# World railways (rails pack): every rail cell the railways pass stamped, as
# [x, z] pairs, so RailLayer can index them without scanning the world. A
# report like ore_layout: NOT part of the world hash (the rails are, in tiles).
var rail_cells: PackedInt32Array = PackedInt32Array()


func setup(seed_val: int, size: String) -> void:
	seed_value = seed_val
	size_name = size
	width = WorldGenConfig.width_for(size)
	height = WorldGenConfig.HEIGHT
	half_width = width / 2
	min_x = -half_width
	max_x = width - half_width - 1


func col(x: int) -> int:
	return x + half_width


func in_x(x: int) -> bool:
	return x >= min_x and x <= max_x


func in_bounds(x: int, z: int) -> bool:
	return x >= min_x and x <= max_x and z >= 0 and z < height


func idx(x: int, z: int) -> int:
	return (x + half_width) * height + z


# Tile id at (x, z), or T_AIR when out of range. Callers that know they are in
# range can index `tiles` directly for speed.
func get_tile(x: int, z: int) -> int:
	if not in_bounds(x, z):
		return Constants.T_AIR
	return tiles[(x + half_width) * height + z] - 1


func set_tile(x: int, z: int, tile: int) -> void:
	if not in_bounds(x, z):
		return
	tiles[(x + half_width) * height + z] = tile + 1


# Wall id at (x, z), or Constants.WALL_NONE when out of range. Mirrors
# get_tile() exactly, same +1 encoding (0 -> WALL_NONE). Walls are backdrop and
# never collide; this is a separate layer from tiles.
func get_wall(x: int, z: int) -> int:
	if not in_bounds(x, z):
		return Constants.WALL_NONE
	# walls is allocated by p01_reset and replaced by p41_walls, but a grid that
	# was cancelled mid-generation or had p41 disabled by name can still reach
	# here with a short array. A missing backdrop is correct behaviour; an
	# out-of-bounds index is not.
	var i: int = (x + half_width) * height + z
	if i >= walls.size():
		return Constants.WALL_NONE
	return walls[i] - 1


func set_wall(x: int, z: int, wall: int) -> void:
	if not in_bounds(x, z):
		return
	var i: int = (x + half_width) * height + z
	if i >= walls.size():
		return
	walls[i] = wall + 1


func get_meta_bits(x: int, z: int) -> int:
	if not in_bounds(x, z):
		return 0
	return meta[(x + half_width) * height + z]


# Biome num at a tile, from the grid; BIOME_NONE when nothing is painted there
# (or the grid has not been built, e.g. a run with biome_grid switched off).
func biome_at(x: int, z: int) -> int:
	if biome_cells.is_empty() or not in_bounds(x, z):
		return WorldGenConfig.BIOME_NONE
	return biome_cells[((x - min_x) / WorldGenConfig.BIOME_CELL) * cell_h + z / WorldGenConfig.BIOME_CELL]


func cave_category(x: int, z: int) -> int:
	return get_meta_bits(x, z) & META_CAVE_MASK


func surface_at(x: int) -> int:
	if not in_x(x):
		return WorldGenConfig.SEA_LEVEL
	return surface[x + half_width]


# Which layer a cell belongs to (WorldGenConfig.LAYER_*). Topsoil follows the
# local surface; everything deeper uses the wiggled flat lines.
func layer_at(x: int, z: int) -> int:
	# layer_lines[0] is the topsoil floor (local surface - 120, wiggled); lines
	# 1..4 are the flat boundaries under Stonebeds, Crystal, Fungal and Ash.
	var cx := clampi(x, min_x, max_x) + half_width
	if z > surface[cx]:
		return WorldGenConfig.LAYER_SKY
	if z > layer_lines[0][cx]:
		return WorldGenConfig.LAYER_TOPSOIL
	for i in range(1, layer_lines.size()):
		if z >= layer_lines[i][cx]:
			return WorldGenConfig.LAYER_STONEBEDS + i - 1
	return WorldGenConfig.LAYER_MOUTH


# layer_depth(x, z) from the design: local depth inside the topsoil, flat depth
# below it. Every layer, ore band and probe uses this one definition.
func layer_depth(x: int, z: int) -> int:
	var surf := surface_at(x)
	var local := surf - z
	if local < WorldGenConfig.TOPSOIL_DEPTH:
		return local
	return maxi(WorldGenConfig.TOPSOIL_DEPTH, WorldGenConfig.SEA_LEVEL - z)


# SHA-256 over every array a pass can write. Same seed + size + GEN_VERSION must
# always give the same string.
func compute_hash() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(tiles)
	ctx.update(meta)
	ctx.update(walls)
	ctx.update(surface.to_byte_array())
	ctx.update(biome)
	ctx.update(rock_line.to_byte_array())
	for line in layer_lines:
		ctx.update(line.to_byte_array())
	return ctx.finish().hex_encode()
