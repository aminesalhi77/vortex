class_name WorldGenerator
extends RefCounted

# ============================================================
#	Runs the ordered pass list (WORLDGEN_PIPELINE.md section 1).
# ============================================================
#	Each pass is timed and can be switched off by name. Generation never
#	touches scenes, nodes or rendering: it only fills a WorldGrid.
#	Later tasks append their passes to PASS_SCRIPTS in pipeline order.
# ============================================================

signal pass_started(pass_name: String, index: int, total: int)

const PASS_SCRIPTS: Array[Script] = [
	# Phase 1 — base terrain (task 14a)
	preload("res://scripts/world/gen/passes/p01_reset.gd"),
	# Phase 2 — surface biomes (task 14c). Biome first, terrain second: the
	# layout decides each column's biome before the heightmap shapes it.
	preload("res://scripts/world/gen/passes/p06_biome_layout.gd"),
	preload("res://scripts/world/gen/passes/p02_heightmap.gd"),
	preload("res://scripts/world/gen/passes/p03_layer_lines.gd"),
	# Task 14c: the 4 x 4 biome grid, from the frame only (before any tiles).
	preload("res://scripts/world/gen/passes/p07_biome_grid.gd"),
	# Task 14d: underground regions, then the roots over them ("roots win").
	# Both read only the frame, and run before the ore passes so ore_bias can
	# read the biome grid.
	preload("res://scripts/world/gen/passes/p08_underground_regions.gd"),
	preload("res://scripts/world/gen/passes/p08a_biome_roots.gd"),
	preload("res://scripts/world/gen/passes/p04_fill_columns.gd"),
	preload("res://scripts/world/gen/passes/p05_bedrock.gd"),
	# Phase 3 — ores, gems, topsoil pockets (task 14b). Run BEFORE caves so
	# worms cut through veins and ore shows in cave walls (Terraria order).
	preload("res://scripts/world/gen/passes/p10_topsoil_pockets.gd"),
	preload("res://scripts/world/gen/passes/p11_ore_bands.gd"),
	preload("res://scripts/world/gen/passes/p12_gems.gd"),
	# Phase 4 — caves (task 14e). The planner runs first; surface_tunnels is a
	# phase-2 pass by design but reads the cave plan, so it runs after it.
	preload("res://scripts/world/gen/passes/p13_cave_plan.gd"),
	preload("res://scripts/world/gen/passes/p13a_set_pieces.gd"),
	# Disabled: Hum Rifts ruin progression (player falls straight to bottom layers).
	# preload("res://scripts/world/gen/passes/p13b_hum_rifts.gd"),
	preload("res://scripts/world/gen/passes/p13c_layer_pockets.gd"),
	preload("res://scripts/world/gen/passes/p14_small_holes.gd"),
	preload("res://scripts/world/gen/passes/p15_topsoil_caves.gd"),
	preload("res://scripts/world/gen/passes/p16_rock_caves.gd"),
	preload("res://scripts/world/gen/passes/p16a_canals.gd"),
	preload("res://scripts/world/gen/passes/p16b_ravines.gd"),
	preload("res://scripts/world/gen/passes/p17_big_rooms.gd"),
	preload("res://scripts/world/gen/passes/p18_boss_rooms.gd"),
	preload("res://scripts/world/gen/passes/p19_wells.gd"),
	preload("res://scripts/world/gen/passes/p20_entrances.gd"),
	preload("res://scripts/world/gen/passes/p09_surface_tunnels.gd"),
	# Phase 6 — pocket rocks (task 14b). After caves so blobs never refill tunnels.
	preload("res://scripts/world/gen/passes/p25_pocket_rocks.gd"),
	# Phase 5 — surface biome strata (task 14c). After every carve and every ore
	# pass: it converts dirt/stone/grass only, so caves and ores are untouched.
	preload("res://scripts/world/gen/passes/p21_biome_strata.gd"),
	# Phase 6 — underground biome blocks (task 14d): roots, pockets, rifts and
	# region features, converted in one threaded pass. Runs after pocket_rocks
	# (so its rocks exist to convert) and before exposed_ore.
	preload("res://scripts/world/gen/passes/p22_biome_convert.gd"),
	# Phase 6 — exposed ore. After every carve (exposure depends on the final
	# cave shape), before finalize (so its ids are validated).
	preload("res://scripts/world/gen/passes/p26_exposed_ore.gd"),
	# Phase 9 — sky islands and space shards (task 14c). Before finalize so its
	# validation sees them.
	preload("res://scripts/world/gen/passes/p36_sky_islands.gd"),
	# Phase 11 — final validation (task 14i). Last VALIDATION pass of the world
	# gen pipeline (p41_walls runs after it so that grid.walls is part of the
	# world hash WorldGenerator computes once every pass has run). p41 does NOT
	# depend on anything p40 produces and is not keyed off grid.top_solid — it
	# reads grid.surface, grid.rock_line, grid.layer_lines and grid.tiles, all
	# of which exist from phase 1. p41 runs last so grid.walls lands in the
	# world hash, nothing else.
	preload("res://scripts/world/gen/passes/p40_finalize.gd"),
	# Phase 11 — walls (task 44c). Runs last; not a dependency of p40_finalize.
	preload("res://scripts/world/gen/passes/p41_walls.gd"),
]

# Pass names to skip (debugging and the determinism tests).
var disabled: Dictionary = {}
var verbose: bool = false

# Per-pass snapshots (task 14i): when set, a PNG of the world is written after
# every pass as <dir>/<NN>_<pass>.png, at 1/snapshot_scale.
var snapshot_dir: String = ""
var snapshot_scale: int = 4

# Background generation (the creation-screen preview, later the loading screen)
# runs this on a worker thread. The main thread may set cancel_requested; the
# generator stops at the next pass boundary and returns null. passes_done is
# read by the main thread for a progress bar. Both are plain ints/bools, so a
# torn read is impossible.
var cancel_requested: bool = false
var passes_done: int = 0
var passes_total: int = 0


static func create_passes() -> Array[GenPass]:
	var out: Array[GenPass] = []
	for script in PASS_SCRIPTS:
		var p: GenPass = script.new()
		out.append(p)
	return out


static func pass_names() -> Array[String]:
	var names: Array[String] = []
	for p in create_passes():
		names.append(p.pass_name)
	return names


func generate(world_seed: int, size_name: String) -> WorldGrid:
	var size := size_name if WorldGenConfig.is_valid_size(size_name) else WorldGenConfig.DEFAULT_SIZE
	var grid := WorldGrid.new()
	grid.setup(world_seed, size)
	var passes := create_passes()
	passes_total = passes.size()
	passes_done = 0
	var started := Time.get_ticks_msec()
	for i in passes.size():
		if cancel_requested:
			return null
		var p: GenPass = passes[i]
		if disabled.has(p.pass_name):
			passes_done = i + 1
			continue
		pass_started.emit(p.pass_name, i, passes.size())
		var t0 := Time.get_ticks_msec()
		p.prepare(world_seed)
		p.run(grid)
		var ms := Time.get_ticks_msec() - t0
		grid.pass_times_ms[p.pass_name] = ms
		grid.pass_order.append(p.pass_name)
		# A planner's output is hashed on its own, so tests can prove that
		# adding, removing or reordering other passes leaves it unchanged.
		if grid.plans.has(p.pass_name):
			grid.plan_hashes[p.pass_name] = plan_hash(grid.plans[p.pass_name])
		if not snapshot_dir.is_empty():
			WorldgenDebug.export_png(grid, snapshot_dir.path_join("%02d_%s.png" % [i + 1, p.pass_name]), snapshot_scale)
		passes_done = i + 1
		if verbose:
			print("[WorldGen] %-18s %6d ms" % [p.pass_name, ms])
	grid.gen_ms = Time.get_ticks_msec() - started
	grid.world_hash = grid.compute_hash()
	if verbose:
		print("[WorldGen] %s world (%d x %d), seed %d: %d ms, hash %s" % [
			size, grid.width, grid.height, world_seed, grid.gen_ms, grid.world_hash.substr(0, 16),
		])
		# The ore passes' own report (task 14b). Filled by
		# OreConfig.record_ore_stat() and otherwise never surfaced, so a world
		# with no ore looked identical to a world with ore in every log.
		var ore_cells: int = grid.ore_layout.size() / 3
		print("[WorldGen] ore/gem cells placed: %d across %d ore ids" % [
			ore_cells, grid.ore_stats.size()])
		var ore_ids: Array = grid.ore_stats.keys()
		ore_ids.sort()
		for ore_id: Variant in ore_ids:
			print("[WorldGen]   %-18s %s" % [str(ore_id), str(grid.ore_stats[ore_id])])
	return grid


# SHA-256 of a plan (arrays/dictionaries of numbers and strings).
static func plan_hash(plan: Variant) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(var_to_bytes(plan))
	return ctx.finish().hex_encode()
