extends GenPass

# Pass 04 · Phase 1 · fill_columns
# Builds every column bottom to top from runs of one material, appended on the
# C++ side, so the 52 M-tile Medium world fills in well under a second. Only
# the dithered bands between layers are decided tile by tile.
#
#   air ........................ above the surface
#   grass ...................... the surface tile (14c swaps in biome skins)
#   dirt ....................... down to the rock line (55-85 deep)
#   dirt/stone dither .......... ROCK_LINE_TRANSITION tiles
#   stone ...................... topsoil + upper Stonebeds
#   stone/dark_stone dither .... around 360 below sea level
#   dark_stone ................. lower Stonebeds
#   crystal_rock, fungal_rock, ash_stone, voidstone, each meeting the next
#   in a LINE_BLEND-tall dithered band centred on its wiggled line.


var _runs: Dictionary = {}				# tile id -> PackedByteArray of HEIGHT copies
var _dither := PackedByteArray()		# 256 x 256 random bytes for this pass


func _init() -> void:
	super("fill_columns", 1)


func run(grid: WorldGrid) -> void:
	_dither.resize(65536)
	for i in 65536:
		_dither[i] = rng.randi() & 0xFF

	var h := grid.height
	var out := PackedByteArray()
	var split_z := WorldGenConfig.SEA_LEVEL - WorldGenConfig.STONEBEDS_SPLIT_DEPTH
	var hb := WorldGenConfig.LINE_BLEND / 2
	var sb := WorldGenConfig.STONEBEDS_SPLIT_BLEND / 2
	for cx in grid.width:
		var x := cx - grid.half_width
		var surf: int = grid.surface[cx]
		var rock: int = grid.rock_line[cx]
		var l1: int = grid.layer_lines[1][cx]
		var l2: int = grid.layer_lines[2][cx]
		var l3: int = grid.layer_lines[3][cx]
		var l4: int = grid.layer_lines[4][cx]
		var col := PackedByteArray()
		var z := 0
		z = _run(col, z, l4 - hb, Constants.T_VOIDSTONE)
		z = _blend(col, x, z, l4 + hb, Constants.T_VOIDSTONE, Constants.T_ASH_STONE)
		z = _run(col, z, l3 - hb, Constants.T_ASH_STONE)
		z = _blend(col, x, z, l3 + hb, Constants.T_ASH_STONE, Constants.T_FUNGAL_ROCK)
		z = _run(col, z, l2 - hb, Constants.T_FUNGAL_ROCK)
		z = _blend(col, x, z, l2 + hb, Constants.T_FUNGAL_ROCK, Constants.T_CRYSTAL_ROCK)
		z = _run(col, z, l1 - hb, Constants.T_CRYSTAL_ROCK)
		z = _blend(col, x, z, l1 + hb, Constants.T_CRYSTAL_ROCK, Constants.T_DARK_STONE)
		z = _run(col, z, split_z - sb, Constants.T_DARK_STONE)
		z = _blend(col, x, z, split_z + sb, Constants.T_DARK_STONE, Constants.T_STONE)
		z = _run(col, z, rock - WorldGenConfig.ROCK_LINE_TRANSITION, Constants.T_STONE)
		z = _blend(col, x, z, rock, Constants.T_STONE, Constants.T_DIRT)
		z = _run(col, z, surf, Constants.T_DIRT)
		z = _run(col, z, surf + 1, Constants.T_GRASS)
		_run(col, z, h, Constants.T_AIR)
		out.append_array(col)
	grid.tiles = out


# Append `tile` from z up to (not including) `until`. Returns the new z.
func _run(col: PackedByteArray, z: int, until: int, tile: int) -> int:
	if until <= z:
		return z
	if not _runs.has(tile):
		var src := PackedByteArray()
		src.resize(WorldGenConfig.HEIGHT)
		src.fill(tile + 1)
		_runs[tile] = src
	var src2: PackedByteArray = _runs[tile]
	col.append_array(src2.slice(0, until - z))
	return until


# A dithered band from z to `until`: the chance of `upper` rises from 0 at the
# bottom of the band to 1 at its top.
func _blend(col: PackedByteArray, x: int, z: int, until: int, lower: int, upper: int) -> int:
	if until <= z:
		return z
	var n := until - z
	var lo := lower + 1
	var up := upper + 1
	var row := (x & 0xFF) << 8
	for k in n:
		var t := int((float(k) + 0.5) / float(n) * 256.0)
		col.append(up if _dither[row | ((z + k) & 0xFF)] < t else lo)
	return until
