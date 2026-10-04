extends GenPass

# Pass 16b · Phase 4 · ravines  (decision D7)
# Rare deep cracks from the surface, 300-900 down, 7-13 wide at the top and
# narrowing to a slot at the bottom, wandering a few tiles side to side. From
# inside one you see several layers at once.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("ravines", 4)


func run(grid: WorldGrid) -> void:
	for rv: Array in grid.plans["cave_plan"]["ravines"]:
		var x0: int = rv[0]
		var depth: int = rv[1]
		var top_half := float(rv[2]) / 100.0
		var wob := FastNoiseLite.new()
		wob.seed = GenRng.noise_seed(int(rv[3]), 1)
		wob.frequency = 1.0 / 70.0
		wob.fractal_octaves = 2
		var surf := grid.surface_at(x0)
		for d in depth:
			var z := surf - d
			var t := float(d) / float(depth)
			var half := top_half * pow(1.0 - t, 0.6) + 0.6
			var cx := float(x0) + wob.get_noise_1d(float(z)) * 8.0
			for x in range(int(floor(cx - half)), int(ceil(cx + half)) + 1):
				CaveCarver.span(grid, x, z, z, Constants.CAVE_TUNNEL, 0)
