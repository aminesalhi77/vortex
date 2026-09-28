class_name ItemDef
extends RefCounted

# One entry from data/items.json.

const DEFAULT_STACK_SIZE := 99

var id: String = ""
var item_name: String = ""
var icon_color: Color = Color.WHITE
var stack_size: int = DEFAULT_STACK_SIZE
var category: String = "block"


static func from_json(entry: Dictionary) -> ItemDef:
	var def := ItemDef.new()
	def.id = str(entry.get("id", ""))
	def.item_name = str(entry.get("name", def.id))
	def.icon_color = parse_color(str(entry.get("icon_color", "#ffffff")))
	def.stack_size = int(entry.get("stack_size", DEFAULT_STACK_SIZE))
	def.category = str(entry.get("category", "block"))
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

