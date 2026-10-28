extends Node

## Town state — tracks present NPCs, houses, flags, trader state.
## Autoload: registered after Bosses in project.godot.

signal npc_arrived(id: String)
signal npc_left(id: String)
signal town_changed()

var present: Dictionary = {}          # id -> {name, house: Vector2i|null, pos: Vector2, arrived_day: int}
var flags: Dictionary = {}            # max_depth, placed_blocks
var pylons: Array = []                # {id, tile: Vector3i, biome}
var lore_seen: Array = []             # lore lines the player has read
var trader_visited_days: Array = []   # days the trader has visited
var trader_ledger: bool = false       # if counterfeit coin was revealed

const SAVE_KEY := "town"

func _ready() -> void:
	# Ensure defaults
	if not present:
		present = {}
	if not flags:
		flags = {}
	if not flags.has("max_depth"):
		flags["max_depth"] = 0
	if not flags.has("placed_blocks"):
		flags["placed_blocks"] = 0
	if not pylons:
		pylons = []
	if not lore_seen:
		lore_seen = []
	if not trader_visited_days:
		trader_visited_days = []
	print("[TOWN] TownState ready. Guide present: ", present.has("guide"))

func save_dict() -> Dictionary:
	return {
		"present": present,
		"flags": flags,
		"pylons": pylons,
		"lore_seen": lore_seen,
		"trader_visited_days": trader_visited_days,
		"trader_ledger": trader_ledger,
	}

func load_dict(d: Dictionary) -> void:
	if not (d is Dictionary):
		return
	present = d.get("present", {})
	flags = d.get("flags", {})
	if not flags.has("max_depth"):
		flags["max_depth"] = 0
	if not flags.has("placed_blocks"):
		flags["placed_blocks"] = 0
	pylons = d.get("pylons", [])
	lore_seen = d.get("lore_seen", [])
	trader_visited_days = d.get("trader_visited_days", [])
	trader_ledger = bool(d.get("trader_ledger", false))
	town_changed.emit()

func get_npc(id: String) -> Dictionary:
	return present.get(id, {})

func is_present(id: String) -> bool:
	return present.has(id)

func set_present(id: String, data: Dictionary) -> void:
	present[id] = data
	town_changed.emit()
	npc_arrived.emit(id)

func remove_npc(id: String) -> void:
	if present.has(id):
		present.erase(id)
		town_changed.emit()
		npc_left.emit(id)

func set_house(id: String, house: Vector2i) -> void:
	if present.has(id):
		var data: Dictionary = present[id].duplicate()
		data["house"] = house
		present[id] = data
		town_changed.emit()

func set_pos(id: String, pos: Vector2) -> void:
	if present.has(id):
		var data: Dictionary = present[id].duplicate()
		data["pos"] = pos
		present[id] = data

func set_arrived_day(id: String, day: int) -> void:
	if present.has(id):
		var data: Dictionary = present[id].duplicate()
		data["arrived_day"] = day
		present[id] = data

func get_flag(key: String, default: Variant = null) -> Variant:
	return flags.get(key, default)

func set_flag(key: String, value: Variant) -> void:
	flags[key] = value
	town_changed.emit()
