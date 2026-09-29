class_name Recipe
extends RefCounted

# One crafting recipe as loaded from data/recipes.json. JSON numbers arrive as
# floats, so every count is funnelled through int().

var id: String = ""
var output_item_id: String = ""
var output_count: int = 1
var inputs: Array[Dictionary] = []
var station: String = Stations.HAND
var unlocked_by_default: bool = true


static func from_json(d: Dictionary) -> Recipe:
	var recipe := Recipe.new()
	recipe.id = str(d.get("id", ""))

	var out: Variant = d.get("output", null)
	if out is Dictionary:
		var out_d: Dictionary = out
		recipe.output_item_id = str(out_d.get("item_id", ""))
		recipe.output_count = int(out_d.get("count", 1))

	var raw_inputs: Variant = d.get("inputs", null)
	if raw_inputs is Array:
		var list: Array = raw_inputs
		for entry: Variant in list:
			if not (entry is Dictionary):
				continue
			var record: Dictionary = entry
			var item_id: String = str(record.get("item_id", ""))
			if item_id.is_empty():
				continue
			recipe.inputs.append({"item_id": item_id, "count": int(record.get("count", 1))})

	recipe.station = str(d.get("station", Stations.HAND))
	recipe.unlocked_by_default = bool(d.get("unlocked_by_default", true))
	return recipe


# A recipe the registry will keep: named, produces something, costs something.
func is_valid() -> bool:
	if id.is_empty() or output_item_id.is_empty():
		return false
	if output_count <= 0 or inputs.is_empty():
		return false
	return true


func output_def() -> ItemDef:
	return ItemRegistry.get_item(output_item_id)

