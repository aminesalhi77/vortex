class_name GemTradeService
extends RefCounted

## gem_trade — Jeweler service: 2 of one gem → 1 of another.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	var tags: Array = NpcRegistry.item_tag("any_gem")
	if tags.is_empty():
		return { "text": "%s says: \"I don't deal in gems.\"" % name, "close": true }
	return { "text": "%s says: \"Two of one gem, one of another. What do you have?\"" % name, "close": false }
