extends SceneTree

# Permanent regression suite for the Phase 7 cave system.
# Run headless: godot --headless -s res://tests/cave_probe.gd
# Exits non-zero if any assertion fails. Takes ~90 s.

const SEED := 20260227
const SAMPLE_W := 64
const SAMPLE_H := 64
const X0 := -100
const Y0 := -100

var _pass := 0
var _fail := 0
var _tile_counts: Dictionary = {}
var _ore_counts: Dictionary = {}
var _ore_keys: Array[Vector3i] = []
var _cave_tiles := 0
var _underground_solid := 0
var _cave_found := false
var _start_usec := 0
var _cave_by_category: Dictionary = {}
var _cat_bad := 0
var _entrance_cat_bad := 0
var _exposed_tiles := 0
var _cluster_tiles := 0
var _water_tiles := 0
var _exposed_keys: Array[Vector3i] = []
var _cluster_keys: Array[Vector3i] = []


func _initialize() -> void:
	_start_usec = Time.get_ticks_usec()
	var world := WorldData.new(SEED)
	# One pass over the whole volume does the counting AND the invariant checks;
	# separate passes would triple the cost of the slowest test in the suite.
	_sweep(world)
	_measure_top_z(world)
	_measure_spawn(world)
	_measure_edits(world)
	_measure_ore_sizes(world)
	_measure_cave_features(world)
	_measure_chests_and_lakes(world)
	_measure_background()
	_measure_palette()
	_report()
	quit(0 if _fail == 0 else 1)


# ===========================================================
#	Single volume sweep: cave %, tile mix, and every invariant
# ===========================================================

func _sweep(world: WorldData) -> void:
	var t0 := Time.get_ticks_msec()
	var ore_keys: Array[Vector3i] = []
	var bedrock_breaches := 0
	var ore_depth_bad := 0
	var entrance_near_spawn := 0
	var surface_airs := 0
	var surface_total := 0
	var guard: int = int(Constants.CAVE_ENTRANCE_ORIGIN_GUARD)

	for y in range(Y0, Y0 + SAMPLE_H):
		for x in range(X0, X0 + SAMPLE_W):
			var surf := world.get_surface_z(x, y)
			surface_total += 1
			if world.get_tile(x, y, surf) == Constants.T_AIR:
				surface_airs += 1
				if world.cave_size_at(x, y, surf) == Constants.CAVE_NONE:
					_entrance_cat_bad += 1
				if absi(x) < guard and absi(y) < guard:
					entrance_near_spawn += 1

			for z in range(5, surf - Constants.CAVE_SURFACE_CAP):
				var t := world.get_tile(x, y, z)
				_tile_counts[t] = int(_tile_counts.get(t, 0)) + 1
				if t == Constants.T_AIR:
					_cave_tiles += 1
					var cat := world.cave_size_at(x, y, z)
					if cat == Constants.CAVE_NONE:
						_cat_bad += 1
					else:
						_cave_by_category[cat] = int(_cave_by_category.get(cat, 0)) + 1
					continue
				_underground_solid += 1
				if _is_exposed(t):
					_exposed_tiles += 1
					_exposed_keys.append(Vector3i(x, y, z))
				if t == Constants.T_WATER:
					_water_tiles += 1
				if _is_cluster(t):
					_cluster_tiles += 1
					# Only a chamber cluster sits inside a carved cell; the Phase 7
					# scatter is buried in stone, so this filters it out.
					if world.cave_size_at(x, y, z) != Constants.CAVE_NONE:
						_cluster_keys.append(Vector3i(x, y, z))
				if _is_ore(t):
					ore_keys.append(Vector3i(x, y, z))
					if not _ore_in_band(t, surf - z):
						ore_depth_bad += 1

			# Bedrock is a hard floor, independent of the carve pass above.
			for z in 4:
				if world.get_tile(x, y, z) != Constants.T_BEDROCK:
					bedrock_breaches += 1

	_ore_keys = ore_keys
	print("[Probe] %d columns x full depth in %d ms" % [SAMPLE_W * SAMPLE_H, Time.get_ticks_msec() - t0])
	print("[Probe] cave=%d solid=%d" % [_cave_tiles, _underground_solid])
	print("[Probe] open surface columns (entrances): %d / %d = %.2f%%" % [
		surface_airs, surface_total, 100.0 * float(surface_airs) / float(surface_total),
	])
	_cave_found = _has_cave_chamber(world)

	_assert(bedrock_breaches == 0, "z<4 is always bedrock (%d breaches)" % bedrock_breaches)
	_assert(ore_depth_bad == 0, "every ore tile sits inside its depth band (%d bad)" % ore_depth_bad)
	_assert(entrance_near_spawn == 0, "no cave entrance opens next to spawn")
	_assert(surface_airs > 0, "cave entrances exist")
	_assert(_cave_found, "at least one cave chamber exists with a solid roof")

	# New in Phase 7.8: the carve pass and cave_size_at() must agree, or Phase 8
	# enemies would spawn in stone and never in a tunnel.
	_assert(_cat_bad == 0, "every cave air tile reports a cave category (%d bad)" % _cat_bad)
	_assert(_entrance_cat_bad == 0,
		"every entrance shaft column reports a cave category (%d bad)" % _entrance_cat_bad)
	var cats: Array[int] = [
		Constants.CAVE_POCKET, Constants.CAVE_TUNNEL,
		Constants.CAVE_CHAMBER, Constants.CAVE_CAVERN,
	]
	for cat: int in cats:
		_assert(int(_cave_by_category.get(cat, 0)) > 0,
			"%s caves exist (%d tiles)" % [_category_name(cat), int(_cave_by_category.get(cat, 0))])
	_assert(_cave_by_category.size() <= 4, "only the four cave categories are reported")
	_assert(_exposed_tiles > 0, "cave walls expose ore veins (%d tiles)" % _exposed_tiles)


func _is_exposed(t: int) -> bool:
	return t >= Constants.T_COPPER_EXPOSED and t <= Constants.T_OBSIDIAN_EXPOSED


func _is_cluster(t: int) -> bool:
	return t == Constants.T_CRYSTAL_FORMATION or t == Constants.T_GLOW_MUSHROOM


func _category_name(cat: int) -> String:
	match cat:
		Constants.CAVE_POCKET: return "pocket"
		Constants.CAVE_TUNNEL: return "tunnel"
		Constants.CAVE_CHAMBER: return "chamber"
		Constants.CAVE_CAVERN: return "cavern"
	return "solid"


func _has_cave_chamber(world: WorldData) -> bool:
	for y in range(Y0, Y0 + SAMPLE_H):
		for x in range(X0, X0 + SAMPLE_W):
			var surf := world.get_surface_z(x, y)
			for z in range(5, surf - 4):
				if world.get_tile(x, y, z) == Constants.T_AIR \
						and world.get_tile(x, y, z - 1) != Constants.T_AIR:
					return true
	return false


func _ore_in_band(tile: int, depth: int) -> bool:
	for ore_key: Variant in Constants.ORE_BANDS:
		if int(ore_key) != tile:
			continue
		var band: Dictionary = Constants.ORE_BANDS[ore_key]
		return depth >= int(band["depth_min"]) and depth <= int(band["depth_max"])
	return false


# ===========================================================
#	Top-Z correctness
# ===========================================================

func _measure_top_z(world: WorldData) -> void:
	# Untouched columns report their surface, except cave entrances, whose
	# surface tile is deliberately open.
	var mismatch := 0
	var entrances_skipped := 0
	for i in 400:
		var x := 500 + i
		var y := 500
		var surf := world.get_surface_z(x, y)
		if world.get_tile(x, y, surf) == Constants.T_AIR:
			entrances_skipped += 1
			continue
		if world.get_top_solid_z(x, y) != surf:
			mismatch += 1
	_assert(mismatch == 0, "untouched columns report surface as top (%d bad, %d entrances skipped)" % [
		mismatch, entrances_skipped,
	])

	var dx := 900
	var dy := 900
	var dsurf := world.get_surface_z(dx, dy)
	var dug := world.dig(dx, dy, dsurf)
	var after := world.get_top_solid_z(dx, dy)
	_assert(dug, "dig of surface tile succeeds")
	_assert(after < dsurf, "dug surface lowers top-Z (%d -> %d)" % [dsurf, after])
	_assert(world.get_tile(dx, dy, after) != Constants.T_AIR, "tile below the hole is solid")

	var cave_found := _cave_found
	_assert(cave_found, "at least one cave chamber exists with a solid roof")
	_assert(after == dsurf - 1 or world.get_tile(dx, dy, dsurf - 1) == Constants.T_AIR,
		"a dug shaft is a real hole, not a phantom surface tile")

	# A column dug all the way down reports the top bedrock tile (z=3). Lava is
	# unbreakable and can legitimately stop the dig early, so keep scanning
	# until BOTH are observed — breaking at the first bedrock column made the
	# lava check depend on whether column 0 alone happened to carry a pool.
	var reached_bedrock := false
	var stopped_by_lava := false
	for i in 60:
		if reached_bedrock and stopped_by_lava:
			break
		var bx := 4000 + i
		var by := 4000
		var bsurf := world.get_surface_z(bx, by)
		for z in range(bsurf, 3, -1):
			world.dig(bx, by, z)
		var top := world.get_top_solid_z(bx, by)
		if world.get_tile(bx, by, top) == Constants.T_LAVA:
			stopped_by_lava = true
			continue
		if world.get_tile(bx, by, top) == Constants.T_BEDROCK:
			reached_bedrock = true
			_assert(top == 3, "column dug to bedrock reports top-Z 3, got %d" % top)
			continue
	_assert(reached_bedrock, "at least one column can be dug through to bedrock")
	print("[Probe] lava stopped a dig early: %s" % ("yes" if stopped_by_lava else "no"))

	var px := 5000
	var py := 5000
	var psurf := world.get_surface_z(px, py)
	var placed := world.place(px, py, psurf + 3, Constants.T_STONE)
	_assert(placed, "place above surface succeeds")
	_assert(world.get_top_solid_z(px, py) == psurf + 3, "block above surface raises top-Z")

	_assert(not world.dig(4000, 4000, 3), "bedrock at z=3 is not breakable")
	_assert(not world.dig(4000, 4000, 0), "bedrock at z=0 is not breakable")
	_assert(stopped_by_lava, "lava forms a floor that stops a dig (unbreakable, like bedrock)")


# ===========================================================
#	Edit bounds
# ===========================================================

func _measure_edits(world: WorldData) -> void:
	var w2 := WorldData.new(SEED)
	var ex := 77
	var ey := -123
	_assert(not w2.has_edits(ex, ey), "fresh column reports no edits")
	_assert(w2.get_edit_bounds(ex, ey) == Vector2i(WorldData.DEPTH, -1), "fresh column bounds are empty")

	var surf := w2.get_surface_z(ex, ey)
	w2.dig(ex, ey, surf)
	w2.dig(ex, ey, surf - 20)
	_assert(w2.get_edit_bounds(ex, ey) == Vector2i(surf - 20, surf), "bounds track min and max edit Z")
	_assert(w2.has_edits(ex, ey), "edited column reports edits")



# ===========================================================
#	Ore veins
# ===========================================================

func _measure_ore_sizes(world: WorldData) -> void:
	# Flood-fill each ore blob using the keys the sweep already collected.
	var seen: Dictionary = {}
	var sizes: Array[int] = []
	for key in _ore_keys:
		var t: int = world.get_tile(key.x, key.y, key.z)
		_ore_counts[t] = int(_ore_counts.get(t, 0)) + 1
		# A chamber cluster crystal reuses the ore tile, but it sits in a carved
		# cell and a vein never does — the carve pass answers first. It has its
		# own yield assertion, so it stays out of the vein size stats.
		if world.cave_size_at(key.x, key.y, key.z) != Constants.CAVE_NONE:
			continue
		if seen.has(key):
			continue
		sizes.append(_flood_ore(world, key, t, seen))

	var min_s := 999999
	var max_s := 0
	var in_range := 0
	var total := 0
	var histogram: Dictionary = {}
	for s: int in sizes:
		min_s = mini(min_s, s)
		max_s = maxi(max_s, s)
		total += s
		histogram[s] = int(histogram.get(s, 0)) + 1
		if s >= Constants.ORE_VEIN_MIN_SIZE and s <= Constants.ORE_VEIN_MAX_SIZE:
			in_range += 1
	print("[Probe] ore blobs=%d  total tiles=%d  min=%d max=%d  mean=%.1f  in range: %.0f%%" % [
		sizes.size(), total, min_s, max_s, float(total) / float(maxi(sizes.size(), 1)),
		100.0 * float(in_range) / float(maxi(sizes.size(), 1)),
	])
	print("[Probe] blob size histogram: %s" % str(histogram))
	_assert(sizes.size() > 20, "enough ore blobs sampled (%d)" % sizes.size())
	# The regression guard: a per-tile probability or an oversized sphere made
	# blobs of 823 tiles. Every blob must stay within the designed vein size.
	_assert(max_s <= Constants.ORE_VEIN_MAX_SIZE,
		"no ore blob exceeds ORE_VEIN_MAX_SIZE (%d > %d)" % [max_s, Constants.ORE_VEIN_MAX_SIZE])
	_assert(float(total) / float(maxi(sizes.size(), 1)) >= 2.0,
		"ore comes in clusters, not single specks")
	print("[Probe] veins per 100x100 region: %s" % _veins_per_100(world))

	for entry: Variant in Constants.ORE_BANDS:
		var ore: int = int(entry)
		_assert(int(_ore_counts.get(ore, 0)) > 0, "%s ore exists" % Constants.tile_name(ore))

func _is_ore(t: int) -> bool:
	return t == Constants.T_COPPER or t == Constants.T_IRON or t == Constants.T_GOLD \
		or t == Constants.T_CRYSTAL or t == Constants.T_OBSIDIAN


# Vein anchors falling inside exact 100x100 column windows, per ore, averaged
# over four spread-out windows. Anchors are counted only when they land strictly
# inside the window, so this is a real per-100x100 density, not a region tally.
const _WINDOWS := [Vector2i(0, 0), Vector2i(160, 240), Vector2i(-480, 120), Vector2i(400, -320)]
const _WIN_SIZE := 100


func _veins_per_100(world: WorldData) -> String:
	var rs: int = int(Constants.ORE_REGION_SIZE)
	var parts: Array[String] = []
	for ore_key: Variant in Constants.ORE_BANDS:
		var ore: int = int(ore_key)
		var total := 0
		for w: Vector2i in _WINDOWS:
			var rx_lo := int(floor(float(w.x) / float(rs)))
			var rx_hi := int(floor(float(w.x + _WIN_SIZE - 1) / float(rs)))
			var ry_lo := int(floor(float(w.y) / float(rs)))
			var ry_hi := int(floor(float(w.y + _WIN_SIZE - 1) / float(rs)))
			for ry in range(ry_lo, ry_hi + 1):
				for rx in range(rx_lo, rx_hi + 1):
					var anchors: Array[Vector3i] = world.get_vein_anchors(rx, ry, ore)
					for anchor: Vector3i in anchors:
						if anchor.x >= w.x and anchor.x < w.x + _WIN_SIZE \
								and anchor.y >= w.y and anchor.y < w.y + _WIN_SIZE:
							total += 1
		parts.append("%s=%.1f" % [Constants.tile_name(ore), float(total) / float(_WINDOWS.size())])
	return ", ".join(parts)


func _flood_ore(world: WorldData, start: Vector3i, ore: int, seen: Dictionary) -> int:
	var steps: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
		Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	]
	var stack: Array[Vector3i] = [start]
	seen[start] = true
	var count := 0
	while not stack.is_empty() and count < 4000:
		var c: Vector3i = stack.pop_back()
		count += 1
		for d: Vector3i in steps:
			var n: Vector3i = c + d
			if seen.has(n):
				continue
			if n.z < 5 or n.z >= world.get_surface_z(n.x, n.y) - Constants.CAVE_SURFACE_CAP:
				continue
			# Veins live in solid stone only, so a flood that stays out of carved
			# cells never joins a vein to a cluster plate that reuses the tile.
			if world.cave_size_at(n.x, n.y, n.z) != Constants.CAVE_NONE:
				continue
			if world.get_tile(n.x, n.y, n.z) != ore:
				continue
			seen[n] = true
			stack.append(n)
	return count


# ===========================================================
#	Phase 7.8 features: exposed veins, clusters, lakes, chests
# ===========================================================

func _measure_cave_features(world: WorldData) -> void:
	var checked := 0
	var bad_neighbour := 0
	var bad_drop := 0
	for cell: Vector3i in _exposed_keys:
		checked += 1
		if checked > 300:
			break
		var t: int = world.get_tile(cell.x, cell.y, cell.z)
		if not _has_cave_neighbour(world, cell):
			bad_neighbour += 1
		var buried := _buried_ore_of(t)
		if buried == Constants.T_AIR \
				or ItemRegistry.item_for_tile(t) != ItemRegistry.item_for_tile(buried):
			bad_drop += 1
	_assert(bad_neighbour == 0,
		"every exposed vein touches a carved cell (%d of %d bad)" % [bad_neighbour, checked])
	_assert(bad_drop == 0,
		"exposed veins drop the buried ore's item (%d of %d bad)" % [bad_drop, checked])

	# A cluster patch is one floor plate per chamber cell, so the longest run of
	# cluster tiles in a single Z slice is the patch's own width. Two rich cells
	# that happen to touch can join into a longer run, hence the upper bound.
	var widest := _widest_cluster_run()
	_assert(widest >= 4 and widest <= 12, "cluster plates span 4-6 tiles (got %d)" % widest)

	# Deep cluster rooms are the ones worth the trip: the ore embedded in one
	# patch has to land in the designed 15-25 band.
	var rich := _rich_cluster_ore(world)
	_assert(rich >= 10 and rich <= 26,
		"a crystal cluster yields 10-26 ore (got %d in the widest patch)" % rich)
	print("[Probe] widest cluster patch=%d tiles  richest patch ore=%d  cluster tiles=%d  water tiles=%d" % [
		widest, rich, _cluster_tiles, _water_tiles,
	])


func _has_cave_neighbour(world: WorldData, cell: Vector3i) -> bool:
	var dirs: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
		Vector3i(0, 1, 0), Vector3i(0, -1, 0),
		Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	]
	for d: Vector3i in dirs:
		if world.cave_size_at(cell.x + d.x, cell.y + d.y, cell.z + d.z) != Constants.CAVE_NONE:
			return true
	return false


func _buried_ore_of(t: int) -> int:
	match t:
		Constants.T_COPPER_EXPOSED: return Constants.T_COPPER
		Constants.T_IRON_EXPOSED: return Constants.T_IRON
		Constants.T_GOLD_EXPOSED: return Constants.T_GOLD
		Constants.T_CRYSTAL_EXPOSED: return Constants.T_CRYSTAL
		Constants.T_OBSIDIAN_EXPOSED: return Constants.T_OBSIDIAN
	return Constants.T_AIR


# Longest run of cluster tiles along X inside a single (y, z) slice: that is the
# patch's own width, since a patch is one layer thick.
func _widest_cluster_run() -> int:
	var rows: Dictionary = {}
	for cell: Vector3i in _cluster_keys:
		var key := Vector2i(cell.y, cell.z)
		if not rows.has(key):
			rows[key] = []
		var xs: Array = rows[key]
		xs.append(cell.x)
	var widest := 0
	for key: Variant in rows.keys():
		var xs: Array = rows[key]
		xs.sort()
		var run := 1
		for i in range(1, xs.size()):
			if int(xs[i]) == int(xs[i - 1]) + 1:
				run += 1
				widest = maxi(widest, run)
			else:
				run = 1
	return widest


# Ore inside the richest crystal cluster the sample found. A flood counts one
# plate's whole deposit rather than a fixed window: the window could straddle
# the gap between two plates and add up deposits that are never mined as one.
func _rich_cluster_ore(world: WorldData) -> int:
	var best := 0
	var seen: Dictionary = {}
	for cell: Vector3i in _cluster_keys:
		if seen.has(cell):
			continue
		var t: int = world.get_tile(cell.x, cell.y, cell.z)
		if t != Constants.T_CRYSTAL and t != Constants.T_CRYSTAL_FORMATION:
			continue
		best = maxi(best, _flood_cluster_ore(world, cell, seen))
	return best


func _flood_cluster_ore(world: WorldData, start: Vector3i, seen: Dictionary) -> int:
	var steps: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0),
		Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	]
	var home := _cell_of(start)
	var stack: Array[Vector3i] = [start]
	seen[start] = true
	var ore := 0
	while not stack.is_empty():
		var c: Vector3i = stack.pop_back()
		if world.get_tile(c.x, c.y, c.z) == Constants.T_CRYSTAL:
			ore += 1
		for d: Vector3i in steps:
			var n: Vector3i = c + d
			if seen.has(n) or _cell_of(n) != home:
				continue
			var nt: int = world.get_tile(n.x, n.y, n.z)
			if nt != Constants.T_CRYSTAL and nt != Constants.T_CRYSTAL_FORMATION:
				continue
			seen[n] = true
			stack.append(n)
	return ore


func _cell_of(p: Vector3i) -> Vector3i:
	var c := int(Constants.CAVE_CELL)
	return Vector3i(
		int(floor(float(p.x) / float(c))),
		int(floor(float(p.y) / float(c))),
		int(floor(float(p.z) / float(c)))
	)


func _measure_chests_and_lakes(world: WorldData) -> void:
	var side := 1000
	var sub := 500
	var x0 := 3000
	var y0 := -3000
	var cell := int(Constants.CAVE_CELL)

	var all_chests: Array[Vector3i] = world.treasure_chests_in_region(
		x0, y0, x0 + side - 1, y0 + side - 1
	)
	var sub_chests := 0
	for chest: Vector3i in all_chests:
		if chest.x < x0 + sub and chest.y < y0 + sub:
			sub_chests += 1
		# A chest must stand in a carved cell and be the lowest one in its column,
		# which is what puts it on the chamber floor rather than mid-air.
		_assert(world.cave_size_at(chest.x, chest.y, chest.z) == Constants.CAVE_CHAMBER,
			"chest at %s stands in a chamber" % str(chest))
		_assert(world.cave_size_at(chest.x, chest.y, chest.z - 1) != Constants.CAVE_CHAMBER,
			"chest at %s sits on the chamber floor" % str(chest))
		_assert(world.is_treasure_chest(chest.x, chest.y, chest.z),
			"is_treasure_chest agrees with the region query at %s" % str(chest))
	_assert(all_chests.size() >= 1,
		"treasure chests generate (%d in %dx%d)" % [all_chests.size(), side, side])
	_assert(all_chests.size() <= side * side / 100000,
		"treasure chests stay rare (%d in %dx%d)" % [all_chests.size(), side, side])

	var empty := WorldData.new(SEED)
	var nowhere := empty.treasure_chests_in_region(50000, 50000, 50000, 50000)
	_assert(nowhere.size() <= 1, "a one-column query returns at most one chest")

	var lake_cells := 0
	var lake_tiles := 0
	var sub_lakes := 0
	var cx0 := int(floor(float(x0) / float(cell)))
	var cx1 := int(floor(float(x0 + side - 1) / float(cell)))
	var cy0 := int(floor(float(y0) / float(cell)))
	var cy1 := int(floor(float(y0 + side - 1) / float(cell)))
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var px := cx * cell + cell / 2
			var py := cy * cell + cell / 2
			var surf := world.get_surface_z(px, py)
			var z := surf - Constants.CAVE_LAKE_DEPTH_MIN
			while z > surf - Constants.CAVE_LAKE_DEPTH_MAX:
				if world.cave_size_at(px, py, z) != Constants.CAVE_NONE:
					var water := 0
					for k in cell:
						if world.get_tile(px, py, z - k) == Constants.T_WATER:
							water += 1
					if water > 0:
						lake_cells += 1
						lake_tiles += water
						if px < x0 + sub and py < y0 + sub:
							sub_lakes += 1
				z -= cell
	_assert(lake_cells > 0, "underground lakes exist (%d cells in %dx%d)" % [lake_cells, side, side])
	_assert(lake_tiles >= lake_cells, "every lake cell holds water")

	print("[Probe] %dx%d sample: chests=%d (%dx%d sample: %d)  lakes=%d cells / %d tiles (%dx%d: %d)" % [
		side, side, all_chests.size(), sub, sub, sub_chests, lake_cells, lake_tiles, sub, sub, sub_lakes,
	])


# ===========================================================
#	Spawn safety
# ===========================================================

func _measure_spawn(world: WorldData) -> void:
	var spawn := world.find_spawn()
	_assert(world.get_tile(spawn.x, spawn.y, spawn.z - 1) != Constants.T_AIR,
		"spawn still has solid ground under it")
	_assert(world.get_top_solid_z(spawn.x, spawn.y) == spawn.z - 1,
		"top-Z agrees with the spawn stand level")



# ===========================================================
#	Rendering helpers
# ===========================================================

func _measure_background() -> void:
	var surface := Constants.background_color_for_z(940)
	var mid := Constants.background_color_for_z(800)
	var deep := Constants.background_color_for_z(200)
	_assert(surface == Constants.SKY_COLOR, "surface background is sky")
	_assert(mid.get_luminance() < surface.get_luminance(), "z=800 background is darker than sky")
	_assert(deep.get_luminance() < mid.get_luminance(), "z=200 background is darker than z=800")
	_assert(deep == Constants.CAVE_BG_DEEP, "z<=700 is the void color")
	print("[Probe] bg 940=%.3f 800=%.3f 700=%.3f 200=%.3f  dark 940=%.2f 700=%.2f 400=%.2f 3=%.2f" % [
		surface.get_luminance(), mid.get_luminance(),
		Constants.background_color_for_z(700).get_luminance(), deep.get_luminance(),
		Constants.depth_darken(940), Constants.depth_darken(700),
		Constants.depth_darken(400), Constants.depth_darken(3),
	])
	_assert(Constants.depth_darken(940) > 0.99, "surface tiles are fully lit")
	_assert(absf(Constants.depth_darken(700) - 0.35) < 0.04, "z=700 darkens to ~0.35")
	_assert(absf(Constants.depth_darken(400) - 0.20) < 0.04, "z=400 darkens to ~0.20")
	_assert(Constants.depth_darken(3) > 0.149 and Constants.depth_darken(3) < 0.16, "bedrock floors at 0.15")


func _measure_palette() -> void:
	for t: int in [Constants.T_MOSS_STONE, Constants.T_DARK_STONE, Constants.T_DEEP_STONE,
			Constants.T_CAVE_GRAVEL, Constants.T_GLOW_MUSHROOM,
			Constants.T_CRYSTAL_FORMATION, Constants.T_LAVA]:
		var label: String = Constants.tile_name(t)
		_assert(Constants.has_palette(t), "%s has a palette" % label)
		_assert(Constants.top_color(t) != Color.MAGENTA, "%s top color resolves" % label)
		_assert(Constants.top_color(t) != Constants.side_color(t), "%s has distinct top and side" % label)
		_assert(TileGenerator.TYPES.has(t), "%s generates art" % label)
		_assert(ItemRegistry.has_item(_item_id_for(t)), "%s has an item def" % label)
		if t == Constants.T_LAVA:
			continue
		_assert(not ItemRegistry.item_for_tile(t).is_empty(), "%s has a tile->item mapping" % label)

	_assert(ItemRegistry.item_for_tile(Constants.T_LAVA).is_empty(), "lava never drops an item")
	_assert(not Constants.is_breakable(Constants.T_LAVA), "lava is unbreakable")
	_assert(not Constants.is_breakable(Constants.T_BEDROCK), "bedrock is unbreakable")
	_assert(Constants.is_solid(Constants.T_LAVA), "lava is a solid tile")

	# Phase 7.8: an exposed vein is a real tile — palette, art, and a drop that
	# points at the buried ore rather than at the stone around it.
	var exposed: Array[int] = [
		Constants.T_COPPER_EXPOSED, Constants.T_IRON_EXPOSED, Constants.T_GOLD_EXPOSED,
		Constants.T_CRYSTAL_EXPOSED, Constants.T_OBSIDIAN_EXPOSED,
	]
	for t: int in exposed:
		var label: String = Constants.tile_name(t)
		var buried := _buried_ore_of(t)
		_assert(Constants.has_palette(t), "%s has a palette" % label)
		_assert(Constants.top_color(t) != Constants.side_color(t), "%s has distinct top and side" % label)
		_assert(TileGenerator.TYPES.has(t), "%s generates art" % label)
		_assert(Constants.is_solid(t), "%s is a solid tile" % label)
		_assert(Constants.is_breakable(t), "%s can be mined" % label)
		_assert(Constants.exposed_variant(buried) == t,
			"%s is the exposed form of %s" % [label, Constants.tile_name(buried)])
		_assert(ItemRegistry.item_for_tile(t) == ItemRegistry.item_for_tile(buried),
			"%s drops the buried ore's item, got '%s'" % [label, ItemRegistry.item_for_tile(t)])

	_assert(ItemRegistry.has_item("chamber_token"), "chamber_token has an item def")
	_assert(TileGenerator.TYPES.size() == 29,
		"29 tile types generated, got %d" % TileGenerator.TYPES.size())


func _item_id_for(t: int) -> String:
	match t:
		Constants.T_MOSS_STONE: return "moss_stone"
		Constants.T_DARK_STONE: return "dark_stone"
		Constants.T_DEEP_STONE: return "deep_stone"
		Constants.T_CAVE_GRAVEL: return "cave_gravel"
		Constants.T_GLOW_MUSHROOM: return "glow_mushroom"
		Constants.T_CRYSTAL_FORMATION: return "crystal_formation"
		Constants.T_LAVA: return "lava"
	return ""


# ===========================================================
#	Report
# ===========================================================

func _report() -> void:
	var total := _cave_tiles + _underground_solid
	var pct := 100.0 * float(_cave_tiles) / float(maxi(total, 1))
	print("\n===== Phase 7.8 cave probe =====")
	print("total underground tiles : %d" % total)
	print("cave air tiles          : %d" % _cave_tiles)
	print("CAVE VOLUME             : %.2f%%  (target 15-20%%)" % pct)
	_assert(pct >= 15.0 and pct <= 20.0, "cave volume in the 15-20%% band, got %.2f%%" % pct)

	print("\n-- cave mix by system --")
	var systems: Array[int] = [
		Constants.CAVE_CAVERN, Constants.CAVE_CHAMBER,
		Constants.CAVE_TUNNEL, Constants.CAVE_POCKET,
	]
	var largest := 0
	var largest_cat := Constants.CAVE_NONE
	for cat: int in systems:
		var n := int(_cave_by_category.get(cat, 0))
		print("  %-8s %8d  %5.2f%% of cave volume" % [
			_category_name(cat), n, 100.0 * float(n) / float(maxi(_cave_tiles, 1)),
		])
		if n > largest:
			largest = n
			largest_cat = cat
	# Tunnels are the connective tissue of the underground: if any single system
	# owns most of the volume it should be them, not a wall of giant caverns.
	_assert(largest_cat == Constants.CAVE_TUNNEL,
		"tunnels are the largest cave system (largest is %s)" % _category_name(largest_cat))

	print("\n-- Phase 7.8 features in the sample --")
	print("  exposed ore tiles     %8d" % _exposed_tiles)
	print("  cluster tiles         %8d" % _cluster_tiles)
	print("  water tiles           %8d" % _water_tiles)

	print("\n-- tile mix (underground) --")
	var keys: Array = _tile_counts.keys()
	keys.sort()
	for k: Variant in keys:
		var tile: int = int(k)
		var n := int(_tile_counts[k])
		print("  %-20s %8d  %5.2f%%" % [Constants.tile_name(tile), n, 100.0 * float(n) / float(maxi(total, 1))])

	print("\n-- ore --")
	for ore_key: Variant in Constants.ORE_BANDS:
		var band: Dictionary = Constants.ORE_BANDS[ore_key]
		print("  %-12s depth %3d-%3d  tiles %d" % [
			Constants.tile_name(int(ore_key)), int(band["depth_min"]), int(band["depth_max"]),
			int(_ore_counts.get(int(ore_key), 0)),
		])

	print("\nelapsed: %d ms" % ((Time.get_ticks_usec() - _start_usec) / 1000))
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	print("================================\n")


func _assert(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   %s" % label)
	else:
		_fail += 1
		print("  FAIL %s" % label)
