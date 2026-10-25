class_name MountFx
extends Node2D

# ============================================================
#	MountFx — a mount's trails, dust, bursts, flames and hazards
# ============================================================
# One node per player (sibling of MountVisual). Particles live in world space
# (top_level) so a trail stays where it was left, and are drawn directly, like
# ParticleBurst: a few hundred textured quads, no node per particle.
#
# Three layers, Terraria-style:
#   this node   normal blend, over the mount, under the rider: dust, smoke, leaves, pages, drops, ground marks
#   "Front"     normal blend, over the rider: the crisp pixel sprite of every glowing particle
#               (flames, embers, sparkles, motes, spores, glyphs) and the summon smoke cloud
#   "Glow"      additive, over everything: a soft halo behind each glowing particle, flashes
# Glowing particles are drawn twice (sprite + halo) so they read on a bright sky
# as well as in a dark cave. Textures come from assets/sprites/mounts/fx/
# (make_mount_art.py), modulated per particle (flames are pre-coloured); a
# missing texture falls back to a plain rect. Positions snap to whole pixels.
#
# Randomness is a counter hashed through GenRng.hash01, never the engine RNG.
# Everything a mount emits is data: def.fx = {
#   "trail":   [spec...]    continuous, gated by "when"
#   "land" / "ability" / "hit" / "summon" / "dismount" / "ko": [spec...] bursts
#   "light": {...}          (MountController owns the light)
#   "idle":  "sway" | ...   (MountVisual owns the runtime tilt) }
# spec = {kind, when, rate|count, colors, life, size, at, glow, fall, ...}

const MAX_PARTS := 360
const SEED := 0x4D4F554E
const GRAVITY := 900.0
const FX_DIR := "res://assets/sprites/mounts/fx/"
const GROUND_KINDS: Array[String] = ["print", "slime", "rime", "splat", "streak"]
const ADDITIVE_KINDS: Array[String] = ["flame", "ember", "spark", "glint", "mote", "spore", "glyph", "ring",
	"implode", "orbit", "flash"]
# kind -> texture base name (frames are "<base>_<n>" when animated)
const TEX := {
	"dust": "dust", "steam": "smoke", "smoke": "smoke", "soot": "smoke", "puff": "smoke",
	"flame": "flame", "ember": "ember", "spark": "spark", "glint": "spark", "mote": "glow", "spore": "glow",
	"implode": "glow", "flash": "glow", "glyph": "glyph", "orbit": "glyph", "drop": "drop", "wake": "drop",
	"bubble": "bubble", "leaf": "leaf", "petal": "petal", "feather": "feather", "page": "page", "shard": "shard",
}
const ANIMATED := {"smoke": 4, "flame": 4, "glyph": 5}
const VARIANTS := {"dust": 3}
const HALO_ALPHA := 0.32
const DUST_GRAVITY := 380.0

var controller: MountController = null
var def: MountDef = null

var _parts: Array[Dictionary] = []
var _acc: Array[float] = []
var _n: int = 0
var _t: float = 0.0
var _orbit: Dictionary = {}
var _step_foot: int = 0
var _tex: Dictionary = {}
var _glow_layer: Node2D = null
var _front: Node2D = null


func _ready() -> void:
	top_level = true
	z_as_relative = true
	_front = Node2D.new()
	_front.name = "Front"
	_front.top_level = true
	_front.z_index = 2
	add_child(_front)
	_front.draw.connect(_draw_front)
	_glow_layer = Node2D.new()
	_glow_layer.name = "Glow"
	_glow_layer.top_level = true
	_glow_layer.z_index = 2
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_layer.material = add
	add_child(_glow_layer)
	_glow_layer.draw.connect(_draw_glow)
	for base: String in ["smoke", "flame", "glyph"]:
		for k: int in int(ANIMATED[base]):
			_load_tex("%s_%d" % [base, k])
	for base: String in VARIANTS:
		for k: int in int(VARIANTS[base]):
			_load_tex("%s_%d" % [base, k])
	for base: String in ["glow", "spark", "ember", "drop", "bubble", "leaf", "petal", "feather", "page", "shard"]:
		_load_tex(base)


func _load_tex(key: String) -> void:
	var path: String = FX_DIR + key + ".png"
	if ResourceLoader.exists(path):
		_tex[key] = load(path) as Texture2D


func begin(d: MountDef) -> void:
	def = d
	_acc.clear()
	_orbit = {}
	for spec: Variant in _list("trail"):
		_acc.append(0.0)
		if str((spec as Dictionary).get("kind", "")) == "orbit":
			_orbit = spec


func end() -> void:
	def = null
	_orbit = {}


func _list(key: String) -> Array:
	if def == null:
		return []
	var l: Variant = def.fx.get(key, [])
	return l if l is Array else []


func _r() -> float:
	_n += 1
	return GenRng.hash01(_n, 7, SEED)


func _rs() -> float:
	return _r() * 2.0 - 1.0


func _feet() -> Vector2:
	var p: Node2D = get_parent() as Node2D
	return p.global_position if p != null else Vector2.ZERO


func _dir() -> float:
	var p: Node = get_parent()
	var f: Variant = p.get("facing") if p != null else null
	return -1.0 if f is Vector2 and (f as Vector2).x < 0.0 else 1.0


func _anchor(at: String) -> Vector2:
	var pos: Vector2 = _feet()
	if def == null:
		return pos
	var w: float = def.hitbox.x * def.art_scale()
	var h: float = def.hitbox.y * def.art_scale()
	var d: float = _dir()
	match at:
		"top":
			return pos + Vector2(_rs() * w * 0.35, -h + 4.0)
		"head":
			return pos + Vector2(d * w * 0.55, -h * 0.75)
		"back":
			return pos + Vector2(-d * w * 0.55, -h * 0.4 + _rs() * 3.0)
		"chimney":
			return pos + Vector2(-d * w * 0.3, -h * 0.9)
		"bottom":
			return pos + Vector2(_rs() * w * 0.35, -2.0)
		"front":
			return pos + Vector2(d * (w * 0.5 + 2.0), -h * 0.3 + _rs() * h * 0.25)
		"center":
			return pos + Vector2(_rs() * w * 0.35, -h * 0.45 + _rs() * h * 0.25)
		"cloud":
			return pos + Vector2(-d * w * 0.25 + _rs() * 6.0, -h + 6.0)
	return pos + Vector2(-d * w * 0.3 + _rs() * w * 0.2, 0.0)


func _color(spec: Dictionary) -> Color:
	var cols: Variant = spec.get("colors", ["#ffffff"])
	if not (cols is Array) or (cols as Array).is_empty():
		return Color.WHITE
	var a: Array = cols
	return ItemDef.parse_color(str(a[int(_r() * float(a.size())) % a.size()]))


# The tile under the feet, for dust in the ground's own colour.
func _ground_color() -> Color:
	var p: Node = get_parent()
	if p == null:
		return Color(0.6, 0.55, 0.45)
	var t: int = MountMotion.tile_under_feet(p)
	if t == Constants.T_AIR or not Constants.is_solid(t):
		return Color(0.75, 0.72, 0.68)
	return Constants.side_color(t).lightened(0.15)


# ------------------------------------------------------------ public

# Continuous emission. Called by MountController.post_move() every physics step.
func tick(delta: float) -> void:
	if def == null or controller == null:
		return
	var p: Node2D = get_parent() as Node2D
	var v: Vector2 = p.get("velocity")
	var airborne_kind: bool = def.archetype == "flying" or def.archetype == "hovering"
	var spd: float = v.length() if airborne_kind else absf(v.x)
	var frac: float = clampf(spd / maxf(def.speed, 1.0), 0.0, 1.0)
	var moving: bool = spd > MountController.MOVING_MIN
	var trail: Array = _list("trail")
	for i: int in trail.size():
		var spec: Dictionary = trail[i]
		if not _when(str(spec.get("when", "moving")), moving, spec):
			continue
		var rate: float = float(spec.get("rate", 0.0))
		if str(spec.get("when", "")) == "moving":
			rate *= frac
		_acc[i] += rate * delta
		while _acc[i] >= 1.0:
			_acc[i] -= 1.0
			_emit(spec, _anchor(str(spec.get("at", "feet"))))
	# ground mounts kick up dust in the colour of the tile they run on
	if controller.grounded and not airborne_kind and frac > 0.55 and not controller.on_water:
		if _r() < delta * 26.0 * frac:
			_emit({"kind": "dust", "life": 0.45, "size": 1.0}, _feet() + Vector2(-_dir() * def.hitbox.x * 0.3 + _rs() * 4.0, -1.0), 0, 1, _ground_color())
	if controller.dash_t > 0.0:
		for spec: Variant in _list("ability"):
			if str((spec as Dictionary).get("kind", "")) == "streak":
				_emit(spec as Dictionary, _feet())
		if _r() < 0.6:
			_emit({"kind": "dust", "life": 0.35, "size": 1.3}, _feet() + Vector2(_rs() * 4.0, -1.0), 0, 1, _ground_color())


func _when(w: String, moving: bool, spec: Dictionary) -> bool:
	var c: MountController = controller
	if spec.has("on_set") and not Constants.in_mount_tile_set(str(spec["on_set"]), MountMotion.tile_under_feet(get_parent())):
		return false
	match w:
		"always":
			return true
		"moving":
			return moving
		"hovering":
			return (c.vmode == "hold" or c.vmode == "hover") and not c.grounded
		"flying":
			return c.vmode == "fly" and not c.grounded
		"climbing":
			return c.climbing
		"digging":
			return c.digging
		"in_water":
			return c.in_water
		"on_water":
			return c.on_water and moving
		"on_land":
			return not c.in_water and not c.on_water and moving
	return false


# Burst events: "summon", "dismount", "ko", "land", "ability", "hit", "step".
func event(ev: String, flag: bool = false) -> void:
	if def == null:
		return
	if ev == "step":
		_step_foot += 1
		for spec: Variant in _list("trail"):
			var s: Dictionary = spec
			if str(s.get("when", "")) != "step":
				continue
			if bool(s.get("on_water", false)) and not controller.on_water:
				continue
			var x_off: float = (-0.25 if _step_foot % 2 == 0 else 0.15) * def.hitbox.x * _dir()
			_emit(s, _feet() + Vector2(x_off, 0.0))
		if def.archetype != "flying" and def.archetype != "hovering" and controller.grounded:
			for k: int in 2:
				_emit({"kind": "dust", "life": 0.4, "size": 1.0}, _feet() + Vector2(_rs() * def.hitbox.x * 0.4, -1.0), 0, 1, _ground_color())
		return
	if ev == "summon" or ev == "dismount" or ev == "ko":
		_smoke_puff(ev)
	if ev == "land" and controller.grounded:
		for k: int in 6:
			_emit({"kind": "dust", "life": 0.5, "size": 1.3, "spread": true}, _feet() + Vector2(_rs() * def.hitbox.x * 0.5, -1.0), k, 6, _ground_color())
	var specs: Array = _list(ev)
	if specs.is_empty():
		specs = _default_burst(ev)
	for spec: Variant in specs:
		var s: Dictionary = spec
		if bool(s.get("if_ability", false)) and not flag:
			continue
		var burst: int = int(s.get("count", 6))
		var at: String = "feet" if ev == "land" else "center"
		for k: int in burst:
			_emit(s, _anchor(at), k, burst)


# The Terraria summon/dismount cloud: a ring of smoke puffs that billow out and
# fade, a flash, and sparkles in the mount's accent colour.
func _smoke_puff(ev: String) -> void:
	var w: float = def.hitbox.x * def.art_scale()
	var h: float = def.hitbox.y * def.art_scale()
	var c: Vector2 = _feet() - Vector2(0.0, h * 0.45)
	var n: int = 16 if ev != "ko" else 22
	var tint: Color = def.color(str(def.art.get("light", "#ffffff"))).lerp(Color(0.92, 0.92, 0.95), 0.6)
	var accent: Color = def.color(str(def.art.get("accent", "#ffffff")))
	for k: int in n:
		var a: float = TAU * float(k) / float(n) + _rs() * 0.2
		var off := Vector2(cos(a) * w * 0.45, sin(a) * h * 0.4)
		_add({"kind": "puff", "p": c + off * 0.6, "v": off * (2.2 + _r() * 1.4) + Vector2(0.0, -18.0), "g": -20.0,
			"life": 0.55 + _r() * 0.25, "max": 0.8, "size": 1.0 + _r() * 0.6, "color": tint, "drag": 3.5,
			"seed": _r() * TAU, "grow": 1.2, "add": false, "front": true})
	_add({"kind": "flash", "p": c, "v": Vector2.ZERO, "g": 0.0, "life": 0.25, "max": 0.25, "size": maxf(w, h) / 6.0,
		"color": accent.lerp(Color.WHITE, 0.4), "seed": 0.0, "add": true})
	for k: int in 10:
		_add({"kind": "spark", "p": c + Vector2(_rs() * w * 0.5, _rs() * h * 0.4), "v": Vector2(_rs() * 40.0, -20.0 - _r() * 40.0),
			"g": 40.0, "life": 0.5 + _r() * 0.3, "max": 0.8, "size": 1.0, "color": accent.lightened(0.3),
			"seed": _r() * TAU, "add": true, "twinkle": true})


func _default_burst(ev: String) -> Array:
	var accent: String = str(def.art.get("accent", "#ffffff"))
	var dark: String = str(def.art.get("dark", "#444444"))
	var body: String = str(def.art.get("body", "#888888"))
	match ev:
		"ko":
			return [{"kind": "shard", "count": 16, "colors": [body, dark, accent], "life": 0.9, "size": 1.5}]
		"hit":
			return [{"kind": "spark", "count": 6, "colors": ["#ffffff", accent], "life": 0.3, "size": 1}]
		"ability":
			return [{"kind": "dust", "count": 6, "colors": [body], "life": 0.4, "size": 1.2}]
	return []


# A summon refused (no room) or a blink/phase with nowhere to go.
func deny(at: Vector2) -> void:
	_add({"kind": "ring", "p": at - Vector2(0.0, 20.0), "v": Vector2.ZERO, "g": 0.0, "life": 0.3, "max": 0.3,
		"size": 14.0, "color": Color(1.0, 0.3, 0.3), "seed": 0.0, "add": true})


# The far end of a teleport: motes rushing in.
func arrive(at: Vector2) -> void:
	if def == null:
		return
	var col: Color = def.color(str(def.art.get("accent", "#ffffff")))
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		var off: Vector2 = Vector2(cos(a), sin(a)) * 22.0
		_add({"kind": "mote", "p": at - Vector2(0.0, def.hitbox.y * 0.5) + off, "v": -off * 2.4, "g": 0.0,
			"life": 0.4, "max": 0.4, "size": 1.0, "color": col, "seed": 0.0, "add": true})


# Live burning flames (Skeleton Fire Horse): world rects MountController hits.
func hazard_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p: Dictionary in _parts:
		if bool(p.get("hazard", false)) and float(p["life"]) > float(p["max"]) * 0.2:
			var at: Vector2 = p["p"]
			out.append(Rect2(at.x - 4.0, at.y - 12.0, 8.0, 12.0))
	return out


func count() -> int:
	return _parts.size()


# ------------------------------------------------------------ spawning

func _emit(spec: Dictionary, at: Vector2, k: int = 0, n: int = 1, tint: Variant = null) -> void:
	var kind: String = str(spec.get("kind", "dust"))
	var life: float = float(spec.get("life", 0.5)) * (0.75 + 0.25 * _r())
	var size: float = float(spec.get("size", 1.0))
	var col: Color = tint if tint is Color else _color(spec)
	var d: float = _dir()
	var additive: bool = ADDITIVE_KINDS.has(kind) or (bool(spec.get("glow", false)) and not GROUND_KINDS.has(kind))
	var part: Dictionary = {"kind": kind, "p": at, "v": Vector2.ZERO, "g": 0.0, "life": life, "max": life,
		"size": size, "color": col, "glow": bool(spec.get("glow", false)), "seed": _r() * TAU, "add": additive}
	match kind:
		"dust":
			# Terraria grit: a few shaded pixels kicked up and back, falling again
			part["v"] = Vector2(-d * 30.0 + _rs() * 35.0, -30.0 - _r() * 55.0)
			if bool(spec.get("spread", false)):
				part["v"] = Vector2(_rs() * 80.0, -25.0 - _r() * 45.0)
			part["g"] = DUST_GRAVITY
			part["drag"] = 1.2
			part["variant"] = clampi(int(size) - 1 + (1 if _r() < 0.4 else 0), 0, 2)
			if bool(spec.get("fall", false)):
				part["v"] = Vector2(_rs() * 10.0, 10.0 + _r() * 15.0)
				part["g"] = 0.0
				part["kind"] = "ash"
		"gravel", "junk", "cog", "shard":
			part["v"] = Vector2(_rs() * 60.0 - d * 20.0, -30.0 - _r() * 60.0)
			part["g"] = GRAVITY
			part["spin"] = _rs() * 12.0
		"spark", "glint":
			part["v"] = Vector2(_rs() * 50.0 - d * 15.0, -25.0 - _r() * 45.0)
			part["g"] = GRAVITY * (0.6 if kind == "spark" else 0.0)
			part["twinkle"] = true
			if bool(spec.get("float", false)):
				part["v"] = Vector2(-d * 10.0 + _rs() * 12.0, _rs() * 10.0)
				part["g"] = 0.0
		"steam", "smoke", "soot":
			part["v"] = Vector2(-d * 10.0 + _rs() * 8.0, -22.0 - _r() * 18.0)
			part["grow"] = 0.9
			part["drag"] = 1.5
			part["size"] = 0.5 + 0.15 * size
		"ember":
			part["v"] = Vector2(_rs() * 14.0, -18.0 - _r() * 26.0)
			part["wobble"] = 22.0
		"ash", "mote", "glyph":
			part["v"] = Vector2(_rs() * 12.0, -12.0 - _r() * 16.0)
			if kind == "ash" or bool(spec.get("fall", false)):
				part["v"] = Vector2(_rs() * 10.0, 8.0 + _r() * 14.0)
			if bool(spec.get("float", false)):
				part["v"] = Vector2(-d * 6.0 + _rs() * 8.0, _rs() * 8.0)
			if kind == "glyph":
				part["frame"] = int(_r() * 5.0)
		"spore":
			part["v"] = Vector2(_rs() * 8.0, (10.0 if bool(spec.get("fall", false)) else -10.0) + _rs() * 6.0)
			part["wobble"] = 12.0
		"drop":
			part["v"] = Vector2(_rs() * 25.0, -10.0 - _r() * 30.0)
			if bool(spec.get("fall", false)) or str(spec.get("at", "")) == "cloud":
				part["v"] = Vector2(_rs() * 4.0, 40.0 + _r() * 30.0)
			part["g"] = GRAVITY * 0.8
		"bubble":
			part["v"] = Vector2(_rs() * 10.0, -30.0 - _r() * 20.0)
			part["wobble"] = 15.0
		"wake":
			part["v"] = Vector2(-d * (40.0 + _r() * 40.0), -40.0 - _r() * 50.0)
			part["g"] = GRAVITY
		"page", "leaf", "petal", "feather":
			part["v"] = Vector2(-d * 15.0 + _rs() * 20.0, 10.0 + _r() * 15.0)
			part["sway"] = 30.0
			part["spin"] = _rs() * 3.0
		"ring":
			part["p"] = at
		"implode":
			var a: float = TAU * float(k) / float(maxi(n, 1))
			var off: Vector2 = Vector2(cos(a), sin(a)) * 22.0
			part["p"] = at + off
			part["v"] = -off / maxf(life, 0.05)
		"afterimage":
			part["p"] = _feet() - Vector2(d * 10.0 * float(k), 0.0)
			part["frame"] = controller.visual.current_frame() if controller != null and controller.visual != null else 0
			part["flip"] = d
		"flame":
			part["p"] = Vector2(at.x + _rs() * 4.0, _feet().y)
			part["hazard"] = bool(spec.get("hazard", false))
			part["v"] = Vector2(0.0, -4.0)
		"print", "slime", "rime", "splat", "streak":
			part["p"] = Vector2(at.x + (_rs() * 6.0 if kind == "splat" else 0.0), _feet().y)
		"orbit":
			return
	if kind == "flame" and bool(spec.get("hazard", false)) and _r() < 0.35:
		# a lick of smoke off the burning trail
		_add({"kind": "smoke", "p": (part["p"] as Vector2) + Vector2(0.0, -6.0), "v": Vector2(_rs() * 6.0, -18.0), "g": 0.0,
			"life": 0.8, "max": 0.8, "size": 0.7, "grow": 0.8, "drag": 1.0, "color": Color(0.25, 0.22, 0.22), "seed": 0.0, "add": false})
	_add(part)


func _add(part: Dictionary) -> void:
	if _parts.size() >= MAX_PARTS:
		_parts.pop_front()
	_parts.append(part)


# ------------------------------------------------------------ simulate + draw

func _process(delta: float) -> void:
	_t += delta
	if _parts.is_empty() and _orbit.is_empty():
		return
	var alive: Array[Dictionary] = []
	for p: Dictionary in _parts:
		var life: float = float(p["life"]) - delta
		if life <= 0.0:
			continue
		p["life"] = life
		var v: Vector2 = p["v"]
		v.y += float(p["g"]) * delta
		if p.has("drag"):
			v *= maxf(0.0, 1.0 - float(p["drag"]) * delta)
		if p.has("sway"):
			v.x += sin(_t * 6.0 + float(p["seed"])) * float(p["sway"]) * delta
		p["v"] = v
		var pos: Vector2 = (p["p"] as Vector2) + v * delta
		if p.has("wobble"):
			pos.x += sin(_t * 9.0 + float(p["seed"])) * float(p["wobble"]) * delta
		p["p"] = pos
		alive.append(p)
	_parts = alive
	queue_redraw()
	_front.queue_redraw()
	_glow_layer.queue_redraw()


func _draw() -> void:
	for p: Dictionary in _parts:
		if not bool(p.get("add", false)) and not bool(p.get("front", false)):
			_draw_part(self, p)


func _draw_front() -> void:
	for p: Dictionary in _parts:
		if bool(p.get("add", false)) or bool(p.get("front", false)):
			_draw_part(_front, p)
	if not _orbit.is_empty() and def != null:
		_draw_orbit(_front, false)


func _draw_glow() -> void:
	for p: Dictionary in _parts:
		if bool(p.get("add", false)):
			_draw_halo(_glow_layer, p)
	if not _orbit.is_empty() and def != null:
		_draw_orbit(_glow_layer, true)


func _tex_for(p: Dictionary) -> Texture2D:
	var kind: String = p["kind"]
	var base: String = str(TEX.get(kind, ""))
	if base.is_empty():
		return null
	if VARIANTS.has(base):
		return _tex.get("%s_%d" % [base, int(p.get("variant", 0)) % int(VARIANTS[base])], null)
	if ANIMATED.has(base):
		var n: int = int(ANIMATED[base])
		var k: float = 1.0 - float(p["life"]) / maxf(float(p["max"]), 0.001)
		var fi: int = clampi(int(k * float(n)), 0, n - 1)
		if base == "flame":
			fi = int(_t * 12.0 + float(p["seed"]) * 3.0) % n
		elif base == "glyph":
			fi = int(p.get("frame", 0)) % n
		return _tex.get("%s_%d" % [base, fi], null)
	if kind in ["mote", "spore", "implode"]:
		return _tex.get("ember", null)
	return _tex.get(base, null)


# Life fraction left (1 -> 0) and the matching opacity.
func _fade(p: Dictionary) -> float:
	var kind: String = p["kind"]
	var k: float = float(p["life"]) / maxf(float(p["max"]), 0.001)
	if GROUND_KINDS.has(kind):
		return minf(k / 0.4, 1.0)
	match kind:
		"flame":
			return minf(1.0, k * 2.5)
		"dust", "gravel", "junk", "cog", "shard":
			return minf(1.0, k * 3.0)
		"smoke", "steam", "soot", "puff":
			return minf(1.0, k * 1.6) * 0.9
	return k


# Drawn size of a textured particle, in whole pixels.
func _sprite_size(p: Dictionary, tex: Texture2D) -> Vector2:
	var kind: String = p["kind"]
	var k: float = float(p["life"]) / maxf(float(p["max"]), 0.001)
	var size: float = float(p["size"])
	var s: float = size
	match kind:
		"dust":
			s = 1.0
		"flame":
			s = size * (1.0 if k > 0.45 else lerpf(0.45, 1.0, k / 0.45))
		"smoke", "steam", "soot", "puff":
			s = size * (1.0 + float(p.get("grow", 0.0)) * (1.0 - k))
		"spark", "glint":
			s = size * (0.6 + 0.5 * absf(sin(_t * 14.0 + float(p["seed"]))))
	var ts: Vector2 = (tex.get_size() * s).round()
	return Vector2(maxf(ts.x, 1.0), maxf(ts.y, 1.0))


func _draw_part(ci: CanvasItem, p: Dictionary) -> void:
	var kind: String = p["kind"]
	var at: Vector2 = (p["p"] as Vector2).round()
	var col: Color = p["color"]
	var size: float = float(p["size"])
	var k: float = float(p["life"]) / maxf(float(p["max"]), 0.001)
	var a: float = _fade(p)
	match kind:
		"ring":
			var r: float = lerpf(2.0, size, 1.0 - k)
			ci.draw_arc(at, r, 0.0, TAU, 28, Color(col, a), 1.0)
			return
		"flash":
			return
		"print", "slime", "rime", "splat":
			var w: float = roundf(size + (2.0 if kind == "slime" else 1.0))
			ci.draw_rect(Rect2(at.x - roundf(w * 0.5), at.y - 1.0, w, 1.0 + (1.0 if kind == "rime" or kind == "splat" else 0.0)), Color(col, a))
			return
		"streak":
			ci.draw_rect(Rect2(at.x - 3.0, at.y - 1.0, 6.0, 1.0), Color(col, a))
			return
		"afterimage":
			_draw_afterimage(ci, p, a)
			return
	var tex: Texture2D = _tex_for(p)
	if tex == null:
		var sz: float = maxf(roundf(size * (1.0 + float(p.get("grow", 0.0)) * (1.0 - k))), 1.0)
		ci.draw_rect(Rect2(at - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(col, a))
		return
	var ts: Vector2 = _sprite_size(p, tex)
	if kind == "flame":
		# pre-coloured; anchored on its base so it burns up from the ground
		ci.draw_texture_rect(tex, Rect2((at - Vector2(ts.x * 0.5, ts.y)).round(), ts), false, Color(1.0, 1.0, 1.0, a))
		return
	var tl: Vector2 = (at - ts * 0.5).round()
	if p.has("spin"):
		ci.draw_set_transform(at, float(p["seed"]) + _t * float(p["spin"]), Vector2.ONE)
		ci.draw_texture_rect(tex, Rect2(-ts * 0.5, ts), false, Color(col, a))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_texture_rect(tex, Rect2(tl, ts), false, Color(col, a))


# The additive bloom behind a glowing particle (and the summon flash).
func _draw_halo(ci: CanvasItem, p: Dictionary) -> void:
	var halo: Texture2D = _tex.get("glow", null)
	if halo == null:
		return
	var kind: String = p["kind"]
	var at: Vector2 = p["p"]
	var col: Color = p["color"]
	var k: float = float(p["life"]) / maxf(float(p["max"]), 0.001)
	var a: float = _fade(p)
	var r: float = 7.0 * float(p["size"])
	match kind:
		"flash":
			r = float(p["size"]) * 3.0 * (1.0 + (1.0 - k))
			a = k * 0.9
		"flame":
			r = 9.0 * float(p["size"])
			at -= Vector2(0.0, 5.0)
			col = Color(1.0, 0.55, 0.2)
			a *= 0.75
		"glyph", "orbit":
			r = 5.0
		"ring", "afterimage":
			return
	ci.draw_texture_rect(halo, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(col, a * HALO_ALPHA * (2.0 if kind == "flash" else 1.0)))


func _draw_afterimage(ci: CanvasItem, p: Dictionary, a: float) -> void:
	if controller == null or controller.visual == null:
		return
	var d: MountDef = def if def != null else controller.def
	if d == null:
		return
	var tex: Texture2D = MountVisual.sheet_texture(d)
	var fw: float = float(d.frame_size.x)
	var fh: float = float(d.frame_size.y)
	var region := Rect2(float(int(p.get("frame", 0))) * fw, 0.0, fw, fh)
	ci.draw_set_transform(p["p"], 0.0, Vector2(float(p.get("flip", 1.0)), 1.0))
	ci.draw_texture_rect_region(tex, Rect2(-d.feet.x, -d.feet.y, fw, fh), region, Color((p["color"] as Color), a * 0.55))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# Rune Throne: glyphs on an ellipse around the seat, drawn each frame: the
# glyph sprites on the front layer, their halos on the additive one.
func _draw_orbit(ci: CanvasItem, halo_pass: bool) -> void:
	var n: int = int(_orbit.get("count", 5))
	var cols: Array = _orbit.get("colors", ["#ffffff"])
	var c: Vector2 = _feet() - Vector2(0.0, def.hitbox.y * def.art_scale() * 0.55)
	for i: int in n:
		var ang: float = _t * 1.3 + TAU * float(i) / float(n)
		var at: Vector2 = (c + Vector2(cos(ang) * 26.0 * def.art_scale(), sin(ang) * 9.0)).round()
		var col: Color = ItemDef.parse_color(str(cols[i % cols.size()]))
		var front: float = 1.0 if sin(ang) > 0.0 else 0.55
		if halo_pass:
			var halo: Texture2D = _tex.get("glow", null)
			if halo != null:
				ci.draw_texture_rect(halo, Rect2(at - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false, Color(col, 0.35 * front))
			continue
		var g: Texture2D = _tex.get("glyph_%d" % (i % 5), null)
		if g != null:
			ci.draw_texture_rect(g, Rect2(at - Vector2(1.0, 2.0), Vector2(3.0, 5.0)), false, Color(col, front))
