class_name SalvageService
extends RefCounted

## salvage — Blacksmith service: metal item → half crafting bars.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	var browser: Object = null
	if browser == null:
		return { "text": "%s says: \"I can't salvage without my recipes.\"" % name, "close": true }
	return { "text": "%s says: \"Hand me a metal weapon or tool and I'll break it down for bars.\"" % name, "close": false }
