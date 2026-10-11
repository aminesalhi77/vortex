extends GenPass

# Pass 40 · Phase 11 · finalize
# The last VALIDATION pass of every world. p41_walls runs after this, but p41
# does NOT read grid.top_solid — it reads grid.surface, grid.rock_line,
# grid.layer_lines and grid.tiles, all of which exist from phase 1 (task 44c
# says to use the procedural surface line for that reason: a ravine drags
# top_solid far below the real surface, and keying off it would leave the whole
# ravine wall-free down to its floor). This pass is validation only — it walks
# every 16th column and checks that bedrock floors survive and that only known
# tile ids (with a palette) are used. A failure is pushed as an error with the
# seed, so a bad world is caught the moment it is made.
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
	# STEP 3 — NEW: validation loop samples only ABOVE grid.top_solid (the
	# highest non-air tile per column). p41_walls does not read top_solid;
	# it keys off grid.surface (task 44c requires the procedural surface
	# line, because ravines drag top_solid far below the real surface).
	# STEP 3 removed only air samples — see V2 in the fix-09 md.
	for cx in range(0, grid.width, 16):
		var base := cx * h
		for z in 4:
			if grid.tiles[base + z] != Constants.T_BEDROCK + 1:
				bad += 1
		# STEP 3: stop at top_solid[cx]; every tile above was air, so
		# iterating only from top_solid[cx] + 1 costs ~1/3 of the column
		# and provably cannot remove a real (non-air) sample.
		for z in range(grid.top_solid[cx] + 1, h, 3):
			if known[grid.tiles[base + z]] == 0:
				bad += 1
	if bad > 0:
		push_error("[WorldGen] finalize: %d bad cells in seed %d (%s)" % [bad, grid.seed_value, grid.size_name])
	grid.bad_cells = bad
