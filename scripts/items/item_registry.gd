class_name ItemRegistry
extends RefCounted

# Static registry over data/items.json. Also owns the tile -> item mapping used
# when digging spawns a dropped item. Tiles absent from the map (rock, water,
# air) drop nothing.

const ITEMS_PATH := "res://data/items.json"

const TILE_ITEMS := {
	Constants.T_GRASS: "grass",
	Constants.T_DIRT: "dirt",
	Constants.T_STONE: "stone",
	Constants.T_SAND: "sand",
	Constants.T_WOOD: "wood",
	Constants.T_LEAVES: "leaves",
	Constants.T_SNOW: "snow",
	Constants.T_GRAVEL: "gravel",
	Constants.T_ROAD: "road",
	Constants.T_COPPER: "copper_ore",
	Constants.T_IRON: "iron_ore",
	Constants.T_GOLD: "gold_ore",
	Constants.T_CRYSTAL: "crystal_ore",
	Constants.T_OBSIDIAN: "obsidian",
	Constants.T_BEDROCK: "bedrock",
	Constants.T_MOSS_STONE: "moss_stone",
	Constants.T_DARK_STONE: "dark_stone",
	Constants.T_DEEP_STONE: "deep_stone",
	Constants.T_CAVE_GRAVEL: "cave_gravel",
	Constants.T_GLOW_MUSHROOM: "glow_mushroom",
	Constants.T_CRYSTAL_FORMATION: "crystal_formation",
	# An exposed vein drops the ore, not the stone it is embedded in, so the
	# mapping points at the same item the buried vein yields.
	Constants.T_COPPER_EXPOSED: "copper_ore",
	Constants.T_IRON_EXPOSED: "iron_ore",
	Constants.T_GOLD_EXPOSED: "gold_ore",
	Constants.T_CRYSTAL_EXPOSED: "crystal_ore",
	Constants.T_OBSIDIAN_EXPOSED: "obsidian",
	# T_LAVA is deliberately absent: it is unbreakable, so digging never
	# succeeds and no drop is ever requested. The item def exists for later use.
}

# Items that place a tile rather than dropping one. The value is the tile id.
const PLACEABLE := {
	"torch": Constants.T_TORCH,
}

static var _items: Dictionary = {}


static func get_item(id: String) -> ItemDef:
	_ensure_loaded()
	var found: Variant = _items.get(id, null)
	if found == null:
		return null
	var def: ItemDef = found
	return def


static func has_item(id: String) -> bool:
	return get_item(id) != null


static func item_for_tile(tile: int) -> String:
	var found: Variant = TILE_ITEMS.get(tile, "")
	return str(found)


# The tile an item places, or T_AIR when it is not a placeable block. Built from
# TILE_ITEMS in order, so an ore item places the buried ore, not the exposed one,
# then overlaid with PLACEABLE: TILE_ITEMS has no torch entry (digging one drops
# nothing), so without that overlay a torch in the hotbar would stop placing.
static var _item_tiles: Dictionary = {}

static func tile_for_item(item_id: String) -> int:
	if _item_tiles.is_empty():
		for tile_v: Variant in TILE_ITEMS.keys():
			var id: String = str(TILE_ITEMS[tile_v])
			if not _item_tiles.has(id):
				_item_tiles[id] = int(tile_v)
		_item_tiles.erase("bedrock")
		for key: Variant in PLACEABLE.keys():
			_item_tiles[str(key)] = int(PLACEABLE[key])
	return int(_item_tiles.get(item_id, Constants.T_AIR))


static func _ensure_loaded() -> void:
	if not _items.is_empty():
		return
	if not FileAccess.file_exists(ITEMS_PATH):
		push_error("[Vortex] item file missing: %s" % ITEMS_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
	if not (parsed is Dictionary):
		push_error("[Vortex] item file is not a JSON object: %s" % ITEMS_PATH)
		return
	var list: Variant = (parsed as Dictionary).get("items", null)
	if not (list is Array):
		push_error("[Vortex] item file has no 'items' array: %s" % ITEMS_PATH)
		return
	var entries: Array = list
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry
		var def: ItemDef = ItemDef.from_json(record)
		_items[def.id] = def

