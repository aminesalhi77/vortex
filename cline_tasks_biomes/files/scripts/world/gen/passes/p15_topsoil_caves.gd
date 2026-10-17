extends GenPass

# Pass 15 · Phase 4 · topsoil_caves
# Narrow winding worms (radius 2.5-5) in the first 120 tiles. They never come
# closer than CAVE_COVER_MIN to the grass; entrances (pass 20) open the way in.

func _init() -> void:
	super("topsoil_caves", 4)


func run(grid: WorldGrid) -> void:
	# Task 14d: styles = true, each worm follows its biome's cave style.
	CaveCarver.worms(grid, grid.plans["cave_plan"]["topsoil_worms"], Constants.CAVE_TUNNEL, 0.5,
		WorldGenConfig.WORM_BRANCH_CHANCE, true)
