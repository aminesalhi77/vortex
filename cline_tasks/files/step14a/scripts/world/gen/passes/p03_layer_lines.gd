extends GenPass

# Pass 03 · Phase 1 · layer_lines
# Frame lines every later pass reads:
#   layer_lines[0]  topsoil floor = local surface - 120, wiggled
#   layer_lines[1..4] flat boundaries 600 / 1,400 / 2,400 / 3,200 below sea
#                    level, each wiggled +-12 (periods ~260 and ~60)
#   rock_line       where solid dirt ends: 55-85 under the surface, rising
#                    toward the peak on mountains so they show stone



func _init() -> void:
	super("layer_lines", 1)


func run(grid: WorldGrid) -> void:
	for i in WorldGenConfig.LAYER_DEPTHS.size():
		var long_n := make_noise(10 + i, WorldGenConfig.LINE_PERIOD_LONG, 2)
		var short_n := make_noise(20 + i, WorldGenConfig.LINE_PERIOD_SHORT, 1)
		var line: PackedInt32Array = grid.layer_lines[i]
		for cx in grid.width:
			var x := float(cx - grid.half_width)
			var w := long_n.get_noise_1d(x) * (1.0 - WorldGenConfig.LINE_SHORT_SHARE) + short_n.get_noise_1d(x) * WorldGenConfig.LINE_SHORT_SHARE
			var wiggle := clampi(roundi(w * WorldGenConfig.LINE_WIGGLE * 1.6), -int(WorldGenConfig.LINE_WIGGLE), int(WorldGenConfig.LINE_WIGGLE))
			if i == 0:
				line[cx] = grid.surface[cx] - WorldGenConfig.LAYER_DEPTHS[0] + wiggle
			else:
				line[cx] = WorldGenConfig.SEA_LEVEL - WorldGenConfig.LAYER_DEPTHS[i] + wiggle
		grid.layer_lines[i] = line

	var rock_n := make_noise(30, WorldGenConfig.ROCK_LINE_PERIOD, 2)
	var rock_d := make_noise(31, WorldGenConfig.ROCK_LINE_DETAIL_PERIOD, 1)
	var span := float(WorldGenConfig.ROCK_LINE_MAX - WorldGenConfig.ROCK_LINE_MIN)
	for cx in grid.width:
		var x := float(cx - grid.half_width)
		var n := rock_n.get_noise_1d(x) * 0.8 + rock_d.get_noise_1d(x) * 0.2
		var t := clampf(n * 0.5 * 1.5 + 0.5, 0.0, 1.0)
		var depth := float(WorldGenConfig.ROCK_LINE_MIN) + t * span
		var above := float(grid.surface[cx] - WorldGenConfig.SEA_LEVEL)
		if above > WorldGenConfig.MOUNTAIN_DIRT_START:
			var m := clampf((above - WorldGenConfig.MOUNTAIN_DIRT_START) / float(WorldGenConfig.MOUNTAIN_DIRT_FULL - WorldGenConfig.MOUNTAIN_DIRT_START), 0.0, 1.0)
			depth = lerpf(depth, float(WorldGenConfig.MOUNTAIN_DIRT_MIN), m)
		grid.rock_line[cx] = grid.surface[cx] - roundi(depth)
