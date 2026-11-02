extends SceneTree

# Permanent regression suite for the world API: bedrock, top-Z, dig/place, edit
# bounds, spawn, depth lighting, and every tile type's palette/art/item.
# Run headless: godot --headless -s res://tests/cave_probe.gd
# Exits non-zero if any assertion fails.
#
# Task 14a rewrite: the world is now a generated 2D slice (WorldGenerator), so
# the old 64 x 64 x/y volume became an x strip at y = 0 on a "test"-size world.
# Generation STATISTICS (cave volume, ore bands, vein sizes, lakes, chests,
# crystal plates) moved to tests/worldgen_probe.gd, where each check switches
# on when the pass that makes it exists (tasks 14b-14h).

const SEED := 20260227
const SIZE := "test"
const SWEEP_X0 := -256
const SWEEP_X1 := 256

var _pass := 0
var _fail := 0
var _start_usec := 0
var _tile_counts: Dictionary = {}


func _initialize() -> void:
	_start_usec = Time.get_ticks_usec()
	var world := WorldData.new(SEED, SIZE)
	print("[Probe] %s world %d x %d generated in %d ms" % [SIZE, world.width, world.depth, world.grid.gen_ms])
	_sweep(world)
	_measure_walls(world)
	_measure_top_z(world)
	_measure_spawn(world)
	_measure_edits(world)
	_measure_background()
	_measure_palette()
	_report()
	quit(0 if _fail == 0 else 1)


# ===========================================================
#	Strip sweep: every tile is a known type, bedrock floor
# ===========================================================

func _sweep(world: WorldData) -> void:
	var t0 := Time.get_ticks_msec()
	var bedrock_breaches := 0
	var unknown := 0
	var cave_air := 0
	var no_category := 0
	for x in range(SWEEP_X0, SWEEP_X1):
		var surf := world.get_surface_z(x, 0)
		for z in world.depth:
			var t := world.get_tile(x, 0, z)
			_tile_counts[t] = int(_tile_counts.get(t, 0)) + 1
			if t != Constants.T_AIR and not Constants.has_palette(t):
				unknown += 1
			if t == Constants.T_AIR and z < surf:
				cave_air += 1
				if world.cave_size_at(x, 0, z) == Constants.CAVE_NONE:
					no_category += 1
		# Bedrock is a hard floor, independent of every pass above it.
		for z in 4:
			if world.get_tile(x, 0, z) != Constants.T_BEDROCK:
				bedrock_breaches += 1
	print("[Probe] %d columns x full depth in %d ms" % [SWEEP_X1 - SWEEP_X0, Time.get_ticks_msec() - t0])
	_assert(bedrock_breaches == 0, "z<4 is always bedrock (%d breaches)" % bedrock_breaches)
	_assert(unknown == 0, "every generated tile is a known type with a palette (%d unknown)" % unknown)
	# Enemies pick spawns by cave system, so open air underground must always
	# say which system carved it (task 14e).
	_assert(cave_air > 0 and no_category == 0,
		"every cave air tile reports a cave category (%d of %d without)" % [no_category, cave_air])
	# The y axis is accepted for compatibility but the world is one slice.
	_assert(world.get_tile(10, 0, 3500) == world.get_tile(10, 77, 3500),
		"every y reads the same generated slice")


# ===========================================================
#	World walls
# ===========================================================

func _measure_walls(world: WorldData) -> void:
	var left := world.min_x - 1
	var right := world.max_x + 1
	_assert(world.get_tile(left, 0, 3700) == Constants.T_BEDROCK and world.get_tile(right, 0, 100) == Constants.T_BEDROCK,
		"beyond both world edges is bedrock (x %d and %d)" % [left, right])
	_assert(not world.dig(right, 0, 3600), "the world wall cannot be dug")
	_assert(world.get_tile(world.max_x, 0, 3) == Constants.T_BEDROCK and world.get_tile(world.max_x, 0, 3000) != Constants.T_BEDROCK,
		"the last column inside the world is normal ground")


# ===========================================================
#	Top-Z correctness
# ===========================================================

func _measure_top_z(world: WorldData) -> void:
	# Untouched columns report their surface (no caves open the surface yet;
	# from task 14e entrance columns are skipped; from FIX 01 well-post columns
	# are skipped — top_solid correctly sees the 3-tall ruin stub above ground).
	var mismatch := 0
	var entrances_skipped := 0
	for i in 400:
		var x := 300 + i
		var surf := world.get_surface_z(x, 0)
		if world.get_tile(x, 0, surf) == Constants.T_AIR:
			entrances_skipped += 1
			continue
		# Task 14c: a coast or mire column under still water reports the water
		# as its top tile, like a well post above ground.
		if world.get_tile(x, 0, surf + 1) == Constants.T_WATER:
			entrances_skipped += 1
			continue
		var top: int = world.get_top_solid_z(x, 0)
		if top != surf and world.get_tile(x, 0, top) == Constants.T_WELL_STONE:
			entrances_skipped += 1
			continue
		# Structures pack: a ruin standing on the ground is the column's top.
		if top != surf and (world.grid.get_meta_bits(x, top) & WorldGrid.META_STRUCTURE) != 0:
			entrances_skipped += 1
			continue
		if top != surf:
			mismatch += 1
	_assert(mismatch == 0, "untouched columns report surface as top (%d bad, %d entrances skipped)" % [
		mismatch, entrances_skipped,
	])

	var dx := 900
	var dsurf := world.get_surface_z(dx, 0)
	var dug := world.dig(dx, 0, dsurf)
	var after := world.get_top_solid_z(dx, 0)
	_assert(dug, "dig of surface tile succeeds")
	_assert(after < dsurf, "dug surface lowers top-Z (%d -> %d)" % [dsurf, after])
	_assert(world.get_tile(dx, 0, after) != Constants.T_AIR, "tile below the hole is solid")
	_assert(after == dsurf - 1 or world.get_tile(dx, 0, dsurf - 1) == Constants.T_AIR,
		"a dug shaft is a real hole, not a phantom surface tile")

	# A column dug all the way down reports the top bedrock tile (z=3). Lava is
	# unbreakable and can stop a dig early; it exists from task 14f.
	var reached_bedrock := false
	var stopped_by_lava := false
	for i in 8:
		var bx := -150 + i
		var bsurf := world.get_surface_z(bx, 0)
		for z in range(bsurf, 3, -1):
			world.dig(bx, 0, z)
		var top := world.get_top_solid_z(bx, 0)
		if world.get_tile(bx, 0, top) == Constants.T_LAVA:
			stopped_by_lava = true
			continue
		if world.get_tile(bx, 0, top) == Constants.T_BEDROCK:
			reached_bedrock = true
			_assert(top == 3, "column dug to bedrock reports top-Z 3, got %d" % top)
			break
	_assert(reached_bedrock, "at least one column can be dug through to bedrock")
	print("[Probe] lava stopped a dig early: %s (lava arrives with task 14f)" % ("yes" if stopped_by_lava else "no"))

	var px := 150
	var psurf := world.get_surface_z(px, 0)
	var placed := world.place(px, 0, psurf + 3, Constants.T_STONE)
	_assert(placed, "place above surface succeeds")
	_assert(world.get_top_solid_z(px, 0) == psurf + 3, "block above surface raises top-Z")

	_assert(not world.dig(-1000, 0, 3), "bedrock at z=3 is not breakable")
	_assert(not world.dig(-1000, 0, 0), "bedrock at z=0 is not breakable")


# ===========================================================
#	Edit bounds
# ===========================================================

func _measure_edits(world: WorldData) -> void:
	# A second WorldData over the same grid: fresh edits, no second generation.
	var w2 := WorldData.new(SEED, SIZE, world.grid)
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
#	Spawn safety
# ===========================================================

func _measure_spawn(world: WorldData) -> void:
	var spawn := world.find_spawn()
	_assert(world.get_tile(spawn.x, spawn.y, spawn.z - 1) != Constants.T_AIR,
		"spawn still has solid ground under it")
	_assert(world.get_top_solid_z(spawn.x, spawn.y) == spawn.z - 1,
		"top-Z agrees with the spawn stand level")


# ===========================================================
#	Rendering helpers (rescaled to the 4,000-tall world)
# ===========================================================

func _measure_background() -> void:
	var surface := Constants.background_color_for_z(Constants.MAX_SURFACE_Z)
	var mid_z := Constants.BG_FADE_TOP_Z - 100
	var mid := Constants.background_color_for_z(mid_z)
	var deep := Constants.background_color_for_z(3000)
	_assert(surface == Constants.SKY_COLOR, "surface background is sky")
	_assert(mid.get_luminance() < surface.get_luminance(), "z=%d background is darker than sky" % mid_z)
	_assert(deep.get_luminance() < mid.get_luminance(), "z=3000 background is darker than z=%d" % mid_z)
	_assert(deep == Constants.CAVE_BG_DEEP, "z<=%d is the void color" % Constants.BG_FADE_BOTTOM_Z)
	var full := Constants.LIGHT_FULL_Z
	print("[Probe] dark %d=%.2f  -600=%.2f  -1500=%.2f  3=%.2f" % [
		full, Constants.depth_darken(full), Constants.depth_darken(full - 600),
		Constants.depth_darken(full - 1500), Constants.depth_darken(3),
	])
	_assert(Constants.depth_darken(full) > 0.99, "surface tiles are fully lit")
	_assert(absf(Constants.depth_darken(full - 600) - 0.41) < 0.04, "600 below the surface darkens to ~0.41")
	_assert(absf(Constants.depth_darken(full - 1500) - 0.27) < 0.04, "1,500 below the surface darkens to ~0.27")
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

	# Task 14a: the 38 world layer blocks (ids 32-69).
	var unbreakable: Array[int] = [Constants.T_HONEY, Constants.T_WELL_STONE]
	var no_palette := 0
	var no_art := 0
	var no_name := 0
	var no_drop: Array[String] = []
	for t: int in Constants.WORLD_LAYER_TILES:
		if not Constants.has_palette(t) or Constants.top_color(t) == Constants.side_color(t):
			no_palette += 1
		if not TileGenerator.TYPES.has(t) or not TileGenerator.IMAGE_TILES.has(t):
			no_art += 1
		if Constants.tile_name(t) == "Unknown":
			no_name += 1
		if unbreakable.has(t):
			continue
		var item := ItemRegistry.item_for_tile(t)
		if item.is_empty() or not ItemRegistry.has_item(item):
			no_drop.append(Constants.tile_name(t))
	_assert(Constants.WORLD_LAYER_TILES.size() == 38, "38 world layer tiles registered, got %d" % Constants.WORLD_LAYER_TILES.size())
	_assert(Constants.WORLD_LAYER_TILES[0] == 32 and Constants.WORLD_LAYER_TILES[37] == 69, "world layer tiles use ids 32-69")
	_assert(no_palette == 0, "every world layer tile has a palette with distinct top and side (%d missing)" % no_palette)
	_assert(no_art == 0, "every world layer tile has PNG art (%d missing)" % no_art)
	_assert(no_name == 0, "every world layer tile has a name (%d missing)" % no_name)
	_assert(no_drop.is_empty(), "every breakable world layer tile drops a real item (missing: %s)" % str(no_drop))
	for t: int in unbreakable:
		_assert(not Constants.is_breakable(t) and ItemRegistry.item_for_tile(t).is_empty(),
			"%s is unbreakable and drops nothing" % Constants.tile_name(t))
	_assert(not Constants.is_solid(Constants.T_HONEY), "honey is a liquid, not a solid")
	_assert(Constants.min_tier(Constants.T_GOLD) == 3 and Constants.min_tier(Constants.T_VOIDSTONE) == 8,
		"pickaxe chain: gold needs iron (3), voidstone needs emberite (8)")
	_assert(Constants.TIER_NAMES.size() == 10, "ten pickaxe tiers are named, Hand to Vortexium")

	# 126 + the structures pack's mossy_brick and cracked_brick (107, 108).
	_assert(TileGenerator.TYPES.size() == 128,
		"128 tile types generated, got %d" % TileGenerator.TYPES.size())


func _buried_ore_of(exposed: int) -> int:
	for ore_key: Variant in Constants.EXPOSED_FOR_ORE:
		if int(Constants.EXPOSED_FOR_ORE[ore_key]) == exposed:
			return int(ore_key)
	return Constants.T_AIR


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
	print("\n===== world API probe (cave_probe) =====")
	print("-- tile mix in the sweep strip --")
	var keys: Array = _tile_counts.keys()
	keys.sort()
	var total := 0
	for k: Variant in keys:
		total += int(_tile_counts[k])
	for k: Variant in keys:
		var n := int(_tile_counts[k])
		print("  %-20s %9d  %5.2f%%" % [Constants.tile_name(int(k)), n, 100.0 * float(n) / float(maxi(total, 1))])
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
