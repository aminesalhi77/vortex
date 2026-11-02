class_name AccessoryCatalog
extends RefCounted

# ============================================================
#	AccessoryCatalog — static access to the accessories pack data
# ============================================================
# data/accessories.json  275 accessories (209 base + 66 tinkered), chest pools,
#                        boss drops, arena rewards, slot counts
# data/wings.json        45 wings: flight numbers, trail, worn sprite
# data/dyes.json         16 dyes: tint colour
#
# Read-only and lazily loaded, like ItemRegistry. Everything that needs to know
# what an accessory does asks here; nothing else parses these files.

const ACCESSORIES_PATH := "res://data/accessories.json"
const WINGS_PATH := "res://data/wings.json"
const DYES_PATH := "res://data/dyes.json"
const ORE_BANDS_PATH := "res://data/ore_bands.json"

const BANDS: Array[String] = ["topsoil", "stonebeds", "crystal", "fungal", "ash", "mouth"]

static var _acc: Dictionary = {}		# id -> record
static var _wings: Dictionary = {}	# id -> record
static var _dyes: Dictionary = {}		# id -> record
static var _meta: Dictionary = {}		# the rest of accessories.json
static var _band_depths: Array = []	# [[band, depth_min, depth_max], ...]
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var a: Dictionary = _read(ACCESSORIES_PATH)
	for r: Variant in a.get("accessories", []):
		var d: Dictionary = r
		_acc[str(d["id"])] = d
	a.erase("accessories")
	_meta = a
	for r: Variant in _read(WINGS_PATH).get("wings", []):
		var d: Dictionary = r
		_wings[str(d["id"])] = d
	for r: Variant in _read(DYES_PATH).get("dyes", []):
		var d: Dictionary = r
		_dyes[str(d["id"])] = d
	var layers: Dictionary = (_read(ORE_BANDS_PATH).get("layers", {}) as Dictionary)
	for band: String in BANDS:
		var l: Dictionary = layers.get(band, {})
		_band_depths.append([band, float(l.get("depth_min", 0)), float(l.get("depth_max", 0))])


static func reload() -> void:
	_acc = {}
	_wings = {}
	_dyes = {}
	_meta = {}
	_band_depths = []
	_loaded = false
	ensure_loaded()


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[AccessoryCatalog] missing %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# ------------------------------------------------------------ lookups

static func is_accessory(id: String) -> bool:
	ensure_loaded()
	return _acc.has(id)


static func is_wing(id: String) -> bool:
	ensure_loaded()
	return _wings.has(id)


static func is_dye(id: String) -> bool:
	ensure_loaded()
	return _dyes.has(id)


static func get_accessory(id: String) -> Dictionary:
	ensure_loaded()
	return _acc.get(id, {})


static func get_wing(id: String) -> Dictionary:
	ensure_loaded()
	return _wings.get(id, {})


static func record(id: String) -> Dictionary:
	ensure_loaded()
	if _acc.has(id):
		return _acc[id]
	return _wings.get(id, {})


static func accessory_ids() -> Array:
	ensure_loaded()
	return _acc.keys()


static func wing_ids() -> Array:
	ensure_loaded()
	return _wings.keys()


static func dye_ids() -> Array:
	ensure_loaded()
	return _dyes.keys()


static func tier(id: String) -> int:
	return int(record(id).get("tier", 0))


static func effects(id: String) -> Dictionary:
	return record(id).get("effects", {})


# Every base accessory inside id (itself for a base one). Two items that share
# any lineage entry cannot be worn together: no duplicate stacking, and no
# wearing a tinkered item next to one of its own parts.
static func lineage(id: String) -> Array:
	var r: Dictionary = record(id)
	if r.has("lineage"):
		return r["lineage"]
	return [id] if not r.is_empty() else []


static func flight(id: String) -> Dictionary:
	return get_wing(id).get("flight", {})


static func trail(id: String) -> Dictionary:
	return get_wing(id).get("trail", {})


static func sprite(id: String) -> Dictionary:
	return get_wing(id).get("sprite", {})


static func dye_color(id: String) -> Color:
	ensure_loaded()
	var d: Dictionary = _dyes.get(id, {})
	if d.is_empty():
		return Color.WHITE
	return Color(str(d.get("color", "#ffffff")))


static func text_lines(id: String) -> Array:
	return record(id).get("text", [])


static func slot_count(kind: String) -> int:
	ensure_loaded()
	return int((_meta.get("slots", {}) as Dictionary).get(kind, 6))


# ------------------------------------------------------------ sources

static func band_for_depth(depth: float) -> String:
	ensure_loaded()
	for b: Variant in _band_depths:
		var a: Array = b
		if depth >= float(a[1]) and depth < float(a[2]):
			return str(a[0])
	if depth < 0.0:
		return "topsoil"
	return "mouth"


static func chest_chance() -> float:
	ensure_loaded()
	return float((_meta.get("chest", {}) as Dictionary).get("chance", 0.0))


static func chest_pool(band: String) -> Array:
	ensure_loaded()
	return ((_meta.get("chest", {}) as Dictionary).get("pools", {}) as Dictionary).get(band, [])


# One accessory id for a chest at `depth` (tiles below the surface), or "".
# `roll` is a Callable returning a float in [0, 1): the chest's own LCG, so the
# result is a runtime roll seeded by the chest cell, not baked world data.
static func chest_roll(depth: float, roll: Callable) -> String:
	var pool: Array = chest_pool(band_for_depth(depth))
	if pool.is_empty() or float(roll.call()) >= chest_chance():
		return ""
	var total: int = 0
	for e: Variant in pool:
		total += int((e as Dictionary).get("weight", 1))
	var pick: float = float(roll.call()) * float(total)
	for e: Variant in pool:
		pick -= float((e as Dictionary).get("weight", 1))
		if pick < 0.0:
			return str((e as Dictionary)["id"])
	return str((pool[pool.size() - 1] as Dictionary)["id"])


# Extra accessory drops for a defeated boss (the tier-defining T4-T6 pieces and
# boss wings). The 16 boss trinkets that already existed stay in bosses.json.
static func boss_drops(boss_id: String) -> Array:
	ensure_loaded()
	return (_meta.get("boss_drops", {}) as Dictionary).get(boss_id, [])


static func arena_reward(arena_id: String) -> String:
	ensure_loaded()
	return str((_meta.get("arena_rewards", {}) as Dictionary).get(arena_id, ""))
