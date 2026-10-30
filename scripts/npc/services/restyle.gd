class_name RestyleService
extends RefCounted

## restyle — Tailor service: character customiser (clothes/colours) for 50 silver.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	return { "text": "%s says: \"Fifty silver and I'll restyle you from head to toe.\"" % name, "close": false }
