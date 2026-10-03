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
	preload("res://scripts/world/gen/passes/p02_heightmap.gd"),
	preload("res://scripts/world/gen/passes/p03_layer_lines.gd"),
	preload("res://scripts/world/gen/passes/p04_fill_columns.gd"),
	preload("res://scripts/world/gen/passes/p05_bedrock.gd"),
]

# Pass names to skip (debugging and the determinism tests).
var disabled: Dictionary = {}
var verbose: bool = false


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
	var started := Time.get_ticks_msec()
	for i in passes.size():
		var p: GenPass = passes[i]
		if disabled.has(p.pass_name):
			continue
		pass_started.emit(p.pass_name, i, passes.size())
		var t0 := Time.get_ticks_msec()
		p.prepare(world_seed)
		p.run(grid)
		var ms := Time.get_ticks_msec() - t0
		grid.pass_times_ms[p.pass_name] = ms
		grid.pass_order.append(p.pass_name)
		if verbose:
			print("[WorldGen] %-18s %6d ms" % [p.pass_name, ms])
	grid.gen_ms = Time.get_ticks_msec() - started
	grid.world_hash = grid.compute_hash()
	if verbose:
		print("[WorldGen] %s world (%d x %d), seed %d: %d ms, hash %s" % [
			size, grid.width, grid.height, world_seed, grid.gen_ms, grid.world_hash.substr(0, 16),
		])
	return grid
