extends GenPass

# Pass 20 · Phase 4 · entrances
# About one every 400 columns: a worm that starts on the grass and digs down
# 60-180 tiles into the cave network. None within ENTRANCE_GUARD of spawn.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("entrances", 4)


func run(grid: WorldGrid) -> void:
	for e: Array in grid.plans["cave_plan"]["entrances"]:
		var x: int = e[0]
		var surf := grid.surface_at(x)
		CaveCarver.worm(grid, float(x), float(surf), float(e[1]), int(e[2]), Constants.CAVE_TUNNEL,
			-1, 0.6, C.ENTRANCE_DOWN_BIAS, C.ENTRANCE_RADIUS)
