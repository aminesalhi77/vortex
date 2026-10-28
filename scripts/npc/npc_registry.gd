class_name NpcRegistry
extends RefCounted

## NPC registry — loads data/npc/npcs.json and provides queries.
## Static class, not an autoload.

const DATA_PATH := "res://data/npc/npcs.json"

static var _data: Dictionary = {}

static func ensure_loaded() -> void:
	if not _data.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not (parsed is Dictionary):
		push_error("[NpcRegistry] %s missing or invalid" % DATA_PATH)
		_data = {"npcs": [], "biomes": [], "biome_names": {}, "item_tags": {}}
		return
	_data = parsed

static func all() -> Array[Dictionary]:
	ensure_loaded()
	return (_data.get("npcs", []) as Array).duplicate(true)

static func get_def(id: String) -> Dictionary:
	ensure_loaded()
	for def in (_data.get("npcs", []) as Array):
		if str(def.get("id", "")) == id:
			return def
	return {}

static func item_tag(tag: String) -> Array[String]:
	ensure_loaded()
	var tags: Dictionary = _data.get("item_tags", {})
	if tags is Dictionary:
		var arr: Variant = tags.get(tag, [])
		if arr is Array:
			return arr.duplicate()
	return []

static func biome_name(id: String) -> String:
	ensure_loaded()
	var names: Dictionary = _data.get("biome_names", {})
	if names is Dictionary:
		return str(names.get(id, id))
	return id

static func validate() -> void:
	ensure_loaded()
	var ids: Dictionary = {}
	var npcs: Array = _data.get("npcs", [])
	if not (npcs is Array):
		return
	for def in npcs:
		var id: String = str(def.get("id", ""))
		if ids.has(id):
			push_error("[NpcRegistry] duplicate NPC id: %s" % id)
		else:
			ids[id] = true
		var char: Variant = def.get("character", {})
		if char is Dictionary:
			var app: Variant = char.get("appearance", {})
			if app is Dictionary:
				var result: Dictionary = CharacterData.normalize({"race": str(char.get("race", "human")), "appearance": app})
				if not bool(result.get("ok", false)):
					push_error("[NpcRegistry] invalid appearance for %s: %s" % [id, str(result.get("error", ""))])
		var rels: Variant = def.get("npcs", {})
		if rels is Dictionary:
			for key in ["love", "like", "dislike", "hate"]:
				var list: Variant = rels.get(key, [])
				if list is Array:
					for target in list:
						if not ids.has(str(target)) and str(target) != "":
							push_error("[NpcRegistry] %s references unknown NPC '%s' in %s" % [id, str(target), key])
