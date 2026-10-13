class_name EnemySpriteFrames
extends RefCounted

# Builds SpriteFrames for an enemy from data/enemy_sheets.json.
# Each enemy has one PNG sheet: rows are animations, columns are frames,
# every cell is cell x cell px, facing right (use flip_h for left), pivot at
# the bottom-centre of the cell (see "pivot").
#
#   var frames := EnemySpriteFrames.build("mother_slime")
#   $AnimatedSprite2D.sprite_frames = frames
#   $AnimatedSprite2D.offset = EnemySpriteFrames.offset_for("mother_slime")
#   $AnimatedSprite2D.play("idle")

const INDEX_PATH := "res://data/enemy_sheets.json"

static var _index: Dictionary = {}
static var _cache: Dictionary = {}


static func index() -> Dictionary:
	if _index.is_empty():
		var f := FileAccess.open(INDEX_PATH, FileAccess.READ)
		if f == null:
			push_error("EnemySpriteFrames: cannot open %s" % INDEX_PATH)
			return {}
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			_index = parsed
	return _index


static func has_enemy(id: String) -> bool:
	return index().has(id)


static func build(id: String) -> SpriteFrames:
	if _cache.has(id):
		return _cache[id]
	var entry: Dictionary = index().get(id, {})
	if entry.is_empty():
		push_error("EnemySpriteFrames: unknown enemy '%s'" % id)
		return null
	var tex: Texture2D = load(entry["sheet"])
	if tex == null:
		push_error("EnemySpriteFrames: missing sheet %s" % entry["sheet"])
		return null
	var cell: int = int(entry["cell"][0])
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for row: Dictionary in entry["rows"]:
		var anim: String = row["name"]
		var durations: Array = row["durations"]
		# Speed is 1 fps so each frame's relative duration is its time in seconds.
		sf.add_animation(anim)
		sf.set_animation_speed(anim, 1.0)
		sf.set_animation_loop(anim, bool(row["loop"]))
		for i in int(row["frames"]):
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * cell, int(row["row"]) * cell, cell, cell)
			sf.add_frame(anim, at, float(durations[i]))
	_cache[id] = sf
	return sf


# Offset that puts the sheet's pivot (feet) on the node's origin.
static func offset_for(id: String) -> Vector2:
	var entry: Dictionary = index().get(id, {})
	if entry.is_empty():
		return Vector2.ZERO
	var cell: float = float(entry["cell"][0])
	var pivot: Array = entry["pivot"]
	return Vector2(cell * 0.5 - float(pivot[0]), cell * 0.5 - float(pivot[1]) - 1.0)
