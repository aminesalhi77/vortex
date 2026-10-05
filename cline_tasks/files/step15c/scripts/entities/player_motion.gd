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
#   update_crawl(p)          every physics tick, before _horizontal()
#   move_mult(p), jump_mult(p)
#   headroom(p, dx)          free tiles above the feet (0..4) at x offset dx

const STAND_H := 44.0
const CRAWL_H := 28.0
const CRAWL_SPEED := 0.5           # doc §7.3 (15f moves this into PlayerStats "crawling")
const MAX_SCAN := 4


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
	var hw: float = _f(p, "HALF_W", 7.0)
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
# of headroom, or while holding down on the ground; stand only with >= 3 tiles.
static func update_crawl(p: Node) -> void:
	if bool(p.call("is_ghost")) if p.has_method("is_ghost") else false:
		if bool(p.get("crawling")):
			set_crawl(p, false)
		return
	if bool(p.get("dodging")) if p.get("dodging") != null else false:
		return
	var want_down: bool = InputMap.has_action("move_down") and Input.is_action_pressed("move_down")
	var here: int = headroom(p)
	var crawling: bool = bool(p.get("crawling"))
	var v: Vector2 = p.get("velocity")
	var input: float = 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		input = Input.get_axis("move_left", "move_right")
	var dir: float = signf(input) if absf(input) > 0.01 else signf(v.x)
	var reach: float = dir * (_f(p, "HALF_W", 7.0) + 2.0)
	var ahead: int = headroom(p, reach) if dir != 0.0 else here
	if crawling:
		# stand only on the ground, with room here AND where the body is heading
		# (standing up mid-fall can land the head in a ceiling after the landing snap)
		if not want_down and bool(p.get("_on_floor")) and fits(p, STAND_H) and (dir == 0.0 or fits(p, STAND_H, reach)):
			set_crawl(p, false)
		return
	# a standing body that does not fit here crawls, on the ground or not
	if not fits(p, STAND_H):
		set_crawl(p, true)
		return
	var on_floor: bool = bool(p.get("_on_floor"))
	if not on_floor:
		return
	if want_down or here < 3:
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
	var hw: float = _f(p, "HALF_W", 7.0)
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
