class_name MountDef
extends RefCounted

# ============================================================
#	MountDef — one mount profile from data/mounts.json
# ============================================================
# Keyed by the summon item's id (the item has category "mount"). Every number
# is in pixels: px/s for speeds, px/s^2 for accel/friction. hitbox is the
# collision box around the feet; rider is the seat (the rider's hips) relative
# to the feet, facing right, y negative = up.

const ARCHETYPES: Array[String] = ["ground", "bouncing", "dashing", "hovering", "flying", "special"]

var id: String = ""
var mount_name: String = ""
var tier: int = 1
var archetype: String = "ground"
var speed: float = 200.0
var jump: float = 420.0
var gravity: float = 1.0
var accel: float = 1000.0
var friction: float = 1200.0
var max_fall: float = 900.0
var hitbox: Vector2 = Vector2(24.0, 48.0)
var rider: Vector2 = Vector2(0.0, -28.0)
var hits: int = 1
var absorb: int = 0
var ability: Dictionary = {}
var passives: Dictionary = {}
var fly: Dictionary = {}
var hover: Dictionary = {}
var bounce: Dictionary = {}
var special: Dictionary = {}
var fx: Dictionary = {}
var sfx: Dictionary = {}
var source: Dictionary = {}
var sheet_path: String = ""
var frame_size: Vector2i = Vector2i(48, 48)
var frames: int = 8
var feet: Vector2 = Vector2(24.0, 48.0)
var art: Dictionary = {}
var raw: Dictionary = {}


static func from_json(e: Dictionary) -> MountDef:
	var d := MountDef.new()
	d.raw = e
	d.id = str(e.get("id", ""))
	d.mount_name = str(e.get("name", d.id))
	d.tier = int(e.get("tier", 1))
	d.archetype = str(e.get("archetype", "ground"))
	d.speed = float(e.get("speed", 200.0))
	d.jump = float(e.get("jump", 420.0))
	d.gravity = float(e.get("gravity", 1.0))
	d.accel = float(e.get("accel", 1000.0))
	d.friction = float(e.get("friction", 1200.0))
	d.max_fall = float(e.get("max_fall", 900.0))
	d.hitbox = _vec(e.get("hitbox", null), Vector2(24.0, 48.0))
	d.rider = _vec(e.get("rider", null), Vector2(0.0, -28.0))
	d.hits = int(e.get("hits", 1))
	d.absorb = int(e.get("absorb", 0))
	d.ability = _dict(e.get("ability", {}))
	d.passives = _dict(e.get("passives", {}))
	d.fly = _dict(e.get("fly", {}))
	d.hover = _dict(e.get("hover", {}))
	d.bounce = _dict(e.get("bounce", {}))
	d.special = _dict(e.get("special", {}))
	d.fx = _dict(e.get("fx", {}))
	d.sfx = _dict(e.get("sfx", {}))
	d.source = _dict(e.get("source", {}))
	d.art = _dict(e.get("art", {}))
	var sheet: Dictionary = _dict(e.get("sheet", {}))
	d.sheet_path = str(sheet.get("path", "res://assets/sprites/mounts/%s.png" % d.id))
	var fs: Vector2 = _vec(sheet.get("frame", null), Vector2(48.0, 48.0))
	d.frame_size = Vector2i(int(fs.x), int(fs.y))
	d.frames = int(sheet.get("frames", 8))
	d.feet = _vec(sheet.get("feet", null), Vector2(fs.x * 0.5, fs.y))
	return d


# True when the profile can be ridden as written: a known archetype, a box at
# least as big as the standing player in both directions (so dismounting can
# never leave the player inside a wall) and sane speeds.
func is_valid() -> bool:
	if id.is_empty() or not ARCHETYPES.has(archetype):
		return false
	if hitbox.x < 14.0 or hitbox.y < 44.0:
		return false
	return speed > 0.0 and accel > 0.0 and friction > 0.0 and hits >= 1


# The art is drawn art.scale x the size of its plan (make_mount_art.py), so
# effects anchored on the body scale with it. 1.0 for profiles without it.
func art_scale() -> float:
	return maxf(float(art.get("scale", 1.0)), 0.1)


func ability_kind() -> String:
	return str(ability.get("kind", ""))


func special_mode() -> String:
	return str(special.get("mode", ""))


func is_flyer() -> bool:
	return archetype == "flying"


func is_hoverer() -> bool:
	return archetype == "hovering"


func num(dict_name: String, key: String, fallback: float) -> float:
	var d: Dictionary = get(dict_name)
	return float(d.get(key, fallback))


func passive(key: String) -> Variant:
	return passives.get(key, null)


func has_passive(key: String) -> bool:
	var v: Variant = passives.get(key, null)
	if v == null:
		return false
	if v is bool:
		return v
	return true


func color(hex: String, fallback: Color = Color.WHITE) -> Color:
	if hex.is_empty():
		return fallback
	return ItemDef.parse_color(hex)


static func _vec(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float((v as Array)[0]), float((v as Array)[1]))
	return fallback


static func _dict(v: Variant) -> Dictionary:
	if v is Dictionary:
		return v
	return {}
