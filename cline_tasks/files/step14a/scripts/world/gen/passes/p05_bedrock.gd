extends GenPass

# Pass 05 · Phase 1 · bedrock
# Z 0..3 is unbreakable in every column. Columns beyond +-W/2 are walls of
# bedrock too, but those are answered by WorldData without being stored.

func _init() -> void:
	super("bedrock", 1)


func run(grid: WorldGrid) -> void:
	var b := Constants.T_BEDROCK + 1
	for cx in grid.width:
		var base := cx * grid.height
		for z in WorldGenConfig.BEDROCK_TOP + 1:
			grid.tiles[base + z] = b
