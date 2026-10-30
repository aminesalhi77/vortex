class_name HousingCheckService
extends RefCounted

## housing_check — Mayor service: run Housing.check on the room the player stands in.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Housing == null or Combat == null or Combat.world == null or Bosses == null or Bosses.player() == null:
		return { "text": "%s can't check housing right now." % name, "close": true }
	var tp: Vector2 = Bosses.player().get_tile_pos()
	var check: Dictionary = Housing.check(Combat.world, int(floor(tp.x)), int(floor(tp.y)))
	if bool(check.get("ok", false)):
		return { "text": "%s says: \"This place will do nicely.\"" % name, "close": true }
	var reason: String = str(check.get("reason", "Unknown problem."))
	return { "text": "%s says: \"%s\"" % [name, reason], "close": true }
