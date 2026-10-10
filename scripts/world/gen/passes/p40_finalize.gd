extends GenPass

# Pass 40 · Phase 11 · finalize
# The last VALIDATION pass of every world (task 44c's p41_walls runs after this,
# because walls read grid.top_solid, which this pass produces):
#   - grid.top_solid: the highest non-air tile of each column (cave entrances
#     and ravines open the surface, so it is not always the surface tile)
#   - a sampled validation: every 16th column keeps its bedrock floor and
#     holds only tile ids that have a palette. A failure is pushed as an error
#     with the seed, so a bad world is caught the moment it is made.
# The world hash itself is computed by WorldGenerator after every pass, so the
# walls p41 writes land in it too.

func _init() -> void:
	super("finalize", 11)


func run(grid: WorldGrid) -> void:
	var h := grid.height
	var top := PackedInt32Array()
	top.resize(grid.width)
	for cx in grid.width:
		var base := cx * h
		# Passes may build ABOVE grid.surface (well posts, 14j sky islands), so
		# the scan starts above the surface line, not on it.
		var z: int = mini(grid.surface[cx] + WorldGenConfig.ABOVE_SURFACE_HEADROOM, h - 1)
		while z > 3 and grid.tiles[base + z] == 0:
			z -= 1
		top[cx] = z
	grid.top_solid = top

	var known := PackedByteArray()
	known.resize(256)
	known[0] = 1
	for t: Variant in Constants.PALETTES.keys():
		if int(t) >= 0 and int(t) < 255:
			known[int(t) + 1] = 1
	var bad := 0
	for cx in range(0, grid.width, 16):
		var base := cx * h
		for z in 4:
			if grid.tiles[base + z] != Constants.T_BEDROCK + 1:
				bad += 1
		for z in range(0, h, 3):
			if known[grid.tiles[base + z]] == 0:
				bad += 1
	if bad > 0:
		push_error("[WorldGen] finalize: %d bad cells in seed %d (%s)" % [bad, grid.seed_value, grid.size_name])
	grid.bad_cells = bad
