class_name RecipeBrowserService
extends RefCounted

## recipe_browser — Guide service: opens 17e's recipe browser on the held item.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	var browser: Object = null
	if browser == null or not browser.has_method("open_on_item"):
		return { "text": "%s says: \"Recipe browsing isn't available right now.\"" % name, "close": true }
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	var held: String = ""
	if inv != null and inv.has_method("held_item"):
		held = str(inv.held_item())
	if held.is_empty():
		return { "text": "%s says: \"Show me an item and I'll tell you how to make it.\"" % name, "close": false }
	browser.call("open_on_item", held)
	return { "text": "%s opens the recipe book to %s." % [name, held], "close": true }
