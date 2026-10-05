class_name PlayerEquipment
extends RefCounted

# ============================================================
#	PlayerEquipment — the 4 armor slots (task 40)
# ============================================================
# Owns what the player wears in head / body / legs / feet, sums defense, and
# detects a full class set. When all four slots hold pieces of the same set,
# that set's bonus switches on.
#
# It works on its own (task 40) and picks up the set-bonus engine automatically
# once task 39 has added scripts/combat/armor_effects.gd — it loads that script
# by path, so nothing here fails to parse before 39 is applied.
#
# Saves as a small dictionary: to_dict() / from_dict(). Unknown or mismatched
# ids in an old save are dropped with a warning, never crash the load.

signal changed
signal set_changed(set_id: String)

const SLOTS: Array[String] = ["head", "body", "legs", "feet"]
const EFFECTS_PATH := "res://scripts/combat/armor_effects.gd"
const SAVE_VERSION := 1

var equipped: Dictionary = {"head": "", "body": "", "legs": "", "feet": ""}
var active_set: String = ""
# ArmorEffects once task 39 is in, otherwise null.
var effects: RefCounted = null


func _init() -> void:
	if ResourceLoader.exists(EFFECTS_PATH):
		var script: Script = load(EFFECTS_PATH)
		if script != null:
			effects = script.new()


# ------------------------------------------------------------ queries

# The slot an item goes in, or "" if it cannot be worn. Base ore shields use
# "offhand" and are not armor slots here.
static func slot_of(item_id: String) -> String:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null or def.category != "armor":
		return ""
	return def.slot if SLOTS.has(def.slot) else ""


func can_equip(item_id: String) -> bool:
	return not slot_of(item_id).is_empty()


func get_item(slot: String) -> String:
	return str(equipped.get(slot, ""))


func is_empty() -> bool:
	for s: String in SLOTS:
		if not get_item(s).is_empty():
			return false
	return true


# Base defense of the worn pieces, plus the set bonus's flat defense, times the
# set bonus's defense multiplier. `ctx` is the ArmorEffects context (hp_ratio,
# still_time, ...); pass {} when nothing is known.
func total_defense(ctx: Dictionary = {}) -> int:
	var sum: float = 0.0
	for s: String in SLOTS:
		var id: String = get_item(s)
		if id.is_empty():
			continue
		var def: ItemDef = ItemRegistry.get_item(id)
		if def != null:
			sum += def.defense
	if effects != null and not active_set.is_empty():
		sum += float(effects.call("stat", "defense", ctx))
		sum *= float(effects.call("stat", "defense_mult", ctx))
	return int(round(sum))


# Sum of one per-piece stat over the worn pieces (the "stats" block every class
# piece carries): piece_stat("melee_damage") -> 0.08 for a full T0 warrior set.
# Always on — no full set needed. Fractions are bonuses, max_hp / max_mana are
# points. See 39_set_bonuses.md for where combat reads each one.
func piece_stat(stat_name: String) -> float:
	var sum: float = 0.0
	for s: String in SLOTS:
		var id: String = get_item(s)
		if id.is_empty():
			continue
		var def: ItemDef = ItemRegistry.get_item(id)
		if def == null:
			continue
		var stats: Variant = def.raw.get("stats", {})
		if stats is Dictionary:
			sum += float((stats as Dictionary).get(stat_name, 0.0))
	return sum


# minion_count is fractional per piece; the player gets the whole slots.
func minion_slots_bonus() -> int:
	return int(floor(piece_stat("minion_count") + 0.0001))


func class_of_set() -> String:
	return str(ArmorSets.get_set(active_set).get("class", "")) if not active_set.is_empty() else ""


# Shown on the HUD: "First Blood" while a set is complete, "" otherwise.
func bonus_name() -> String:
	return ArmorSets.bonus_name(active_set) if not active_set.is_empty() else ""


func bonus_text() -> String:
	return str(ArmorSets.get_set(active_set).get("set_bonus", "")) if not active_set.is_empty() else ""


# ------------------------------------------------------------ changes

# Puts an item on. Returns the id it replaced ("" if the slot was empty), or
# null if the item cannot be worn — the caller keeps it in that case.
func equip(item_id: String) -> Variant:
	var slot: String = slot_of(item_id)
	if slot.is_empty():
		return null
	var previous: String = get_item(slot)
	equipped[slot] = item_id
	_refresh_set()
	changed.emit()
	return previous


func unequip(slot: String) -> String:
	var previous: String = get_item(slot)
	if previous.is_empty():
		return ""
	equipped[slot] = ""
	_refresh_set()
	changed.emit()
	return previous


# Right-click / drag from the bag: takes one item from that inventory cell and
# wears it; whatever was worn goes back into the bag (or the swap is refused if
# it does not fit, so nothing is ever lost).
func equip_from_inventory(inv: PlayerInventory, area: int, index: int) -> bool:
	var data: Variant = inv.get_slot(area, index)
	if data == null:
		return false
	var stack: Dictionary = data
	var item_id: String = str(stack.get("item_id", ""))
	var slot: String = slot_of(item_id)
	if slot.is_empty():
		return false
	var previous: String = get_item(slot)
	var count: int = int(stack.get("count", 1))
	if count <= 1:
		inv.set_slot(area, index, null)
	else:
		stack["count"] = count - 1
		inv.set_slot(area, index, stack)
	if not previous.is_empty():
		if count <= 1:
			inv.set_slot(area, index, {"item_id": previous, "count": 1})
		elif inv.add_item(previous, 1) > 0:
			# no room for the old piece: undo
			stack["count"] = count
			inv.set_slot(area, index, stack)
			return false
	equip(item_id)
	return true


func unequip_to_inventory(inv: PlayerInventory, slot: String) -> bool:
	var id: String = get_item(slot)
	if id.is_empty():
		return false
	if inv.add_item(id, 1) > 0:
		return false
	unequip(slot)
	return true


func _refresh_set() -> void:
	var found: String = ""
	for s: String in SLOTS:
		var sid: String = ArmorSets.set_of_piece(get_item(s))
		if sid.is_empty() or (not found.is_empty() and sid != found):
			found = ""
			break
		found = sid
	if found == active_set:
		return
	active_set = found
	if effects != null:
		effects.call("set_active", active_set)
	set_changed.emit(active_set)


# ------------------------------------------------------------ saving

func to_dict() -> Dictionary:
	return {"version": SAVE_VERSION, "equipped": equipped.duplicate(), "active_set": active_set}


func from_dict(d: Dictionary) -> void:
	var src: Dictionary = d.get("equipped", {}) if d.get("equipped", {}) is Dictionary else {}
	for s: String in SLOTS:
		var id: String = str(src.get(s, ""))
		if id.is_empty():
			equipped[s] = ""
		elif slot_of(id) == s:
			equipped[s] = id
		else:
			push_warning("[Vortex] save had '%s' in %s; dropped" % [id, s])
			equipped[s] = ""
	active_set = "__reload__"
	_refresh_set()
	changed.emit()
