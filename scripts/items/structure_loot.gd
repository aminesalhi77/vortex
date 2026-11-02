class_name StructureLoot
extends RefCounted

# Structures pack: loot pools for generated chests (railway stations, buried vaults, etc.).
# Pools are keyed strings in data/structure_loot.json, loaded once at start.
# Every entry: {id, min, max}; count is rolled in [min, max] with the cell seed.

const KEEP_KEYS: Array[String] = ["dungeon_key", "golden_key"]


static var _pools: Dictionary = {}
static var _loaded: bool = false


static func has_pool(pool: String) -> bool:
	_ensure_loaded()
	return _pools.has(pool)


static func roll(pool: String, rng: Callable) -> Array:
	_ensure_loaded()
	var rows: Array = _pools.get(pool, [])
	var out: Array = []
	for row: Variant in rows:
		var d: Dictionary = row
		var id: String = String(d.get("id", ""))
		var mn: int = int(d.get("min", 1))
		var mx: int = int(d.get("max", mn))
		var n: int = mn + int(rng.call() * float(mx - mn + 1))
		if n > 0:
			out.append({"id": id, "count": n})
	return out


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var f: FileAccess = FileAccess.open("res://data/structure_loot.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if parsed is Dictionary:
			_pools = parsed as Dictionary
