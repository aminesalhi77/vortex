class_name RecipeRegistry
extends RefCounted

# Static registry over data/recipes.json, mirroring ItemRegistry: lazy load on
# first access, cached for the session. Owns the craft transaction — a craft is
# all-or-nothing so a full inventory never eats ingredients for nothing.

const RECIPES_PATH := "res://data/recipes.json"
# Task 36: class armor recipes (480 pieces + 6 reagent/station recipes).
const ARMOR_RECIPES_PATH := "res://data/armor_recipes.json"

static var _recipes: Array[Recipe] = []
static var _by_id: Dictionary = {}
static var _by_station: Dictionary = {}


static func get_all() -> Array[Recipe]:
	_ensure_loaded()
	return _recipes


static func get_recipe(id: String) -> Recipe:
	_ensure_loaded()
	var found: Variant = _by_id.get(id, null)
	if found == null:
		return null
	var recipe: Recipe = found
	return recipe


static func get_recipes_for_station(station: String) -> Array[Recipe]:
	_ensure_loaded()
	var result: Array[Recipe] = []
	var found: Variant = _by_station.get(station, null)
	if found == null:
		return result
	var list: Array = found
	for entry: Variant in list:
		var recipe: Recipe = entry
		result.append(recipe)
	return result


# True when every input is currently held. Station availability is a UI concern.
static func can_craft(recipe: Recipe, inventory: PlayerInventory) -> bool:
	if recipe == null or inventory == null:
		return false
	for inp: Dictionary in recipe.inputs:
		if inventory.count_item(str(inp["item_id"])) < int(inp["count"]):
			return false
	return true


# All-or-nothing craft. Returns false and mutates nothing when anything is
# missing, unknown, or the output has nowhere to go.
static func craft(recipe: Recipe, inventory: PlayerInventory) -> bool:
	if not can_craft(recipe, inventory):
		return false
	if not ItemRegistry.has_item(recipe.output_item_id):
		return false
	if free_space(inventory, recipe.output_item_id) < recipe.output_count:
		return false
	for inp: Dictionary in recipe.inputs:
		inventory.remove_item(str(inp["item_id"]), int(inp["count"]))
	inventory.add_item(recipe.output_item_id, recipe.output_count)
	return true


# How many times this recipe can be repeated with what is held (0 if not once).
static func max_craftable(recipe: Recipe, inventory: PlayerInventory) -> int:
	if recipe == null or inventory == null or recipe.inputs.is_empty():
		return 0
	var best: int = -1
	for inp: Dictionary in recipe.inputs:
		var need: int = int(inp["count"])
		var have: int = inventory.count_item(str(inp["item_id"]))
		var times: int = 0
		if need > 0:
			times = int(floor(float(have) / float(need)))
		if best < 0 or times < best:
			best = times
	if best < 0:
		return 0
	return best


# Advanced recipes stay hidden until the player has held every input at least
# once this session; basic ones are known from the start.
static func is_unlocked(recipe: Recipe, inventory: PlayerInventory) -> bool:
	if recipe == null:
		return false
	if recipe.unlocked_by_default:
		return true
	if inventory == null:
		return false
	for inp: Dictionary in recipe.inputs:
		if not inventory.discovered_items.has(str(inp["item_id"])):
			return false
	return true


# Units of item_id that would still fit — stack headroom plus empty slots.
static func free_space(inventory: PlayerInventory, item_id: String) -> int:
	if inventory == null or item_id.is_empty():
		return 0
	var def: ItemDef = ItemRegistry.get_item(item_id)
	var max_stack: int = ItemDef.DEFAULT_STACK_SIZE if def == null else def.stack_size
	var space: int = 0
	for area: Array in [inventory.slots, inventory.hotbar]:
		for i in range(area.size()):
			var data: Variant = area[i]
			if data == null:
				space += max_stack
				continue
			var stack: Dictionary = data
			if str(stack.get("item_id", "")) == item_id:
				space += max_stack - int(stack.get("count", 0))
	return space


# ============================================================
#	Loading
# ============================================================

static func _ensure_loaded() -> void:
	if not _recipes.is_empty():
		return
	if not FileAccess.file_exists(RECIPES_PATH):
		push_error("[Vortex] recipe file missing: %s" % RECIPES_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES_PATH))
	if not (parsed is Dictionary):
		push_error("[Vortex] recipe file is not a JSON object: %s" % RECIPES_PATH)
		return
	var list: Variant = (parsed as Dictionary).get("recipes", null)
	if not (list is Array):
		push_error("[Vortex] recipe file has no 'recipes' array: %s" % RECIPES_PATH)
		return
	var entries: Array = (list as Array).duplicate()
	entries.append_array(_extra_recipe_entries())	# task 36
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry
		var recipe := Recipe.from_json(record)
		if not recipe.is_valid():
			push_warning("[Vortex] skipping invalid recipe: %s" % str(record.get("id", "<no id>")))
			continue
		if _by_id.has(recipe.id):
			push_warning("[Vortex] duplicate recipe id: %s" % recipe.id)
			continue
		_validate(recipe)
		_recipes.append(recipe)
		_by_id[recipe.id] = recipe
		if not _by_station.has(recipe.station):
			_by_station[recipe.station] = []
		var station_list: Array = _by_station[recipe.station]
		station_list.append(recipe)
	print("[Vortex] recipes loaded: %d" % _recipes.size())


static func _validate(recipe: Recipe) -> void:
	if not ItemRegistry.has_item(recipe.output_item_id):
		push_error("[Vortex] recipe '%s' outputs unknown item '%s'" % [recipe.id, recipe.output_item_id])
	if not Stations.is_valid(recipe.station):
		push_error("[Vortex] recipe '%s' uses unknown station '%s'" % [recipe.id, recipe.station])
	for inp: Dictionary in recipe.inputs:
		var item_id: String = str(inp["item_id"])
		if not ItemRegistry.has_item(item_id):
			push_error("[Vortex] recipe '%s' needs unknown item '%s'" % [recipe.id, item_id])


# Task 36: class armor recipes, kept in their own file and merged after recipes.json.
static func _extra_recipe_entries() -> Array:
	if not FileAccess.file_exists(ARMOR_RECIPES_PATH):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARMOR_RECIPES_PATH))
	if not (parsed is Dictionary):
		push_error("[Vortex] armor recipe file is not a JSON object: %s" % ARMOR_RECIPES_PATH)
		return []
	var list: Variant = (parsed as Dictionary).get("recipes", null)
	return list if list is Array else []
