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
signal progress(pct: float, status: String)

# Pass weights for the progress bar (must sum to 100). Reflects typical
# relative cost of each pass so the bar moves smoothly on all world sizes.
const PASS_WEIGHTS := {
	"reset": 2,
	"biome_layout": 3,
	"heightmap": 5,
	"layer_lines": 2,
	"biome_grid": 3,
	"underground_regions": 5,
	"biome_roots": 4,
	"fill_columns": 8,
	"bedrock": 4,
	"topsoil_pockets": 4,
	"ore_bands": 6,
	"gems": 4,
	"cave_plan": 15,
	"set_pieces": 2,
	"layer_pockets": 3,
	"small_holes": 4,
	"topsoil_caves": 8,
	"rock_caves": 10,
	"canals": 4,
	"ravines": 4,
	"big_rooms": 6,
	"boss_rooms": 4,
	"wells": 0,
	"entrances": 4,
	"surface_tunnels": 6,
	"pocket_rocks": 6,
	"biome_strata": 8,
	"biome_convert": 25,
	"exposed_ore": 6,
	"sky_islands": 4,
	"finalize": 3,
	"walls": 6,
}

# Human-readable status text shown under the progress bar while each pass runs.
const PASS_LABELS := {
	"reset": "Resetting world grid",
	"biome_layout": "Placing surface biomes",
	"heightmap": "Shaping terrain heightmap",
	"layer_lines": "Drawing underground layers",
	"biome_grid": "Building biome map",
	"underground_regions": "Carving underground regions",
	"biome_roots": "Growing biome roots",
	"fill_columns": "Filling terrain columns",
	"bedrock": "Placing bedrock",
	"topsoil_pockets": "Placing topsoil pockets",
	"ore_bands": "Placing ore bands",
	"gems": "Placing gems",
	"cave_plan": "Planning caves",
	"set_pieces": "Placing set pieces",
	"layer_pockets": "Placing pocket biomes",
	"small_holes": "Carving small holes",
	"topsoil_caves": "Carving topsoil caves",
	"rock_caves": "Carving rock caves",
	"canals": "Digging canals",
	"ravines": "Carving ravines",
	"big_rooms": "Building big rooms",
	"boss_rooms": "Building boss arenas",
	"wells": "Placing Wells",
	"entrances": "Placing entrances",
	"surface_tunnels": "Digging surface tunnels",
	"pocket_rocks": "Placing pocket rocks",
	"biome_strata": "Converting biome strata",
	"biome_convert": "Converting underground biomes",
	"exposed_ore": "Exposing ore veins",
	"sky_islands": "Building sky islands",
	"finalize": "Finalizing world",
	"walls": "Building walls",
}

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

# The pass currently running, set before each pass and read by the main thread
# for a status label. Plain String; torn reads are harmless (show a partial
# frame at worst).
var current_pass: String = ""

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
	preload("res://scripts/world/gen/passes/p13c_layer_pockets.gd"),
	preload("res://scripts/world/gen/passes/p14_small_holes.gd"),
	preload("res://scripts/world/gen/passes/p15_topsoil_caves.gd"),
	preload("res://scripts/world/gen/passes/p16_rock_caves.gd"),
	preload("res://scripts/world/gen/passes/p16a_canals.gd"),
	preload("res://scripts/world/gen/passes/p16b_ravines.gd"),
	preload("res://scripts/world/gen/passes/p17_big_rooms.gd"),
	preload("res://scripts/world/gen/passes/p18_boss_rooms.gd"),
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
	# Phase 7 — structures (structures pack). The planner first (reads only the
	# frame and the cave plan), then one stamper per family. After every carve
	# and ore pass, so nothing tunnels through a finished ruin; before finalize,
	# so the new tile ids are validated.
	preload("res://scripts/world/gen/passes/p27_structures_plan.gd"),
	preload("res://scripts/world/gen/passes/p28_structures_cabin.gd"),
	preload("res://scripts/world/gen/passes/p29_structures_vault.gd"),
	preload("res://scripts/world/gen/passes/p30_structures_mineshaft.gd"),
	preload("res://scripts/world/gen/passes/p31_structures_shrine.gd"),
	preload("res://scripts/world/gen/passes/p32_structures_chapel.gd"),
	preload("res://scripts/world/gen/passes/p33_structures_hermitage.gd"),
	preload("res://scripts/world/gen/passes/p34_structures_forge.gd"),
	preload("res://scripts/world/gen/passes/p35_structures_last_camp.gd"),
	preload("res://scripts/world/gen/passes/p36_structures_durn.gd"),
	preload("res://scripts/world/gen/passes/p37_structures_city.gd"),
	preload("res://scripts/world/gen/passes/p38_structures_watchtower.gd"),
	preload("res://scripts/world/gen/passes/p38a_structures_stones.gd"),
	preload("res://scripts/world/gen/passes/p38b_structures_bandit_camp.gd"),
	preload("res://scripts/world/gen/passes/p39_structures_sky_shrine.gd"),
	preload("res://scripts/world/gen/passes/p39a_structures_floating_ruins.gd"),
	preload("res://scripts/world/gen/passes/p39b_structures_ister.gd"),
	# Phase 7 — world railways (rails pack). After pocket rocks so no blob refills
	# a rail tunnel; before finalize so top_solid and the validation see them,
	# and before walls so a rail tunnel through rock gets its backdrop.
	preload("res://scripts/world/gen/passes/p26_rail_plan.gd"),
	preload("res://scripts/world/gen/passes/p27_railways.gd"),
	preload("res://scripts/world/gen/passes/p19_wells.gd"),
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
	# Structures pack: backdrop walls for ruins. Must follow p41_walls, which
	# rebuilds grid.walls from scratch.
	preload("res://scripts/world/gen/passes/p42_structures_backdrop.gd"),
]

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
	var total_weight := 0
	for p in passes:
		total_weight += PASS_WEIGHTS.get(p.pass_name, 5)
	var cumulative := 0
	for i in passes.size():
		if cancel_requested:
			return null
		var p: GenPass = passes[i]
		current_pass = p.pass_name
		if disabled.has(p.pass_name):
			cumulative += PASS_WEIGHTS.get(p.pass_name, 5)
			progress.emit(cumulative / total_weight, PASS_LABELS.get(p.pass_name, p.pass_name))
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
		cumulative += PASS_WEIGHTS.get(p.pass_name, 5)
		progress.emit(cumulative / total_weight, PASS_LABELS.get(p.pass_name, p.pass_name))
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
