extends GenPass

# Pass 10 · Phase 3 · topsoil_pockets
# Fossil, Salt, Amber (topsoil band), Bone Block in the first 120 tiles.
# Hosts: pocket_hosts (dirt, stone). Deferred veins (crystal, sporesteel,
# obsidian, emberite, vortexium) are no-op bands referenced for balance.

const ORE_CONFIG := preload("res://scripts/world/ore_config.gd")


func _init() -> void:
	super("topsoil_pockets", 3)


func run(grid: WorldGrid) -> void:
	var plan := ORE_CONFIG.build_plan(grid, "topsoil_pockets", seed)
	grid.plans["topsoil_pockets"] = plan
	ORE_CONFIG.stamp_plan(grid, "topsoil_pockets", plan)
