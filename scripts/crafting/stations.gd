class_name Stations
extends RefCounted

# Crafting station ids. Recipes reference these by string. A station is usable
# when the player has one available — Phase 5 only exposes hand + workbench,
# later phases drive availability from placed station blocks.

const HAND := "hand"
const WORKBENCH := "workbench"
const FURNACE := "furnace"
const ANVIL := "anvil"
const ALCHEMY_TABLE := "alchemy_table"
const LOOM := "loom"	# task 36
const EMBERITE_ANVIL := "emberite_anvil"	# task 36
const SIGIL_FORGE := "sigil_forge"	# task 36

const ALL: Array[String] = [HAND, WORKBENCH, FURNACE, ANVIL, ALCHEMY_TABLE, LOOM, EMBERITE_ANVIL, SIGIL_FORGE]

const DISPLAY_NAMES := {
	HAND: "Hand",
	WORKBENCH: "Workbench",
	FURNACE: "Furnace",
	ANVIL: "Anvil",
	ALCHEMY_TABLE: "Alchemy Table",
	LOOM: "Loom",
	EMBERITE_ANVIL: "Emberite Anvil",
	SIGIL_FORGE: "Sigil Forge",
}


static func display_name(id: String) -> String:
	var found: Variant = DISPLAY_NAMES.get(id, null)
	if found == null:
		return id
	return str(found)


static func is_valid(id: String) -> bool:
	return ALL.has(id)

