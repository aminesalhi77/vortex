class_name Happiness
extends RefCounted

## Happiness — Terraria 1.4 style NPC happiness multipliers.
## Biome + neighbour + crowding factors, cached and recomputed on change.

const DATA_PATH := "res://data/npc/happiness.json"

# How many tiles above the surface count as "surface biome".
const SURFACE_BAND_DEPTH := 10

# Subsurface tile → happiness biome mapping.
const SUBSURFACE_BIOME: Dictionary = {
	Constants.T_CRYSTAL: "crystal",
	Constants.T_CRYSTAL_ROCK: "crystal",
	Constants.T_CRYSTAL_FORMATION: "crystal",
	Constants.T_CRYSTAL_EXPOSED: "crystal",
	Constants.T_GLOWING_QUARTZ: "crystal",
	Constants.T_AMETHYST: "crystal",
	Constants.T_GEODE: "crystal",
	Constants.T_VOID_CRYSTAL: "crystal",
	Constants.T_FUNGAL_ROCK: "fungal",
	Constants.T_FUNGAL_STEM: "fungal",
	Constants.T_FUNGAL_CAP: "fungal",
	Constants.T_SPORE_BLOCK: "fungal",
	Constants.T_ASH_STONE: "ash",
	Constants.T_ASH: "ash",
	Constants.T_OBSIDIAN_BLOCK: "ash",
}

static var _data: Dictionary = {}
static var _cache: Dictionary = {}  # "id:x:z" → {mult, reasons}

static func ensure_loaded() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (parsed is Dictionary):
		push_error("[Happiness] %s missing or invalid" % DATA_PATH)
		_data = {}
		return
	_data = parsed

static func clear_cache() -> void:
	_cache = {}

# --- Biome detection -------------------------------------------------------

## Return the happiness biome category at a world position.
static func biome_at(world: WorldData, x: int, z: int) -> String:
	ensure_loaded()
	if world == null:
		return "caverns"

	# Surface band: use the column's surface biome.
	var surf_z: int = world.get_surface_z(x, 0)
	if z >= surf_z - SURFACE_BAND_DEPTH:
		var surf_biome_idx: int = int(world.surface_biome_at(x))
		return _biome_index_to_name(surf_biome_idx)

	# Subsurface: determine from the block at this position.
	var tile: int = world.get_tile(x, 0, z)
	if SUBSURFACE_BIOME.has(tile):
		return SUBSURFACE_BIOME[tile]
	return "caverns"

static func _biome_index_to_name(idx: int) -> String:
	var biomes: Array = _data.get("biomes", [])
	if biomes is Array and idx >= 0 and idx < biomes.size():
		return str(biomes[idx])
	return "caverns"

# --- Multiplier computation ------------------------------------------------

## Compute the happiness multiplier and reasons for an NPC at a house position.
## Returns {mult: float, reasons: Array[String]}.
static func multiplier(npc_id: String, house_x: int, house_z: int) -> Dictionary:
	ensure_loaded()

	# Homeless → neutral.
	if house_x == -1 and house_z == -1:
		return { "mult": 1.0, "reasons": ["I need a home."] }

	# Trader → fixed 1.25.
	if npc_id == "trader":
		return { "mult": 1.25, "reasons": ["I'm just passing through."] }

	var cache_key: String = "%s:%d:%d" % [npc_id, house_x, house_z]
	if _cache.has(cache_key):
		return _cache[cache_key].duplicate()

	var def: Dictionary = NpcRegistry.get_def(npc_id)
	if not def or def.is_empty():
		return { "mult": 1.0, "reasons": [] }

	var world: WorldData = Combat.world if Combat != null else null
	if world == null:
		return { "mult": 1.0, "reasons": [] }

	var house_biome: String = biome_at(world, house_x, house_z)
	var npc_biomes: Dictionary = def.get("biomes", {})
	if not (npc_biomes is Dictionary):
		npc_biomes = {}

	var m: float = 1.0
	var reasons: Array = []

	# Biome factor.
	var biome_mult: float = _biome_factor(npc_biomes, house_biome)
	if biome_mult != 1.0:
		m *= biome_mult
		reasons.append(_biome_reason(npc_biomes, house_biome))

	# Neighbour factors: other present NPCs housed within 25 tiles.
	var neighbour_radius: float = float(_data.get("neighbour_radius_tiles", 25))
	var neighbours: int = 0
	for other_id in Town.present.keys():
		if other_id == npc_id:
			continue
		var other_data: Dictionary = Town.get_npc(other_id)
		var other_house: Variant = other_data.get("house", null)
		if not other_house or other_house == null:
			continue
		var ox: int = int(other_house.x)
		var oz: int = int(other_house.y)
		var dist: float = Vector2(float(house_x), float(house_z)).distance_to(Vector2(float(ox), float(oz))) * float(Constants.TILE_W)
		if dist > neighbour_radius:
			continue
		neighbours += 1

		var npc_rels: Dictionary = def.get("npcs", {})
		if not (npc_rels is Dictionary):
			npc_rels = {}
		var rel_mult: float = _npc_factor(npc_rels, other_id)
		if rel_mult != 1.0:
			m *= rel_mult
			reasons.append(_npc_reason(npc_rels, other_id))

	# Solitude / crowding.
	var solitude: Dictionary = _data.get("solitude", {})
	var crowded: Dictionary = _data.get("crowded", {})
	var solitude_max: int = int(solitude.get("max_neighbours", 2))
	var solitude_mult: float = float(solitude.get("mult", 0.95))
	var crowded_over: int = int(crowded.get("over", 3))
	var crowded_mult_each: float = float(crowded.get("mult_each", 1.05))

	if neighbours <= solitude_max:
		m *= solitude_mult
		reasons.append("Likes the quiet.")
	elif neighbours > crowded_over:
		var extra: int = neighbours - crowded_over
		m *= pow(crowded_mult_each, float(extra))
		reasons.append("It's too crowded.")

	# Clamp.
	var clamp_arr: Array = _data.get("clamp", [0.75, 1.5])
	var min_m: float = float(clamp_arr[0]) if clamp_arr.size() >= 1 else 0.75
	var max_m: float = float(clamp_arr[1]) if clamp_arr.size() >= 2 else 1.5
	m = clamp(m, min_m, max_m)

	var result: Dictionary = { "mult": m, "reasons": reasons }
	_cache[cache_key] = result
	return result.duplicate()

static func _biome_factor(biomes: Dictionary, biome: String) -> float:
	if biome.is_empty():
		return 1.0
	var love: String = str(biomes.get("love", ""))
	var like: String = str(biomes.get("like", ""))
	var dislike: String = str(biomes.get("dislike", ""))
	var hate: String = str(biomes.get("hate", ""))
	if biome == love:
		return 0.88
	if biome == like:
		return 0.94
	if biome == dislike:
		return 1.06
	if biome == hate:
		return 1.12
	return 1.0

static func _biome_reason(biomes: Dictionary, biome: String) -> String:
	var love: String = str(biomes.get("love", ""))
	var like: String = str(biomes.get("like", ""))
	var dislike: String = str(biomes.get("dislike", ""))
	var hate: String = str(biomes.get("hate", ""))
	var name: String = NpcRegistry.biome_name(biome)
	if biome == love:
		return "Loves living in %s." % name
	if biome == like:
		return "Likes living in %s." % name
	if biome == dislike:
		return "Dislikes living in %s." % name
	if biome == hate:
		return "Hates living in %s." % name
	return ""

static func _npc_factor(rels: Dictionary, other_id: String) -> float:
	var love: Array = rels.get("love", [])
	var like: Array = rels.get("like", [])
	var dislike: Array = rels.get("dislike", [])
	var hate: Array = rels.get("hate", [])
	if not (love is Array): love = []
	if not (like is Array): like = []
	if not (dislike is Array): dislike = []
	if not (hate is Array): hate = []
	if other_id in love:
		return 0.88
	if other_id in like:
		return 0.94
	if other_id in dislike:
		return 1.06
	if other_id in hate:
		return 1.12
	return 1.0

static func _npc_reason(rels: Dictionary, other_id: String) -> String:
	var def: Dictionary = NpcRegistry.get_def(other_id)
	var name: String = str(def.get("name", other_id)) if def else other_id
	var love: Array = rels.get("love", [])
	var like: Array = rels.get("like", [])
	var dislike: Array = rels.get("dislike", [])
	var hate: Array = rels.get("hate", [])
	if other_id in love:
		return "Loves his neighbour %s." % name
	if other_id in like:
		return "Likes his neighbour %s." % name
	if other_id in dislike:
		return "Dislikes his neighbour %s." % name
	if other_id in hate:
		return "Hates his neighbour %s." % name
	return ""

# --- Public queries --------------------------------------------------------

## Get the happiness multiplier for an NPC at their house position.
static func get_multiplier(npc_id: String) -> float:
	var data: Dictionary = Town.get_npc(npc_id)
	var house: Variant = data.get("house", null)
	if not house or house == null:
		return 1.0
	var result: Dictionary = multiplier(npc_id, int(house.x), int(house.y))
	return float(result.get("mult", 1.0))

## Get the happiness reasons for an NPC at their house position.
static func get_reasons(npc_id: String) -> Array[String]:
	var data: Dictionary = Town.get_npc(npc_id)
	var house: Variant = data.get("house", null)
	if not house or house == null:
		return ["I need a home."]
	var result: Dictionary = multiplier(npc_id, int(house.x), int(house.y))
	var reasons: Array = result.get("reasons", [])
	if reasons is Array:
		return reasons
	return []

## Invalidate cached happiness for a specific NPC (call when they move house).
static func invalidate(npc_id: String) -> void:
	var keys: Array = []
	for key in _cache.keys():
		if str(key).begins_with(npc_id + ":"):
			keys.append(key)
	for key in keys:
		_cache.erase(key)

## Invalidate all happiness caches (call when town changes significantly).
static func invalidate_all() -> void:
	_cache = {}
