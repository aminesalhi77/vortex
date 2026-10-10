extends GenPass

# Pass 12 · Phase 3 · gems
# 1-3 tile gem clusters. Host rock only, never next to ore.
# Max cluster size clamped to 3 (ore_bands.json passes.gems.max_cluster).

const ORE_CONFIG := preload("res://scripts/world/ore_config.gd")


func _init() -> void:
	super("gems", 3)


func run(grid: WorldGrid) -> void:
	var plan := ORE_CONFIG.build_plan(grid, "gems", seed)
	grid.plans["gems"] = plan
	ORE_CONFIG.stamp_plan(grid, "gems", plan)
