class_name HatchEggService
extends RefCounted

## hatch_egg — Beastkeeper service: explains pet egg system.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	return { "text": "%s says: \"Pet eggs? Those need warmth and time. Not my specialty yet.\"" % name, "close": true }
