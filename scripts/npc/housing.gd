class_name Housing
extends RefCounted

## Housing — room validation using iterative flood fill (no recursion).
## check(world, x, z) returns {ok, reason, cells, rect, furniture}

const MIN_CELLS := 40
const MAX_CELLS := 750
const MIN_HEIGHT := 3
const MIN_WIDTH := 6

## Tile constants for housing roles (must match Constants + PLACEABLE in ItemRegistry)
const T_DOOR := 147
const T_IRON_DOOR := 148
const T_CHAIR := 149
const T_TABLE := 150
const T_CAMPFIRE := 151
const T_CANDLE := 152
const T_LANTERN := 153
const T_TORCH := 29

static var _placeable_by_tile: Dictionary = {}

static func _ensure_placeables() -> void:
	if not _placeable_by_tile.is_empty():
		return
	# Load data/placeables.json for housing roles keyed by tile id
	var path := "res://data/placeables.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	var list: Variant = parsed.get("placeables", [])
	if not (list is Array):
		return
	for entry in list:
		if not (entry is Dictionary):
			continue
		var tile: Variant = entry.get("tile", null)
		var role: Variant = entry.get("housing", "")
		if tile != null and role != "":
			_placeable_by_tile[int(tile)] = str(role)

static func _role_of(tile: int) -> String:
	_ensure_placeables()
	return _placeable_by_tile.get(tile, "")

static func check(world: WorldData, x: int, z: int) -> Dictionary:
	_ensure_placeables()
	if world == null:
		return { "ok": false, "reason": "No world." }
	# Must start on an air cell
	if world.get_tile(x, 0, z) != Constants.T_AIR:
		return { "ok": false, "reason": "Not an empty space." }

	# Iterative flood fill over air cells, 4-way. Solid tiles block.
	var stack: Array = [ Vector2i(x, z) ]
	var visited: Dictionary = {}
	var min_x: int = x
	var max_x: int = x
	var min_z: int = z
	var max_z: int = z
	var has_door: bool = false
	var has_light: bool = false
	var has_table: bool = false
	var has_chair: bool = false
	var cells: int = 0
	var reached_sky: bool = false

	while stack.size() > 0:
		if cells >= MAX_CELLS:
			return { "ok": false, "reason": "Room too large — I need something cozier." }
		var cur: Vector2i = stack.pop_back()
		if visited.has(cur):
			continue
		visited[cur] = true
		cells += 1
		min_x = mini(min_x, cur.x)
		max_x = maxi(max_x, cur.x)
		min_z = mini(min_z, cur.y)
		max_z = maxi(max_z, cur.y)

		# Check if this cell has open sky above (not enclosed from top)
		var above_z: int = cur.y - 1
		if above_z >= 0 and world.get_tile(cur.x, 0, above_z) == Constants.T_AIR:
			reached_sky = true

		# Check what object is at this cell (door, light, table, chair)
		var t: int = world.get_tile(cur.x, 0, cur.y)
		var role: String = _role_of(t)
		match role:
			"door": has_door = true
			"light": has_light = true
			"table": has_table = true
			"chair": has_chair = true

		# Flood to 4 neighbors
		var neighbors: Array = [
			Vector2i(cur.x + 1, cur.y),
			Vector2i(cur.x - 1, cur.y),
			Vector2i(cur.x, cur.y + 1),
			Vector2i(cur.x, cur.y - 1),
		]
		for n in neighbors:
			if visited.has(n):
				continue
			if n.x < 0 or n.y < 0:
				continue
			var nt: int = world.get_tile(n.x, 0, n.y)
			if nt == Constants.T_AIR:
				stack.push_back(n)

	if cells < MIN_CELLS:
		return { "ok": false, "reason": "Too small. I need room to breathe." }
	if reached_sky:
		return { "ok": false, "reason": "Not enclosed — I can see the sky." }
	if not has_door:
		return { "ok": false, "reason": "Missing a door." }
	if not has_light:
		return { "ok": false, "reason": "Missing a light source." }
	if not has_table:
		return { "ok": false, "reason": "Missing a table." }
	if not has_chair:
		return { "ok": false, "reason": "Missing a chair." }

	var rect: Rect2i = Rect2i(min_x, min_z, max_x - min_x + 1, max_z - min_z + 1)
	return {
		"ok": true,
		"reason": "This place will do nicely.",
		"cells": cells,
		"rect": rect,
		"furniture": { "light": has_light, "table": has_table, "chair": has_chair, "door": has_door }
	}
