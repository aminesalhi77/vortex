class_name BuyOreService
extends RefCounted

## buy_ore — Prospector service: buys ores at 1.5× sell price.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	return { "text": "%s says: \"I'll buy your ores at a fair rate. What have you got?\"" % name, "close": false }
