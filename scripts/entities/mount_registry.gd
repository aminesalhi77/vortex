class_name MountRegistry
extends RefCounted

# ============================================================
#	MountRegistry — static registry over data/mounts.json
# ============================================================
# Mirrors ItemRegistry: lazy load on first access, cached for the session.
# A mount is an item (category "mount") plus a profile here with the same id.
# An item without a profile is a mount the game cannot ride yet: it is ignored,
# never an error, so a half-applied pack still boots.

const MOUNTS_PATH := "res://data/mounts.json"
# Chance that an opened chamber chest also holds a mount from its depth band.
const CHEST_CHANCE := 0.05
const AUDIO_CATALOG_PATH := "res://data/audio_catalog.json"

static var _defs: Dictionary = {}
static var _order: Array[String] = []
static var _loaded: bool = false
static var _sfx: Dictionary = {}
static var _sfx_loaded: bool = false


static func get_def(id: String) -> MountDef:
	_ensure_loaded()
	var found: Variant = _defs.get(id, null)
	if found == null:
		return null
	var d: MountDef = found
	return d


static func has_mount(id: String) -> bool:
	return get_def(id) != null


# Every ridable id, in data order (tier 1 first).
static func all_ids() -> Array[String]:
	_ensure_loaded()
	return _order.duplicate()


# True for an item the player can ride: the catalog says "mount" and a profile exists.
static func is_mount_item(item_id: String) -> bool:
	if not has_mount(item_id):
		return false
	var def: ItemDef = ItemRegistry.get_item(item_id)
	return def != null and def.category == "mount"


# The ids a chest in this depth band may roll ("chest" sources of that tier).
static func chest_pool(tier: int) -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for id: String in _order:
		var d: MountDef = _defs[id]
		if str(d.source.get("kind", "")) == "chest" and int(d.source.get("tier", 0)) == tier:
			out.append(id)
	return out


# Deterministic chest roll. `roll_a` decides whether a mount drops, `roll_b`
# which one; both come from the chest's own seeded sequence.
static func chest_mount(tier: int, roll_a: float, roll_b: float) -> String:
	if roll_a >= CHEST_CHANCE:
		return ""
	var pool: Array[String] = chest_pool(clampi(tier, 1, 6))
	if pool.is_empty():
		return ""
	return pool[clampi(int(roll_b * float(pool.size())), 0, pool.size() - 1)]


# Files of an audio_catalog "sfx" entry, or [] when the id is absent. Mount
# sounds are optional: a missing id or file is silence, never an error.
static func sfx_files(sfx_id: String) -> Array:
	if not _sfx_loaded:
		_sfx_loaded = true
		if FileAccess.file_exists(AUDIO_CATALOG_PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AUDIO_CATALOG_PATH))
			if parsed is Dictionary:
				var s: Variant = (parsed as Dictionary).get("sfx", {})
				if s is Dictionary:
					_sfx = s
	var e: Variant = _sfx.get(sfx_id, null)
	if not (e is Dictionary):
		return []
	var files: Variant = (e as Dictionary).get("files", [])
	return files if files is Array else []


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(MOUNTS_PATH):
		push_warning("[Vortex] %s missing: no mount can be ridden" % MOUNTS_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOUNTS_PATH))
	if not (parsed is Dictionary):
		push_error("[Vortex] mounts file is not a JSON object: %s" % MOUNTS_PATH)
		return
	var list: Variant = (parsed as Dictionary).get("mounts", null)
	if not (list is Array):
		push_error("[Vortex] mounts file has no 'mounts' array: %s" % MOUNTS_PATH)
		return
	for entry: Variant in (list as Array):
		if not (entry is Dictionary):
			continue
		var d: MountDef = MountDef.from_json(entry as Dictionary)
		if not d.is_valid():
			push_warning("[Vortex] skipping invalid mount profile: %s" % d.id)
			continue
		if _defs.has(d.id):
			push_warning("[Vortex] duplicate mount profile: %s" % d.id)
			continue
		_defs[d.id] = d
		_order.append(d.id)
