extends GenPass

# Pass 01 · Phase 1 · reset
# Allocates every array for a W x 4,000 world: all air, no frame data yet.


func _init() -> void:
	super("reset", 1)


func run(grid: WorldGrid) -> void:
	var cells := grid.width * grid.height
	grid.tiles = PackedByteArray()
	grid.tiles.resize(cells)		# zero-filled = air
	grid.meta = PackedByteArray()
	grid.meta.resize(cells)
	# Background walls (task 44c). Allocated here with tiles and meta rather
	# than only at the end of p41_walls, so get_wall() is safe to call from any
	# pass, from a disabled-pass test run, and from a generation cancelled at a
	# pass boundary. Zero-filled = WALL_NONE.
	grid.walls = PackedByteArray()
	grid.walls.resize(cells)
	grid.surface = PackedInt32Array()
	grid.surface.resize(grid.width)
	grid.surface.fill(WorldGenConfig.SEA_LEVEL)
	grid.biome = PackedByteArray()
	grid.biome.resize(grid.width)
	grid.rock_line = PackedInt32Array()
	grid.rock_line.resize(grid.width)
	grid.layer_lines.clear()
	for i in WorldGenConfig.LAYER_DEPTHS.size():
		var line := PackedInt32Array()
		line.resize(grid.width)
		line.fill(WorldGenConfig.SEA_LEVEL - WorldGenConfig.LAYER_DEPTHS[i])
		grid.layer_lines.append(line)
	grid.plans.clear()
	grid.plan_hashes.clear()
	grid.rooms.clear()
	grid.props.clear()
	grid.chests.clear()
	grid.chest_tags.clear()
	grid.chest_loot.clear()				# rails pack
	grid.rail_cells = PackedInt32Array()	# rails pack
	grid.structures.clear()
