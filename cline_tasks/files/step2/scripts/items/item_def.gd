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
var tool_kind: String = ""
var tool_power: float = 1.0
var tool_tier: int = 0
# Weapons. Not used yet: read by the damage pipeline once combat exists.
var damage: int = 0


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
	def.damage = int(entry.get("damage", 0))
	return def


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

