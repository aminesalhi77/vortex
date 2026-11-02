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
const TINKERERS_WORKSHOP := "tinkerers_workshop"	# accessories pack

const ALL: Array[String] = [HAND, WORKBENCH, FURNACE, ANVIL, ALCHEMY_TABLE, LOOM, EMBERITE_ANVIL, SIGIL_FORGE, TINKERERS_WORKSHOP]

const DISPLAY_NAMES := {
	HAND: "Hand",
	WORKBENCH: "Workbench",
	FURNACE: "Furnace",
	ANVIL: "Anvil",
	ALCHEMY_TABLE: "Alchemy Table",
	LOOM: "Loom",
	EMBERITE_ANVIL: "Emberite Anvil",
	SIGIL_FORGE: "Sigil Forge",
	TINKERERS_WORKSHOP: "Tinkerer's Workshop",
}


static func display_name(id: String) -> String:
	var found: Variant = DISPLAY_NAMES.get(id, null)
	if found == null:
		return id
	return str(found)


static func is_valid(id: String) -> bool:
	return ALL.has(id)


# Stations that are always at hand (no item needed).
const ALWAYS: Array[String] = [HAND, WORKBENCH]


# Accessories pack: a station is available when it is always at hand, or when
# the player CARRIES its item (the station item ids equal the station ids).
# Stations cannot be placed as blocks yet; carrying one is the stand-in, the same
# way the workbench is always available. This also makes furnace / anvil /
# alchemy recipes craftable, which nothing enabled before.
static func carried(id: String, inventory: PlayerInventory) -> bool:
	if ALWAYS.has(id):
		return true
	if inventory == null or not ALL.has(id):
		return false
	return inventory.count_item(id) > 0

