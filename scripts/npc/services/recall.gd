class_name RecallService
extends RefCounted

## recall — Well-Keeper service: teleport to world spawn for 20 silver.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
	var copper: int = Wallet.total(inv) if inv != null else 0
	if copper < 2000:
		return { "text": "%s says: \"Recalling to the well costs 20 silver. You don't have enough.\"" % name, "close": true }
	return { "text": "%s says: \"I can recall you to the world spawn for 20 silver.\"" % name, "close": false, "price": 2000 }
