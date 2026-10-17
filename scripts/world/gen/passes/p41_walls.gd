extends GenPass

# Pass 41 · Phase 11 · walls
# Background-wall layer (task 44c). Runs last so grid.walls is part of the
# world hash WorldGenerator computes after every pass. Does NOT depend on
# p40_finalize and does NOT read grid.top_solid: p41 keys off the procedural
# surface line grid.surface (task 44c requires it — top_solid is the highest
# non-air tile, dragged far below the real surface by ravines and cave
# entrances, so using it would leave ravine walls open all the way down to
# their floor). p41 reads grid.surface, grid.rock_line, grid.layer_lines and
# grid.tiles only.
#
# Deterministic by construction: this pass uses NO randomness at all — no rng,
# no GenRng.hash3(). super("walls", 11) still runs so prepare() seeds rng for
# free; we simply never read it. Do not "fix" the missing rng usage.

const WC := preload("res://scripts/world/gen/worldgen_config.gd")

var _runs: Dictionary = {}		# wall id -> PackedByteArray of HEIGHT copies
var _biome_walls: Dictionary = {}

func _init() -> void:
	super("walls", 11)


func _run(col: PackedByteArray, z: int, until: int, wall: int, grid: WorldGrid, cx: int) -> int:
	if until <= z:
		return z
	var current_z := z
	var world_x := cx - grid.half_width
	var half_w := grid.half_width
	var h := grid.height
	var r := int(WorldGenConfig.WALL_ENCLOSE_RADIUS)
	var tiles := grid.tiles
	var w := grid.width
	while current_z < until:
		var idx := (cx - grid.half_width + half_w) * h + current_z
		var tile := tiles[idx]
		var wall_to_set := wall
		
		var tile_id := tile - 1
		if tile_id == Constants.T_AIR and wall_to_set != Constants.WALL_NONE:
			# Check enclosure: ANY solid tile within radius r on both sides at this z.
			# Must match lighting_probe._enclosed_world exactly (any, not all).
			var left := false
			var i := 1
			while i <= r and not left:
				var left_cx := cx - i
				if left_cx >= 0 and left_cx < w and tiles[left_cx * h + current_z] > 1:
					left = true
				i += 1
			var right := false
			i = 1
			while i <= r and not right:
				var right_cx := cx + i
				if right_cx >= 0 and right_cx < w and tiles[right_cx * h + current_z] > 1:
					right = true
				i += 1
			if not left or not right:
				wall_to_set = Constants.WALL_NONE
				
		col.append_array([wall_to_set + 1])
		current_z += 1
	return until


func run(grid: WorldGrid) -> void:
	var h := grid.height
	var out := PackedByteArray()
	var split_z := WC.SEA_LEVEL - WC.STONEBEDS_SPLIT_DEPTH
	_load_biome_walls()
	for cx in grid.width:
		var surf: int = grid.surface[cx]
		var rock: int = grid.rock_line[cx]
		var l1: int = grid.layer_lines[1][cx]
		var l2: int = grid.layer_lines[2][cx]
		var l3: int = grid.layer_lines[3][cx]
		var l4: int = grid.layer_lines[4][cx]
		var col := PackedByteArray()
		var z := 0
		z = _run(col, z, WC.WALL_FLOOR_Z, Constants.WALL_NONE, grid, cx)
		z = _run(col, z, l4, Constants.T_VOID_WALL, grid, cx)
		z = _run(col, z, l3, Constants.T_ASH_WALL, grid, cx)
		z = _run(col, z, l2, Constants.T_FUNGAL_WALL, grid, cx)
		z = _run(col, z, l1, Constants.T_CRYSTAL_WALL, grid, cx)
		z = _run(col, z, split_z, Constants.T_DARK_STONE_WALL, grid, cx)
		var bw: PackedInt32Array = _biome_walls.get(int(grid.biome[cx]), PackedInt32Array([Constants.T_DIRT_WALL, Constants.T_STONE_WALL]))
		var l0: int = grid.layer_lines[0][cx]
		z = _run(col, z, l0 + 1, Constants.T_STONE_WALL, grid, cx)
		z = _run(col, z, rock, bw[1], grid, cx)
		z = _run(col, z, surf - WC.WALL_TOP_GAP, bw[0], grid, cx)
		z = _run(col, z, h, Constants.WALL_NONE, grid, cx)
		out.append_array(col)
	grid.walls = out


func _run_old(col: PackedByteArray, z: int, until: int, wall: int) -> int:
	if until <= z:
		return z
	if not _runs.has(wall):
		var src := PackedByteArray()
		src.resize(WC.HEIGHT)
		src.fill(wall + 1)
		_runs[wall] = src
	var src2: PackedByteArray = _runs[wall]
	col.append_array(src2.slice(0, until - z))
	return until


func _load_biome_walls() -> void:
	_biome_walls.clear()
	for e: Dictionary in BiomeData.of_kind("surface"):
		var w: Dictionary = e.get("walls", {})
		var soil := BiomeData.tile(str(w.get("soil", "T_DIRT_WALL")))
		var stone := BiomeData.tile(str(w.get("stone", "T_STONE_WALL")))
		_biome_walls[int(e["num"])] = PackedInt32Array([soil, stone])
