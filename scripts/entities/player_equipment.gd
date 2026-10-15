class_name PlayerEquipment
extends Node

## Four armor slots (head, body, legs, feet). Validates against armor_catalog.json.
## Emits equipment_changed and set_bonus_changed so stats/visuals can react.

signal equipment_changed(slot: String)
signal set_bonus_changed(set_id: String, active: bool)

const SLOTS: Array[String] = ["head", "body", "legs", "feet"]

var equipped: Dictionary
var _inventory: PlayerInventory = null
var _last_sets: Array[String] = []


func _init() -> void:
	equipped = {"head": "", "body": "", "legs": "", "feet": ""}
	_inventory = PlayerInventory.new()


## Bind the live inventory so unequipped items go to the player's bag.
func set_inventory(inv: PlayerInventory) -> void:
	_inventory = inv


## Returns true if equipped, false if rejected (with warning).
func equip(slot: String, item_id: String) -> bool:
	if not SLOTS.has(slot):
		push_warning("[Equip] invalid slot: %s" % slot)
		return false
	
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null:
		push_warning("[Equip] unknown item: %s" % item_id)
		return false
	if def.category != "armor":
		push_warning("[Equip] not armor: %s (category=%s)" % [item_id, def.category])
		return false
	
	var item_slot: String = str(def.raw.get("slot", ""))
	if item_slot != slot:
		push_warning("[Equip] %s goes in '%s', not '%s'" % [item_id, item_slot, slot])
		return false
	
	# If something is already equipped, unequip it first (returns to inventory)
	var current: String = equipped[slot]
	if not current.is_empty():
		unequip(slot)
	
	equipped[slot] = item_id
	equipment_changed.emit(slot)
	_emit_set_changes()
	return true


## Returns true if unequipped, false if slot was already empty.
func unequip(slot: String) -> bool:
	if not SLOTS.has(slot):
		push_warning("[Equip] invalid slot: %s" % slot)
		return false
	
	var current: String = equipped[slot]
	if current.is_empty():
		return false
	
	equipped[slot] = ""
	
	# Return to inventory
	if _inventory != null:
		_inventory.add_item(current, 1)
	
	equipment_changed.emit(slot)
	_emit_set_changes()
	return true


## Takes the piece off WITHOUT putting it in the bag, for the inventory UI's
## cursor (the piece rides the mouse instead). Returns the item id, or "" if
## the slot was empty. unequip() is the bag-returning variant.
func take(slot: String) -> String:
	if not SLOTS.has(slot):
		push_warning("[Equip] invalid slot: %s" % slot)
		return ""
	var current: String = equipped[slot]
	if current.is_empty():
		return ""
	equipped[slot] = ""
	equipment_changed.emit(slot)
	_emit_set_changes()
	return current


func get_equipped(slot: String) -> String:
	if SLOTS.has(slot):
		return equipped[slot]
	return ""


func get_all_equipped() -> Dictionary:
	return equipped.duplicate(true)


func total_defense() -> int:
	var total: int = 0
	for slot: String in SLOTS:
		var id: String = equipped[slot]
		if not id.is_empty():
			var def: ItemDef = ItemRegistry.get_item(id)
			if def != null:
				total += def.defense
	return total


## Returns set IDs where all 4 pieces are currently equipped.
func active_set_ids() -> Array[String]:
	var counts: Dictionary = {}
	for slot: String in SLOTS:
		var id: String = equipped[slot]
		if not id.is_empty():
			var def: ItemDef = ItemRegistry.get_item(id)
			if def != null:
				var set_id: String = str(def.raw.get("armor_set_id", ""))
				if not set_id.is_empty():
					counts[set_id] = counts.get(set_id, 0) + 1
	var out: Array[String] = []
	for set_id: String in counts:
		if counts[set_id] == 4:
			out.append(set_id)
	return out


## Called internally when equipment changes. Emits set_bonus_changed for
## any set that crossed the 4-piece threshold.
func _emit_set_changes() -> void:
	var current: Array[String] = active_set_ids()
	for set_id: String in _last_sets:
		if not current.has(set_id):
			set_bonus_changed.emit(set_id, false)
	for set_id: String in current:
		if not _last_sets.has(set_id):
			set_bonus_changed.emit(set_id, true)
	_last_sets = current


## Serialization for save/load.
func to_dict() -> Dictionary:
	return {"equipped": equipped.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	if not data.has("equipped"):
		return
	var saved: Dictionary = data["equipped"]
	for slot: String in SLOTS:
		if saved.has(slot):
			var id: String = str(saved[slot])
			if id.is_empty():
				equipped[slot] = ""
			else:
				var def: ItemDef = ItemRegistry.get_item(id)
				if def != null and def.category == "armor":
					equipped[slot] = id
				else:
					push_warning("[Equip] saved item %s no longer valid, dropping" % id)
					equipped[slot] = ""
	_emit_set_changes()