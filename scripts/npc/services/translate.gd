class_name TranslateService
extends RefCounted

## translate — Chronicler service: consume tablet/scroll → lore entry + 1 renown.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Bosses == null:
		return { "text": "%s says: \"I can't translate right now.\"" % name, "close": true }
	var inv: PlayerInventory = Bosses.inventory()
	if inv == null:
		return { "text": "%s says: \"You have nothing to translate.\"" % name, "close": true }
	var has_tablet: bool = inv.count_item("carved_tablet") > 0 or inv.count_item("ancient_scroll") > 0
	if not has_tablet:
		return { "text": "%s says: \"Bring me a tablet or scroll and I'll read it.\"" % name, "close": false }
	return { "text": "%s says: \"I can translate that for you. It'll cost you the tablet.\"" % name, "close": false }
