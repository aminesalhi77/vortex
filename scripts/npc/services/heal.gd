class_name HealService
extends RefCounted

## heal — Healer service: full heal; price = missing HP × (1 + bosses defeated) copper.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Bosses == null:
		return { "text": "%s says: \"I can't heal you right now.\"" % name, "close": true }
	var player: Node2D = Bosses.player()
	if player == null:
		return { "text": "%s says: \"Where are you?\"" % name, "close": true }
	var hp: Variant = player.get("hp")
	var max_hp: Variant = player.get("max_hp")
	if hp == null or max_hp == null:
		return { "text": "%s says: \"You seem fine to me.\"" % name, "close": true }
	var missing: int = int(max_hp) - int(hp)
	if missing <= 0:
		return { "text": "%s says: \"You're at full health.\"" % name, "close": true }
	var bosses_defeated: int = 0
	if Bosses.has_method("defeated_count"):
		bosses_defeated = int(Bosses.defeated_count())
	var price: int = missing * (1 + bosses_defeated)
	if missing < 10:
		price = 0
	var msg: String = "%s says: \"That'll be %s copper for a full heal.\"" % [name, Wallet.format(price)]
	return { "text": msg, "close": false, "price": price, "missing": missing }
