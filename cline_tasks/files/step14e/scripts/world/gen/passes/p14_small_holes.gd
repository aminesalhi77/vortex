extends GenPass

# Pass 14 · Phase 4 · small_holes
# Little pockets everywhere below 20 tiles: 1-6 tiny overlapping discs each.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("small_holes", 4)


func run(grid: WorldGrid) -> void:
	var discs := PackedFloat32Array()
	for h: Array in grid.plans["cave_plan"]["holes"]:
		var r := RandomNumberGenerator.new()
		r.seed = int(h[4])
		var x := float(h[0])
		var z := float(h[1])
		var rad := float(h[2]) / 100.0
		for s in int(h[3]):
			discs.append(x)
			discs.append(z)
			discs.append(rad)
			x += r.randf_range(-1.5, 1.5)
			z += r.randf_range(-1.0, 1.0)
	CaveCarver.carve_discs(grid, discs, Constants.CAVE_POCKET)
