class_name ItemRegistry
extends RefCounted

# Static registry over data/items.json. Also owns the tile -> item mapping used
# when digging spawns a dropped item. Tiles absent from the map (rock, water,
# air) drop nothing.

const ITEMS_PATH := "res://data/items.json"
# 400+ item catalog: icons, names, stats and lore for items the game will grow
# into. Loaded after ITEMS_PATH; items.json wins for any id defined in both.
const CATALOG_PATH := "res://data/items_catalog.json"
# 208 special weapons (4 classes x 52): icon, stats, sprite sheets and attack rig.
const WEAPONS_PATH := "res://data/weapons_catalog.json"
# Task 36: 120 class armor sets (480 pieces), 4 class sigils, voidstone, Sigil Forge.
const ARMOR_PATH := "res://data/armor_catalog.json"
# Task 14: boss summon items, keys, boss weapons/armor/accessories/pets/mounts, materials.
const BOSS_ITEMS_PATH := "res://data/boss_items.json"
# Accessories pack: 275 accessories, 45 wings, 16 dyes and the Tinkerer's Workshop.
# Loaded last; for the 38 accessory ids that already existed it owns desc and
# tier (their effects are defined by data/accessories.json now).
const ACCESSORY_ITEMS_PATH := "res://data/items_catalog_accessories.json"
const ICON_DIR := "res://assets/items/"
const ICON_SIZE := 32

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
	# Built blocks drop themselves, so mining a placed plank wall gives planks
	# back instead of nothing.
	Constants.T_PLANKS: "planks",
	Constants.T_STONE_BRICK: "stone_brick",
	# World layer blocks (task 14a). Swamp grass and mycelium drop the soil under
	# them, as grass drops nothing special; the fungal stem and cap reuse the
	# existing fungal_log / fungus_block items. T_HONEY and T_WELL_STONE are
	# absent on purpose: both are unbreakable, like lava.
	Constants.T_GRANITE: "granite",
	Constants.T_SLATE: "slate",
	Constants.T_LIMESTONE: "limestone",
	Constants.T_CRYSTAL_ROCK: "crystal_rock",
	Constants.T_FUNGAL_ROCK: "fungal_rock",
	Constants.T_ASH_STONE: "ash_stone",
	Constants.T_BASALT: "basalt",
	Constants.T_MAGMA_ROCK: "magma_rock",
	Constants.T_VOIDSTONE: "voidstone",
	Constants.T_COAL: "coal",
	Constants.T_SILVER: "silver_ore",
	Constants.T_DIAMOND: "diamond",
	Constants.T_SPORESTEEL: "sporesteel_ore",
	Constants.T_EMBERITE: "emberite_ore",
	Constants.T_VORTEXIUM: "vortexium_ore",
	Constants.T_CLAY: "clay",
	Constants.T_MUD: "mud",
	Constants.T_SWAMP_GRASS: "mud",
	Constants.T_DUNE_SAND: "dune_sand",
	Constants.T_HARDENED_SAND: "hardened_sand",
	Constants.T_SANDSTONE: "sandstone",
	Constants.T_ICE: "ice",
	Constants.T_ICE_STONE: "ice_stone",
	Constants.T_SPORE_SOIL: "spore_soil",
	Constants.T_MYCELIUM: "spore_soil",
	Constants.T_FUNGAL_STEM: "fungal_log",
	Constants.T_FUNGAL_CAP: "fungus_block",
	Constants.T_MARBLE: "marble",
	Constants.T_GLOWING_QUARTZ: "glowing_quartz",
	Constants.T_AMETHYST: "amethyst",
	Constants.T_GEODE: "amethyst",
	Constants.T_ASH: "ash_block",
	Constants.T_OBSIDIAN_BLOCK: "obsidian",
	Constants.T_VOID_CRYSTAL: "void_crystal",
	Constants.T_IMPOSSIBLE: "impossible_geometry",
	Constants.T_SPORE_BLOCK: "spore_block",
	# Ores, gems and deposits (task 14b). Every breakable new tile drops the
	# item its catalog entry names; the pocket rocks are reused layer blocks.
	Constants.T_METEORITE: "meteorite_ore", Constants.T_MYTHRIL: "mythril_ore",
	Constants.T_ADAMANTITE: "adamantite_ore", Constants.T_AETHER: "aether_ore",
	Constants.T_FOSSIL: "fossil", Constants.T_SALT: "salt", Constants.T_QUARTZ: "quartz",
	Constants.T_AMBER: "amber", Constants.T_RESONANCE_ORE: "resonance_ore",
	Constants.T_GHOST_IRON: "ghost_iron_ore", Constants.T_BONE_BLOCK: "bone_block",
	Constants.T_SULFUR: "sulfur", Constants.T_SUNSTONE: "sunstone",
	Constants.T_VOIDSTONE_SHARD: "voidstone_shard", Constants.T_RUBY: "ruby",
	Constants.T_SAPPHIRE: "sapphire", Constants.T_EMERALD: "emerald",
	Constants.T_TOPAZ: "topaz", Constants.T_ONYX: "onyx", Constants.T_MOONSTONE: "moonstone",
	# Biome blocks (14c/14d): each drops the item data/blocks_catalog.json names.
	# Flowering grass drops dirt and aether grass drops aether soil, as grass
	# and swamp grass drop the soil under them.
	Constants.T_FLOWER_GRASS: "dirt", Constants.T_CRACKED_STONE: "cracked_stone",
	Constants.T_COBBLESTONE: "cobblestone", Constants.T_AETHER_GRASS: "aether_soil",
	Constants.T_AETHER_SOIL: "aether_soil", Constants.T_SKYSTONE: "skystone",
	Constants.T_SKYSTONE_BRICK: "skystone_brick", Constants.T_STARBRASS_PLATE: "starbrass_plate",
	Constants.T_SUNGLASS: "sunglass", Constants.T_RAIN_CLOUD: "rain_cloud",
	# Structures pack: aged ruin masonry gives back plain stone brick.
	Constants.T_MOSSY_BRICK: "stone_brick", Constants.T_CRACKED_BRICK: "stone_brick",
	# Minecart rails (rails pack). T_RAIL comes first, so placing a Minecart
	# Track places the flat rail (tile_for_item keeps the FIRST tile per item)
	# and main.gd re-shapes it; every shape and the rusted world track drop the
	# same item back. Booster east is the booster's placement tile; main.gd
	# turns it west when the player faces west.
	Constants.T_RAIL: "minecart_track",
	Constants.T_RAIL_RAMP_E: "minecart_track",
	Constants.T_RAIL_RAMP_W: "minecart_track",
	Constants.T_RAIL_RUSTED: "minecart_track",
	Constants.T_RAIL_RUSTED_RAMP_E: "minecart_track",
	Constants.T_RAIL_RUSTED_RAMP_W: "minecart_track",
	Constants.T_RAIL_BOOST_E: "booster_track",
	Constants.T_RAIL_BOOST_W: "booster_track",
	Constants.T_RAIL_BRAKE: "brake_track",
	Constants.T_RAIL_BUMPER: "track_bumper",
	# T_LAVA is deliberately absent: it is unbreakable, so digging never
	# succeeds and no drop is ever requested. The item def exists for later use.
}

# Items that place a tile rather than dropping one. The value is the tile id.
const PLACEABLE := {
	"torch": Constants.T_TORCH,
	"door": Constants.T_DOOR,
	"iron_door": Constants.T_IRON_DOOR,
	"chair": Constants.T_CHAIR,
	"table": Constants.T_TABLE,
	"campfire": Constants.T_CAMPFIRE,
	"candle": Constants.T_CANDLE,
	"lantern": Constants.T_LANTERN,
	"bed": Constants.T_BED,
	"chest": Constants.T_CHEST,
	"furnace": Constants.T_FURNACE,
	"anvil": Constants.T_ANVIL,
	"alchemy_table": Constants.T_ALCHEMY_TABLE,
	"loom": Constants.T_LOOM,
	"sawmill": Constants.T_SAWMILL,
	"workbench": Constants.T_WORKBENCH,
	"pylon_verdant": Constants.T_PYLON_VERDANT,
	"pylon_forest": Constants.T_PYLON_FOREST,
	"pylon_desert": Constants.T_PYLON_DESERT,
	"pylon_tundra": Constants.T_PYLON_TUNDRA,
	"pylon_caverns": Constants.T_PYLON_CAVERNS,
	"pylon_crystal": Constants.T_PYLON_CRYSTAL,
	"pylon_fungal": Constants.T_PYLON_FUNGAL,
	"pylon_ash": Constants.T_PYLON_ASH,
	"pylon_well": Constants.T_PYLON_WELL,
}

# Reverse lookup: tile id -> item id, for rendering furniture PNGs.
# Built from PLACEABLE at first use.
static var _tile_to_item: Dictionary = {}

static func tile_to_item(tile: int) -> String:
	if _tile_to_item.is_empty():
		for item_id in PLACEABLE.keys():
			var tile_id: int = PLACEABLE[item_id]
			_tile_to_item[tile_id] = item_id
	return _tile_to_item.get(tile, "")

# Wall id -> wall item id. Mining a wall drops the item here; placing the item
# writes the wall id back. Only the seven wall types that exist in the tree
# (Constants T_DIRT_WALL..T_VOID_WALL, 90-96). Read from Step 0.2, not assumed.
const WALL_ITEMS := {
	Constants.T_DIRT_WALL: "dirt_wall_item",
	Constants.T_STONE_WALL: "stone_wall_item",
	Constants.T_DARK_STONE_WALL: "dark_stone_wall_item",
	Constants.T_CRYSTAL_WALL: "crystal_wall_item",
	Constants.T_FUNGAL_WALL: "fungal_wall_item",
	Constants.T_ASH_WALL: "ash_wall_item",
	Constants.T_VOID_WALL: "void_wall_item",
	# Biome walls (14c/14d): ids 127-146.
	Constants.T_SANDSTONE_WALL: "sandstone_wall_item",
	Constants.T_HARDENED_SAND_WALL: "hardened_sand_wall_item",
	Constants.T_SNOW_WALL: "snow_wall_item",
	Constants.T_ICE_WALL: "ice_wall_item",
	Constants.T_ICE_STONE_WALL: "ice_stone_wall_item",
	Constants.T_SLATE_WALL: "slate_wall_item",
	Constants.T_GRANITE_WALL: "granite_wall_item",
	Constants.T_LIMESTONE_WALL: "limestone_wall_item",
	Constants.T_MARBLE_WALL: "marble_wall_item",
	Constants.T_BASALT_WALL: "basalt_wall_item",
	Constants.T_OBSIDIAN_WALL: "obsidian_wall_item",
	Constants.T_MUD_WALL: "mud_wall_item",
	Constants.T_CLAY_WALL: "clay_wall_item",
	Constants.T_CRACKED_STONE_WALL: "cracked_stone_wall_item",
	Constants.T_COBBLESTONE_WALL: "cobblestone_wall_item",
	Constants.T_MOSS_STONE_WALL: "moss_stone_wall_item",
	Constants.T_AETHER_SOIL_WALL: "aether_soil_wall_item",
	Constants.T_SKYSTONE_WALL: "skystone_wall_item",
	Constants.T_SKYSTONE_BRICK_WALL: "skystone_brick_wall_item",
	Constants.T_STARBRASS_WALL: "starbrass_wall_item",
}


# The item a mined wall id drops, or "" when that wall has no item.
static func item_for_wall(wall_id: int) -> String:
	var found: Variant = WALL_ITEMS.get(wall_id, "")
	return str(found)


static var _items: Dictionary = {}
static var _icons: Dictionary = {}


static func get_item(id: String) -> ItemDef:
	_ensure_loaded()
	var found: Variant = _items.get(id, null)
	if found == null:
		# Accessories pack: fall back to AccessoryCatalog for accessory/wing/dye ids.
		var acc: Dictionary = AccessoryCatalog.get_accessory(id)
		if acc != null:
			return _item_def_from_accessory(acc)
		return null
	var def: ItemDef = found
	return def


# Accessories pack: build an ItemDef from an AccessoryCatalog accessory record.
static func _item_def_from_accessory(acc: Dictionary) -> ItemDef:
	var def := ItemDef.new()
	def.id = str(acc.get("id", ""))
	def.item_name = str(acc.get("name", def.id))
	def.desc = str(acc.get("desc", ""))
	def.tier = int(acc.get("tier", 0))
	def.category = str(acc.get("category", "accessory"))
	def.slot = str(acc.get("slot", ""))
	def.stack_size = 1
	def.icon_path = str(acc.get("icon", ""))
	def.raw = acc
	return def


static func has_item(id: String) -> bool:
	return get_item(id) != null


# Item id -> wall id, the reverse of WALL_ITEMS. Placement resolves through
# this so a wall item never falls through to the block path.
static var _wall_items: Dictionary = {}


static func wall_for_item(item_id: String) -> int:
	_ensure_loaded()
	if _wall_items.is_empty():
		for wall_v: Variant in WALL_ITEMS.keys():
			_wall_items[str(WALL_ITEMS[wall_v])] = int(wall_v)
	var found: Variant = _wall_items.get(item_id, Constants.WALL_NONE)
	return int(found)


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
	for record: Dictionary in _read_items(ITEMS_PATH, true):
		var def: ItemDef = ItemDef.from_json(record)
		_items[def.id] = def
	for path: String in [CATALOG_PATH, WEAPONS_PATH, BOSS_ITEMS_PATH, ARMOR_PATH]:
		_merge_records(_read_items(path, false))


static func _merge_records(records: Array[Dictionary]) -> void:
	for record: Dictionary in records:
		var id: String = str(record.get("id", ""))
		if id.is_empty():
			continue
		if _items.has(id):
			(_items[id] as ItemDef).merge_catalog(record)
		else:
			var def: ItemDef = ItemDef.from_json(record)
			_items[def.id] = def


static func _read_items(path: String, required: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		if required:
			push_error("[Vortex] item file missing: %s" % path)
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("[Vortex] item file is not a JSON object: %s" % path)
		return out
	var list: Variant = (parsed as Dictionary).get("items", null)
	if not (list is Array):
		push_error("[Vortex] item file has no 'items' array: %s" % path)
		return out
	for entry: Variant in (list as Array):
		if entry is Dictionary:
			out.append(entry as Dictionary)
	return out


# True for the 208 special weapons from data/weapons_catalog.json (they carry an
# attack "rig") and the 64 boss weapons. The basic tier weapons are not included.
# special_weapon_ids() lists only the 208 (boss weapons carry a "boss" field).
static func is_special_weapon(item_id: String) -> bool:
	var def: ItemDef = get_item(item_id)
	return def != null and def.raw.has("rig")


# A special weapon's full catalog record: weapon_class, element, rig, sprites, ...
static func weapon_data(item_id: String) -> Dictionary:
	var def: ItemDef = get_item(item_id)
	if def == null or not def.raw.has("rig"):
		return {}
	return def.raw


# All special weapon ids, optionally one class ("warrior", "ranger", "mage", "summoner").
static func special_weapon_ids(weapon_class: String = "") -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for id: Variant in _items.keys():
		var def: ItemDef = _items[id]
		if def.raw.has("rig") and not def.raw.has("boss") and (weapon_class.is_empty() or str(def.raw.get("weapon_class", "")) == weapon_class):
			out.append(str(id))
	out.sort()
	return out


static func all_ids() -> Array:
	_ensure_loaded()
	return _items.keys()


# The item's 32x32 pixel-art icon. Missing art falls back to a framed square in
# the item's icon_color, so a new item never shows up blank or crashes the UI.
static func icon(item_id: String) -> Texture2D:
	if _icons.has(item_id):
		return _icons[item_id]
	var tex: Texture2D = null
	var def: ItemDef = get_item(item_id)
	var path: String = ICON_DIR + item_id + ".png"
	if def != null and not def.icon_path.is_empty():
		path = def.icon_path
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		tex = _fallback_icon(def.icon_color if def != null else Color.MAGENTA)
	_icons[item_id] = tex
	return tex


static func _fallback_icon(fill: Color) -> Texture2D:
	var img := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.10, 0.10, 0.18)
	for y in range(6, 26):
		for x in range(6, 26):
			var edge: bool = x == 6 or y == 6 or x == 25 or y == 25
			img.set_pixel(x, y, outline if edge else fill)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# HD armor base-string resolution
# ---------------------------------------------------------------------------
# The HD armor pack stores one full-frame sprite per piece:
#   armor_hd/<base>_helm/_helmet/_hood/_cowl.png      (head)
#   armor_hd/<base>_chestplate/_plate/_robe.png      (body/torso)
#   armor_hd/<base>_leggings/_greaves/_breeches.png  (legs)
#   armor_hd/<base>_boots/_treads/_slippers/_sandals.png (feet)
#   armor_hd/<base>_<chest_suffix>_arm_back.png
#   armor_hd/<base>_<chest_suffix>_arm_front.png
#
# Armor item ids end with the piece suffix (e.g. "iron_chestplate",
# "abyssal_robe", "ash_walkers_cloak_jerkin"), so stripping the known suffix
# yields the base string used to locate the HD textures.

const HD_HEAD_SUFFIXES := ["_helm", "_helmet", "_hood", "_cowl"]
const HD_BODY_SUFFIXES := ["_chestplate", "_plate", "_robe", "_jerkin", "_vestment", "_coat", "_shell"]
const HD_LEGS_SUFFIXES := ["_leggings", "_greaves", "_breeches"]
const HD_FEET_SUFFIXES := ["_boots", "_treads", "_slippers", "_sandals"]


# Strip the slot's piece suffix from `item_id` to recover the HD armor base
# string (e.g. "iron_chestplate" + "body" -> "iron"). Returns "" when the id
# does not end in any known suffix for that slot, meaning no HD art exists.
static func armor_hd_base(item_id: String, slot: String) -> String:
	var suffixes: Array[String]
	match slot:
		"head": suffixes = HD_HEAD_SUFFIXES
		"body": suffixes = HD_BODY_SUFFIXES
		"legs": suffixes = HD_LEGS_SUFFIXES
		"feet": suffixes = HD_FEET_SUFFIXES
		_: return ""
	for suf: String in suffixes:
		if item_id.ends_with(suf):
			var base: String = item_id.substr(0, item_id.length() - suf.length())
			if not base.is_empty():
				return base
			break
	return ""
