extends SceneTree

# Task 44 probe: real light propagation (sky + torches, Terraria-style).
# The grid is seeded from sky (air at/above top_solid) and emitters, then
# swept twice with per-tile falloff. Sky is full bright, deep dark is black,
# rebuild stays under budget.
#
# Task 44c extends this probe in place: FEATURE A (amortized sweep, A1-A5) and
# FEATURE B (background walls, B1-B7). +12 checks over task 44's six.

const SEED := 20260227
const SIZE := "test"

var _pass := 0
var _fail := 0
var _main: Node = null
var _checked := false
var _wall_sig := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_main = main


func _physics_process(_d: float) -> bool:
	if _checked:
		return false

	var world = _main.get("world")
	# Untyped: WorldRenderer in a -s script cannot be referenced by class_name
	# at compile time (same rule as VortexPlayer/DroppedItem in .clinerules).
	var wr: Node2D = _main.get("world_renderer")

	# Wait for renderer to be set up and light map to exist
	if wr.get("_material") == null or not bool(wr.get("_light_valid")):
		return false

	_checked = true

	# Force a rebuild around the surface column: the boot camera rect does
	# not reliably cover the surface, so the sky assertions read a region
	# built explicitly for them. Larger z = higher on screen (sky).
	var px: int = int(wr.get("player_x"))
	var top: int = int(world.call("get_top_solid_z", px, 0))
	var region := Rect2i(px - 30, top - 35, 60, 46)
	wr.call("rebuild_light", region)

	# 1. Buffer sizes line up: one mask byte per tile, three floats per tile.
	var reg: Vector2i = wr.get("_region_size")
	var mask: PackedByteArray = wr.get("_solid_mask")
	var mbuf: PackedFloat32Array = wr.get("_light_buf")
	_check(mask.size() == reg.x * reg.y,
		"solid mask covers region (%d == %dx%d)" % [mask.size(), reg.x, reg.y])
	_check(mbuf.size() == mask.size() * 3,
		"light buf is 3x mask (%d)" % mbuf.size())

	# 2. Sky is full bright: the top_solid tile itself, and 5 rows above it.
	# rebuild_light stores the region verbatim, so local rows are exact.
	var rr: Rect2i = wr.get("_light_region")
	var col: int = px - rr.position.x
	var i_top: int = ((top - rr.position.y) * rr.size.x + col) * 3
	var i_sky: int = i_top + 5 * rr.size.x * 3
	var i_deep: int = i_top - 30 * rr.size.x * 3
	_check(mbuf[i_top] > 0.95 and mbuf[i_top + 1] > 0.95 and mbuf[i_top + 2] > 0.95,
		"top_solid row lit (%.2f, %.2f, %.2f)" % [mbuf[i_top], mbuf[i_top + 1], mbuf[i_top + 2]])
	_check(mbuf[i_sky] > 0.95 and mbuf[i_sky + 1] > 0.95 and mbuf[i_sky + 2] > 0.95,
		"5 above surface lit (%.2f, %.2f, %.2f)" % [mbuf[i_sky], mbuf[i_sky + 1], mbuf[i_sky + 2]])
	_check(mbuf[i_deep] < 0.05 and mbuf[i_deep + 1] < 0.05 and mbuf[i_deep + 2] < 0.05,
		"30 below surface dark (%.3f, %.3f, %.3f)" % [mbuf[i_deep], mbuf[i_deep + 1], mbuf[i_deep + 2]])
	# 3. Rebuild time under budget.
	_check(float(wr.get("light_rebuild_ms")) < 40.0,
		"rebuild %.2f ms < 40.0" % float(wr.get("light_rebuild_ms")))

	# ---------------- FEATURE A — amortized sweep (task 44c) ----------------

	# A1: LIGHT_THROTTLE is retired.
	_check(wr.get("LIGHT_THROTTLE") == null, "A1 LIGHT_THROTTLE removed")

	# A4: the phase table sums to LIGHT_CHUNKS.
	var frames: Array = wr.get("LIGHT_PHASE_FRAMES")
	var fsum := 0
	for f: Variant in frames:
		fsum += int(f)
	_check(fsum == int(wr.get("LIGHT_CHUNKS")),
		"A4 LIGHT_PHASE_FRAMES sums to LIGHT_CHUNKS (%d == %d)" % [fsum, int(wr.get("LIGHT_CHUNKS"))])

	# A3: the amortized result equals the single-shot result (catches a
	# mis-ordered strip). Run both on the same rect, compare every float.
	wr.call("_light_begin", region)
	wr.call("rebuild_light_sync", region)
	var single: PackedFloat32Array = wr.get("_light_buf")
	wr.call("_light_begin", region)
	var chunks: int = int(wr.get("LIGHT_CHUNKS"))
	for _a in chunks:
		wr.call("_light_advance")
	var amort: PackedFloat32Array = wr.get("_light_buf")
	var eq: bool = single.size() == amort.size()
	if eq:
		for k: int in single.size():
			if absf(single[k] - amort[k]) > 0.000001:
				eq = false
				break
	_check(eq, "A3 amortized buffer equals single-shot buffer")

	# A2: a rebuild started by _light_dirty reaches IDLE within LIGHT_CHUNKS
	# frames, and light_rebuilds incremented by exactly 1.
	var reb0: int = int(wr.get("light_rebuilds"))
	wr.set("_light_dirty", true)
	for _b in chunks:
		wr.call("_update_light")
	var reb1: int = int(wr.get("light_rebuilds"))
	_check(int(wr.get("_light_phase")) == 0 and reb1 == reb0 + 1,
		"A2 dirty rebuild -> IDLE in %d frames, rebuilds %d->%d" % [chunks, reb0, reb1])

	# A5: no upload mid-rebuild — _light_region only changes on the frame
	# light_rebuilds increments.
	var reb_base: int = int(wr.get("light_rebuilds"))
	var region_base: Rect2i = wr.get("_light_region")
	wr.set("_light_dirty", true)
	var a5_ok := true
	for _c in chunks:
		wr.call("_update_light")
		if int(wr.get("light_rebuilds")) == reb_base:
			if wr.get("_light_region") != region_base:
				a5_ok = false
	_check(a5_ok, "A5 no light upload mid-rebuild")

	# ---------------- FEATURE B — walls (task 44c) ----------------
	# B1..B4 are read-only on the generated world; B5..B7 mutate one cell each,
	# after every read-only and light check has already run.
	var floor_z: int = int(WorldGenConfig.WALL_FLOOR_Z)
	var gap: int = int(WorldGenConfig.WALL_TOP_GAP)

	# B1: solid cells below the surface have a wall; cells at/above the gap do not.
	var b1 := true
	var sx: int = -200
	while sx <= 200:
		var sfc: int = world.call("get_surface_z", sx, 0)
		var z: int = floor_z
		while z < sfc - gap:
			if Constants.is_solid(world.get_tile(sx, 0, z)) and world.get_wall(sx, 0, z) == Constants.WALL_NONE:
				b1 = false
				break
			z += 1
		var za: int = sfc - gap
		while za >= floor_z and za <= sfc and b1:
			if world.get_wall(sx, 0, za) != Constants.WALL_NONE:
				b1 = false
			za += 1
		if not b1:
			break
		sx += 7
	_check(b1, "B1 walls behind solid cells below surface, none above the gap")

	# B2: the WALL_TOP_GAP strip itself is wall-free in every sampled column.
	var b2 := true
	sx = -200
	while sx <= 200 and b2:
		var sfc2: int = world.call("get_surface_z", sx, 0)
		var z2: int = sfc2 - gap
		while z2 < sfc2:
			if world.get_wall(sx, 0, z2) != Constants.WALL_NONE:
				b2 = false
				break
			z2 += 1
		sx += 7
	_check(b2, "B2 WALL_TOP_GAP strip is wall-free")

	# B3: a wall behind an air (carved) cell is its depth band's material. The
	# expected id mirrors p41_walls' exact bands (rock_line + layer_lines), which
	# follow the block material — not layer_at, whose topsoil floor (surface-120)
	# sits above the rock line.
	var b3 := true
	var b3_n := 0
	sx = -200
	while sx <= 200:
		var sfc3: int = world.call("get_surface_z", sx, 0)
		var z3: int = floor_z
		while z3 < sfc3 - gap:
			var wal: int = world.get_wall(sx, 0, z3)
			if wal != Constants.WALL_NONE and world.get_tile(sx, 0, z3) == Constants.T_AIR:
				b3_n += 1
				if wal != _expected_wall(world, sx, z3):
					b3 = false
					break
			z3 += 1
		if not b3:
			break
		sx += 7
	_check(b3 and b3_n > 0, "B3 wall behind carved cave is the layer material (%d cells)" % b3_n)

	# B4: an unenclosed air cell has WALL_NONE. Its enclosure test must match
	# p41_walls' (same radius, same is_solid over the same tiles).
	var b4 := true
	sx = -200
	while sx <= 200:
		var sfc4: int = world.call("get_surface_z", sx, 0)
		var z4: int = floor_z
		while z4 < sfc4 - gap:
			if world.get_tile(sx, 0, z4) == Constants.T_AIR and not _enclosed_world(world, sx, z4):
				if world.get_wall(sx, 0, z4) != Constants.WALL_NONE:
					b4 = false
					break
			z4 += 1
		if not b4:
			break
		sx += 7
	_check(b4, "B4 unenclosed air has WALL_NONE")

	# B5: light does not seed through a wall. A surface-adjacent open-air cell is
	# sunlit; placing a wall behind it drops it below the sunlit level.
	var tz: int = world.call("get_top_solid_z", px, 0)
	var az: int = tz + 1
	var rect5 := Rect2i(px - 20, tz - 6, 60, 44)
	wr.call("rebuild_light_sync", rect5)
	var before: Color = wr.call("light_at", px, az)
	world.call("place_wall", px, 0, az, Constants.T_STONE_WALL)
	wr.call("rebuild_light_sync", rect5)
	var after: Color = wr.call("light_at", px, az)
	_check(before.r > 0.95 and after.r < 0.95,
		"B5 wall blocks sun seed (%.2f -> %.2f)" % [before.r, after.r])
	world.call("dig_wall", px, 0, az)

	# B6: walls are not solid — placing one does not move get_top_solid_z.
	var top6: int = world.call("get_top_solid_z", px, 0)
	world.call("place_wall", px, 0, top6, Constants.T_DIRT_WALL)
	_check(int(world.call("get_top_solid_z", px, 0)) == top6, "B6 place_wall does not change top_solid_z")
	world.call("dig_wall", px, 0, top6)

	# B7: dig_wall() then get_wall() is WALL_NONE, emits wall_changed once, and
	# leaves get_tile() at that cell untouched.
	var bx: int = px + 30
	var bz: int = tz + 2
	var tile_before: int = world.get_tile(bx, 0, bz)
	_wall_sig = 0
	world.wall_changed.connect(_on_wall)
	world.call("place_wall", bx, 0, bz, Constants.T_STONE_WALL)
	var had: int = world.get_wall(bx, 0, bz)
	var dug_ok: bool = world.call("dig_wall", bx, 0, bz)
	var after_wall: int = world.get_wall(bx, 0, bz)
	var tile_after: int = world.get_tile(bx, 0, bz)
	world.wall_changed.disconnect(_on_wall)
	_check(had != Constants.WALL_NONE and dug_ok and after_wall == Constants.WALL_NONE \
			and tile_before == tile_after and _wall_sig == 2,
		"B7 dig_wall clears wall + emits wall_changed once per op, leaves tile untouched")

	_main.queue_free()
	_report()
	quit(0 if _fail == 0 else 1)
	return true


func _on_wall(_x: int, _y: int, _z: int) -> void:
	_wall_sig += 1


# Depth-band wall that p41_walls places at (x, z), reproduced from the same
# inputs the pass uses (rock_line + layer_lines), shallow-to-deep. This tracks
# the block material, not layer_at (whose topsoil floor is above the rock line).
func _expected_wall(world: Object, x: int, z: int) -> int:
	var grid: WorldGrid = world.grid
	var cx: int = x + grid.half_width
	var rock: int = grid.rock_line[cx]
	var split_z: int = int(WorldGenConfig.SEA_LEVEL - WorldGenConfig.STONEBEDS_SPLIT_DEPTH)
	var l1: int = grid.layer_lines[1][cx]
	var l2: int = grid.layer_lines[2][cx]
	var l3: int = grid.layer_lines[3][cx]
	var l4: int = grid.layer_lines[4][cx]
	# Tasks 14c/14d: biome walls, mirroring p41_walls (see _biome_wall).
	var bw := _biome_wall(grid, x, z, cx, rock)
	if bw != -2:
		return bw
	if z >= rock:
		return Constants.T_DIRT_WALL
	if z >= split_z:
		return Constants.T_STONE_WALL
	if z >= l1:
		return Constants.T_DARK_STONE_WALL
	if z >= l2:
		return Constants.T_CRYSTAL_WALL
	if z >= l3:
		return Constants.T_FUNGAL_WALL
	if z >= l4:
		return Constants.T_ASH_WALL
	return Constants.T_VOID_WALL


# The wall p41_walls gives a cell because of a biome, or -2 when no biome rule
# applies (then the depth bands above decide). Mirrors p41 exactly:
#   set piece rectangles (arenas, Wells) keep the layer's wall;
#   the topsoil's soil / stone bands take the column's surface biome walls;
#   below the topsoil: pocket > root > region, each only if biomes.json names
#   a wall for it; region bands are split as plans["underground_regions"] says.
func _biome_wall(grid: WorldGrid, x: int, z: int, cx: int, rock: int) -> int:
	var sp: Dictionary = grid.plans.get("set_pieces", {})
	for r: Array in sp.get("rects", []) + sp.get("wells", []):
		var a: Array = r if r.size() == 4 else [int(r[1]), int(r[2]), int(r[3]), int(r[4])]
		if x >= int(a[0]) and x <= int(a[2]) and z >= int(a[1]) and z <= int(a[3]):
			return -2
	var floor_z: int = grid.layer_lines[0][cx]
	if z > floor_z:
		var w: Dictionary = BiomeData.by_num(int(grid.biome[cx])).get("walls", {})
		if z >= rock:
			return BiomeData.tile(str(w.get("soil", "T_DIRT_WALL")))
		return BiomeData.tile(str(w.get("stone", "T_STONE_WALL")))
	for p: Array in (grid.plans.get("layer_pockets", {}) as Dictionary).get("pockets", []):
		var pw := str((BiomeData.by_num(int(p[0])).get("walls", {}) as Dictionary).get("pocket", ""))
		if pw.is_empty():
			continue
		var u := float(x - int(p[1])) / float(p[3])
		if u * u >= 1.0:
			continue
		var dz := int(float(p[4]) * sqrt(1.0 - u * u))
		if z >= int(p[2]) - dz and z <= int(p[2]) + dz:
			return BiomeData.tile(pw)
	var roots: Dictionary = grid.plans.get("biome_roots", {})
	if not roots.is_empty():
		var ccx: int = cx / WorldGenConfig.BIOME_CELL
		var lo: int = (roots["lo"] as PackedInt32Array)[ccx]
		if lo >= 0:
			var hi: int = (roots["hi"] as PackedInt32Array)[ccx]
			var num := int(grid.biome_cells[ccx * grid.cell_h + hi])
			var rw := str((BiomeData.by_num(num).get("walls", {}) as Dictionary).get("root", ""))
			if not rw.is_empty() and z >= lo * WorldGenConfig.BIOME_CELL and z < mini(hi * WorldGenConfig.BIOME_CELL + WorldGenConfig.BIOME_CELL, floor_z + 1):
				return BiomeData.tile(rw)
	var reg: Dictionary = grid.plans.get("underground_regions", {})
	var bands: Array = reg.get("bands", [])
	for bi in bands.size():
		var band: Dictionary = bands[bi]
		var num2 := int((band["cols"] as PackedByteArray)[cx])
		var gw := str((BiomeData.by_num(num2).get("walls", {}) as Dictionary).get("region", ""))
		if gw.is_empty():
			continue
		var li := bi / 2
		var layer := int(band["layer"])
		var top: int = grid.layer_lines[layer - WorldGenConfig.LAYER_STONEBEDS][cx]
		var bottom: int = WorldGenConfig.BEDROCK_TOP + 1
		if layer - WorldGenConfig.LAYER_STONEBEDS + 1 < grid.layer_lines.size():
			bottom = grid.layer_lines[layer - WorldGenConfig.LAYER_STONEBEDS + 1][cx]
		var split: int = ((reg["split"] as Array)[li] as PackedInt32Array)[cx]
		var z0: int = bottom if bool(band["lower"]) else split
		var z1: int = split if bool(band["lower"]) else top
		if z >= maxi(z0, WorldGenConfig.WALL_FLOOR_Z) and z < z1:
			return BiomeData.tile(gw)
	return -2


# Same two-sided horizontal enclosure as p41_walls: solid within
# WALL_ENCLOSE_RADIUS columns on both sides at this z.
func _enclosed_world(world: Object, x: int, z: int) -> bool:
	var r: int = int(WorldGenConfig.WALL_ENCLOSE_RADIUS)
	var left := false
	for i in range(1, r + 1):
		if Constants.is_solid(world.get_tile(x - i, 0, z)):
			left = true
			break
	if not left:
		return false
	for i in range(1, r + 1):
		if Constants.is_solid(world.get_tile(x + i, 0, z)):
			return true
	return false


func _report() -> void:
	print("\n===== lighting probe (task 44 + 44c) =====")
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	print("================================\n")
