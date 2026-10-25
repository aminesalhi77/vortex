class_name MountVisual
extends Node2D

# ============================================================
#	MountVisual — the mount sheet, its glowmask, and the rider (child of the player)
# ============================================================
# Drawn BEHIND the player's own body (z_index -1), so the rider sits in front
# of the mount like in Terraria: the near leg drapes over the flank.
#
# The rider is the player's real HD rig (PlayerBody) when its art is installed:
# this node re-poses it every frame after PlayerBody has run — lower body in a
# seated "straddle" (STRADDLE_ANIM / STRADDLE_FRAME) or standing, upper body
# idle unless a weapon action is playing — and moves it so the rig's hip anchor
# sits on the profile's seat. Without rig art, a 4-layer seated rider tinted
# with the character's colours is drawn instead.
#
# Sheet (make_mount_art.py): one row of 16 frames, facing right, feet at the
# bottom centre; sheet.anims = {name: [first, count, fps]}:
#   idle 0-3 · run 4-11 · jump 12 · fall 13 · ability 14-15
# A second sheet (<id>_glow.png, same layout) is drawn additively on top.

const SHEET_DIR := "res://assets/sprites/mounts/"
const RIDER_LAYERS: Array[String] = ["skin", "cloth", "hair", "ink"]
const RIDER_HIPS := Vector2(10.0, 20.0)
const RIDER_FRAMES := 4
const HAND := Vector2(5.0, -9.0)
const OUTLINE := Color(0.102, 0.102, 0.180)
const RUN_FPS_MIN := 7.0
const RUN_FPS_MAX := 14.0
const WING_FPS := 12.0
const RIG_UPPER_KEEP: Array[String] = ["swing", "thrust", "aim", "cast", "hurt"]
# The rig's seated legs: the landing crouch (knees bent, feet under the hips)
# hangs the near leg down the mount's flank, the way Terraria draws a rider.
const STRADDLE_ANIM := "land"
const STRADDLE_FRAME := 0
const DEFAULT_ANIMS := {"idle": [0, 4, 4.0], "run": [4, 8, 12.0], "jump": [12, 1, 0.0], "fall": [13, 1, 0.0], "ability": [14, 2, 10.0]}

var controller: MountController = null
var def: MountDef = null

var _flip: Node2D = null
var _sprite: Sprite2D = null
var _glow: Sprite2D = null
var _riders: Array[Sprite2D] = []
var _t: float = 0.0
var _anim_t: float = 0.0
var _anim: String = "idle"
var _pop: float = 1.0
var _frame: int = 0
var _anims: Dictionary = DEFAULT_ANIMS


func _ready() -> void:
	visible = false
	z_index = -1
	_flip = Node2D.new()
	_flip.name = "Flip"
	add_child(_flip)
	_sprite = Sprite2D.new()
	_sprite.name = "Mount"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_flip.add_child(_sprite)
	_glow = Sprite2D.new()
	_glow.name = "Glow"
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_flip.add_child(_glow)
	for layer: String in RIDER_LAYERS:
		var r := Sprite2D.new()
		r.name = "Rider_" + layer
		r.centered = false
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.hframes = RIDER_FRAMES
		r.offset = -RIDER_HIPS
		_flip.add_child(r)
		_riders.append(r)


func show_mount(d: MountDef) -> void:
	def = d
	var sheet: Dictionary = d.raw.get("sheet", {}) if d.raw.get("sheet", {}) is Dictionary else {}
	var anims: Variant = sheet.get("anims", DEFAULT_ANIMS)
	_anims = anims if anims is Dictionary else DEFAULT_ANIMS
	var tex: Texture2D = sheet_texture(d)
	for s: Sprite2D in [_sprite, _glow]:
		s.hframes = maxi(d.frames, 1)
		s.frame = 0
		s.centered = true
		# Centered, so put the frame's feet pixel on this node's origin.
		s.position = Vector2(float(d.frame_size.x) * 0.5 - d.feet.x, float(d.frame_size.y) * 0.5 - d.feet.y)
		s.rotation = 0.0
	_sprite.texture = tex
	var glow_path: String = str(sheet.get("glow", ""))
	_glow.texture = load(glow_path) as Texture2D if not glow_path.is_empty() and ResourceLoader.exists(glow_path) else null
	_glow.visible = _glow.texture != null
	_apply_rider_colours()
	_pop = 0.0
	_anim_t = 0.0
	visible = true
	var shadow: Variant = _player().get("shadow") if _player() != null else null
	if shadow is Node2D:
		(shadow as Node2D).scale = Vector2(d.hitbox.x / 20.0, 1.0)


func hide_mount() -> void:
	visible = false
	def = null
	var p: Node2D = _player()
	if p == null:
		return
	var shadow: Variant = p.get("shadow")
	if shadow is Node2D:
		(shadow as Node2D).scale = Vector2.ONE
		(shadow as Node2D).visible = true
	var body: Variant = p.get("body")
	if body is Node2D:
		(body as Node2D).position = Vector2.ZERO


func current_frame() -> int:
	return _frame


func flip_sign() -> float:
	return signf(_flip.scale.x) if _flip != null else 1.0


# True when the player's HD rig is drawn as the rider (art installed).
func uses_rig() -> bool:
	var body: PlayerBody = _player().get("body") as PlayerBody if _player() != null else null
	return body != null and body.active and body.rig != null


func _player() -> Node2D:
	return get_parent() as Node2D


# The mount's sheet, or a framed silhouette in the profile's colours so a mount
# whose art has not been generated yet is still visible and never crashes.
static func sheet_texture(d: MountDef) -> Texture2D:
	if ResourceLoader.exists(d.sheet_path):
		var t: Texture2D = load(d.sheet_path) as Texture2D
		if t != null:
			return t
	var fw: int = d.frame_size.x
	var fh: int = d.frame_size.y
	var img := Image.create(fw * maxi(d.frames, 1), fh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body: Color = d.color(str(d.art.get("body", "")), Color(0.6, 0.6, 0.6))
	var w: int = int(d.hitbox.x)
	var h: int = int(minf(d.hitbox.y * 0.55, float(fh)))
	for f: int in d.frames:
		var x0: int = f * fw + int((fw - w) * 0.5)
		for y: int in range(fh - h, fh):
			for x: int in range(x0, x0 + w):
				var edge: bool = y == fh - h or y == fh - 1 or x == x0 or x == x0 + w - 1
				img.set_pixel(x, y, OUTLINE if edge else body)
	return ImageTexture.create_from_image(img)


func _apply_rider_colours() -> void:
	var p: Node2D = _player()
	var app: Dictionary = {}
	var c: Variant = p.get("character") if p != null else null
	if c is Dictionary:
		app = ((c as Dictionary).get("appearance", {}) as Dictionary)
	var tints: Dictionary = {
		"skin": _ramp_mid(str(app.get("skin", "skin_human_tan")), Color(0.86, 0.66, 0.52)),
		"cloth": _ramp_mid(str(app.get("top_color", "cloth_teal")), Color(0.25, 0.45, 0.55)),
		"hair": _ramp_mid(str(app.get("hair_color", "hair_brown")), Color(0.35, 0.22, 0.12)),
		"ink": Color.WHITE,
	}
	for i: int in RIDER_LAYERS.size():
		var layer: String = RIDER_LAYERS[i]
		var path: String = SHEET_DIR + "rider_%s.png" % layer
		var r: Sprite2D = _riders[i]
		r.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
		r.modulate = tints[layer]


static func _ramp_mid(ramp_id: String, fallback: Color) -> Color:
	var r: Array = CharacterData.ramp(ramp_id)
	if r.is_empty():
		return fallback
	return Color(str(r[r.size() >> 1]))


func _process(delta: float) -> void:
	if def == null or controller == null or not visible:
		return
	var p: Node2D = _player()
	if p == null:
		return
	_t += delta
	_pop = minf(_pop + delta / MountController.SUMMON_TIME, 1.0)
	var v: Vector2 = p.get("velocity")
	var facing: Vector2 = p.get("facing")
	var dir: float = -1.0 if facing.x < 0.0 else 1.0
	# Pop in from the feet: grow fast, overshoot a little, settle at 1.
	var k: float = _pop
	var pop: float = lerpf(0.4, 1.0, 1.0 - pow(1.0 - k, 3.0)) + sin(k * PI) * 0.10
	_flip.scale = Vector2(dir * pop, pop)
	var step: Variant = p.get("_step_offset")
	position = Vector2(0.0, float(step) if step != null else 0.0)

	_pick_anim(v, delta)
	_sprite.frame = clampi(_frame, 0, maxi(def.frames - 1, 0))
	_glow.frame = _sprite.frame
	_idle_motion(v, dir)
	modulate = Color(1.0, 0.55, 0.55) if controller.hit_flash > 0.0 else Color.WHITE
	_glow.modulate = Color(1, 1, 1, 0.85 + 0.15 * sin(_t * 17.0))
	var shadow: Variant = p.get("shadow")
	if shadow is Node2D:
		(shadow as Node2D).visible = controller.grounded
	if uses_rig():
		for r: Sprite2D in _riders:
			r.visible = false
		_pose_rig(p, dir)
	else:
		_place_rider(v)
		_place_held(dir)


func _anim_range(an: String) -> Array:
	var a: Variant = _anims.get(an, DEFAULT_ANIMS.get(an, [0, 1, 0.0]))
	return a if a is Array and (a as Array).size() >= 3 else [0, 1, 0.0]


func _pick_anim(v: Vector2, delta: float) -> void:
	var c: MountController = controller
	var airborne_kind: bool = def.archetype == "flying" or def.archetype == "hovering"
	var an: String = "idle"
	var fps: float = 4.0
	var speed_frac: float = clampf(absf(v.x) / maxf(def.speed, 1.0), 0.0, 1.0)
	if c.dash_t > 0.0 or c.shell_on or c.leap_hold >= 0.0 or c.climbing or c.digging:
		an = "ability"
	elif airborne_kind and not c.grounded:
		var moving: bool = v.length() > MountController.MOVING_MIN
		an = "run" if moving or def.archetype == "flying" else "idle"
		fps = WING_FPS if an == "run" else 5.0
	elif c.vmode == "swim":
		an = "run"
		fps = 8.0
	elif not c.grounded:
		an = "jump" if v.y < 0.0 else "fall"
	elif absf(v.x) > MountController.MOVING_MIN:
		an = "run"
		fps = lerpf(RUN_FPS_MIN, RUN_FPS_MAX, speed_frac)
	var r: Array = _anim_range(an)
	if an != _anim:
		_anim = an
		_anim_t = 0.0
	if an != "run" and an != "idle" and an != "ability":
		fps = float(r[2])
	elif an == "ability":
		fps = float(r[2])
	_anim_t += delta * fps
	var count: int = maxi(int(r[1]), 1)
	_frame = int(r[0]) + (int(_anim_t) % count)


# Small runtime motions the sheet cannot carry (tilt with speed).
func _idle_motion(v: Vector2, dir: float) -> void:
	var style: String = str(def.fx.get("idle", ""))
	_sprite.rotation = 0.0
	if style == "sway":
		var kx: float = clampf(v.x / maxf(def.speed, 1.0), -1.0, 1.0) * dir
		_sprite.rotation = kx * 0.10 + sin(_t * 3.0) * 0.025 + clampf(v.y / 2400.0, -0.08, 0.08)
	elif style == "rock":
		_sprite.rotation = sin(_t * 1.6) * 0.04
	_glow.rotation = _sprite.rotation


# The HD rig as the rider: re-posed after PlayerBody's own _process (this node
# is added later, so it runs later), then moved so its hip sits on the seat.
func _pose_rig(p: Node2D, dir: float) -> void:
	var body: PlayerBody = p.get("body") as PlayerBody
	var rig: CharacterRig = body.rig
	var upper: String = body.anim.upper
	var uf: int = body.anim.upper_frame
	if not RIG_UPPER_KEEP.has(upper):
		upper = "idle"
		uf = int(_t * 4.0) % 4
	var standing: bool = str(def.raw.get("rider_pose", "straddle")) == "stand"
	var lower: String = "idle" if standing else STRADDLE_ANIM
	var lf: int = (int(_t * 4.0) % 4) if standing else STRADDLE_FRAME
	rig.set_facing(dir > 0.0)
	rig.set_frames(lower, lf, upper, uf)
	var hip: Vector2 = rig.transform * rig.anchor_local("hip")
	var ride_bob: float = 0.0
	if _anim == "run" and controller.grounded:
		ride_bob = float((_frame - 4) % 2)
	var seat: Vector2 = Vector2(def.rider.x * dir, def.rider.y) * _flip.scale.y + position + Vector2(0.0, ride_bob)
	if standing:
		seat.y += 2.0
	body.position = seat - hip
	var held: Variant = p.get("_held_pivot")
	if held is Node2D and (held as Node2D).get_parent() == p:
		(held as Node2D).position = body.position + rig.transform * rig.hand_front_local()


func _place_rider(v: Vector2) -> void:
	var rf: int = 0
	if controller.dash_t > 0.0 or controller.leap_hold >= 0.0 or controller.shell_on:
		rf = 2
	elif controller.hit_flash > 0.0:
		rf = 3
	elif absf(v.x) > def.speed * 0.6:
		rf = 1
	var gait: float = 0.0
	if controller.grounded and _anim == "run":
		gait = float((_frame - 4) % 2)
	for r: Sprite2D in _riders:
		r.position = def.rider + Vector2(0.0, gait)
		r.frame = rf
		r.visible = r.texture != null and not controller.shell_on


# Without the rig, the held item follows the tinted rider's hand.
func _place_held(dir: float) -> void:
	var held: Variant = _player().get("_held_pivot")
	if not (held is Node2D):
		return
	var hp: Vector2 = def.rider + HAND
	(held as Node2D).position = Vector2(hp.x * dir, hp.y) + position
