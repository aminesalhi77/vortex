class_name TownReportService
extends RefCounted

## town_report — Mayor service: list every NPC with icon, mood, multiplier, reasons.
static func run(npc_id: String) -> Dictionary:
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	var name: String = str(def.get("name", npc_id))
	if Town == null:
		return { "text": "%s has no town data." % name, "close": true }
	var lines: Array = []
	for npc in Town.present.keys():
		var ndef: Dictionary = NpcRegistry.get_def(npc)
		var mult: float = Happiness.get_multiplier(npc)
		var mood: String = _mood_word(mult)
		var reasons: Array = Happiness.get_reasons(npc)
		var reason_str: String = ""
		if reasons.size() > 0:
			reason_str = reasons[0]
		lines.append("%s — %s (×%.2f) %s" % [str(ndef.get("name", npc)), mood, mult, reason_str])
	if lines.is_empty():
		return { "text": "%s says: \"No one lives here yet.\"" % name, "close": true }
	var text: String = "%s's town report:\n" % name
	for i in range(lines.size()):
		if i > 0:
			text += "\n"
		text += lines[i]
	return { "text": text, "close": true }

static func _mood_word(m: float) -> String:
	if m <= 0.82: return "Ecstatic"
	elif m <= 0.92: return "Happy"
	elif m <= 1.05: return "Content"
	elif m <= 1.2: return "Unhappy"
	return "Miserable"
