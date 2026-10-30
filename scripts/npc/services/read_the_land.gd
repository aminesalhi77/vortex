class_name ReadTheLandService
extends RefCounted

## read_the_land — Druid service: biome of room + which NPCs love/hate it.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Combat == null or Combat.world == null or Bosses == null or Bosses.player() == null or Happiness == null:
		return { "text": "%s can't read the land right now." % name, "close": true }
	var tp: Vector2 = Bosses.player().get_tile_pos()
	var biome: String = Happiness.biome_at(Combat.world, int(floor(tp.x)), int(floor(tp.y)))
	var bname: String = NpcRegistry.biome_name(biome)
	return { "text": "%s says: \"This land is %s. I can feel its spirits.\"" % [name, bname], "close": true }
