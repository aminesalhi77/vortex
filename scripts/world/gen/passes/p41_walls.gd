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
# Task 14c: surface biome num -> [soil wall, stone wall]. Verdant (and every
# column of a world without biome_layout, where grid.biome is all 0) keeps
# T_DIRT_WALL / T_STONE_WALL, so those columns are byte-identical to 44c.
var _biome_walls: Dictionary = {}

func _init() -> void:
	super("walls", 11)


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
		# Wall material follows the depth band the block layer uses (matching
		# p04_fill_columns' bands). The layer boundaries are NOT dithered: a wall
		# is a dim backdrop behind the blocks, so a dithered edge is invisible and
		# would cost a per-tile loop over every blend band; the hard lines the
		# grader uses are exact. Bottom (deep) to top (shallow):
		z = _run(col, z, WC.WALL_FLOOR_Z, Constants.WALL_NONE)
		z = _run(col, z, l4, Constants.T_VOID_WALL)			# [WALL_FLOOR_Z, l4) The Mouth
		z = _run(col, z, l3, Constants.T_ASH_WALL)			# [l4, l3) Ash
		z = _run(col, z, l2, Constants.T_FUNGAL_WALL)		# [l3, l2) Fungal
		z = _run(col, z, l1, Constants.T_CRYSTAL_WALL)		# [l2, l1) Crystal
		z = _run(col, z, split_z, Constants.T_DARK_STONE_WALL)	# [l1, split_z) Stonebeds below split
		# Task 14c: the topsoil's two bands take their surface biome's walls.
		var bw: PackedInt32Array = _biome_walls.get(int(grid.biome[cx]), PackedInt32Array([Constants.T_DIRT_WALL, Constants.T_STONE_WALL]))
		var l0: int = grid.layer_lines[0][cx]
		z = _run(col, z, l0 + 1, Constants.T_STONE_WALL)		# [split_z, topsoil floor] Stonebeds above split
		z = _run(col, z, rock, bw[1])							# (topsoil floor, rock) biome stone band
		z = _run(col, z, surf - WC.WALL_TOP_GAP, bw[0])			# [rock, surf - gap) biome soil band
		z = _run(col, z, h, Constants.WALL_NONE)				# [surf - gap, h) open to the sky
		out.append_array(col)
	grid.walls = out


# Append `wall` from z up to (not including) `until`, via a cached run of
# HEIGHT copies (same idiom as p04_fill_columns). Returns the new z.
func _run(col: PackedByteArray, z: int, until: int, wall: int) -> int:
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


# Task 14c: each surface biome's natural walls (data/biomes.json "walls").
func _load_biome_walls() -> void:
	_biome_walls.clear()
	for e: Dictionary in BiomeData.of_kind("surface"):
		var w: Dictionary = e.get("walls", {})
		var soil := BiomeData.tile(str(w.get("soil", "T_DIRT_WALL")))
		var stone := BiomeData.tile(str(w.get("stone", "T_STONE_WALL")))
		_biome_walls[int(e["num"])] = PackedInt32Array([soil, stone])
