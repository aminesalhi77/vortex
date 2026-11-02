class_name PlayerAccessories
extends Node

# ============================================================
#	PlayerAccessories — accessory, wing, vanity and dye slots
# ============================================================
# A child of the player named "PlayerAccessories" (sibling of PlayerEquipment).
# A sibling rather than an extension of PlayerEquipment: armor is 4 fixed slots
# with set bonuses and its own save block and probes; accessories are 6 open
# slots with a no-duplicate rule, conditions, triggers and abilities. Sharing a
# class would mean every armor change risks the accessory rules and the reverse.
#
# Rows (the inventory sheet's equipment grid, top to bottom):
#   head, body, legs, feet        armor rows: vanity + dye here, equip = PlayerEquipment
#   acc0 .. acc5                  six accessory rows: equip + vanity + dye
#   wings                         the wing row: equip + vanity + dye
# Columns: "equip", "vanity", "dye".
#
# Rules:
#   equip  acc rows : accessories only; no two that share any lineage entry
#                    (same item twice, or a tinkered item and one of its parts)
#   equip  wings    : wings only
#   vanity acc rows : any accessory (looks only; no effect)
#   vanity wings    : wings (its sprite replaces the equipped wing's)
#   vanity armor    : armor for that row's slot (drawn instead of the worn piece)
#   dye    any row  : dyes only (tints that row's visual)
#
# This node never touches the inventory: the UI moves items between the bag,
# the cursor and the slots, and calls place()/take().

signal changed

const ARMOR_ROWS: Array[String] = ["head", "body", "legs", "feet"]
const ACC_ROWS: Array[String] = ["acc0", "acc1", "acc2", "acc3", "acc4", "acc5"]
const WING_ROW := "wings"
const COLUMNS: Array[String] = ["equip", "vanity", "dye"]

var slots: Dictionary = {}		# "column/row" -> item id ("" = empty)

var _abilities: Dictionary = {}		# merged, unconditional
var _cond: Array = []			# [{"if": {}, "source": id, ...effects}]
var _base_sets: Array = []		# PlayerStats mod sets (unconditional)
var _triggers: Dictionary = {"on_hit": [], "on_kill": [], "on_hurt": []}
var _info: Array = []
var _immune: Dictionary = {}


func _init() -> void:
	name = "PlayerAccessories"
	clear()


func clear() -> void:
	slots = {}
	for row: String in all_rows():
		for col: String in COLUMNS:
			slots["%s/%s" % [col, row]] = ""
	_rebuild()


static func all_rows() -> Array[String]:
	var out: Array[String] = []
	out.append_array(ARMOR_ROWS)
	out.append_array(ACC_ROWS)
	out.append(WING_ROW)
	return out


# ------------------------------------------------------------ slots

func get_item(column: String, row: String) -> String:
	return str(slots.get("%s/%s" % [column, row], ""))


# "" when id may go in that slot, otherwise the reason it may not (for the UI).
func can_place(column: String, row: String, id: String) -> String:
	if not slots.has("%s/%s" % [column, row]):
		return "No such slot"
	if id.is_empty():
		return ""
	if column == "dye":
		return "" if AccessoryCatalog.is_dye(id) else "Only dyes go here"
	if column == "equip" and ARMOR_ROWS.has(row):
		return "Armor is worn through PlayerEquipment"
	if row == WING_ROW:
		return "" if AccessoryCatalog.is_wing(id) else "Only wings go here"
	if ARMOR_ROWS.has(row):
		var def: ItemDef = ItemRegistry.get_item(id)
		if def == null or def.category != "armor" or str(def.raw.get("slot", "")) != row:
			return "Only %s armor goes here" % row
		return ""
	# accessory rows
	if not AccessoryCatalog.is_accessory(id):
		return "Only accessories go here"
	if column == "vanity":
		return ""
	var mine: Array = AccessoryCatalog.lineage(id)
	for other: String in ACC_ROWS:
		if other == row:
			continue
		var oid: String = get_item("equip", other)
		if oid.is_empty():
			continue
		for part: Variant in AccessoryCatalog.lineage(oid):
			if mine.has(part):
				var def2: ItemDef = ItemRegistry.get_item(oid)
				return "Already wearing %s" % (def2.item_name if def2 != null else oid)
	return ""


# Puts id in the slot. Returns the id that was there ("" if none), or null when
# refused (can_place said no). Nothing is lost: the caller keeps what it gets.
func place(column: String, row: String, id: String) -> Variant:
	if not can_place(column, row, id).is_empty():
		return null
	var key: String = "%s/%s" % [column, row]
	var prev: String = str(slots[key])
	slots[key] = id
	_rebuild()
	changed.emit()
	# Recompute stats immediately so defense / max_life / damage reach Health.
	var rt: Node = get_parent().get_node_or_null("StatsRuntime")
	if rt != null:
		rt.call("tick", 0.0)
	# Notify PlayerFlight when the wings slot changes.
	if row == WING_ROW:
		var fl: Node = get_parent().get_node_or_null("PlayerFlight")
		if fl != null:
			fl.call("_reset_wing")
	return prev


# Empties the slot and returns what was in it ("" if empty).
func take(column: String, row: String) -> String:
	var key: String = "%s/%s" % [column, row]
	if not slots.has(key):
		return ""
	var prev: String = str(slots[key])
	if prev.is_empty():
		return ""
	slots[key] = ""
	_rebuild()
	changed.emit()
	# Recompute stats immediately so defense / max_life / damage reach Health.
	var rt: Node = get_parent().get_node_or_null("StatsRuntime")
	if rt != null:
		rt.call("tick", 0.0)
	# Notify PlayerFlight when the wings slot changes.
	if row == WING_ROW:
		var fl: Node = get_parent().get_node_or_null("PlayerFlight")
		if fl != null:
			fl.call("_reset_wing")
	return prev


# First accessory row that would take id (for right-click / shift-click equip),
# or "" when none would. Prefers an empty row.
func free_row_for(id: String) -> String:
	if AccessoryCatalog.is_wing(id):
		return WING_ROW if can_place("equip", WING_ROW, id).is_empty() else ""
	for row: String in ACC_ROWS:
		if get_item("equip", row).is_empty() and can_place("equip", row, id).is_empty():
			return row
	return ""


# ------------------------------------------------------------ what is worn

# Accessories and the wing that do something (equip column only).
func functional_ids() -> Array[String]:
	var out: Array[String] = []
	for row: String in ACC_ROWS:
		var id: String = get_item("equip", row)
		if not id.is_empty():
			out.append(id)
	var w: String = get_item("equip", WING_ROW)
	if not w.is_empty():
		out.append(w)
	return out


func wing_id() -> String:
	return get_item("equip", WING_ROW)


# The wing to draw: vanity first, then the equipped one.
func visual_wing() -> String:
	var v: String = get_item("vanity", WING_ROW)
	return v if not v.is_empty() else wing_id()


func dye_for(row: String) -> String:
	return get_item("dye", row)


func is_worn(id: String) -> bool:
	return functional_ids().has(id)


# ------------------------------------------------------------ effects

func _rebuild() -> void:
	_abilities = {}
	_cond = []
	_base_sets = []
	_triggers = {"on_hit": [], "on_kill": [], "on_hurt": []}
	_info = []
	_immune = {}
	for id: String in functional_ids():
		var eff: Dictionary = AccessoryCatalog.effects(id)
		if AccessoryEffects.has_stat_part(eff):
			_base_sets.append(AccessoryEffects.modset("acc:" + id, eff))
		AccessoryEffects.merge_abilities(_abilities, eff.get("abilities", {}))
		for w: Variant in eff.get("when", []):
			var wd: Dictionary = (w as Dictionary).duplicate(true)
			wd["source"] = id
			_cond.append(wd)
		for kind: String in _triggers:
			for t: Variant in eff.get(kind, []):
				(_triggers[kind] as Array).append({"id": id, "t": t})
		for i: Variant in eff.get("info", []):
			if not _info.has(i):
				_info.append(i)
		for s: Variant in eff.get("immune", []):
			_immune[str(s)] = true


# Mod sets for PlayerStats ctx["equipment"]: the unconditional ones, plus every
# "when" block whose condition holds in ctx right now.
func modsets(ctx: Dictionary) -> Array:
	var out: Array = _base_sets.duplicate()
	for w: Variant in _cond:
		var wd: Dictionary = w
		if AccessoryEffects.has_stat_part(wd) and AccessoryEffects.condition(wd.get("if", {}), ctx):
			out.append(AccessoryEffects.modset("acc:%s@when" % str(wd["source"]), wd))
	return out


# Merged abilities, including conditional ones that hold in ctx.
func abilities(ctx: Dictionary = {}) -> Dictionary:
	var out: Dictionary = _abilities.duplicate(true)
	for w: Variant in _cond:
		var wd: Dictionary = w
		if wd.has("abilities") and AccessoryEffects.condition(wd.get("if", {}), ctx):
			AccessoryEffects.merge_abilities(out, wd["abilities"])
	return out


func has_ability(name_id: String, ctx: Dictionary = {}) -> bool:
	return abilities(ctx).has(name_id)


func triggers(kind: String) -> Array:
	return _triggers.get(kind, [])


func info() -> Array:
	return _info


func immune(status_id: String) -> bool:
	return _immune.has(status_id)


# ------------------------------------------------------------ save

func to_dict() -> Dictionary:
	return {"version": 1, "slots": slots.duplicate()}


# Loads a saved block. Unknown ids, ids in the wrong slot and lineage clashes
# are dropped with a warning (a hand-edited save cannot stack duplicates); what
# was dropped is returned so the caller can give it back to the bag.
func from_dict(data: Dictionary) -> Array[String]:
	clear()
	var dropped: Array[String] = []
	var saved: Variant = data.get("slots", {})
	if not (saved is Dictionary):
		return dropped
	# equip first in row order, so the earliest copy of a clash wins
	var keys: Array = (saved as Dictionary).keys()
	keys.sort()
	for k: Variant in keys:
		var key: String = str(k)
		var id: String = str((saved as Dictionary)[k])
		if id.is_empty() or not slots.has(key):
			continue
		var parts: PackedStringArray = key.split("/")
		if ItemRegistry.get_item(id) == null or place(parts[0], parts[1], id) == null:
			push_warning("[PlayerAccessories] dropped '%s' from %s" % [id, key])
			dropped.append(id)
	return dropped
