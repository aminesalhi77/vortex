class_name BossData
extends RefCounted
## Static, cached access to data/bosses.json (generated from docs/bosses/BOSS_BIBLE.md)
## and to the boss sprites cut from the reference art (assets/sprites/bosses/<id>/<part>.png).

const PATH := "res://data/bosses.json"
const SPRITE_DIR := "res://assets/sprites/bosses/"
const AI_DIR := "res://scripts/bosses/ai/"

## Progression order (main chain first, then the optional bosses).
const ORDER := [
	"buried_king", "choir", "rotmother", "mouths_keeper", "warden", "iron_congregation",
	"frozen_vigil", "drowned_choir", "first_visitor", "the_mouth",
	"grinning_trader", "hive_mother", "singed_one", "the_silence", "tides_of_vael", "forgotten_king",
]

static var _bosses: Dictionary = {}
static var _loaded: bool = false
static var _sprites: Dictionary = {}


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		push_error("BossData: %s is missing" % PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary and (parsed as Dictionary).get("bosses") is Dictionary:
		_bosses = (parsed as Dictionary)["bosses"]
	else:
		push_error("BossData: %s has no 'bosses' object" % PATH)


static func ids() -> Array:
	_ensure()
	var out: Array = []
	for id: String in ORDER:
		if _bosses.has(id):
			out.append(id)
	for id: Variant in _bosses.keys():
		if not out.has(id):
			out.append(id)
	return out


static func has_boss(id: String) -> bool:
	_ensure()
	return _bosses.has(id)


static func get_boss(id: String) -> Dictionary:
	_ensure()
	return _bosses.get(id, {})


static func display_name(id: String) -> String:
	return String(get_boss(id).get("name", id))


## The boss whose summon item this is, or "".
static func boss_for_item(item_id: String) -> String:
	_ensure()
	for id: Variant in _bosses.keys():
		var s: Dictionary = (_bosses[id] as Dictionary).get("summon", {})
		if String(s.get("item", "")) == item_id:
			return String(id)
	return ""


## Boss sprite part, cached. owner "_shared" holds the generic particles
## (orb_white, note, acorn, honey, stinger, petal, ember, rock). Missing = null.
static func sprite(owner: String, part: String) -> Texture2D:
	var key: String = owner + "/" + part
	if _sprites.has(key):
		return _sprites[key]
	var path: String = SPRITE_DIR + owner + "/" + part + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_sprites[key] = tex
	return tex


## Every sprite part a boss folder has (for probes and the debug viewer).
static func parts(owner: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(SPRITE_DIR + owner)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".png"):
			out.append(f.get_basename())
	out.sort()
	return out


## Instantiates the boss: scripts/bosses/ai/<id>.gd (falls back to the plain Boss).
static func create(id: String) -> Boss:
	var path: String = AI_DIR + id + ".gd"
	var b: Boss = null
	if ResourceLoader.exists(path):
		b = (load(path) as GDScript).new() as Boss
	else:
		push_warning("BossData: no AI script for %s, using the base Boss" % id)
		b = Boss.new()
	b.name = "Boss_" + id
	b.setup(id)
	return b


static func color_of(hex: String) -> Color:
	return Color.from_string(hex, Color.WHITE)
