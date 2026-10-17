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
	_cave_checks(small, "small")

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
				# Task 14d: a block the biome at this cell places on purpose (a
				# root's mix, a region's features, a pocket, a rift) counts as that
				# cell's host rock. The 70% threshold is unchanged.
				if _is_host_family(layer, t) or BiomeData.is_signature(g.biome_at(cx - g.half_width, z), t):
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
#	W23-W29e: caves (task 14e)
# ===========================================================

func _cave_checks(g: WorldGrid, size_name: String) -> void:
	var plan: Dictionary = g.plans.get("cave_plan", {})
	var h := g.height

	# W23: open volume per layer, and which system owns it near the top.
	var air := {}
	var tot := {}
	var upper_cats := {}
	var uncategorised := 0
	for cx in range(0, g.width, 3):
		var x := cx - g.half_width
		var base := cx * h
		var surf: int = g.surface[cx]
		for z in range(8, surf - 2, 2):
			var layer := g.layer_at(x, z)
			tot[layer] = int(tot.get(layer, 0)) + 1
			if g.tiles[base + z] != 0:
				continue
			air[layer] = int(air.get(layer, 0)) + 1
			var cat: int = g.meta[base + z] & WorldGrid.META_CAVE_MASK
			if cat == Constants.CAVE_NONE:
				uncategorised += 1
			if layer <= WorldGenConfig.LAYER_STONEBEDS:
				upper_cats[cat] = int(upper_cats.get(cat, 0)) + 1
	var out_of_band: Array[String] = []
	var report: Array[String] = []
	for layer in range(WorldGenConfig.LAYER_TOPSOIL, WorldGenConfig.LAYER_MOUTH + 1):
		var share := float(air.get(layer, 0)) / float(maxi(int(tot.get(layer, 1)), 1))
		var band: Vector2 = WorldGenConfig.CAVE_VOLUME[layer]
		report.append("%s %.0f%%" % [WorldGenConfig.LAYER_NAMES[layer], share * 100.0])
		if share < band.x or share > band.y:
			out_of_band.append(WorldGenConfig.LAYER_NAMES[layer])
	var tunnels := int(upper_cats.get(Constants.CAVE_TUNNEL, 0))
	var tunnels_lead := true
	for k: Variant in upper_cats.keys():
		if int(upper_cats[k]) > tunnels:
			tunnels_lead = false
	_check("W23", "rock_caves", out_of_band.is_empty() and tunnels_lead,
		"cave volume per layer in band (%s; out: %s); tunnels lead in Topsoil + Stonebeds" % [", ".join(report), str(out_of_band)])

	# W24: entrances.
	var entrances: Array = plan.get("entrances", [])
	var expected := float(g.width) / float(WorldGenConfig.ENTRANCE_SPACING)
	var open := 0
	var near_spawn := 0
	for e: Array in entrances:
		var ex: int = e[0]
		if absi(ex) < WorldGenConfig.ENTRANCE_GUARD:
			near_spawn += 1
		for dx in range(-3, 4):
			if g.get_tile(ex + dx, g.surface_at(ex + dx)) == Constants.T_AIR:
				open += 1
				break
	_check("W24", "entrances", entrances.size() >= int(expected * 0.6) and entrances.size() <= int(expected * 1.3) + 1
		and open >= int(float(entrances.size()) * 0.9) and near_spawn == 0,
		"%d entrances (~%d expected), %d open the surface, %d near spawn" % [entrances.size(), int(expected), open, near_spawn])

	# W25: every open cell under the surface knows which cave system made it.
	_check("W25", "rock_caves", uncategorised == 0,
		"every cave air cell reports a cave category (%d without)" % uncategorised)

	# W26: a real chamber, with rock above and below.
	var chamber_ok := false
	for rm: Dictionary in g.rooms:
		if rm.get("kind", "") == "chamber":
			var x: int = rm["x"]
			var z: int = rm["z"]
			var roof: int = rm["roof"]
			if g.get_tile(x, z) == Constants.T_AIR and g.get_tile(x, z + roof + 6) != Constants.T_AIR:
				chamber_ok = true
				break
	_check("W26", "big_rooms", chamber_ok, "a Stonebeds chamber exists with a solid roof")

	# W27: room sizes by layer.
	var bad_rooms: Array[String] = []
	var counts := {}
	for rm: Dictionary in g.rooms:
		var kind: String = rm.get("kind", "")
		if not WorldGenConfig.ROOMS.has(kind):
			continue
		counts[kind] = int(counts.get(kind, 0)) + 1
		var hw: int = rm["half_w"]
		var def: Dictionary = WorldGenConfig.ROOMS[kind]
		if hw < def["half_w"].x or hw > def["half_w"].y:
			bad_rooms.append(kind)
	var ash_ok := int(counts.get("ash_hall", 0)) >= 1 and int(counts.get("fungal_cavern", 0)) >= 1
	_check("W27", "big_rooms", bad_rooms.is_empty() and ash_ok and counts.size() == WorldGenConfig.ROOMS.size(),
		"every room type present %s; Ash halls 600-1,400 wide, fungal caverns 300-700 (bad: %s)" % [str(counts), str(bad_rooms)])

	# W28: boss arenas.
	var arenas_bad: Array[String] = []
	var arenas := 0
	for b: Array in plan.get("boss_rooms", []):
		arenas += 1
		var bx: int = b[1]
		var floor_z: int = b[2]
		var mid := floor_z + 3
		var target := WorldGenConfig.SEA_LEVEL - floor_z - int(b[4])
		var spec_depth := 0
		for d: Array in WorldGenConfig.BOSS_ROOMS:
			if d[0] == b[0]:
				spec_depth = d[1]
		var floor_solid := g.get_tile(bx + int(b[3]) / 2, floor_z - 1) != Constants.T_AIR
		var room_bit := (g.get_meta_bits(bx, mid) & WorldGrid.META_ROOM) != 0
		if g.get_tile(bx, mid) != Constants.T_AIR or not floor_solid or not room_bit or absi(target - spec_depth) > 40:
			arenas_bad.append(str(b[0]))
	_check("W28", "boss_rooms", arenas == 11 and arenas_bad.is_empty(),
		"11 boss arenas carved at their depth with solid floors (%d planned, bad: %s)" % [arenas, str(arenas_bad)])

	# W29: The Mouth sits at the bottom on well_stone; the Forgotten King is sealed.
	var mouth_ok := false
	var sealed := true
	for b: Array in plan.get("boss_rooms", []):
		var bx: int = b[1]
		var fz: int = b[2]
		var hw: int = b[3]
		var hh: int = b[4]
		if b[5] == "final":
			mouth_ok = WorldGenConfig.SEA_LEVEL - fz >= 3500 and g.get_tile(bx, fz - 1) == Constants.T_WELL_STONE
		if b[5] == "secret":
			var s: int = WorldGenConfig.SECRET_SHELL
			for x in range(bx - hw - s, bx + hw + s + 1):
				for z: int in [fz - s, fz + 2 * hh + s]:
					if g.get_tile(x, z) == Constants.T_AIR:
						sealed = false
			for z in range(fz - s, fz + 2 * hh + s + 1):
				for x: int in [bx - hw - s, bx + hw + s]:
					if g.get_tile(x, z) == Constants.T_AIR:
						sealed = false
	_check("W29", "boss_rooms", mouth_ok and sealed,
		"The Mouth's chamber is >= 3,500 deep on well_stone; the Forgotten King's room is sealed (%s)" % ("yes" if sealed else "NO"))

	# W29a: canals and rivers.
	var canals: Array = plan.get("canals", [])
	var long_ok := 0
	var rivers := 0
	var lava := 0
	for c: Dictionary in canals:
		var center: PackedInt32Array = c["center"]
		var x0: int = c["x0"]
		var open_cols := 0
		for k in range(0, center.size(), 5):
			if g.get_tile(x0 + k, center[k]) == Constants.T_AIR:
				open_cols += 1
		if center.size() >= 300 and float(open_cols) >= float(center.size() / 5) * 0.95:
			long_ok += 1
		if c["river"]:
			rivers += 1
		if c["lava"]:
			lava += 1
	var want := int(float(g.width) / 1000.0 * WorldGenConfig.CANALS_PER_1000 * 0.5)
	_check("W29a", "canals", long_ok >= want and long_ok == canals.size() and rivers + lava > 0,
		"%d canals 300-1,500 long and open end to end (%d rivers, %d lava rivers)" % [long_ok, rivers, lava])

	# W29b: ravines reach deep and stay away from spawn.
	var ravines: Array = plan.get("ravines", [])
	var deep_ok := 0
	for rv: Array in ravines:
		var rx: int = rv[0]
		var half_z := g.surface_at(rx) - int(rv[1]) / 2
		var found := false
		for dx in range(-12, 13):
			if g.get_tile(rx + dx, half_z) == Constants.T_AIR:
				found = true
		if found and absi(rx) >= WorldGenConfig.RAVINE_SPAWN_GUARD and int(rv[1]) >= WorldGenConfig.RAVINE_DEPTH.x:
			deep_ok += 1
	_check("W29b", "ravines", ravines.size() >= 1 and deep_ok == ravines.size(),
		"%d ravines, all 300+ deep, open halfway down, away from spawn" % ravines.size())

	# W29c: the nine Wells of Vael.
	var wells: Array = plan.get("wells", [])
	var wells_ok := 0
	for w: Array in wells:
		var wx: int = w[0]
		var surf := g.surface_at(wx)
		var open_rows := 0
		var rows := 0
		for z in range(int(w[1]) + 5, surf - 12, 7):
			rows += 1
			for dx in range(-4, 5):
				if g.get_tile(wx + dx, z) == Constants.T_AIR:
					open_rows += 1
					break
		# Each post stands on ITS OWN column's surface (p19, task 44c review B1);
		# on a Greyspire Crag's slope (task 14c) that is not the centre's surface.
		var post_x := wx - WorldGenConfig.WELL_HALF_WIDTH - 1
		var posts := g.get_tile(post_x, g.surface_at(post_x) + 1) == Constants.T_WELL_STONE
		if absi(wx) >= WorldGenConfig.WELL_SPAWN_GUARD and posts and open_rows >= int(float(rows) * 0.95):
			wells_ok += 1
	_check("W29c", "wells", wells.size() == WorldGenConfig.WELL_COUNT and wells_ok == wells.size(),
		"%d of %d wells open from the surface to the Stonebeds floor, with well_stone posts" % [wells_ok, wells.size()])

	# W29d: the spawn safe zone stays solid near the surface.
	var breaches := 0
	for x in range(-WorldGenConfig.SAFE_ZONE_HALF, WorldGenConfig.SAFE_ZONE_HALF + 1):
		var surf := g.surface_at(x)
		for z in range(surf - WorldGenConfig.SAFE_ZONE_DEPTH + 1, surf + 1):
			if g.get_tile(x, z) == Constants.T_AIR:
				breaches += 1
	_check("W29d", "entrances", breaches == 0,
		"no cave opens within %d columns of spawn down to %d deep (%d open cells)" % [
			WorldGenConfig.SAFE_ZONE_HALF, WorldGenConfig.SAFE_ZONE_DEPTH, breaches])

	# W29e: the cave plan does not depend on tiles (caves are carved from it).
	var gen := WorldGenerator.new()
	gen.disabled = {"small_holes": true, "rock_caves": true}
	var other := gen.generate(SEED, "test")
	var base_gen := WorldGenerator.new().generate(SEED, "test")
	_check("W29e", "cave_plan", other.plan_hashes.get("cave_plan", "x") == base_gen.plan_hashes.get("cave_plan", "y"),
		"the cave plan is identical with small_holes and rock_caves switched off")

	# W29f: worm carving runs on worker threads; the world must not depend on it.
	CaveCarver.threads_enabled = false
	var single := WorldGenerator.new().generate(SEED, "test")
	CaveCarver.threads_enabled = true
	var multi := WorldGenerator.new().generate(SEED, "test")
	_check("W29f", "rock_caves", single.world_hash == multi.world_hash and multi.world_hash == base_gen.world_hash,
		"threaded and single-threaded cave carving give the same world (%s...)" % multi.world_hash.substr(0, 12))

	# W30: main tunnel routes must be tall enough to stand in (the player is
	# 3 tiles). Measured on the small world as vertical air runs per column:
	# a run is walkable when it is >= CAVE_MIN_TUNNEL_HEIGHT tiles tall.
	# Entrances and breaching surface tunnels are shallower near the grass on
	# purpose, so only runs at least CAVE_COVER_MIN deep are counted.
	var walkable := 0
	var short_runs := 0
	var short_samples: Array[String] = []
	var h30 := g.height
	for cx in range(1, g.width - 1):
		var base := cx * h30
		var surf30: int = g.surface[cx]
		var z30 := WorldGenConfig.CARVE_FLOOR_Z
		while z30 < surf30 - 2:
			if g.tiles[base + z30] != 0:
				z30 += 1
				continue
			var z0_30 := z30
			while z30 < surf30 - 2 and g.tiles[base + z30] == 0:
				z30 += 1
			var run30 := z30 - z0_30
			if surf30 - z0_30 < WorldGenConfig.CAVE_COVER_MIN:
				continue			# an entrance / breach at the surface
			var tunnel30 := false
			for zz in range(z0_30, z30):
				if (g.meta[base + zz] & WorldGrid.META_CAVE_MASK) == Constants.CAVE_TUNNEL:
					tunnel30 = true
					break
			if not tunnel30:
				continue
			if run30 >= WorldGenConfig.CAVE_MIN_TUNNEL_HEIGHT:
				walkable += 1
			else:
				short_runs += 1
				if short_samples.size() < 5:
					short_samples.append("x=%d,z=%d,h=%d" % [cx - g.half_width, z0_30, run30])
	var total30 := walkable + short_runs
	_check("W30", "rock_caves", total30 > 1000 and short_runs <= int(float(total30) * 0.01),
		"%d of %d tunnel columns stand up (%.2f%%); main routes >= %d tiles tall%s" % [
			walkable, total30, 100.0 * float(walkable) / float(maxi(total30, 1)),
			WorldGenConfig.CAVE_MIN_TUNNEL_HEIGHT,
			"" if short_samples.is_empty() else "; short: " + ", ".join(short_samples)])

	# W31: pipeline order (task 14b)
	var passes_order := g.pass_order
	var idx_bedrock := passes_order.find("bedrock")
	var idx_topsoil := passes_order.find("topsoil_pockets")
	var idx_ore_bands := passes_order.find("ore_bands")
	var idx_gems := passes_order.find("gems")
	var idx_cave_plan := passes_order.find("cave_plan")
	var idx_surface_tunnels := passes_order.find("surface_tunnels")
	var idx_pocket_rocks := passes_order.find("pocket_rocks")
	var idx_finalize := passes_order.find("finalize")
	var order_ok := idx_bedrock >= 0 and idx_topsoil > idx_bedrock and idx_ore_bands > idx_topsoil and idx_gems > idx_ore_bands and idx_cave_plan > idx_gems
	order_ok = order_ok and idx_surface_tunnels >= 0 and idx_pocket_rocks > idx_surface_tunnels and idx_finalize > idx_pocket_rocks
	_check("W31", "topsoil_pockets", order_ok,
		"pipeline order: bedrock < topsoil_pockets < ore_bands < gems < cave_plan, surface_tunnels < pocket_rocks < finalize")

	# W32: GEN_VERSION >= 3
	_check("W32", "topsoil_pockets", WorldGenConfig.GEN_VERSION >= 3,
		"GEN_VERSION is %d (>= 3)" % WorldGenConfig.GEN_VERSION)

	# W33: plan_hashes holds all four new planners
	var has_plans := g.plan_hashes.has("topsoil_pockets") and g.plan_hashes.has("ore_bands") \
		and g.plan_hashes.has("gems") and g.plan_hashes.has("pocket_rocks")
	_check("W33", "topsoil_pockets", has_plans,
		"plan_hashes has topsoil_pockets, ore_bands, gems, pocket_rocks")

	# W34: caves cut through veins: >= 500 ore tiles touch cave air on Small world
	var ore_tiles := [70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89,
		7, 8, 13, 14, 15, 41, 42, 43, 44, 45, 46, 61, 62, 63]  # 14b + original ores + gems
	if size_name == "small":
		var ore_air_touch := 0
		var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for cx in range(1, g.width - 1):
			var base := cx * g.height
			for z in range(1, g.height - 1):
				var t := g.tiles[base + z] - 1
				if ore_tiles.has(t):
					# Check 4-neighbours for cave air
					for d: Vector2i in dirs:
						var nx := cx - g.half_width + d.x
						var nz := z + d.y
						if g.in_bounds(nx, nz) and g.get_tile(nx, nz) == Constants.T_AIR and g.cave_category(nx, nz) != Constants.CAVE_NONE:
							ore_air_touch += 1
							break
		_check("W34", "rock_caves", ore_air_touch >= 500,
			"%d ore tiles touch cave air (>= 500)" % ore_air_touch)
	else:
		_check("W34", "rock_caves", true, "W34 only checked on Small world (skipped on %s)" % size_name)

	# W35: every layer from Topsoil to The Mouth holds at least one ore type
	var layer_has_ore := {}
	for layer in range(WorldGenConfig.LAYER_TOPSOIL, WorldGenConfig.LAYER_MOUTH + 1):
		layer_has_ore[layer] = false
	for cx in range(0, g.width, 10):
		for z in range(1, g.height - 1):
			var t := g.tiles[(cx * g.height) + z] - 1
			if ore_tiles.has(t):
				var layer := g.layer_at(cx - g.half_width, z)
				if layer >= WorldGenConfig.LAYER_TOPSOIL and layer <= WorldGenConfig.LAYER_MOUTH:
					layer_has_ore[layer] = true
	var missing_layers: Array[String] = []
	for layer in range(WorldGenConfig.LAYER_TOPSOIL, WorldGenConfig.LAYER_MOUTH + 1):
		if not layer_has_ore[layer]:
			missing_layers.append(WorldGenConfig.LAYER_NAMES[layer])
	_check("W35", "topsoil_pockets", missing_layers.is_empty(),
		"every layer has at least one ore type (missing: %s)" % str(missing_layers))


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
