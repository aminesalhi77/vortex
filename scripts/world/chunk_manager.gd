class_name ChunkManager
extends RefCounted

# ============================================================
#	Chunk manager — infinite world, XY chunks only
# ============================================================
#	The world has no bounds. Chunks are XY-only regions of the
#	world (CHUNK_X × CHUNK_Y columns). Each chunk spans the entire
#	Z range — it's just a key for grouping columns in the renderer.
# ============================================================

var world: WorldData

# Currently visible chunk keys — Vector2i(chunk_x, chunk_y)
var loaded: Dictionary = {}

# Track where we last computed from
var last_player_chunk: Vector2i = Vector2i(-99999, -99999)
var last_player_z: int = -99999

# Version bumped whenever loaded set changes
var version: int = 0


func _init(world_ref: WorldData) -> void:
	world = world_ref


# ============================================================
#	Public
# ============================================================

func update(px: int, py: int, pz: int) -> bool:
	var c := _chunk_of(px, py)
	# Also trigger recompute if the Z bucket changed a lot
	var z_bucket := pz / Constants.CHUNK_Z
	if c == last_player_chunk and z_bucket == last_player_z / Constants.CHUNK_Z:
		return false
	last_player_chunk = c
	last_player_z = pz
	_recompute_loaded(c)
	version += 1
	return true


func get_loaded_chunks() -> Array:
	return loaded.keys()


func get_version() -> int:
	return version


# A tile edit changed the world without the player having crossed a chunk
# boundary. Bump the version so layers that cache geometry from it (trees,
# surface decor) re-evaluate immediately instead of drifting out of sync until
# the next boundary crossing.
func notify_tile_changed(_world_x: int, _world_z: int) -> void:
	version += 1


func get_stats() -> String:
	return "%d chunks | center c(%d,%d)" % [
		loaded.size(),
		last_player_chunk.x,
		last_player_chunk.y,
	]


# ============================================================
#	Internal
# ============================================================

func _chunk_of(x: int, y: int) -> Vector2i:
	return Vector2i(
		int(floor(float(x) / float(Constants.CHUNK_X))),
		int(floor(float(y) / float(Constants.CHUNK_Y))),
	)


func _recompute_loaded(center: Vector2i) -> void:
	loaded.clear()
	var rx := Constants.LOAD_RADIUS_X
	var ry := Constants.LOAD_RADIUS_Y
	for dy in range(-ry, ry + 1):
		for dx in range(-rx, rx + 1):
			loaded[Vector2i(center.x + dx, center.y + dy)] = true


# ============================================================
#	Queries
# ============================================================

func is_chunk_loaded(chunk_x: int, chunk_y: int) -> bool:
	return loaded.has(Vector2i(chunk_x, chunk_y))


func is_cell_loaded(x: int, y: int, _z: int) -> bool:
	var c := _chunk_of(x, y)
	return loaded.has(c)