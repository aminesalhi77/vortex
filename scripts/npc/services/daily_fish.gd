class_name DailyFishService
extends RefCounted

## daily_fish — Angler service: asks for one fish per day; reward = coins + bait/potion.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	return { "text": "%s says: \"Bring me a fine fish and I'll make it worth your while.\"" % name, "close": false }
