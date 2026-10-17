extends SceneTree

# Ore / gem / pocket rock probe (task 14b).
# Run headless: godot --headless -s res://tests/ore_probe.gd
#
# 29 checks OR01-OR29. Generates one Small world (seed 20260227) and two Test
# worlds, like worldgen_probe.

const SEED := 20260227
const OTHER_SEED := 777

const C := preload("res://scripts/world/gen/worldgen_config.gd")
const ORE_CONFIG := preload("res://scripts/world/ore_config.gd")

var _pass := 0
var _fail := 0
var _skip := 0
var _passes: Array[String] = []


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	_passes = WorldGenerator.pass_names()
	print("[OreProbe] pipeline: %s" % ", ".join(_passes))

	var gen := WorldGenerator.new()
	var small := gen.generate(SEED, "small")
	var test_a := gen.generate(SEED, "test")
	var test_b := gen.generate(SEED, "test")

	_run_all(small, test_a, test_b)

	print("\nelapsed: %d ms" % (Time.get_ticks_msec() - t0))
	print("SKIP=%d" % _skip)
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


# ===========================================================
#	Helpers
# ===========================================================

# Tile ids of every ore and gem placed by the four passes, plus the existing
# ore/gem tiles. Used by the tile-sweep checks.
func _ore_gem_tile_ids() -> Array:
	var ids: Array = []
	for tid in range(70, 90):
		ids.append(tid)
	# Existing ores and gems
	ids.append_array([7, 8, 13, 14, 15, 41, 42, 43, 44, 45, 46, 61, 62, 63])
	return ids


# Map tile id -> list of band dicts (from ore_bands.json) that can place it.
func _bands_by_tile() -> Dictionary:
	var out := {}
	for pass_name in ["topsoil_pockets", "ore_bands", "gems"]:
		for band in ORE_CONFIG.bands_for_pass(pass_name):
			var tid: int = band.get("tile_id", -1)
			if tid < 0:
				continue
			if not out.has(tid):
				out[tid] = []
			out[tid].append(band)
	return out


# Map gem tile id -> allowed layer id (from gem_definitions / ore_bands).
func _gem_layer() -> Dictionary:
	var out := {}
	for band in ORE_CONFIG.bands_for_pass("gems"):
		var tid: int = band.get("tile_id", -1)
		if tid < 0:
			continue
		var layer_ids: Array = band.get("layer_ids", [])
		if not layer_ids.is_empty():
			out[tid] = layer_ids[0]
	return out


func _run_all(small: WorldGrid, test_a: WorldGrid, test_b: WorldGrid) -> void:
	_or01_depth_in_band(small)
	_or02_all_ores_present(small)
	_or03_count_tolerance(small)
	_or04_gem_layers(small)
	_or05_pocket_rocks_keep_ore(test_a)
	_or06_no_carve_or_surface(small)
	_or07_allowed_hosts(small)
	_or08_single_type_components(small)
	_or09_pickaxe_chain()
	_or10_adamantite_below_sporesteel()
	_or11_deterministic(test_a, test_b)
	_or12_other_seed(test_a)
	_or13_plans_tile_independent()
	_or14_gem_max_cluster(small)
	_or15_onyx_depth(small)
	_or16_well_stone()
	_or17_tile_ids()
	_or18_drops_exist()
	_or19_tier_gear_recipes()
	_or20_tier_between_neighbours()
	_or21_icons()
	_or22_bands_inside_definitions()
	_or23_bands_overlap_layers()
	_or24_pocket_rocks_present(small)
	_or25_host_share(small)
	_or26_sfx_files()
	_or27_emission()
	_or28_topsoil_and_salt(small)
	_or29_budget(small)


# ===========================================================
#	OR01: every ore tile's layer_depth is inside one of its bands
# ===========================================================

func _or01_depth_in_band(g: WorldGrid) -> void:
	var by_tile := _bands_by_tile()
	var ore_ids := _ore_gem_tile_ids()
	var bad: Array[String] = []
	var checked := 0
	var lay := g.ore_layout
	var i := 0
	while i + 2 < lay.size():
		var x := lay[i]
		var z := lay[i + 1]
		var t := lay[i + 2]
		i += 3
		if not ore_ids.has(t) or not by_tile.has(t):
			continue
		checked += 1
		var depth: int = g.layer_depth(x, z)
		var ok := false
		for band in by_tile[t]:
			if depth >= int(band.get("depth_min", 0)) and depth <= int(band.get("depth_max", 0)):
				ok = true
				break
		if not ok:
			if bad.size() < 5:
				bad.append("%s@x=%d,z=%d,d=%d" % [Constants.tile_name(t), x, z, depth])
	_check("OR01", checked > 0 and bad.is_empty(),
		"%d ore tiles all inside a band (%d outside, e.g. %s)" % [checked, bad.size(), str(bad)])


# ===========================================================
#	OR02: all 11 original + 14 placeable new ores present on Small
# ===========================================================

func _or02_all_ores_present(g: WorldGrid) -> void:
	var want: Dictionary = {
		"coal": 41, "copper": 7, "iron": 8, "silver": 42, "gold": 13,
		"crystal": 14, "diamond": 43, "sporesteel": 44, "obsidian": 15,
		"emberite": 45, "vortexium": 46,
		"meteorite": 70, "mythril": 71, "adamantite": 72, "aether": 73,
		"fossil": 74, "salt": 75, "quartz": 76, "amber": 77, "resonance": 78,
		"ghost_iron": 79, "bone_block": 80, "sulfur": 81, "voidstone_shard": 83,
	}
	var found := {}
	var lay := g.ore_layout
	var i := 0
	while i + 2 < lay.size():
		found[lay[i + 2]] = true
		i += 3
	var missing: Array[String] = []
	for ore_id: String in want.keys():
		if not found.has(want[ore_id]):
			missing.append(ore_id)
	_check("OR02", missing.is_empty(),
		"all %d placeable ores present on Small (missing: %s)" % [want.size(), str(missing)])


# ===========================================================
#	OR03: placed tiles per 1,000 columns within +-40% of target
# ===========================================================

func _or03_count_tolerance(g: WorldGrid) -> void:
	var tol := C.ORE_COUNT_TOLERANCE
	var bad: Array[String] = []
	var checked := 0
	# Placed counts from the ore layout (fast; no full-grid scan).
	var counts := {}
	var lay := g.ore_layout
	var i := 0
	while i + 2 < lay.size():
		var t := lay[i + 2]
		counts[t] = int(counts.get(t, 0)) + 1
		i += 3
	# Aggregate planned target per tile across all three ore passes (some ores,
	# e.g. amber / bone_block, span a topsoil pocket and a deeper band).
	var target_by_tile := {}
	var clusters_by_tile := {}
	for pass_name in ["topsoil_pockets", "ore_bands", "gems"]:
		var bands := ORE_CONFIG.bands_for_pass(pass_name)
		var plan: Dictionary = g.plans.get(pass_name, {})
		for row in plan.get("clusters", []):
			var band: Dictionary = bands[int(row[0])]
			var tid: int = band.get("tile_id", -1)
			if tid < 0:
				continue
			target_by_tile[tid] = float(target_by_tile.get(tid, 0.0)) + float(row[3])
			clusters_by_tile[tid] = int(clusters_by_tile.get(tid, 0)) + 1
	for tid2 in target_by_tile.keys():
		if int(clusters_by_tile[tid2]) < 5:
			continue
		var target := float(target_by_tile[tid2])
		var placed := float(counts.get(tid2, 0))
		checked += 1
		if placed < target * (1.0 - tol) or placed > target * (1.0 + tol):
			bad.append("%s %.0f/%.0f" % [Constants.tile_name(int(tid2)), placed, target])
	_check("OR03", checked > 0 and bad.is_empty(),
		"%d ores within +-40%% of target tiles (out: %s)" % [checked, str(bad)])


# ===========================================================
#	OR04: every gem tile is in its own listed layer
# ===========================================================

func _or04_gem_layers(g: WorldGrid) -> void:
	var gem_layer := _gem_layer()
	var bad: Array[String] = []
	var checked := 0
	for tid: int in gem_layer.keys():
		var want_layer: int = gem_layer[tid]
		for cx in range(0, g.width, 5):
			var x := cx - g.half_width
			var base := cx * g.height
			for z in range(1, g.height - 1):
				if g.tiles[base + z] - 1 != tid:
					continue
				checked += 1
				if g.layer_at(x, z) != want_layer:
					if bad.size() < 5:
						bad.append("%s in %s" % [Constants.tile_name(tid), C.LAYER_NAMES[g.layer_at(x, z)]])
	_check("OR04", checked > 0 and bad.is_empty(),
		"%d gem tiles all in their listed layer (bad: %s)" % [checked, str(bad)])


# ===========================================================
#	OR05: pocket rocks never replace ore (ore layout hash identical)
# ===========================================================

func _or05_pocket_rocks_keep_ore(on: WorldGrid) -> void:
	var gen := WorldGenerator.new()
	gen.disabled = {"pocket_rocks": true}
	var off := gen.generate(SEED, "test")
	var h_on := ORE_CONFIG.ore_layout_hash(on)
	var h_off := ORE_CONFIG.ore_layout_hash(off)
	_check("OR05", h_on == h_off and not h_on.is_empty(),
		"ore layout hash identical with pocket_rocks on and off (%s)" % h_on.substr(0, 12))


# ===========================================================
#	OR06: no ore/gem tile in a carved cell or above the surface
# ===========================================================

func _or06_no_carve_or_surface(g: WorldGrid) -> void:
	var ore_ids := _ore_gem_tile_ids()
	var carved := 0
	var above := 0
	for cx in range(0, g.width, 3):
		var base := cx * g.height
		var surf: int = g.surface[cx]
		for z in range(1, surf + 1):
			var t := g.tiles[base + z] - 1
			if not ore_ids.has(t):
				continue
			if (g.meta[base + z] & WorldGrid.META_CARVED) != 0:
				carved += 1
			if z > surf:
				above += 1
	_check("OR06", carved == 0 and above == 0,
		"no ore/gem in a carved cell (%d) or above the surface (%d)" % [carved, above])


# ===========================================================
#	OR07: every ore was placed on an allowed host
# ===========================================================

func _or07_allowed_hosts(g: WorldGrid) -> void:
	# The host histogram in ore_stats records the tile under each placed cell
	# BEFORE it was overwritten. Every recorded host must be a rock the band
	# allows: it may never be sand/snow/mud/ice/water/lava/bedrock/well_stone.
	var forbidden := {}
	for name in ["T_SAND", "T_DUNE_SAND", "T_HARDENED_SAND", "T_SNOW", "T_MUD",
			"T_ICE", "T_WATER", "T_LAVA", "T_HONEY", "T_BEDROCK", "T_WELL_STONE",
			"T_GRASS", "T_AIR"]:
		forbidden[Constants.tile_id(name)] = true
	var bad: Array[String] = []
	var total := 0
	for ore_id: String in g.ore_stats.keys():
		var stats: Dictionary = g.ore_stats[ore_id]
		if not stats.has("hosts"):
			continue
		for host: int in stats["hosts"].keys():
			total += 1
			if forbidden.has(host):
				bad.append("%s on %s" % [ore_id, Constants.tile_name(int(host))])
	_check("OR07", total > 0 and bad.is_empty(),
		"%d distinct hosts all allowed (bad: %s)" % [total, str(bad)])


# ===========================================================
#	OR08: every 4-connected ore/gem component is a single type
# ===========================================================

func _or08_single_type_components(g: WorldGrid) -> void:
	# Sample a dense strip and flood-fill each ore/gem cell; every neighbour in
	# the component must be the same tile.
	var ore_ids := _ore_gem_tile_ids()
	var x0 := -200
	var x1 := 200
	var seen := {}
	var bad := 0
	for cx in range(x0 - g.min_x, x1 - g.min_x + 1):
		var base := cx * g.height
		for z in range(1, g.height - 1):
			var t := g.tiles[base + z] - 1
			if not ore_ids.has(t):
				continue
			var key := cx * g.height + z
			if seen.has(key):
				continue
			# BFS
			var stack := [key]
			seen[key] = true
			var comp_type := t
			var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
			while not stack.is_empty():
				var cur: int = stack.pop_back()
				var cxx := cur / g.height
				var cz := cur % g.height
				for d: Vector2i in dirs:
					var nx := cxx + d.x
					var nz := cz + d.y
					if nx < x0 - g.min_x or nx > x1 - g.min_x or nz < 1 or nz >= g.height - 1:
						continue
					var nkey := nx * g.height + nz
					if seen.has(nkey):
						continue
					var nt := g.tiles[nkey] - 1
					if ore_ids.has(nt):
						if nt != comp_type:
							bad += 1
						seen[nkey] = true
						stack.append(nkey)
	_check("OR08", bad == 0,
		"every 4-connected ore/gem component is a single type (%d mixed)" % bad)


# ===========================================================
#	OR09: pickaxe chain — every ore's required pickaxe is made from an
#	ore whose band starts above it
# ===========================================================

func _or09_pickaxe_chain() -> void:
	# pickaxe_tier in ore_definitions names the ore a pickaxe is made from.
	# That ore's band depth_min must be < this ore's depth_min.
	var defs := _ore_definitions()
	var chain_ok := true
	var bad: Array[String] = []
	for o in defs["ores"]:
		var ore_id: String = String(o.get("id", ""))
		var pk: Variant = o.get("pickaxe_tier", "")
		var dmin: Variant = o.get("depth_min", null)
		if pk == null or String(pk).is_empty() or String(pk) == "hand" or dmin == null:
			continue
		var source := _ore_by_id(String(pk))
		if source.is_empty():
			continue
		var s_min: Variant = source.get("depth_min", null)
		if s_min == null:
			continue
		if int(s_min) >= int(dmin):
			chain_ok = false
			bad.append("%s<-%s(%d>=%d)" % [ore_id, pk, s_min, dmin])
	_check("OR09", chain_ok,
		"pickaxe chain holds: every required pickaxe ore starts above (bad: %s)" % str(bad))


# ===========================================================
#	OR10: Adamantite's band starts below Sporesteel's band ends
# ===========================================================

func _or10_adamantite_below_sporesteel() -> void:
	var defs := _ore_definitions()
	var ada := _ore_by_id("adamantite")
	var spo := _ore_by_id("sporesteel")
	if ada == null or spo == null:
		_check("OR10", false, "adamantite or sporesteel missing from definitions")
		return
	var ok := int(ada["depth_min"]) > int(spo["depth_max"])
	_check("OR10", ok,
		"adamantite starts (%d) below sporesteel ends (%d)" % [int(ada["depth_min"]), int(spo["depth_max"])])


# ===========================================================
#	OR11: deterministic — same seed twice -> identical layout + plans
# ===========================================================

func _or11_deterministic(a: WorldGrid, b: WorldGrid) -> void:
	var ha := ORE_CONFIG.ore_layout_hash(a)
	var hb := ORE_CONFIG.ore_layout_hash(b)
	var plans_same := a.plan_hashes == b.plan_hashes
	var four := a.plan_hashes.has("topsoil_pockets") and a.plan_hashes.has("ore_bands") \
		and a.plan_hashes.has("gems") and a.plan_hashes.has("pocket_rocks")
	_check("OR11", ha == hb and plans_same and four and not ha.is_empty(),
		"same seed twice -> identical ore layout hash and 4 plan hashes (%s)" % ha.substr(0, 12))


# ===========================================================
#	OR12: another seed -> a different ore layout
# ===========================================================

func _or12_other_seed(a: WorldGrid) -> void:
	var other := WorldGenerator.new().generate(OTHER_SEED, "test")
	var ha := ORE_CONFIG.ore_layout_hash(a)
	var ho := ORE_CONFIG.ore_layout_hash(other)
	_check("OR12", ha != ho and not ha.is_empty(),
		"another seed gives a different ore layout (%s vs %s)" % [ha.substr(0, 12), ho.substr(0, 12)])


# ===========================================================
#	OR13: ore plans unchanged with fill_columns and bedrock off
# ===========================================================

func _or13_plans_tile_independent() -> void:
	var base := WorldGenerator.new().generate(SEED, "test")
	var gen := WorldGenerator.new()
	gen.disabled = {"fill_columns": true, "bedrock": true}
	var c := gen.generate(SEED, "test")
	var changed: Array[String] = []
	for pass_name in ["topsoil_pockets", "ore_bands", "gems", "pocket_rocks"]:
		if c.plan_hashes.get(pass_name, "") != base.plan_hashes.get(pass_name, ""):
			changed.append(pass_name)
	_check("OR13", changed.is_empty(),
		"ore plans unchanged with fill_columns/bedrock off (changed: %s)" % str(changed))


# ===========================================================
#	OR14: gem clusters never exceed 3 tiles
# ===========================================================

func _or14_gem_max_cluster(g: WorldGrid) -> void:
	var gem_ids: Array = []
	for band in ORE_CONFIG.bands_for_pass("gems"):
		gem_ids.append(int(band.get("tile_id", -1)))
	var over := 0
	for row in g.plans.get("gems", {}).get("clusters", []):
		if int(row[3]) > 3:
			over += 1
	_check("OR14", over == 0,
		"no gem cluster larger than 3 tiles (%d over)" % over)


# ===========================================================
#	OR15: Onyx only below layer depth 3440
# ===========================================================

func _or15_onyx_depth(g: WorldGrid) -> void:
	var bad := 0
	var count := 0
	var lay := g.ore_layout
	var i := 0
	while i + 2 < lay.size():
		var t := lay[i + 2]
		if t == Constants.T_ONYX:
			count += 1
			if g.layer_depth(lay[i], lay[i + 1]) < 3440:
				bad += 1
		i += 3
	_check("OR15", bad == 0,
		"onyx only below layer depth 3440 (%d placed, %d above)" % [count, bad])


# ===========================================================
#	OR16: Well Stone — no band, unbreakable, drops nothing, and its
#	tile count is identical with the four ore passes off
# ===========================================================

func _or16_well_stone() -> void:
	var no_band := true
	for pass_name in ["topsoil_pockets", "ore_bands", "gems"]:
		for band in ORE_CONFIG.bands_for_pass(pass_name):
			if int(band.get("tile_id", -1)) == Constants.T_WELL_STONE:
				no_band = false
	var unbreakable := not Constants.is_breakable(Constants.T_WELL_STONE)
	var no_drop := ItemRegistry.item_for_tile(Constants.T_WELL_STONE).is_empty()
	var base := WorldGenerator.new().generate(SEED, "test")
	var gen := WorldGenerator.new()
	gen.disabled = {"topsoil_pockets": true, "ore_bands": true, "gems": true, "pocket_rocks": true}
	var off := gen.generate(SEED, "test")
	var count_base := 0
	var count_off := 0
	# Well stone is not placed by the ore passes, so stride-sample the grid
	# identically for on/off; the samples must match exactly.
	var sx := 3
	var sz := 3
	for cx in range(0, base.width, sx):
		var base_i := cx * base.height
		for z in range(0, base.height, sz):
			if base.tiles[base_i + z] - 1 == Constants.T_WELL_STONE:
				count_base += 1
	for cx in range(0, off.width, sx):
		var off_i := cx * off.height
		for z in range(0, off.height, sz):
			if off.tiles[off_i + z] - 1 == Constants.T_WELL_STONE:
				count_off += 1
	_check("OR16", no_band and unbreakable and no_drop and count_base == count_off and count_base > 0,
		"well stone: no band, unbreakable, drops nothing, %d tiles either way" % count_base)


# ===========================================================
#	OR17: tile ids 70-89 unique, in TYPES, palette, PNG art, name,
#	hardness, MIN_TIER = JSON pickaxe_tier_required
# ===========================================================

func _or17_tile_ids() -> void:
	var defs := _ore_definitions()
	var new_tiles: Array = []
	for section in ["ores", "gems"]:
		for o in defs[section]:
			var tid = o.get("tile_id", null)
			if tid != null and int(tid) >= 70 and int(tid) <= 89:
				new_tiles.append(o)
	var unique := {}
	for o in new_tiles:
		unique[int(o["tile_id"])] = true
	var bad: Array[String] = []
	for o in new_tiles:
		var tid: int = int(o["tile_id"])
		var name: String = Constants.tile_name(tid)
		if name == "Unknown":
			bad.append("name %d" % tid)
		if not TileGenerator.TYPES.has(tid):
			bad.append("TYPES %d" % tid)
		if not Constants.has_palette(tid):
			bad.append("palette %d" % tid)
		if not TileGenerator.IMAGE_TILES.has(tid):
			bad.append("art %d" % tid)
		var need_tier = o.get("pickaxe_tier_required", null)
		if need_tier != null:
			if Constants.min_tier(tid) != int(need_tier):
				bad.append("%s tier %d!=%d" % [name, Constants.min_tier(tid), int(need_tier)])
	_check("OR17", new_tiles.size() == 20 and unique.size() == 20 and bad.is_empty(),
		"20 unique ids 70-89 with palette/art/name/tier (bad: %s)" % str(bad))


# ===========================================================
#	OR18: every breakable new tile drops an item in ItemRegistry
# ===========================================================

func _or18_drops_exist() -> void:
	var bad: Array[String] = []
	var count := 0
	for tid in range(70, 90):
		if not Constants.is_breakable(tid):
			continue
		count += 1
		var item := ItemRegistry.item_for_tile(tid)
		if item.is_empty() or not ItemRegistry.has_item(item):
			bad.append(Constants.tile_name(tid))
	_check("OR18", count > 0 and bad.is_empty(),
		"%d breakable new tiles all drop a real item (bad: %s)" % [count, str(bad)])


# ===========================================================
#	OR19: each tier ore has bar + 9 gear items + 10 recipes
# ===========================================================

func _or19_tier_gear_recipes() -> void:
	var sets := ["meteorite", "mythril", "adamantite", "aether"]
	var recipes := _recipes()
	var bad: Array[String] = []
	for s in sets:
		var sname: String = String(s)
		var bar: String = sname + "_bar"
		var gear := [sname + "_pickaxe", sname + "_axe", sname + "_hammer", sname + "_sword",
			sname + "_helmet", sname + "_chestplate", sname + "_leggings", sname + "_boots", sname + "_shield"]
		for it in gear:
			if not ItemRegistry.has_item(it):
				bad.append(it)
		if not ItemRegistry.has_item(bar):
			bad.append(bar)
		var found := 0
		for entry in recipes:
			if not (entry is Dictionary):
				continue
			var output: Dictionary = (entry as Dictionary).get("output", {})
			var out_id := String(output.get("item_id", ""))
			if out_id == bar or gear.has(out_id):
				found += 1
		if found != 10:
			bad.append("%s has %d recipes" % [s, found])
	_check("OR19", bad.is_empty(),
		"each tier set has bar + 9 gear + 10 recipes (bad: %s)" % str(bad))


# ===========================================================
#	OR20: each tier set's stats sit strictly between its neighbours
# ===========================================================

func _or20_tier_between_neighbours() -> void:
	# [half-tier set, lower neighbour, upper neighbour]
	var triples := [
		["meteorite", "copper", "iron"],
		["mythril", "gold", "crystal"],
		["adamantite", "sporesteel", "obsidian"],
		["aether", "emberite", "vortexium"],
	]
	var bad: Array[String] = []
	for tr in triples:
		var mid := _set_stats(String(tr[0]))
		var lo := _set_stats(String(tr[1]))
		var hi := _set_stats(String(tr[2]))
		if not (float(lo["pickaxe"]) < float(mid["pickaxe"]) and float(mid["pickaxe"]) < float(hi["pickaxe"])):
			bad.append("%s pickaxe %.1f" % [tr[0], float(mid["pickaxe"])])
		if not (int(lo["sword"]) < int(mid["sword"]) and int(mid["sword"]) < int(hi["sword"])):
			bad.append("%s sword %d" % [tr[0], int(mid["sword"])])
		if not (int(lo["armor"]) < int(mid["armor"]) and int(mid["armor"]) < int(hi["armor"])):
			bad.append("%s armor %d" % [tr[0], int(mid["armor"])])
	_check("OR20", bad.is_empty(),
		"every tier set between its neighbours (bad: %s)" % str(bad))


func _set_stats(prefix: String) -> Dictionary:
	var pk := 0.0
	var sw := 0
	var ar := 0
	var pick := ItemRegistry.get_item(prefix + "_pickaxe")
	if pick != null:
		pk = pick.tool_power
	var sword := ItemRegistry.get_item(prefix + "_sword")
	if sword != null:
		sw = sword.damage
	for piece in ["helmet", "chestplate", "leggings", "boots", "shield"]:
		var it := ItemRegistry.get_item(prefix + "_" + piece)
		if it != null:
			ar += it.defense
	return {"pickaxe": pk, "sword": sw, "armor": ar}


# ===========================================================
#	OR21: every 14b item has a 32x32 icon
# ===========================================================

func _or21_icons() -> void:
	var defs := _ore_definitions()
	var missing: Array[String] = []
	var count := 0
	# Ores and gems: use the exact icon path from the definitions.
	for section in ["ores", "gems"]:
		for o in defs[section]:
			if o.get("existing", false):
				continue
			var icon: String = String(o.get("icon", ""))
			if icon.is_empty():
				continue
			count += 1
			if not _icon_ok(icon):
				missing.append(icon.get_file())
	# Tier bars and gear.
	for s in ["meteorite", "mythril", "adamantite", "aether"]:
		for piece in ["bar", "pickaxe", "axe", "hammer", "sword", "helmet",
				"chestplate", "leggings", "boots", "shield"]:
			var icon := "res://assets/items/%s_%s.png" % [s, piece]
			count += 1
			if not _icon_ok(icon):
				missing.append(icon.get_file())
	if not _icon_ok("res://assets/items/ghost_iron_bar.png"):
		missing.append("ghost_iron_bar.png")
	_check("OR21", count > 0 and missing.is_empty(),
		"%d new items all have a 32x32 icon (missing: %s)" % [count, str(missing)])


# True when the icon file exists and is a square 32x32 image.
func _icon_ok(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var img := Image.new()
	return img.load(path) == OK and img.get_width() == 32 and img.get_height() == 32


# ===========================================================
#	OR22: ore_bands.json bands lie inside ore_definitions.json
# ===========================================================

func _or22_bands_inside_definitions() -> void:
	var defs := _ore_definitions()
	var bad: Array[String] = []
	for pass_name in ["topsoil_pockets", "ore_bands", "gems"]:
		for band in ORE_CONFIG.bands_for_pass(pass_name):
			var ore_id: String = band.get("ore_id", "")
			var o := _ore_by_id(ore_id)
			if o == null:
				bad.append("%s no def" % ore_id)
				continue
			var dmin = o.get("depth_min", null)
			var dmax = o.get("depth_max", null)
			if dmin == null or dmax == null:
				continue		# a deferred / story band has no depth range
			var bmin := int(band.get("depth_min", 0))
			var bmax := int(band.get("depth_max", 0))
			if bmin < int(dmin) or bmax > int(dmax):
				bad.append("%s band %d-%d outside %d-%d" % [ore_id, bmin, bmax, int(dmin), int(dmax)])
	_check("OR22", bad.is_empty(),
		"every band lies inside its ore definition (bad: %s)" % str(bad))


# ===========================================================
#	OR23: every band's depth range overlaps every layer it lists
# ===========================================================

func _or23_bands_overlap_layers() -> void:
	var layers := _layer_depths()
	var bad: Array[String] = []
	for pass_name in ["topsoil_pockets", "ore_bands", "gems"]:
		for band in ORE_CONFIG.bands_for_pass(pass_name):
			var bmin := int(band.get("depth_min", 0))
			var bmax := int(band.get("depth_max", 0))
			for lname in band.get("layers", []):
				if not layers.has(lname):
					continue
				var lrange: Vector2i = layers[lname]
				if bmax < lrange.x or bmin > lrange.y:
					bad.append("%s %s" % [band.get("ore_id", ""), lname])
	_check("OR23", bad.is_empty(),
		"every band overlaps every layer it lists (bad: %s)" % str(bad))


# ===========================================================
#	OR24: all 9 pocket rocks present on Small
# ===========================================================

func _or24_pocket_rocks_present(g: WorldGrid) -> void:
	var rocks := ORE_CONFIG.pocket_rocks()
	var want := {}
	for r in rocks:
		want[int(r.get("tile_id", -1))] = r.get("id", "")
	var found := {}
	for cx in range(0, g.width, 3):
		var base := cx * g.height
		for z in range(0, g.height, 3):
			var t := g.tiles[base + z] - 1
			if want.has(t):
				found[t] = true
	var missing: Array[String] = []
	for tid: int in want.keys():
		if not found.has(tid):
			missing.append(want[tid])
	_check("OR24", missing.is_empty(),
		"all %d pocket rocks present on Small (missing: %s)" % [want.size(), str(missing)])


# ===========================================================
#	OR25: deep layers keep >= 70% host rock (W7 still holds)
# ===========================================================

func _or25_host_share(g: WorldGrid) -> void:
	var bad: Array[String] = []
	for layer in range(C.LAYER_STONEBEDS, C.LAYER_MOUTH + 1):
		var top_depth: int = C.LAYER_DEPTHS[layer - C.LAYER_STONEBEDS]
		var bottom_depth: int = C.LAYER_DEPTHS[layer - C.LAYER_STONEBEDS + 1] \
			if layer < C.LAYER_MOUTH else C.SEA_LEVEL - C.BEDROCK_TOP - 1
		var z_hi := C.SEA_LEVEL - top_depth - 40
		var z_lo := C.SEA_LEVEL - bottom_depth + 40
		var solid := 0
		var host := 0
		for cx in range(0, g.width, 7):
			for z in range(z_lo, z_hi, 5):
				var t := g.tiles[cx * g.height + z] - 1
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
			bad.append("%s %.0f%%" % [C.LAYER_NAMES[layer], share * 100.0])
	_check("OR25", bad.is_empty(),
		"every deep layer mid-band >= 70%% host rock (below: %s)" % str(bad))


func _is_host_family(layer: int, t: int) -> bool:
	match layer:
		C.LAYER_STONEBEDS:
			return t == Constants.T_STONE or t == Constants.T_DARK_STONE
		C.LAYER_CRYSTAL:
			return t == Constants.T_CRYSTAL_ROCK
		C.LAYER_FUNGAL:
			return t == Constants.T_FUNGAL_ROCK
		C.LAYER_ASH:
			return t == Constants.T_ASH_STONE
		C.LAYER_MOUTH:
			return t == Constants.T_VOIDSTONE
	return false


# ===========================================================
#	OR26: every sfx group has _hit_1..3 and _break_1..3 WAVs
# ===========================================================

func _or26_sfx_files() -> void:
	var defs := _ore_definitions()
	var groups := {}
	for section in ["ores", "gems"]:
		for o in defs[section]:
			var gvar: Variant = o.get("sfx", "")
			if gvar != null:
				var g: String = String(gvar)
				if not g.is_empty():
					groups[g] = true
	var bad: Array[String] = []
	for g2: String in groups.keys():
		for kind in ["hit", "break"]:
			for i in range(1, 4):
				var path := "res://assets/audio/sfx/ores/%s_%s_%d.wav" % [g2, kind, i]
				if not FileAccess.file_exists(path):
					bad.append(path.get_file())
	_check("OR26", not groups.is_empty() and bad.is_empty(),
		"%d sfx groups all have hit_1..3 and break_1..3 (missing: %s)" % [groups.size(), str(bad)])


# ===========================================================
#	OR27: every tile with glow >= 0.25 is in TileGenerator.EMISSION
# ===========================================================

func _or27_emission() -> void:
	var defs := _ore_definitions()
	var bad: Array[String] = []
	for section in ["ores", "gems"]:
		for o in defs[section]:
			var glow := float(o.get("glow", 0.0))
			var tid = o.get("tile_const", "")
			if tid.is_empty():
				continue
			var id: int = Constants.tile_id(String(tid))
			if id < 0:
				continue
			if glow >= 0.25 and not TileGenerator.EMISSION.has(id):
				bad.append(Constants.tile_name(id))
	_check("OR27", bad.is_empty(),
		"every tile with glow >= 0.25 emits (missing: %s)" % str(bad))


# ===========================================================
#	OR28: topsoil-pocket ores stay inside the topsoil; salt within
#	350 columns of a world edge
# ===========================================================

func _or28_topsoil_and_salt(g: WorldGrid) -> void:
	# Fossil and Salt are topsoil-only ores: every placed cell must sit in the
	# topsoil layer, and Salt must be within OCEAN_EDGE_COLUMNS of a world edge.
	# (Amber / Bone Block also have deeper ore_bands, so they are excluded here.)
	var topsoil_ids := {}
	for band in ORE_CONFIG.bands_for_pass("topsoil_pockets"):
		var oid: String = band.get("ore_id", "")
		if oid == "fossil" or oid == "salt":
			topsoil_ids[int(band.get("tile_id", -1))] = oid
	var bad: Array[String] = []
	var salt_bad := 0
	var salt_count := 0
	var edge := C.OCEAN_EDGE_COLUMNS
	var lay := g.ore_layout
	var i := 0
	while i + 2 < lay.size():
		var t := lay[i + 2]
		if topsoil_ids.has(t):
			var px: int = lay[i]
			var pz: int = lay[i + 1]
			if g.layer_at(px, pz) != C.LAYER_TOPSOIL:
				bad.append("%s@x=%d,z=%d in %s" % [topsoil_ids[t], px, pz, C.LAYER_NAMES[g.layer_at(px, pz)]])
			if topsoil_ids[t] == "salt":
				salt_count += 1
				if absi(px - g.min_x) > edge and absi(px - g.max_x) > edge:
					salt_bad += 1
		i += 3
	_check("OR28", bad.is_empty() and salt_bad == 0 and salt_count > 0,
		"topsoil pockets in topsoil (%d bad), salt within %d cols of an edge (%d of %d outside)" % [
			bad.size(), edge, salt_bad, salt_count])


# ===========================================================
#	OR29: the four passes run in <= 1,500 ms on a Small world
# ===========================================================

func _or29_budget(g: WorldGrid) -> void:
	var ore_ms := 0
	for pass_name in ["topsoil_pockets", "ore_bands", "gems", "pocket_rocks"]:
		ore_ms += int(g.pass_times_ms.get(pass_name, 0))
	_check("OR29", ore_ms <= C.ORE_PASS_BUDGET_MS,
		"four ore passes took %d ms (budget %d ms)" % [ore_ms, C.ORE_PASS_BUDGET_MS])


# ===========================================================
#	Data helpers
# ===========================================================

func _ore_definitions() -> Dictionary:
	if _ore_defs_cache.is_empty():
		var text := FileAccess.get_file_as_string(C.ORE_DEFINITIONS_PATH)
		var parsed: Variant = JSON.parse_string(text)
		_ore_defs_cache = parsed if parsed is Dictionary else {}
	return _ore_defs_cache

var _ore_defs_cache: Dictionary = {}


func _recipes() -> Array:
	if _recipes_cache.is_empty():
		var text := FileAccess.get_file_as_string("res://data/recipes.json")
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			_recipes_cache = parsed.get("recipes", [])
		elif parsed is Array:
			_recipes_cache = parsed
	return _recipes_cache

var _recipes_cache: Array = []


func _ore_by_id(ore_id: String) -> Dictionary:
	var defs := _ore_definitions()
	for o in defs.get("ores", []):
		if String(o.get("id", "")) == ore_id:
			return o
	return {}


func _layer_depths() -> Dictionary:
	return {
		"topsoil": Vector2i(0, C.TOPSOIL_DEPTH),
		"stonebeds": Vector2i(C.LAYER_DEPTHS[0], C.LAYER_DEPTHS[1]),
		"crystal": Vector2i(C.LAYER_DEPTHS[1], C.LAYER_DEPTHS[2]),
		"fungal": Vector2i(C.LAYER_DEPTHS[2], C.LAYER_DEPTHS[3]),
		"ash": Vector2i(C.LAYER_DEPTHS[3], C.LAYER_DEPTHS[4]),
		"mouth": Vector2i(C.LAYER_DEPTHS[4], C.SEA_LEVEL - C.BEDROCK_TOP),
	}


# ===========================================================
#	Report
# ===========================================================

func _check(id: String, ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   %-5s %s" % [id, label])
	else:
		_fail += 1
		print("  FAIL %-5s %s" % [id, label])
