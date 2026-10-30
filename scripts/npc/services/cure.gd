class_name CureService
extends RefCounted

## cure — Healer service: removes poison/burn/slow via StatusEffects API.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Bosses == null:
		return { "text": "%s says: \"I can't cure you right now.\"" % name, "close": true }
	var player: Object = Bosses.player() if Bosses != null else null
	if player == null:
		return { "text": "%s says: \"Where are you?\"" % name, "close": true }
	if not player.has_method("cure_status"):
		return { "text": "%s says: \"You don't seem to have any ailments.\"" % name, "close": true }
	player.call("cure_status")
	return { "text": "%s says: \"All cured. Feel better.\"" % name, "close": true }
