extends GenPass

# Pass 16 · Phase 4 · rock_caves
# The main tunnel network: ~1 worm per 7,000 tiles^2 below the topsoil, the
# radius following the layer (3-7 in Stonebeds up to 5-12 in the Fungal Deeps).

func _init() -> void:
	super("rock_caves", 4)


func run(grid: WorldGrid) -> void:
	# Task 14d: styles = true, each worm follows its biome's cave style.
	CaveCarver.worms(grid, grid.plans["cave_plan"]["worms"], Constants.CAVE_TUNNEL, 1.0,
		WorldGenConfig.WORM_BRANCH_CHANCE, true)
