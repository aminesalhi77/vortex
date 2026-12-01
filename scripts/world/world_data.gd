class_name WorldData
extends RefCounted

# ============================================================
#	World data — a generated, finite world plus the player's edits
# ============================================================
#	Since task 14a the world is built once by WorldGenerator (an ordered list
#	of Terraria-style passes, see cline_tasks/WORLDGEN_PIPELINE.md) into a
#	WorldGrid, and this class reads it. The public API is unchanged, so the
#	renderer, player, mining and layers did not have to change.
#
#	  - x runs -W/2 .. W/2-1 (W from the world size); beyond that is bedrock
#	  - Z is bounded [0, DEPTH); DEPTH = 4,000 for every size
#	  - y is accepted everywhere for compatibility but the world is one 2D
#	    slice: every y reads the same generated tiles (edits still key on y)
#	  - Same seed + same size + same GEN_VERSION -> the same world, always
# ============================================================

const DEPTH := Constants.WORLD_DEPTH
var depth: int = DEPTH

var seed_value: int
var size_name: String = WorldGenConfig.DEFAULT_SIZE
var grid: WorldGrid

# Copies of the grid fields get_tile() touches, so the hot path is a couple of
# comparisons and one array read.
var _tiles: PackedByteArray
# Cached copy of grid.walls (task 44c), same shape and +1 encoding as _tiles.
var _walls: PackedByteArray = PackedByteArray()
var _half_width: int = 0
var min_x: int = 0
var max_x: int = 0
var width: int = 0

# Per-column caches. Each entry is 8-12 bytes.
var top_z_cache: Dictionary = {}		# Vector2i → int
var max_edit_z_cache: Dictionary = {}	# Vector2i → int (highest z ever edited in this column)
var min_edit_z_cache: Dictionary = {}	# Vector2i → int (lowest z ever edited in this column)
var edit_bounds_cache: Dictionary = {}	# Vector2i → bool (column has any edit at all)

# Sparse overlay of everything the player has changed.
# Key = Vector3i(x, y, z), Value = tile id.
var edits: Dictionary = {}

# Background wall overlay (task 44c): the player's wall delta, keyed exactly
# like edits. A wall never changes top_z_cache, so wall functions must not call
# _invalidate_column(). Task 44c places walls at generation only and does not yet
# create wall edits; the model is complete so B4/B5 read through one API.
var wall_edits: Dictionary = {}

# Object state (a chest's opened flag, and later any other placed object) lives
# beside the tile overlay rather than inside it: get_tile() hands an `edits`
# value straight back as a tile id, so a non-tile sentinel stored there would
# render as an unknown block.
var object_state: Dictionary = {}

# Chest contents: keyed by Vector3i cell, value is an Array of
# {"item_id": String, "count": int} stacks. Lives beside object_state so it is
# saved/loaded together with the world's per-object data.
var chest_contents: Dictionary = {}
# Chest spatial index: x -> [Vector3i, ...]. Built lazily by
# treasure_chests_in_region() and kept current by add_runtime_chest().
var _chests_by_x: Dictionary = {}

# Emitted after dig() or place() changes a tile, so the renderer can rebuild
# only the block that changed instead of the whole screen.
signal tile_changed(x: int, y: int, z: int)

# Emitted after dig_wall() or place_wall() changes a wall (task 44c), so the
# renderer rebuilds the wall mesh and the light map re-seeds the sun.
signal wall_changed(x: int, y: int, z: int)


# A pre-generated grid can be passed in (the loading screen generates on a
# thread; probes share one grid between checks). Otherwise the world is
# generated here, synchronously.
# Rails pack: the passes a pre-railways save generates without.
const RAILWAY_PASSES: Array[String] = ["rail_plan", "railways"]
# The GEN_VERSION this world's terrain was made with. A legacy save keeps the
# version it was written with, so it stays railway-free across saves.
var gen_version: int = WorldGenConfig.GEN_VERSION


func _init(seed_val: int, size: String = WorldGenConfig.DEFAULT_SIZE, pre_generated: WorldGrid = null,
		disabled_passes: Array[String] = []) -> void:
	seed_value = seed_val
	size_name = size if WorldGenConfig.is_valid_size(size) else WorldGenConfig.DEFAULT_SIZE
	if pre_generated != null:
		grid = pre_generated
	else:
		var gen := WorldGenerator.new()
		for pass_name: String in disabled_passes:
			gen.disabled[pass_name] = true
		grid = gen.generate(seed_value, size_name)
	if disabled_passes.has("railways"):
		gen_version = WorldGenConfig.RAILWAYS_GEN_VERSION - 1
	_tiles = grid.tiles
	_walls = grid.walls
	_half_width = grid.half_width
	min_x = grid.min_x
	max_x = grid.max_x
	width = grid.width


# ============================================================
#	Surface, layers, biomes
# ============================================================

func get_surface_z(x: int, _y: int) -> int:
	if x < min_x or x > max_x:
		return DEPTH - 1		# the bedrock wall runs to the top of the world
	return grid.surface[x + _half_width]


# WorldGenConfig.LAYER_* for a cell (sky, topsoil, stonebeds, crystal, fungal,
# ash, mouth). Layer art, music and enemy spawns key off this.
func layer_at(x: int, z: int) -> int:
	return grid.layer_at(x, z)


func layer_name_at(x: int, z: int) -> String:
	return WorldGenConfig.LAYER_NAMES[grid.layer_at(x, z)]


# Biome num at a tile (data/biomes.json "num", task 14c), O(1) from the 4 x 4
# biome grid. WorldGenConfig.BIOME_NONE where nothing is painted (below the
# topsoil until task 14d). Music, backgrounds, enemy pools, weather and the
# runtime effects of task 14l read this.
func biome_at(x: int, z: int) -> int:
	return grid.biome_at(x, z)


# The biome's string id ("frostreach"), or "" for BIOME_NONE.
func biome_id_at(x: int, z: int) -> String:
	var n := biome_at(x, z)
	if n == WorldGenConfig.BIOME_NONE:
		return ""
	return BiomeData.id_of(n)


# Surface biome id of a column. Until task 14c every column is 0 (verdant).
func surface_biome_at(x: int) -> int:
	return int(grid.biome[clampi(x, min_x, max_x) + _half_width])


# Kept for SkyLayer, which reads it for the surface background.
func _pick_biome(x: int, _y: int) -> int:
	return surface_biome_at(x)


# ============================================================
#	Tile access — the heart of the world
# ============================================================

func get_tile(x: int, y: int, z: int) -> int:
	# Edits first — player changes override generated tiles
	var ekey := Vector3i(x, y, z)
	if edits.has(ekey):
		return edits[ekey]
	if z < 0 or z >= DEPTH:
		return Constants.T_AIR
	if x < min_x or x > max_x:
		return Constants.T_BEDROCK
	return _tiles[(x + _half_width) * DEPTH + z] - 1


# Which cave system carved a cell (Constants.CAVE_*). Enemies read this to pick
# spawns. Generated caves arrive in task 14e; until then this is CAVE_NONE.
func cave_size_at(x: int, _y: int, z: int) -> int:
	if z < 0 or z >= DEPTH or x < min_x or x > max_x:
		return Constants.CAVE_NONE
	return grid.cave_category(x, z)


# Deterministic per-tile hash — always same answer for same input. Tree and
# decor layers use it for render-side scatter; world generation itself uses
# GenRng with per-pass seeds instead.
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
	# Passes may build ABOVE the procedural surface (well posts, 14j sky
	# islands) and the player may stack blocks there, so the scan starts above
	# the surface line. Only an edit higher than that raises it further.
	var top := surf + WorldGenConfig.ABOVE_SURFACE_HEADROOM
	if top >= DEPTH:
		top = DEPTH - 1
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


# Restores a saved overlay in one go (task 07). This is deliberately NOT dig()/
# place() in a loop: a load happens before the renderer is built, so firing
# tile_changed once per tile would wake a renderer that is not listening yet, and
# re-invalidate the same column thousands of times. Each column is invalidated
# once instead, and nothing is emitted.
func load_edits(saved: Dictionary) -> void:
	edits = saved.duplicate()
	var columns: Dictionary = {}
	for key: Variant in edits.keys():
		var cell: Vector3i = key
		var column := Vector2i(cell.x, cell.y)
		if not columns.has(column):
			columns[column] = [cell.z, cell.z]
			continue
		var bounds: Array = columns[column]
		bounds[0] = mini(int(bounds[0]), cell.z)
		bounds[1] = maxi(int(bounds[1]), cell.z)
	for column_key: Variant in columns.keys():
		var column2: Vector2i = column_key
		var range_z: Array = columns[column_key]
		top_z_cache.erase(column2)
		edit_bounds_cache[column2] = true
		min_edit_z_cache[column2] = int(range_z[0])
		max_edit_z_cache[column2] = int(range_z[1])


# Read-only view of a column's edit bounds, for diagnostics.
func get_edit_bounds(x: int, y: int) -> Vector2i:
	var key := Vector2i(x, y)
	return Vector2i(
		int(min_edit_z_cache.get(key, DEPTH)),
		int(max_edit_z_cache.get(key, -1))
	)


# ============================================================
#	Background walls (task 44c)
# ============================================================

# Wall id at (x, y, z), or Constants.WALL_NONE out of bounds. Mirrors get_tile()
# with the wall overlay and wall grid. Unlike get_tile(), an out-of-range X is
# WALL_NONE, not bedrock: the edge wall is a block, not a backdrop. Walls never
# collide, so this is never consulted for the surface line.
func get_wall(x: int, y: int, z: int) -> int:
	var ekey := Vector3i(x, y, z)
	if wall_edits.has(ekey):
		return wall_edits[ekey]
	if z < 0 or z >= DEPTH:
		return Constants.WALL_NONE
	if x < min_x or x > max_x:
		return Constants.WALL_NONE
	# Same guard as WorldGrid.get_wall(): a grid generated with p41_walls
	# disabled, or cancelled before it ran, has a short walls array. The
	# renderer reads this once per cell of every wall mesh, so an unguarded
	# index here is thousands of errors per frame rather than one.
	var i: int = (x + _half_width) * DEPTH + z
	if i >= _walls.size():
		return Constants.WALL_NONE
	return _walls[i] - 1


# Removes the wall at a cell. Returns false when there is no wall there. Emits
# wall_changed; deliberately does NOT touch top_z_cache (a wall is not solid).
func dig_wall(x: int, y: int, z: int) -> bool:
	if get_wall(x, y, z) == Constants.WALL_NONE:
		return false
	wall_edits[Vector3i(x, y, z)] = Constants.WALL_NONE
	wall_changed.emit(x, y, z)
	return true


# Places a wall in an empty wall cell. Returns false when a wall is already
# there. Emits wall_changed; does not touch the block grid or its caches.
func place_wall(x: int, y: int, z: int, wall_id: int) -> bool:
	if get_wall(x, y, z) != Constants.WALL_NONE:
		return false
	wall_edits[Vector3i(x, y, z)] = wall_id
	wall_changed.emit(x, y, z)
	return true


# Restores a saved wall overlay in one go, exactly like load_edits(): bulk
# assign, emit nothing. Task 44c does not persist wall_edits yet (a walls.bin
# sidecar is the follow-up), so nothing currently calls this with data.
func load_wall_edits(saved: Dictionary) -> void:
	wall_edits = saved.duplicate()


func has_edits(x: int, y: int) -> bool:
	return edit_bounds_cache.has(Vector2i(x, y))


# ===========================================================
#	Treasure chests
# ===========================================================
# Chests are placed by the generator (task 14h) into grid.chests as
# Vector3i(x, 0, z). Until then the list is empty and these return nothing.

func is_treasure_chest(x: int, _y: int, z: int) -> bool:
	return grid.chests.has(Vector3i(x, 0, z))


# Every chest whose column falls inside the given box. The box is inclusive and
# a chest is returned at most once however wide the box is.
func treasure_chests_in_region(x0: int, y0: int, x1: int, y1: int) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	if mini(y0, y1) > 0 or maxi(y0, y1) < 0:
		return found
	var lo_x := mini(x0, x1)
	var hi_x := maxi(x0, x1)
	# Build the per-x index once, then only visit chests whose x is in range
	# instead of scanning all grid.chests every call.
	if _chests_by_x.is_empty() and not grid.chests.is_empty():
		for c: Vector3i in grid.chests:
			var arr: Array = _chests_by_x.get(c.x, [])
			arr.append(c)
			_chests_by_x[c.x] = arr
	for x in range(lo_x, hi_x + 1):
		var arr: Variant = _chests_by_x.get(x)
		if arr != null:
			for c: Vector3i in arr:
				found.append(c)
	return found


# Structures pack: true for a cell a structure pass built (wall, floor or room
# air). The renderer lets these keep a back wall above the surface line.
func is_structure_cell(x: int, z: int) -> bool:
	return (grid.get_meta_bits(x, z) & WorldGrid.META_STRUCTURE) != 0


# Structures pack: a structure chest's tag, {"pool": loot pool, "lock": item id
# or ""}. Empty for an untagged chest (TreasureChest then uses its own pool).
func chest_tag(cell: Vector3i) -> Dictionary:
	return grid.chest_tags.get(Vector3i(cell.x, 0, cell.z), {})


# A chest that appears after generation (the fallen meteorite). Same lists as
# generated chests, so the chest scan in main.gd finds it.
func add_runtime_chest(cell: Vector3i, pool: String, lock: String = "") -> void:
	var c := Vector3i(cell.x, 0, cell.z)
	if not grid.chest_tags.has(c):
		grid.chests.append(c)
		# Keep the per-x index current
		var arr: Array = _chests_by_x.get(cell.x, [])
		arr.append(c)
		_chests_by_x[cell.x] = arr
	grid.chest_tags[c] = {"pool": pool, "lock": lock}


func set_chest_opened(cell: Vector3i) -> void:
	object_state[cell] = Constants.CAVE_CHEST_OPENED


func is_chest_opened(cell: Vector3i) -> bool:
	return int(object_state.get(cell, 0)) == Constants.CAVE_CHEST_OPENED


# ============================================================
#	Chest inventory
# ============================================================
# Chest contents live here (not on the DroppedItem stack) so a chest keeps its
# items across save/load and across open/close. Key = chest cell,
# value = Array of {"item_id": String, "count": int}.

func chest_contents_at(cell: Vector3i) -> Array:
	return chest_contents.get(cell, [])


func set_chest_contents_at(cell: Vector3i, contents: Array) -> void:
	if contents.is_empty():
		chest_contents.erase(cell)
	else:
		chest_contents[cell] = contents


# Trees are placed by a hash of their column, so a chopped tree would grow back
# the next time its chunk loads. Felled columns are remembered here (and belong
# in the save file once save/load exists).
var felled_trees: Dictionary = {}	# Vector2i(x, y) -> true


func set_tree_felled(x: int, y: int) -> void:
	felled_trees[Vector2i(x, y)] = true


func is_tree_felled(x: int, y: int) -> bool:
	return felled_trees.has(Vector2i(x, y))


# True for a column inside the generated world (beyond it is the bedrock wall).
func in_xy(x: int, _y: int) -> bool:
	return x >= min_x and x <= max_x


# ============================================================
#	Spawn — near x = 0 on dry ground
# ============================================================

func find_spawn() -> Vector3i:
	# Spawn at the first dry-land patch inward from x=16 (edges are ocean).
	var spawn_x := 16
	for x in range(16, 1000):
		var z := grid.surface_at(x)
		var tile := grid.get_tile(x, z)
		if tile != Constants.T_WATER:
			spawn_x = x
			break
	var final_z := grid.surface_at(spawn_x)
	return Vector3i(spawn_x, 0, final_z + 1)
