extends SceneTree

# World generation probe (task pack 14, WORLDGEN_PIPELINE.md section 6.3).
# Run headless: godot --headless -s res://tests/worldgen_probe.gd
#
# Every check names the pass it needs. A check whose pass is not in the
# pipeline yet prints SKIP and is not counted, so this file can hold the checks
# for tasks that have not been done, and each task "switches on" its own.
# run_tests.sh raises the PASS minimum as tasks land.
#
# Worlds: a "test" world twice (determinism) and a "small" world once.

const SEED := 20260227
const OTHER_SEED := 777

# Frozen: if this changes, every text seed a player ever shared now makes a
# different world. Only change it together with a GEN_VERSION bump.
const FROZEN_TEXT := "vael"
const FROZEN_TEXT_SEED := 789652687271177568	# checked against an independent Python port of GenRng

var _pass := 0
var _fail := 0
var _skip := 0
var _passes: Array[String] = []


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_passes = WorldGenerator.pass_names()
	print("[WorldGenProbe] pipeline: %s" % ", ".join(_passes))

	var gen := WorldGenerator.new()
	var small := gen.generate(SEED, "small")
	var test_a := gen.generate(SEED, "test")
	var test_b := gen.generate(SEED, "test")
	_print_times(small)

	_frame_checks(small, test_a)
	_surface_checks(small)
	_layer_checks(small)
	_seed_checks(test_a, test_b)
	_map_checks(test_a, test_b)

	print("\nelapsed: %d ms" % (Time.get_ticks_msec() - t0))
	print("SKIP=%d (checks for passes not built yet)" % _skip)
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ===========================================================
#	W1-W2: frame and bedrock
# ===========================================================

func _frame_checks(small: WorldGrid, test: WorldGrid) -> void:
	var ok_size := small.width == 9000 and small.height == 4000 and test.width == 2400 and test.height == 4000 \
		and small.tiles.size() == small.width * small.height and small.min_x == -4500 and small.max_x == 4499
	var w := WorldData.new(SEED, "small", small)
	var walls := w.get_tile(small.min_x - 1, 0, 3600) == Constants.T_BEDROCK and w.get_tile(small.max_x + 1, 0, 10) == Constants.T_BEDROCK
	_check("W1", "reset", ok_size and walls,
		"grid is W x 4,000 (small 9,000, test 2,400), x = -W/2..W/2-1, bedrock beyond both edges")

	var breaches := 0
	for cx in small.width:
		var base := cx * small.height
		for z in 4:
			if small.tiles[base + z] != Constants.T_BEDROCK + 1:
				breaches += 1
	_check("W2", "bedrock", breaches == 0, "Z 0-3 is bedrock in every column (%d breaches)" % breaches)


# ===========================================================
#	W3-W5: surface shape
# ===========================================================

func _surface_checks(g: WorldGrid) -> void:
	var total := 0
	var lo := 1 << 30
	var hi := -(1 << 30)
	for cx in g.width:
		var s: int = g.surface[cx]
		total += s
		lo = mini(lo, s)
		hi = maxi(hi, s)
	var mean := float(total) / float(g.width)
	_check("W3", "heightmap",
		absf(mean - WorldGenConfig.SEA_LEVEL) <= 10.0 and lo >= WorldGenConfig.SURFACE_MIN and hi <= WorldGenConfig.SURFACE_MAX,
		"mean surface %.1f within 3,600 +-10, range %d..%d inside %d..%d" % [
			mean, lo, hi, WorldGenConfig.SURFACE_MIN, WorldGenConfig.SURFACE_MAX])

	# Hills alone stay inside +-25; mountains and valleys are the only way out
	# of that band, and together they stay rare.
	var features: Array = g.plans.get("heightmap", {}).get("features", [])
	var in_feature := PackedByteArray()
	in_feature.resize(g.width)
	for f: Array in features:
		for x in range(int(f[0]) - int(f[1]), int(f[0]) + int(f[1]) + 1):
			if g.in_x(x):
				in_feature[g.col(x)] = 1
	var hill_cols := 0
	var hill_ok := 0
	var feature_cols := 0
	for cx in g.width:
		if in_feature[cx] == 1:
			feature_cols += 1
			continue
		hill_cols += 1
		if absi(g.surface[cx] - WorldGenConfig.SEA_LEVEL) <= int(WorldGenConfig.HILL_AMPLITUDE):
			hill_ok += 1
	var hill_share := float(hill_ok) / float(maxi(hill_cols, 1))
	var feature_share := float(feature_cols) / float(g.width)
	_check("W4", "heightmap", hill_share >= 0.99 and feature_share <= 0.20 and features.size() > 0,
		"hills stay within +-25 in %.1f%% of columns; %d mountains/valleys cover %.1f%% (<= 20%%)" % [
			hill_share * 100.0, features.size(), feature_share * 100.0])

	var flat := true
	var s0: int = g.surface[g.col(0)]
	for x in range(-WorldGenConfig.SPAWN_FLAT_HALF, WorldGenConfig.SPAWN_FLAT_HALF + 1):
		if g.surface[g.col(x)] != s0:
			flat = false
	_check("W5", "heightmap", flat, "spawn columns x -6..+6 share one surface Z (%d)" % s0)


# ===========================================================
#	W6-W8: layer lines, host rocks, rock line
# ===========================================================

func _layer_checks(g: WorldGrid) -> void:
	# W6: lines stay near nominal and are not ruled straight.
	var off_band := 0
	var straight_lines := 0
	for i in g.layer_lines.size():
		var line: PackedInt32Array = g.layer_lines[i]
		var worst_distinct := 1 << 30
		for start in range(0, g.width - 1000, 1000):
			var seen := {}
			for cx in range(start, start + 1000):
				var nominal: int = (g.surface[cx] if i == 0 else WorldGenConfig.SEA_LEVEL) - WorldGenConfig.LAYER_DEPTHS[i]
				if absi(line[cx] - nominal) > int(WorldGenConfig.LINE_WIGGLE):
					off_band += 1
				seen[line[cx]] = true
			worst_distinct = mini(worst_distinct, seen.size())
		if worst_distinct < 8:
			straight_lines += 1
	_check("W6", "layer_lines", off_band == 0 and straight_lines == 0,
		"5 layer lines stay within +-12 of nominal (%d off) with >= 8 distinct values per 1,000 columns (%d too straight)" % [
			off_band, straight_lines])

	# W7: the middle of each deep layer is (still) mostly its host rock.
	var bad_layers: Array[String] = []
	for layer in range(WorldGenConfig.LAYER_STONEBEDS, WorldGenConfig.LAYER_MOUTH + 1):
		var top_depth: int = WorldGenConfig.LAYER_DEPTHS[layer - WorldGenConfig.LAYER_STONEBEDS]
		var bottom_depth: int = WorldGenConfig.LAYER_DEPTHS[layer - WorldGenConfig.LAYER_STONEBEDS + 1] \
			if layer < WorldGenConfig.LAYER_MOUTH else WorldGenConfig.SEA_LEVEL - WorldGenConfig.BEDROCK_TOP - 1
		var z_hi := WorldGenConfig.SEA_LEVEL - top_depth - 40
		var z_lo := WorldGenConfig.SEA_LEVEL - bottom_depth + 40
		var solid := 0
		var host := 0
		for cx in range(0, g.width, 7):
			for z in range(z_lo, z_hi, 5):
				var t: int = g.tiles[cx * g.height + z] - 1
				if t == Constants.T_AIR or t == Constants.T_WATER or t == Constants.T_LAVA or t == Constants.T_HONEY:
					continue
				solid += 1
				if _is_host_family(layer, t):
					host += 1
		var share := float(host) / float(maxi(solid, 1))
		if share < 0.70:
			bad_layers.append("%s %.0f%%" % [WorldGenConfig.LAYER_NAMES[layer], share * 100.0])
	_check("W7", "fill_columns", bad_layers.is_empty(),
		"mid-band of every deep layer is >= 70%% host rock (below: %s)" % str(bad_layers))

	# W8: thick Terraria-style dirt (decision D5).
	var land := 0
	var in_range := 0
	var worst_distinct := 1 << 30
	for start in range(0, g.width - 1000, 1000):
		var seen := {}
		for cx in range(start, start + 1000):
			if g.surface[cx] - WorldGenConfig.SEA_LEVEL > WorldGenConfig.MOUNTAIN_DIRT_START:
				continue		# mountains thin their dirt on purpose
			land += 1
			var d: int = g.surface[cx] - g.rock_line[cx]
			if d >= WorldGenConfig.ROCK_LINE_MIN and d <= WorldGenConfig.ROCK_LINE_MAX:
				in_range += 1
			seen[d] = true
		worst_distinct = mini(worst_distinct, seen.size())
	var dirt_share := float(in_range) / float(maxi(land, 1))
	var mid_x := g.col(300)
	var dirt_tile: int = g.tiles[mid_x * g.height + g.surface[mid_x] - 30] - 1
	_check("W8", "fill_columns", dirt_share >= 0.95 and worst_distinct >= 8 and dirt_tile == Constants.T_DIRT,
		"rock line 55-85 under the surface in %.1f%% of land columns, >= 8 distinct depths per 1,000 (got %d), dirt 30 down" % [
			dirt_share * 100.0, worst_distinct])


func _is_host_family(layer: int, t: int) -> bool:
	match layer:
		WorldGenConfig.LAYER_STONEBEDS:
			return t == Constants.T_STONE or t == Constants.T_DARK_STONE
		WorldGenConfig.LAYER_CRYSTAL:
			return t == Constants.T_CRYSTAL_ROCK
		WorldGenConfig.LAYER_FUNGAL:
			return t == Constants.T_FUNGAL_ROCK
		WorldGenConfig.LAYER_ASH:
			return t == Constants.T_ASH_STONE
		WorldGenConfig.LAYER_MOUTH:
			return t == Constants.T_VOIDSTONE
	return false


# ===========================================================
#	S1-S3: seeds (decision D2)
# ===========================================================

func _seed_checks(a: WorldGrid, b: WorldGrid) -> void:
	var s1 := GenRng.seed_from_text(FROZEN_TEXT)
	var s1b := GenRng.seed_from_text("  " + FROZEN_TEXT + " ")
	var numeric := GenRng.seed_from_text("12345") == 12345
	_check("S1", "reset", s1 == FROZEN_TEXT_SEED and s1b == s1 and numeric,
		"text seed \"%s\" -> %d every run (frozen %d); \"12345\" -> 12345" % [FROZEN_TEXT, s1, FROZEN_TEXT_SEED])

	var drawn := WorldSeed.resolve_text("   ")
	_check("S2", "reset", not drawn.is_empty() and drawn.is_valid_int() and GenRng.seed_from_text(drawn) == int(drawn),
		"a blank seed draws a visible numeric seed (\"%s\")" % drawn)

	var other := WorldGenerator.new().generate(OTHER_SEED, "test")
	_check("S3", "fill_columns", a.world_hash == b.world_hash and a.world_hash != other.world_hash and a.world_hash.length() == 64,
		"same seed + size twice -> identical hash %s...; another seed differs" % a.world_hash.substr(0, 12))


# ===========================================================
#	W9-W12: plans, maps, preview (task 14i)
# ===========================================================

func _map_checks(a: WorldGrid, b: WorldGrid) -> void:
	var same := a.plan_hashes.size() > 0 and a.plan_hashes == b.plan_hashes
	_check("W9", "finalize", same,
		"every planner's plan hash is identical across two runs (%d plans: %s)" % [a.plan_hashes.size(), ", ".join(a.plan_hashes.keys())])

	# Planners read only config + frame, never tiles: switching off the
	# stampers that fill and floor the world must not change any plan.
	print("  (an 'ERROR: finalize' line next is expected: bedrock is switched off on purpose)")
	var gen := WorldGenerator.new()
	gen.disabled = {"fill_columns": true, "bedrock": true}
	var c := gen.generate(SEED, "test")
	var changed: Array[String] = []
	for k: String in a.plan_hashes.keys():
		if c.plan_hashes.get(k, "") != a.plan_hashes[k]:
			changed.append(k)
	_check("W10", "finalize", changed.is_empty() and c.plan_hashes.size() == a.plan_hashes.size(),
		"plans are unchanged with fill_columns and bedrock switched off (changed: %s)" % str(changed))

	var img := WorldgenDebug.render(a, 4)
	var colors := {}
	for y in range(0, img.get_height(), 7):
		for x in range(0, img.get_width(), 7):
			colors[img.get_pixel(x, y).to_rgba32()] = true
	_check("W11", "finalize", img.get_width() == 600 and img.get_height() == 1000 and colors.size() >= 8,
		"map at 1/4 is 600 x 1,000 px with %d colours (>= 8)" % colors.size())

	var t0 := Time.get_ticks_msec()
	var prev := WorldgenDebug.preview(a, WorldPregen.PREVIEW_WIDTH)
	var ms := Time.get_ticks_msec() - t0
	var sky := prev.get_pixel(prev.get_width() / 2, 2).is_equal_approx(WorldgenDebug.SKY)
	var deep := not prev.get_pixel(prev.get_width() / 2, prev.get_height() - 3).is_equal_approx(WorldgenDebug.SKY)
	_check("W12", "finalize", prev.get_width() <= WorldPregen.PREVIEW_WIDTH and prev.get_width() * 2 >= WorldPregen.PREVIEW_WIDTH and sky and deep and a.bad_cells == 0,
		"preview map is %d x %d px (sky on top, rock below) in %d ms; finalize found %d bad cells" % [prev.get_width(), prev.get_height(), ms, a.bad_cells])


# ===========================================================
#	Helpers
# ===========================================================

func _print_times(g: WorldGrid) -> void:
	print("[WorldGenProbe] small world %d x %d in %d ms:" % [g.width, g.height, g.gen_ms])
	for name: String in g.pass_order:
		print("    %-18s %6d ms" % [name, int(g.pass_times_ms[name])])


func _check(id: String, needs_pass: String, ok: bool, label: String) -> void:
	if not _passes.has(needs_pass):
		_skip += 1
		print("  SKIP %-4s %s (needs pass '%s')" % [id, label, needs_pass])
		return
	if ok:
		_pass += 1
		print("  ok   %-4s %s" % [id, label])
	else:
		_fail += 1
		print("  FAIL %-4s %s" % [id, label])
