extends GenPass

# Pass 11 · Phase 3 · ore_bands
# Every metal/utility ore in its depth band below topsoil.
# Hosts: the layer's host rock(s) from ore_bands.json layers.*.host.

const ORE_CONFIG := preload("res://scripts/world/ore_config.gd")


func _init() -> void:
	super("ore_bands", 3)


func run(grid: WorldGrid) -> void:
	# Planner is tile-independent; stamper applies it. Splitting them keeps
	# the plan hash stable when fill_columns / bedrock are toggled (W13/OR13).
	var plan := ORE_CONFIG.build_plan(grid, "ore_bands", seed)
	grid.plans["ore_bands"] = plan
	ORE_CONFIG.stamp_plan(grid, "ore_bands", plan)
