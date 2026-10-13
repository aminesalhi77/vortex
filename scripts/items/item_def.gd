class_name ItemDef
extends RefCounted

# One entry from data/items.json.

const DEFAULT_STACK_SIZE := 99

var id: String = ""
var item_name: String = ""
var icon_color: Color = Color.WHITE
var stack_size: int = DEFAULT_STACK_SIZE
var category: String = "block"
# Tools. tool_kind is "pickaxe", "axe", "sword" or "" for anything else.
# tool_power divides the time a matching tile takes to break (hand = 1.0).
# tool_tier gates which tiles can be mined at all (see Constants.MIN_TIER).
# wall_power divides the time a hammer needs to break a wall (hand = 1.0).
var tool_kind: String = ""
var tool_power: float = 1.0
var tool_tier: int = 0
var wall_power: float = 1.0
# Weapons. Not used yet: read by the damage pipeline once combat exists.
var damage: int = 0
# Catalog fields (data/items_catalog.json). tier drives the rarity colour.
var desc: String = ""
var tier: int = 0
var defense: int = 0
var slot: String = ""
var icon_path: String = ""
# Every raw JSON field, for stats a system reads before ItemDef grows a field
# for it (heal, mana, hunger, effect, duration...).
var raw: Dictionary = {}


static func from_json(entry: Dictionary) -> ItemDef:
	var def := ItemDef.new()
	def.id = str(entry.get("id", ""))
	def.item_name = str(entry.get("name", def.id))
	def.icon_color = parse_color(str(entry.get("icon_color", "#ffffff")))
	def.stack_size = int(entry.get("stack_size", DEFAULT_STACK_SIZE))
	def.category = str(entry.get("category", "block"))
	def.tool_kind = str(entry.get("tool_kind", ""))
	def.tool_power = float(entry.get("tool_power", 1.0))
	def.tool_tier = int(entry.get("tool_tier", 0))
	def.wall_power = float(entry.get("wall_power", 1.0))
	def.damage = int(entry.get("damage", 0))
	def.desc = str(entry.get("desc", ""))
	def.tier = int(entry.get("tier", 0))
	def.defense = int(entry.get("defense", 0))
	def.slot = str(entry.get("slot", ""))
	def.icon_path = str(entry.get("icon", ""))
	def.raw = entry
	return def


# Fills fields that items.json leaves empty from a catalog entry for the same
# id. items.json stays the authority for anything it does set.
func merge_catalog(entry: Dictionary) -> void:
	if desc.is_empty():
		desc = str(entry.get("desc", ""))
	if tier == 0:
		tier = int(entry.get("tier", 0))
	if defense == 0:
		defense = int(entry.get("defense", 0))
	if slot.is_empty():
		slot = str(entry.get("slot", ""))
	if icon_path.is_empty():
		icon_path = str(entry.get("icon", ""))
	if is_equal_approx(wall_power, 1.0) and entry.has("wall_power"):
		wall_power = float(entry.get("wall_power", 1.0))
	for k: Variant in entry.keys():
		if not raw.has(k):
			raw[k] = entry[k]


static func parse_color(hex: String) -> Color:
	var digits: String = hex
	if digits.begins_with("#"):
		digits = digits.substr(1)
	if digits.length() != 6:
		return Color.WHITE
	return Color(
		float(digits.substr(0, 2).hex_to_int()) / 255.0,
		float(digits.substr(2, 2).hex_to_int()) / 255.0,
		float(digits.substr(4, 2).hex_to_int()) / 255.0
	)

