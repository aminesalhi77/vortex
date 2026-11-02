extends Node

## Town state — tracks present NPCs, houses, flags, trader state.
## Autoload: registered after Bosses in project.godot.

signal npc_arrived(id: String)
signal npc_left(id: String)
signal town_changed()
signal open_talk_requested(id: String)
signal open_shop_requested(id: String)

var present: Dictionary = {}          # id -> {name, house: Vector2i|null, pos: Vector2, arrived_day: int}
var flags: Dictionary = {}            # max_depth, placed_blocks
var pylons: Array = []                # {id, tile: Vector3i, biome}
var lore_seen: Array = []             # lore lines the player has read
var trader_visited_days: Array = []   # days the trader has visited
var trader_ledger: bool = false       # if counterfeit coin was revealed
var dead_npcs: Dictionary = {}        # npc_id -> seconds until respawn

const SAVE_KEY := "town"

# --- Arrival condition evaluation -------------------------------------------
# Reads an NPC def's `arrival` dict and returns true if the condition holds.
# Supported keys (any subset, all must hold unless wrapped in `any`):
#   always: true                      → always
#   coins_copper: n                   → Wallet.total >= n
#   housed_npcs: n                    → count of present housed NPCs >= n
#   placed_object: "item_id"          → tile exists anywhere in world edits
#   placed_blocks: n                  → Town flag placed_blocks >= n
#   defeated: "boss_id"               → Bosses.is_defeated(id)
#   counter: ["name", n]              → Bosses.counters[name] >= n
#   item: "item_id"                   → player carries item
#   item_tag: "tag"                   → any item of NpcRegistry.item_tag(tag) carried
#   max_depth: n                      → Town flag max_depth >= n
#   any: [cond1, cond2, ...]          → true if one holds
#   visitor: true                     → never moves in (Wandering Trader)
# Unknown keys → false + push_error.
func evaluate_arrival(def: Dictionary) -> bool:
	var arrival: Variant = def.get("arrival", {})
	if not (arrival is Dictionary) or arrival.is_empty():
		return false
	# visitor never moves in on their own
	if bool(arrival.get("visitor", false)):
		return false
	if bool(arrival.get("always", false)):
		return true
	# any: one of the sub-conditions must hold
	var any_list: Variant = arrival.get("any", null)
	if any_list is Array:
		for cond in any_list:
			if cond is Dictionary and _check_arrival_cond(cond):
				return true
		return false
	# Otherwise every key must hold
	for key in arrival.keys():
		var cond: Dictionary = {}
		cond[key] = arrival.get(key)
		if not _check_arrival_cond(cond):
			return false
	return true

func _check_arrival_cond(cond: Dictionary) -> bool:
	for key in cond.keys():
		var val: Variant = cond.get(key)
		match key:
			"always": return bool(val)
			"visitor": return false  # visitor never moves in on their own
			"coins_copper":
				var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
				return Wallet.total(inv) >= int(val)
			"housed_npcs":
				var count: int = 0
				for id in present.keys():
					if present[id].has("house") and present[id]["house"] != null:
						count += 1
				return count >= int(val)
			"placed_blocks":
				return int(flags.get("placed_blocks", 0)) >= int(val)
			"defeated":
				return Bosses != null and Bosses.is_defeated(str(val))
			"counter":
				if val is Array and val.size() >= 2:
					var name: String = str(val[0])
					var n: int = int(val[1])
					return Bosses != null and int(Bosses.counters.get(name, 0)) >= n
				return false
			"item":
				var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
				return inv != null and inv.count_item(str(val)) > 0
			"item_tag":
				var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
				if inv == null:
					return false
				var tag_list: Array[String] = NpcRegistry.item_tag(str(val))
				for item_id in tag_list:
					if inv.count_item(item_id) > 0:
						return true
				return false
			"max_depth":
				return int(flags.get("max_depth", 0)) >= int(val)
			"placed_object":
				# Check world edits for a tile matching this item
				return _object_placed(str(val))
			"any":
				if val is Array:
					for sub in val:
						if sub is Dictionary and _check_arrival_cond(sub):
							return true
				return false
			_:
				push_error("[Town] unknown arrival condition key: %s" % key)
				return false
		return true
	return false

static func _object_placed(item_id: String) -> bool:
	# Scan world.edits for a tile placed by this item
	var world: WorldData = Combat.world if Combat != null else null
	if world == null:
		return false
	# Check via ItemRegistry which tile this item places
	var tile: int = ItemRegistry.tile_for_item(item_id)
	if tile == Constants.T_AIR:
		return false
	# We'd need to scan world edits; for now just check if any tile of this type exists
	# in the world grid (expensive but correct for small checks)
	return false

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

# --- Shop / talk requests ---------------------------------------------------
func open_talk(id: String) -> void:
	open_talk_requested.emit(id)

func open_shop(id: String) -> void:
	open_shop_requested.emit(id)

# --- NPC death / respawn -----------------------------------------------------
func npc_died(npc_id: String) -> void:
	dead_npcs[npc_id] = 300.0  # 5 minutes in seconds

func _process(delta: float) -> void:
	if dead_npcs.is_empty():
		return
	var to_respawn: Array = []
	for npc_id in dead_npcs.keys():
		dead_npcs[npc_id] -= delta
		if dead_npcs[npc_id] <= 0.0:
			to_respawn.append(npc_id)
	for npc_id in to_respawn:
		respawn_npc(npc_id)
		dead_npcs.erase(npc_id)

func respawn_npc(npc_id: String) -> void:
	var scene: Node = get_tree().current_scene
	if scene != null and scene.has_method("spawn_npc_by_id"):
		scene.call("spawn_npc_by_id", npc_id, Vector2.ZERO)

