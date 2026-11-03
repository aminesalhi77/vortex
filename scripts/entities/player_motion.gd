class_name PlayerMotion
extends RefCounted

# ============================================================
#	PlayerMotion — crawl (15c), dodge roll (15e), stat multipliers (15f)
# ============================================================
# 15_character_creation.md §7.3. Static helpers called from player.gd so the
# player script only gains a few lines. The player is passed untyped (Node) and
# read with get(), so this file never depends on VortexPlayer or its autoloads.
#
# Hitbox (doc D3): standing 14 x 44, crawling 14 x 28. The height option never
# changes it. 44 px needs 3 tiles of headroom; crawl fits 2-tile gaps.
#
#   update_dodge(p, delta)   every physics tick, first (15e)
#   update_crawl(p)          every physics tick, before _horizontal()
#   dodge_velocity(p)        _horizontal() uses it while a roll is on
#   move_mult(p), jump_mult(p)
#   headroom(p, dx)          free tiles above the feet (0..4) at x offset dx
#
# Dodge roll (doc §7.3, 15e): Ctrl (rebindable "dodge") or a double tap of
# left/right within 0.25 s. 96 px in 0.32 s (300 px/s), i-frames 0.26 s,
# cooldown 0.8 s from the start, crawl-height hitbox while rolling (rolls
# under 2-tile gaps, then crawls). Not while crawling or airborne.
#
# Accessories pack: a worn dash accessory (PlayerFlight.dash()) replaces the
# roll's distance, cooldown and i-frames, can allow it mid-air, and can bash
# (PlayerFlight._dash_bash). Same 300 px/s speed; the length follows the distance.

const STAND_H := 44.0
const CRAWL_H := 28.0
const CRAWL_SPEED := 0.5           # doc §7.3 (15f moves this into PlayerStats "crawling")
const MAX_SCAN := 4
const DODGE_DIST := 96.0
const DODGE_TIME := 0.32
const DODGE_IFRAMES := 0.26
const DODGE_COOLDOWN := 0.8
const DOUBLE_TAP := 0.25


static func _f(p: Node, prop: String, fallback: float) -> float:
	var v: Variant = p.get(prop)
	return float(v) if v != null else fallback


static func _solid(p: Node, x: int, z: int) -> bool:
	var w: Variant = p.get("world")
	if w == null:
		return false
	return Constants.is_solid((w as Object).call("get_tile", x, 0, z))


static func body_level(p: Node) -> int:
	return int(ceilf(-(p as Node2D).position.y / float(Constants.TILE_H)))


static func columns(p: Node, dx: float = 0.0) -> Vector2i:
	var hw: float = _f(p, "half_w", _f(p, "HALF_W", 7.0))	# mounts pack: live width
	var x: float = (p as Node2D).position.x + dx
	# exact edges: a body may not stand up while even 1 px of it is under a low ceiling
	return Vector2i(int(floor((x - hw + 0.01) / float(Constants.TILE_W))),
		int(floor((x + hw - 0.01) / float(Constants.TILE_W))))


# Free tiles straight above the feet, from the body's own level up (0..4).
static func headroom(p: Node, dx: float = 0.0, from_level: int = -9999) -> int:
	var cols: Vector2i = columns(p, dx)
	var z0: int = body_level(p) if from_level == -9999 else from_level
	var n: int = 0
	for k: int in MAX_SCAN:
		for x: int in range(cols.x, cols.y + 1):
			if _solid(p, x, z0 + k):
				return n
		n += 1
	return n


# True when a body of height h at the player's position (+dx) overlaps no solid
# tile. Works mid-air too (an airborne body can span 4 rows).
static func fits(p: Node, h: float, dx: float = 0.0) -> bool:
	var cols: Vector2i = columns(p, dx)
	var y: float = (p as Node2D).position.y
	var z0: int = int(ceilf(-y / float(Constants.TILE_H)))
	var z1: int = int(ceilf(-(y - h + 0.5) / float(Constants.TILE_H)))
	for x: int in range(cols.x, cols.y + 1):
		for z: int in range(z0, z1 + 1):
			if _solid(p, x, z):
				return false
	return true


static func tiles_for(h: float) -> int:
	return int(ceilf(h / float(Constants.TILE_H)))


static func set_crawl(p: Node, on: bool) -> void:
	p.set("crawling", on)
	var h: float = CRAWL_H if on else STAND_H
	p.set("body_h", h)
	for c: Node in p.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var r: RectangleShape2D = (c as CollisionShape2D).shape
			r.size = Vector2(r.size.x, h)
			(c as CollisionShape2D).position = Vector2(0.0, -h * 0.5)
	# 15f: the stats see the new posture at once (crawling halves move speed)
	var rt: Node = p.get_node_or_null("StatsRuntime")
	if rt != null and rt.has_method("tick"):
		rt.call("tick", 0.0)


# Doc §7.3: crawl automatically when walking into a gap with >= 2 and < 3 tiles
# of headroom. (move_down/crouch disabled per request)
static func update_crawl(p: Node) -> void:
	if bool(p.call("is_ghost")) if p.has_method("is_ghost") else false:
		if bool(p.get("crawling")):
			set_crawl(p, false)
		return
	if bool(p.get("dodging")) if p.get("dodging") != null else false:
		return
	var here: int = headroom(p)
	var crawling: bool = bool(p.get("crawling"))
	var v: Vector2 = p.get("velocity")
	var input: float = 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		input = Input.get_axis("move_left", "move_right")
	var dir: float = signf(input) if absf(input) > 0.01 else signf(v.x)
	var reach: float = dir * (_f(p, "half_w", _f(p, "HALF_W", 7.0)) + 2.0)
	var ahead: int = headroom(p, reach) if dir != 0.0 else here
	if crawling:
		# stand only on the ground, with room here AND where the body is heading
		if bool(p.get("_on_floor")) and fits(p, STAND_H) and (dir == 0.0 or fits(p, STAND_H, reach)):
			set_crawl(p, false)
		return
	# a standing body that does not fit here crawls, on the ground or not
	if not fits(p, STAND_H):
		set_crawl(p, true)
		return
	var on_floor: bool = bool(p.get("_on_floor"))
	if not on_floor:
		return
	if here < 3:
		set_crawl(p, true)
		return
	if dir == 0.0:
		return
	var level: int = body_level(p)
	if ahead == 2:
		set_crawl(p, true)
		return
	# a one-tile step up into a low gap: crawl onto it
	if ahead == 0 and headroom(p, reach, level + 1) == 2:
		set_crawl(p, true)


# Speed multiplier for _horizontal(): crawl 50% (15f: from PlayerStats).
static func move_mult(p: Node) -> float:
	var stats: Variant = p.get("stats")
	if stats != null and (stats as Object).has_method("value"):
		return float((stats as Object).call("value", "move_speed", 1.0))
	return CRAWL_SPEED if bool(p.get("crawling")) else 1.0


static func jump_mult(p: Node) -> float:
	if bool(p.get("crawling")):
		return 0.0
	var stats: Variant = p.get("stats")
	if stats != null and (stats as Object).has_method("value"):
		return float((stats as Object).call("value", "jump", 1.0))
	return 1.0


# True when the box at the player's position overlaps a solid tile (probes).
# The player's own resolver treats the outer 1 px of each side as grace (it
# tests columns at HALF_W - 1), so overlaps inside that grace do not count.
static func inside_solid(p: Node) -> bool:
	var pos: Vector2 = (p as Node2D).position
	var hw: float = _f(p, "half_w", _f(p, "HALF_W", 7.0))	# mounts pack: live width
	var h: float = _f(p, "body_h", STAND_H)
	var r := Rect2(pos.x - hw + 1.0, pos.y - h + 0.5, hw * 2.0 - 2.0, h - 1.5)
	var x0: int = int(floor(r.position.x / float(Constants.TILE_W)))
	var x1: int = int(floor(r.end.x / float(Constants.TILE_W)))
	var z_top: int = int(ceilf(-r.position.y / float(Constants.TILE_H)))
	var z_bot: int = int(ceilf(-r.end.y / float(Constants.TILE_H)))
	for x: int in range(x0, x1 + 1):
		for z: int in range(z_bot, z_top + 1):
			if _solid(p, x, z):
				if Constants.tile_rect(x, z).intersects(r):
					return true
	return false


# ------------------------------------------------------------ dodge roll (15e)

static func _meta(p: Node, k: String, d: Variant) -> Variant:
	return p.get_meta(k, d)


static func can_dodge(p: Node) -> bool:
	return not bool(p.get("dodging")) and not bool(p.get("crawling")) and bool(p.get("_on_floor")) \
		and float(_meta(p, "dodge_cd", 0.0)) <= 0.0 and not (bool(p.get("dead")) if p.get("dead") != null else false)


# Starts a roll in direction dir (-1 / +1). Returns true when it started.
static func start_dodge(p: Node, dir: float) -> bool:
	if not can_dodge(p):
		return false
	p.set("dodging", true)
	p.set("dodge_time", 0.0)
	p.set_meta("dodge_dir", -1.0 if dir < 0.0 else 1.0)
	p.set_meta("dodge_done", 0.0)
	p.set_meta("dodge_cd", DODGE_COOLDOWN)
	p.set("iframes", DODGE_IFRAMES)
	p.set("facing", Vector2(-1.0 if dir < 0.0 else 1.0, 0.0))
	_set_height(p, CRAWL_H)
	# combat (task 11A) owns damage: tell its Health about the i-frames if it can listen
	var h: Variant = p.get("health")
	if h is Object:
		if (h as Object).has_method("grant_iframes"):
			(h as Object).call("grant_iframes", DODGE_IFRAMES)
		elif "iframes" in (h as Object):
			(h as Object).set("iframes", maxf(float((h as Object).get("iframes")), DODGE_IFRAMES))
	# Muted: player action sound (hurt kept). Dodge-roll SFX disabled.
	# var sounds_mode: String = InputBindings.get_setting("player_sounds_mode", "hurt_only")
	# if AudioManager != null and sounds_mode == "all":
	# 	AudioManager.play_sfx("dodge_roll", p.global_position)
	# 	var gender: String = "male"
	# 	if p.has("character"):
	# 		var char: Variant = p.get("character")
	# 		if char is Dictionary:
	# 			var app: Variant = char.get("appearance", {})
	# 			if app is Dictionary:
	# 				gender = str(app.get("gender", "male"))
	# 	var dodge_voice: String = "dodge_female" if gender == "female" else "dodge_male"
	# 	AudioManager.play_sfx_2d(dodge_voice)
	return true


static func _set_height(p: Node, h: float) -> void:
	p.set("body_h", h)
	for c: Node in p.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var r: RectangleShape2D = (c as CollisionShape2D).shape
			r.size = Vector2(r.size.x, h)
			(c as CollisionShape2D).position = Vector2(0.0, -h * 0.5)


static func is_invulnerable(p: Node) -> bool:
	return float(p.get("iframes")) > 0.0 if p.get("iframes") != null else false


# Every physics tick, before update_crawl(). Reads the dodge action and the
# double tap, counts the timers, ends the roll.
static func update_dodge(p: Node, delta: float) -> void:
	p.set_meta("dodge_cd", maxf(float(_meta(p, "dodge_cd", 0.0)) - delta, 0.0))
	if p.get("iframes") != null:
		p.set("iframes", maxf(float(p.get("iframes")) - delta, 0.0))
	var now: float = float(_meta(p, "tap_clock", 0.0)) + delta
	p.set_meta("tap_clock", now)
	if bool(p.get("dodging")):
		var t: float = float(p.get("dodge_time")) + delta
		p.set("dodge_time", t)
		var done: float = float(_meta(p, "dodge_done", 0.0))
		if t >= DODGE_TIME or done >= DODGE_DIST - 0.01:
			end_dodge(p)
		return
	var dir: float = 0.0
	if InputMap.has_action("dodge") and Input.is_action_just_pressed("dodge"):
		var f: Variant = p.get("facing")
		var axis: float = Input.get_axis("move_left", "move_right") if InputMap.has_action("move_left") else 0.0
		dir = signf(axis) if absf(axis) > 0.01 else (-1.0 if f is Vector2 and (f as Vector2).x < 0.0 else 1.0)
	for side: String in ["move_left", "move_right"]:
		if InputMap.has_action(side) and Input.is_action_just_pressed(side):
			var last: float = float(_meta(p, "tap_" + side, -9.0))
			if now - last <= DOUBLE_TAP:
				dir = -1.0 if side == "move_left" else 1.0
				p.set_meta("tap_" + side, -9.0)
			else:
				p.set_meta("tap_" + side, now)
	if dir != 0.0 and bool(p.get("can_dash")):
		start_dodge(p, dir)
		# Accessories pack: dash accessory overrides roll distance / cooldown / i-frames.
		var dp: Dictionary = dash_params(p)
		if dp.size() > 0:
			p.set_meta("dodge_cd", float(dp.get("cooldown", DODGE_COOLDOWN)))
			p.set("iframes", float(dp.get("iframes", DODGE_IFRAMES)))
			if dp.has("distance"):
				p.set_meta("dodge_dist_override", float(dp.get("distance")))


static func end_dodge(p: Node) -> void:
	p.set("dodging", false)
	# the roll's momentum ends with it (96 px means 96 px); held input walks on
	var v: Vector2 = p.get("velocity")
	p.set("velocity", Vector2(0.0, v.y))
	# stand if there is room, otherwise keep crawling (rolled under a low gap)
	if fits(p, STAND_H):
		_set_height(p, STAND_H)
		p.set("crawling", false)
	else:
		set_crawl(p, true)


# Horizontal speed while rolling: 300 px/s, the last step trimmed so the roll is
# exactly 96 px on open ground. Counts the distance actually covered.
static func dodge_velocity(p: Node, delta: float) -> float:
	# Accessories pack: dash accessory can override roll distance (read below).
	var _dd_unused: float = float(p.get_meta("dodge_dist_override", DODGE_DIST))
	var dir: float = float(_meta(p, "dodge_dir", 1.0))
	var done: float = float(_meta(p, "dodge_done", 0.0))
	var step: float = minf(DODGE_DIST / DODGE_TIME * delta, maxf(DODGE_DIST - done, 0.0))
	p.set_meta("dodge_done", done + step)
	return dir * step / maxf(delta, 1e-6)


# The worn dash accessory's parameters ({} = the vanilla roll).
static func dash_params(p: Node) -> Dictionary:
	var fl: Node = p.get_node_or_null("PlayerFlight")
	return fl.call("dash") if fl != null else {}
