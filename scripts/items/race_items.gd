class_name RaceItems
extends RefCounted

# ============================================================
#	RaceItems — starting items and what the four race items do (task 15f)
# ============================================================
# 15_character_creation.md §1.3 "Starting item"; brief §13.
#   Human    nothing
#   Hollin   15 Torches (already an item)
#   Vessari  Tuning Shard  - held or carried: crystal ore within 8 tiles pulses (RaceEffects)
#   Murrow   5 Mendcaps    - use: +20 life over 5 s (needs task 11A's Health to heal)
#   Cindrel  Ember Flask   - held: a light (+35% light radius), works underwater
#   Hushed   Hum-Stone     - held: an arrow points to the nearest Well (the spawn until Wells exist)
#
# grant_once(player): adds the race's item on the first world load only. The flag
# lives on the player (`starting_items_given`) so task 07's save keeps it.

const MENDCAP_HEAL := 20.0
const MENDCAP_TIME := 5.0


static func starting_item(race_id: String) -> Dictionary:
	var si: Variant = CharacterData.race(race_id).get("starting_item", null)
	return si if si is Dictionary else {}


static func grant_once(player: Object) -> bool:
	if player == null or bool(player.get("starting_items_given")):
		return false
	var c: Variant = player.get("character")
	var race_id: String = str((c as Dictionary).get("race", "human")) if c is Dictionary else "human"
	player.set("starting_items_given", true)
	var si: Dictionary = starting_item(race_id)
	if si.is_empty():
		return false
	var inv: Variant = player.get("inventory")
	if inv == null or not (inv as Object).has_method("add_item"):
		return false
	(inv as Object).call("add_item", str(si["id"]), int(si["count"]))
	# Every race also starts with a torch for cave exploration
	(inv as Object).call("add_item", "torch", 1)
	return true


# Using an item from the hotbar (wire into your item-use code, e.g. 11A potions).
# Returns true when the item did something and one should be consumed.
static func use(player: Object, item_id: String) -> bool:
	match item_id:
		"mendcap":
			var rt: Variant = player.get_node_or_null("StatsRuntime") if player is Node else null
			if rt == null:
				return false
			(rt as Object).call("add_buff", "item:mendcap", {"heal_per_sec": MENDCAP_HEAL / MENDCAP_TIME}, MENDCAP_TIME)
			return true
	return false
