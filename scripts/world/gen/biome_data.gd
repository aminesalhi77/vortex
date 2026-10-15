class_name BiomeData
extends RefCounted

# ============================================================
#	data/biomes.json, loaded once (tasks 14c/14d)
# ============================================================
#	Every biome (surface, sky, root, region, pocket, set piece) is one entry.
#	`num` is what the world stores (WorldGrid.biome, WorldGrid.biome_cells):
#	append-only, never renumbered. Tiles are named by their Constants const
#	("T_SAND") and resolved here, so tile ids still live only in Constants
#	(the 14b rule, D14b-4).
#
#	Pure data, no nodes: safe on the world-generation worker thread. Loaded
#	lazily on first use; reload() is for tests that edit the file.
# ============================================================

static var _loaded: bool = false
static var _doc: Dictionary = {}
static var _by_id: Dictionary = {}		# id -> entry
static var _by_num: Dictionary = {}		# num -> entry
static var _convertible: PackedByteArray = PackedByteArray()	# 256, indexed by tile + 1


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var path := WorldGenConfig.BIOMES_PATH
	if not FileAccess.file_exists(path):
		push_error("[BiomeData] %s is missing" % path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("[BiomeData] %s is not a JSON object" % path)
		return
	_doc = parsed
	var list: Array = _doc.get("biomes", [])
	for v: Variant in list:
		var e: Dictionary = v
		_by_id[str(e["id"])] = e
		_by_num[int(e["num"])] = e
	_convertible = PackedByteArray()
	_convertible.resize(256)
	for n: Variant in _doc.get("convertible", []):
		var t: int = tile(str(n))
		if t >= 0:
			_convertible[t + 1] = 1


static func reload() -> void:
	_loaded = false
	_doc = {}
	_by_id.clear()
	_by_num.clear()
	_ensure()


static func doc() -> Dictionary:
	_ensure()
	return _doc


static func all() -> Array:
	_ensure()
	return _doc.get("biomes", [])


static func has(id: String) -> bool:
	_ensure()
	return _by_id.has(id)


static func by_id(id: String) -> Dictionary:
	_ensure()
	var e: Variant = _by_id.get(id, {})
	return e


static func by_num(num: int) -> Dictionary:
	_ensure()
	var e: Variant = _by_num.get(num, {})
	return e


static func num_of(id: String) -> int:
	var e := by_id(id)
	return int(e.get("num", WorldGenConfig.BIOME_NONE))


static func id_of(num: int) -> String:
	var e := by_num(num)
	return str(e.get("id", ""))


# Entries of one kind ("surface", "sky", "root", "region", "pocket",
# "set_piece"), in num order, so every loop over them is deterministic.
static func of_kind(kind: String) -> Array[Dictionary]:
	_ensure()
	var out: Array[Dictionary] = []
	var nums: Array = _by_num.keys()
	nums.sort()
	for n: Variant in nums:
		var e: Dictionary = _by_num[n]
		if str(e.get("kind", "")) == kind:
			out.append(e)
	return out


# A Constants tile name ("T_SAND") -> id. Unknown names are an error, never a
# silent air tile.
static func tile(name: String) -> int:
	if name.is_empty():
		return Constants.T_AIR
	var t := Constants.tile_id(name)
	if t < 0 and name != "T_AIR":
		push_error("[BiomeData] unknown tile name '%s' in biomes.json" % name)
	return t


# A weighted mix [["T_SAND", 0.6], ["T_SANDSTONE", 0.4]] as a 256-entry table:
# lut[b] is the tile for a dither byte b. One array read per tile at stamp time
# instead of a weighted pick. Empty mix -> empty table.
static func mix_lut(mix: Array) -> PackedInt32Array:
	var lut := PackedInt32Array()
	if mix.is_empty():
		return lut
	lut.resize(256)
	var total := 0.0
	for m: Variant in mix:
		total += float((m as Array)[1])
	var acc := 0.0
	var b := 0
	for i in mix.size():
		var m: Array = mix[i]
		acc += float(m[1]) / maxf(total, 0.0001)
		var until := 256 if i == mix.size() - 1 else clampi(roundi(acc * 256.0), 0, 256)
		var t := tile(str(m[0]))
		while b < until:
			lut[b] = t
			b += 1
	return lut


# 256 bytes indexed by (tile + 1): 1 where biome conversion may replace the
# tile (host rocks, plain soil, 14b pocket rocks). Ores, gems, deposits,
# liquids, well_stone, bedrock and air are 0.
static func convertible() -> PackedByteArray:
	_ensure()
	return _convertible


static func cave_style(name: String) -> Dictionary:
	_ensure()
	var styles: Dictionary = _doc.get("cave_styles", {})
	var s: Variant = styles.get(name, styles.get("standard", {}))
	return s


# How many of a surface/sky biome a world of this size gets.
static func count_for(e: Dictionary, size_name: String) -> int:
	var c: Dictionary = {}
	if e.has("layout"):
		c = (e["layout"] as Dictionary).get("count", {})
	elif e.has("sky"):
		c = (e["sky"] as Dictionary).get("count", {})
	elif e.has("set_piece"):
		c = (e["set_piece"] as Dictionary).get("count", {})
	return int(c.get(size_name, c.get("medium", 0)))


# Biome widths in biomes.json are Medium tiles; every size scales them.
static func width_scale(grid_width: int) -> float:
	return float(grid_width) / WorldGenConfig.BIOME_REF_WIDTH


# Ore bias of a biome for one ore id (data/ore_bands.json "ore"); 1.0 if none.
static func ore_bias(num: int, ore_id: String) -> float:
	var e := by_num(num)
	var b: Dictionary = e.get("ore_bias", {})
	return float(b.get(ore_id, 1.0))


# Every tile a biome places on purpose (root blocks, region feature tiles and
# cores, pocket shell/core, rift veins), as a set of tile ids. worldgen_probe W7
# and ore_probe OR25 count these as "host rock" inside that biome (task 14d).
static var _signature: Dictionary = {}


static func is_signature(num: int, t: int) -> bool:
	if num == WorldGenConfig.BIOME_NONE:
		return false
	if not _signature.has(num):
		var out := {}
		var e := by_num(num)
		var mixes: Array = []
		var kind := str(e.get("kind", ""))
		if kind == "root":
			mixes.append((e["root"] as Dictionary)["blocks"])
		if kind == "pocket":
			mixes.append((e["pocket"] as Dictionary)["shell"])
			mixes.append((e["pocket"] as Dictionary)["core"])
		if kind == "set_piece" and (e["set_piece"] as Dictionary).has("veins"):
			mixes.append((e["set_piece"] as Dictionary)["veins"])
		for m: Variant in mixes:
			for pair: Variant in (m as Array):
				out[tile(str((pair as Array)[0]))] = true
		if kind == "region":
			for f: Variant in (e["region"] as Dictionary)["features"]:
				out[tile(str((f as Dictionary)["tile"]))] = true
				out[tile(str((f as Dictionary).get("core", (f as Dictionary)["tile"])))] = true
		_signature[num] = out
	return (_signature[num] as Dictionary).has(t)


static func map_color(num: int) -> Color:
	var e := by_num(num)
	if e.is_empty():
		return Color(0.0, 0.0, 0.0)
	return Color.html(str(e.get("map_color", "#000000")))


static func display_name(num: int) -> String:
	var e := by_num(num)
	return str(e.get("name", ""))