class_name WellLoreService
extends RefCounted

## well_lore — Well-Keeper service: lists which of the nine sigils found.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Town == null:
		return { "text": "%s has no well lore records." % name, "close": true }
	var found: int = 0
	for key in Town.present.keys():
		if key.begins_with("sigil_"):
			found += 1
	return { "text": "%s says: \"I sense %d of the nine sigils have been claimed.\"" % [name, found], "close": true }
