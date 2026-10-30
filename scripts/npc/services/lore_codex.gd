class_name LoreCodexService
extends RefCounted

## lore_codex — Chronicler service: Codex screen (lore lines read + translated entries).
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Town == null:
		return { "text": "%s has no lore records." % name, "close": true }
	var count: int = Town.lore_seen.size()
	return { "text": "%s says: \"I have recorded %d lore entries so far.\"" % [name, count], "close": true }
