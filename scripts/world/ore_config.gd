class_name OreConfig
extends RefCounted

# ============================================================
#	Ore / Gem / Pocket Rock configuration and shared helpers (task 14b)
# ============================================================
#	Loads the three JSON tables once, resolves tile const names via
#	Constants.tile_id(), and exposes the data the four passes need.
#	No randf()/randi() in the planner — uses GenRng hashes and seeded RNGs.
# ============================================================

const C := preload("res://scripts/world/gen/worldgen_config.gd")
const GEN_RNG := preload("res://scripts/world/gen/gen_rng.gd")
const CONSTANTS := preload("res://scripts/core/constants.gd")
const CAVE_CARVER := preload("res://scripts/world/gen/cave_carver.gd")

const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static var _loaded := false
static var _ore_defs: Dictionary = {}
static var _ore_bands: Dictionary = {}
static var _gem_defs: Dictionary = {}
static var _bands_cache: Dictionary = {}
static var _pocket_rocks: Array = []
static var _never_replace: Array[int] = []
static var _ore_gem_tiles: Array[int] = []
static var _layer_by_name: Dictionary = {}
static var _host_cache: Dictionary = {}
static var _ore_gem_set: Dictionary = {}
static var _layer_host_sets_cache: Dictionary = {}

static func _load() -> void:
	if _loaded:
		return
	_loaded = true

	# ---- Layer name -> WorldGenConfig.LAYER_* ----
	_layer_by_name = {
		"sky": C.LAYER_SKY,
		"topsoil": C.LAYER_TOPSOIL,
		"stonebeds": C.LAYER_STONEBEDS,
		"crystal": C.LAYER_CRYSTAL,
		"fungal": C.LAYER_FUNGAL,
		"ash": C.LAYER_ASH,
		"mouth": C.LAYER_MOUTH,
	}

	# ---- Load JSON tables ----
	var ore_text := FileAccess.get_file_as_string(C.ORE_DEFINITIONS_PATH)
	var ore_parsed: Variant = JSON.parse_string(ore_text)
	_ore_defs = ore_parsed if ore_parsed is Dictionary else {}

	var bands_text := FileAccess.get_file_as_string(C.ORE_BANDS_PATH)
	var bands_parsed: Variant = JSON.parse_string(bands_text)
	_ore_bands = bands_parsed if bands_parsed is Dictionary else {}

	var gem_text := FileAccess.get_file_as_string(C.GEM_DEFINITIONS_PATH)
	var gem_parsed: Variant = JSON.parse_string(gem_text)
	_gem_defs = gem_parsed if gem_parsed is Dictionary else {}

	# ---- Build never_replace set (tile ids) ----
	if _ore_bands.has("never_replace"):
		for name in _ore_bands["never_replace"]:
			var tid := CONSTANTS.tile_id(name)
			if tid >= 0:
				_never_replace.append(tid)

	# ---- Build ore/gem tile set (for neighbour check) ----
	# From ore_definitions (ores + gems)
	for section in ["ores", "gems"]:
		if _ore_defs.has(section):
			for o in _ore_defs[section]:
				var const_name: String = o.get("tile_const", "")
				if const_name:
					var tid := CONSTANTS.tile_id(const_name)
					if tid >= 0:
						_ore_gem_tiles.append(tid)
	# Exposed ore variants also count as ore for neighbour blocking
	for base in CONSTANTS.EXPOSED_FOR_ORE:
		_ore_gem_tiles.append(int(base))
	# Unique + O(1) set
	var seen := {}
	var uniq: Array[int] = []
	for t in _ore_gem_tiles:
		if not seen.has(t):
			seen[t] = true
			uniq.append(t)
	_ore_gem_tiles = uniq
	_ore_gem_set = seen

	# ---- Build pocket rocks list (resolved) ----
	if _ore_bands.has("pocket_rocks"):
		for r in _ore_bands["pocket_rocks"]:
			var const_name: String = r.get("tile_const", "")
			if const_name:
				var tid := CONSTANTS.tile_id(const_name)
				if tid >= 0:
					var entry: Dictionary = r.duplicate(true)
					entry["tile_id"] = tid
					# layers -> layer ids (host rock is resolved at stamp time via
					# _host_cache keyed by layer name).
					var lids: Array[int] = []
					for lname in r.get("layers", []):
						if _layer_by_name.has(lname):
							lids.append(_layer_by_name[lname])
					entry["layer_ids"] = lids
					_pocket_rocks.append(entry)

	# ---- Build host cache: layer name -> Array[int] of host rock ids ----
	if _ore_bands.has("layers"):
		for lname in _ore_bands["layers"]:
			var ldata: Dictionary = _ore_bands["layers"][lname]
			var hosts: Array[int] = []
			if ldata.has("host"):
				for hname in ldata["host"]:
					var hid := CONSTANTS.tile_id(hname)
					if hid >= 0:
						hosts.append(hid)
			_host_cache[lname] = hosts
	# Pocket hosts
	if _ore_bands.has("pocket_hosts"):
		var ph: Array[int] = []
		for hname in _ore_bands["pocket_hosts"]:
			var hid := CONSTANTS.tile_id(hname)
			if hid >= 0:
				ph.append(hid)
		_host_cache["pocket"] = ph


# ============================================================
#	Public data access
# ============================================================

static func bands_for_pass(pass_name: String) -> Array:
	"""Return list of bands for a given pass, with tile_id and layer_ids resolved."""
	_load()
	if _bands_cache.has(pass_name):
		return _bands_cache[pass_name]

	var out: Array = []
	if _ore_bands.has("bands"):
		for bi in range(_ore_bands["bands"].size()):
			var b: Dictionary = _ore_bands["bands"][bi]
			if b.get("pass", "") != pass_name:
				continue
			var entry: Dictionary = b.duplicate(true)
			var const_name: String = b.get("tile_const", "")
			if const_name:
				entry["tile_id"] = CONSTANTS.tile_id(const_name)
			# layers -> layer ids
			var layer_ids: Array[int] = []
			if b.has("layers"):
				for lname in b["layers"]:
					if _layer_by_name.has(lname):
						layer_ids.append(_layer_by_name[lname])
			entry["layer_ids"] = layer_ids
			# Host ids: topsoil_pockets uses pocket_hosts (dirt + stone);
			# other passes use the union of their layers' host rocks.
			var host_ids: Array[int] = []
			if pass_name == "topsoil_pockets" and _host_cache.has("pocket"):
				for hid in _host_cache["pocket"]:
					host_ids.append(hid)
			elif b.has("layers"):
				for lname in b["layers"]:
					if _host_cache.has(lname):
						for hid in _host_cache[lname]:
							if not host_ids.has(hid):
								host_ids.append(hid)
			entry["host_ids"] = host_ids
			# Precomputed dictionary forms for the hot growth path (used by
			# growth path); built once per band, not per cluster.
			var hset := {}
			for hid in host_ids:
				hset[hid] = true
			entry["host_set"] = hset
			var lset := {}
			for lid in layer_ids:
				lset[lid] = true
			entry["layer_set"] = lset
			# ore_id
			entry["ore_id"] = b.get("ore", "")
			entry["band_index"] = bi
			out.append(entry)
	_bands_cache[pass_name] = out
	return out


static func pocket_rocks() -> Array:
	_load()
	return _pocket_rocks


static func never_replace_set() -> Array[int]:
	_load()
	return _never_replace


static func is_ore_gem(tile: int) -> bool:
	_load()
	return _ore_gem_set.has(tile)


static func layer_index(name: String) -> int:
	_load()
	return int(_layer_by_name.get(name, -1))


# Cached map of layer name -> {host_tile: true} for O(1) host lookups in the
# pocket-rock stamper. Built once, reused for every blob.
static func _layer_host_sets() -> Dictionary:
	if _layer_host_sets_cache.is_empty():
		var out := {}
		for lname in C.LAYER_NAMES:
			var hs := {}
			for hid in _host_cache.get(lname, []):
				hs[hid] = true
			out[lname] = hs
		_layer_host_sets_cache = out
	return _layer_host_sets_cache


# ---- Planner (tile-independent) ----
# Build the full cluster plan for an ore pass. Uses only frame data (surface,
# layer_lines), so the plan is identical with fill_columns / bedrock toggled.
static func build_plan(grid: WorldGrid, pass_name: String, seed: int) -> Dictionary:
	var bands := bands_for_pass(pass_name)
	var plan := {"clusters": [], "ore_ids": []}
	for bi in range(bands.size()):
		var band: Dictionary = bands[bi]
		var ore_id: String = band.get("ore_id", "")
		# Deferred / story bands (sunstone, aether sky veins, meteorite craters) are skipped.
		if band.has("deferred_placements") and band["deferred_placements"].size() > 0:
			continue
		plan["ore_ids"].append(ore_id)
		var ore_seed := GEN_RNG.sub_seed(seed, GEN_RNG.hash_text(ore_id) & 0x7FFFFFFF)
		var band_seed := GEN_RNG.sub_seed(ore_seed, bi)
		# Cluster count for this band.
		var rule: String = band.get("rule", "")
		var n: int
		if rule == "ocean_edge":
			n = int(band.get("clusters_per_edge", 0)) * 2
		else:
			var chance := float(band.get("chance_per_100_columns", 0))
			if chance > 0.0:
				n = 0
				var slots := maxi(grid.width / 100, 1)
				for s in range(slots):
					var ss := GEN_RNG.sub_seed(band_seed, 1000 + s)
					var sr := RandomNumberGenerator.new()
					sr.seed = ss
					if sr.randf() < chance:
						n += 1
			else:
				n = maxi(roundi(float(grid.width) / 1000.0 * float(band.get("clusters_per_1000_columns", 0))), 1)
		for ci in range(n):
			var cluster_seed := GEN_RNG.sub_seed(band_seed, ci)
			var rng := RandomNumberGenerator.new()
			rng.seed = cluster_seed
			var size := rng.randi_range(int(band.get("cluster_size_min", 1)), int(band.get("cluster_size_max", 1)))
			if pass_name == "gems":
				size = mini(size, 3)
			var pos := pick_position(grid, band, rng)
			if pos.is_empty():
				continue
			plan["clusters"].append([bi, int(pos[0]), int(pos[1]), size, cluster_seed])
	return plan


# ---- Stamper (tile-dependent) ----
# Apply a plan to the grid, recording stats. Deferred from build_plan so the
# plan hash never depends on tiles (W13 / OR13).
static func stamp_plan(grid: WorldGrid, pass_name: String, plan: Dictionary) -> void:
	var bands := bands_for_pass(pass_name)
	var ore_layout := grid.ore_layout
	for row in plan["clusters"]:
		var bi: int = row[0]
		var x: int = row[1]
		var z: int = row[2]
		var size: int = row[3]
		var cseed: int = row[4]
		var band: Dictionary = bands[bi]
		var ore_id: String = band.get("ore_id", "")
		var placed := growth_stamp(grid, band, x, z, size, cseed, ore_layout, ore_id)
		if placed > 0:
			if not grid.ore_stats.has(ore_id):
				grid.ore_stats[ore_id] = {"placed": 0, "clusters": 0, "dropped": 0, "hosts": {}}
			grid.ore_stats[ore_id]["clusters"] = int(grid.ore_stats[ore_id].get("clusters", 0)) + 1
		else:
			record_dropped(grid, ore_id)


# ============================================================
#	Shared planner/stamper helpers
# ============================================================

# Pick a valid start position for a cluster within a band.
# Returns [x, z] or empty Array if no valid position after attempts.
static func pick_position(grid: WorldGrid, band: Dictionary, rng: RandomNumberGenerator) -> Array:
	var depth_min := int(band.get("depth_min", 0))
	var depth_max := int(band.get("depth_max", 0))
	var layer_ids: Array = band.get("layer_ids", [])
	var rule: String = band.get("rule", "")
	var attempts := C.ORE_PLACE_ATTEMPTS

	var edge_cols := C.OCEAN_EDGE_COLUMNS
	var left_edge_lo := grid.min_x
	var left_edge_hi := grid.min_x + edge_cols - 1
	var right_edge_lo := grid.max_x - edge_cols + 1
	var right_edge_hi := grid.max_x

	for a in attempts:
		var x: int
		if rule == "ocean_edge":
			# Pick left or right edge window
			var side := rng.randi_range(0, 1)
			if side == 0:
				x = rng.randi_range(left_edge_lo, left_edge_hi)
			else:
				x = rng.randi_range(right_edge_lo, right_edge_hi)
		else:
			x = rng.randi_range(grid.min_x + 8, grid.max_x - 8)

		var d := rng.randi_range(depth_min, depth_max)
		var z: int
		if d < C.TOPSOIL_DEPTH:
			z = grid.surface_at(x) - d
		else:
			z = C.SEA_LEVEL - d

		if z < 0 or z >= grid.height:
			continue
		if layer_ids.has(grid.layer_at(x, z)):
			return [x, z]

	return []


# Check if a tile can be placed at (x, z) for a given band.
# Conditions: in bounds; current tile in host_ids and not already this ore/gem;
# layer_depth inside band; layer_at in band layers; no 4-neighbour is a
# *different* ore/gem.
# NOTE: the hot ore-growth path inlines this test inside growth_stamp; this
# helper is kept as the readable reference for the same conditions.
static func _can_place(grid: WorldGrid, band: Dictionary, x: int, z: int, tile: int) -> bool:
	if not grid.in_bounds(x, z):
		return false
	var cur := grid.get_tile(x, z)
	if cur == tile:
		return false
	if is_ore_gem(cur) and cur != tile:
		return false
	var host_ids: Array = band.get("host_ids", [])
	if not host_ids.has(cur):
		return false
	var depth := grid.layer_depth(x, z)
	if depth < int(band.get("depth_min", 0)) or depth > int(band.get("depth_max", 0)):
		return false
	var layer_ids: Array = band.get("layer_ids", [])
	if not layer_ids.has(grid.layer_at(x, z)):
		return false
	# No 4-neighbour holds a *different* ore/gem (same type is fine).
	for d in NEIGHBORS:
		var nx := x + d.x
		var nz := z + d.y
		if not grid.in_bounds(nx, nz):
			continue
		var nt := grid.get_tile(nx, nz)
		if nt != tile and _ore_gem_set.has(nt):
			return false
	return true


# Growth brush: stamp up to `size` cells starting from (x0, z0). Returns placed count.
# Everything is inlined (raw array reads, inlined layer_at, ore/gem set and host
# histogram) — no per-cell Dictionary.get or grid method calls — so the ore
# passes stay inside their time budget (OR29). The readable _can_place above
# documents the exact test this inlines.
static func growth_stamp(grid: WorldGrid, band: Dictionary, x0: int, z0: int, size: int, seed: int, out_layout: PackedInt32Array, ore_id: String) -> int:
	var tile := int(band.get("tile_id", -1))
	if tile < 0:
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	# Band data is precomputed on the cached band dict (see bands_for_pass).
	var host_set: Dictionary = band.get("host_set", {})
	var layer_set: Dictionary = band.get("layer_set", {})
	var dmin := int(band.get("depth_min", 0))
	var dmax := int(band.get("depth_max", 0))

	var tiles := grid.tiles
	var h := grid.height
	var half_w := grid.half_width
	var surface := grid.surface
	var layer_lines := grid.layer_lines
	var lines0 := layer_lines[0]
	var nlines := layer_lines.size()
	var topsoil_depth: int = C.TOPSOIL_DEPTH
	var sea: int = C.SEA_LEVEL

	# Host histogram (OR07) fetched once per cluster, not per cell.
	if not grid.ore_stats.has(ore_id):
		grid.ore_stats[ore_id] = {"placed": 0, "clusters": 0, "dropped": 0, "hosts": {}}
	var hosts: Dictionary = grid.ore_stats[ore_id]["hosts"]

	var placed := 0
	var tries := 0
	var max_tries := 4 * size
	var cells: Array[Vector2i] = []

	# Centre cell.
	if x0 >= -half_w and x0 <= half_w - 1 and z0 >= 0 and z0 < h:
		var cx0 := x0 + half_w
		var c0 := tiles[cx0 * h + z0] - 1
		if c0 != tile and not _ore_gem_set.has(c0) and host_set.has(c0):
			var local0 := surface[cx0] - z0
			var dep0 := local0 if local0 < topsoil_depth else maxi(topsoil_depth, sea - z0)
			var lay0 := 6
			if z0 > surface[cx0]:
				lay0 = 0
			elif z0 > lines0[cx0]:
				lay0 = 1
			else:
				for li0 in range(1, nlines):
					if z0 >= layer_lines[li0][cx0]:
						lay0 = 2 + li0 - 1
						break
			if dep0 >= dmin and dep0 <= dmax and layer_set.has(lay0):
				var base0 := cx0 * h
				var blocked := false
				if x0 > -half_w:
					var a := tiles[base0 - h + z0] - 1
					if a != tile and _ore_gem_set.has(a): blocked = true
				if not blocked and x0 < half_w - 1:
					var b := tiles[base0 + h + z0] - 1
					if b != tile and _ore_gem_set.has(b): blocked = true
				if not blocked and z0 > 0:
					var c2 := tiles[base0 + z0 - 1] - 1
					if c2 != tile and _ore_gem_set.has(c2): blocked = true
				if not blocked and z0 < h - 1:
					var d2 := tiles[base0 + z0 + 1] - 1
					if d2 != tile and _ore_gem_set.has(d2): blocked = true
				if not blocked:
					hosts[c0] = int(hosts.get(c0, 0)) + 1
					tiles[base0 + z0] = tile + 1
					out_layout.append(x0); out_layout.append(z0); out_layout.append(tile)
					cells.append(Vector2i(x0, z0))
					placed += 1

	while placed < size and tries < max_tries:
		tries += 1
		if cells.is_empty():
			break
		var ci := rng.randi_range(0, cells.size() - 1)
		var cur_cell := cells[ci]
		var dir: Vector2i = NEIGHBORS[rng.randi_range(0, 3)]
		var x := cur_cell.x + dir.x
		var z := cur_cell.y + dir.y
		if x < -half_w or x > half_w - 1 or z < 0 or z >= h:
			continue
		var cx := x + half_w
		var cur := tiles[cx * h + z] - 1
		if cur == tile or _ore_gem_set.has(cur) or not host_set.has(cur):
			continue
		var local := surface[cx] - z
		var depth := local if local < topsoil_depth else maxi(topsoil_depth, sea - z)
		if depth < dmin or depth > dmax:
			continue
		var layer := 6
		if z > surface[cx]:
			layer = 0
		elif z > lines0[cx]:
			layer = 1
		else:
			for li in range(1, nlines):
				if z >= layer_lines[li][cx]:
					layer = 2 + li - 1
					break
		if not layer_set.has(layer):
			continue
		# No 4-neighbour is a different ore/gem.
		var base := cx * h
		var bad := false
		if x > -half_w:
			var a := tiles[base - h + z] - 1
			if a != tile and _ore_gem_set.has(a): bad = true
		if not bad and x < half_w - 1:
			var b := tiles[base + h + z] - 1
			if b != tile and _ore_gem_set.has(b): bad = true
		if not bad and z > 0:
			var c2 := tiles[base + z - 1] - 1
			if c2 != tile and _ore_gem_set.has(c2): bad = true
		if not bad and z < h - 1:
			var d2 := tiles[base + z + 1] - 1
			if d2 != tile and _ore_gem_set.has(d2): bad = true
		if bad:
			continue
		hosts[cur] = int(hosts.get(cur, 0)) + 1
		tiles[base + z] = tile + 1
		out_layout.append(x); out_layout.append(z); out_layout.append(tile)
		cells.append(Vector2i(x, z))
		placed += 1

	return placed




# Helper: compute a deterministic ore layout hash from grid.ore_layout.
static func ore_layout_hash(grid: WorldGrid) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(grid.ore_layout.to_byte_array())
	return ctx.finish().hex_encode()


# Helper: pick a start position for a pocket rock blob (no host check at center, worm discs do it).
static func pick_pocket_start(grid: WorldGrid, band: Dictionary, rng: RandomNumberGenerator) -> Array:
	var depth_min := int(band.get("depth_min", 0))
	var depth_max := int(band.get("depth_max", 0))
	var layer_ids: Array = band.get("layer_ids", [])

	for attempt in C.ORE_PLACE_ATTEMPTS:
		var x := rng.randi_range(grid.min_x + 8, grid.max_x - 8)
		var d := rng.randi_range(depth_min, depth_max)
		var z: int
		if d < C.TOPSOIL_DEPTH:
			z = grid.surface_at(x) - d
		else:
			z = C.SEA_LEVEL - d
		if z < 0 or z >= grid.height:
			continue
		if layer_ids.has(grid.layer_at(x, z)):
			return [x, z]
	return []


# Stamp a pocket rock blob using CaveCarver.worm sink mode.
# band: dict with tile_id, layer_ids, blob_size_min, blob_size_max, host_ids per layer
static func stamp_pocket_blob(grid: WorldGrid, band: Dictionary, rng: RandomNumberGenerator) -> int:
	var start := pick_pocket_start(grid, band, rng)
	if start.is_empty():
		return 0

	var x := float(start[0])
	var z := float(start[1])
	var size := rng.randi_range(int(band.get("blob_size_min", 10)), int(band.get("blob_size_max", 40)))
	var worm_len := maxf(1.0, float(size) / 3.0)
	var worm_seed := rng.randi()

	# Run worm in sink mode (records discs only, no carving)
	var sink := PackedFloat32Array()
	CAVE_CARVER.worm(grid, x, z, worm_len, worm_seed, CONSTANTS.CAVE_NONE,
		0, 0.0, 0.0, Vector2(1.0, 2.2), 0.0, 1.0, sink, true)

	var rock_tile := int(band.get("tile_id", -1))
	if rock_tile < 0:
		return 0

	var placed := 0
	var max_cells := int(band.get("blob_size_max", 40))
	var layer_ids: Array = band.get("layer_ids", [])
	# Per-layer host sets, cached once for the whole world (see _layer_host_sets).
	var host_sets := _layer_host_sets()
	var tiles := grid.tiles
	var h := grid.height
	var half_w := grid.half_width
	var rock_stored := rock_tile

	for d in range(0, sink.size(), 3):
		if placed >= max_cells:
			break
		var cx := roundi(sink[d])
		var cz := roundi(sink[d + 1])
		var r := sink[d + 2]
		# Layer is constant across a disc (radius <= 2.2), so sample it once.
		var layer := grid.layer_at(cx, cz)
		if not layer_ids.has(layer):
			continue
		var hs2: Dictionary = host_sets[C.LAYER_NAMES[layer]]
		var rr := r * r
		var ri := int(ceil(r))
		for dx in range(-ri, ri + 1):
			if placed >= max_cells:
				break
			var nx := cx + dx
			if nx < -half_w or nx >= half_w:
				continue
			for dz in range(-ri, ri + 1):
				if placed >= max_cells:
					break
				if dx * dx + dz * dz > rr:
					continue
				var nz := cz + dz
				if nz < 0 or nz >= h:
					continue
				var idx := (nx + half_w) * h + nz
				var cur := tiles[idx] - 1
				if cur == rock_tile or _ore_gem_set.has(cur):
					continue
				if not hs2.has(cur):
					continue
				tiles[idx] = rock_tile + 1
				placed += 1
	return placed


# Build ore_stats entry for an ore during stamping.
# grid.ore_stats[ore_id] = {placed, clusters, dropped, hosts: {tile: n}}
static func record_ore_stat(grid: WorldGrid, ore_id: String, placed: int, cur_tile: int) -> void:
	if not grid.ore_stats.has(ore_id):
		grid.ore_stats[ore_id] = {"placed": 0, "clusters": 0, "dropped": 0, "hosts": {}}
	var stats: Dictionary = grid.ore_stats[ore_id]
	stats.placed = int(stats.placed) + placed
	stats.hosts[cur_tile] = int(stats.hosts.get(cur_tile, 0)) + 1


# Record a dropped cluster (could not be placed after attempts).
static func record_dropped(grid: WorldGrid, ore_id: String) -> void:
	if not grid.ore_stats.has(ore_id):
		grid.ore_stats[ore_id] = {"placed": 0, "clusters": 0, "dropped": 0, "hosts": {}}
	grid.ore_stats[ore_id].dropped = int(grid.ore_stats[ore_id].get("dropped", 0)) + 1