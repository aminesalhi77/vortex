class_name MountMotion
extends RefCounted

# ============================================================
#	MountMotion — tile geometry + per-archetype vertical control
# ============================================================
# Static helpers, like PlayerMotion: the controller passes itself (Node) and
# the player (Node2D) untyped and they are read with get(), so this file never
# depends on VortexPlayer or on an autoload (tests compile it before either).
#
# Conventions are player.gd's: the node origin is the FEET, screen y is -z*16,
# the body occupies level ceil(-y/16) upward, the tile under the feet is
# ceil(-(y + FOOT_SAMPLE)/16).

const TILE := 16.0
const FOOT_SAMPLE := 1.5
# Same value as VortexPlayer.GRAVITY (mount_probe asserts it): a gravity scale
# of 1.0 must feel exactly like walking.
const GRAVITY := 1400.0
const JUMP_CUT := 0.9
const HOVER_SCAN := 16
const FOLLOW_SPRING := 7.0


static func world_of(p: Node) -> Object:
	var w: Variant = p.get("world")
	return w as Object if w is Object else null


static func tile(p: Node, x: int, z: int) -> int:
	var w: Object = world_of(p)
	if w == null:
		return Constants.T_AIR
	return int(w.call("get_tile", x, 0, z))


static func solid(p: Node, x: int, z: int) -> bool:
	return Constants.is_solid(tile(p, x, z))


static func feet(p: Node) -> Vector2:
	return (p as Node2D).position


static func body_level(y: float) -> int:
	return int(ceilf(-y / TILE))


static func ground_level(y: float) -> int:
	return int(ceilf(-(y + FOOT_SAMPLE) / TILE))


static func head_level(y: float, h: float) -> int:
	return int(ceilf(-(y - h) / TILE))


static func cols(x: float, w: float) -> Vector2i:
	return Vector2i(int(floor((x - w * 0.5 + 0.01) / TILE)), int(floor((x + w * 0.5 - 0.01) / TILE)))


# True when a w x h box with its feet at the player's feet (+dx, +dy) overlaps
# no solid tile. The summon check and every teleport go through here.
static func fits_box(p: Node, w: float, h: float, dx: float = 0.0, dy: float = 0.0) -> bool:
	var pos: Vector2 = feet(p) + Vector2(dx, dy)
	var c: Vector2i = cols(pos.x, w)
	var z0: int = int(ceilf(-pos.y / TILE))
	var z1: int = int(ceilf(-(pos.y - h + 0.5) / TILE))
	for x: int in range(c.x, c.y + 1):
		for z: int in range(z0, z1 + 1):
			if solid(p, x, z):
				return false
	return true


# Pixels from the feet down to the first floor below (solid, or water for a
# water-walker), INF when none within HOVER_SCAN tiles.
static func altitude(p: Node, w: float, water_floor: bool) -> float:
	var pos: Vector2 = feet(p)
	var c: Vector2i = cols(pos.x, w - 2.0)
	var g: int = ground_level(pos.y)
	for k: int in HOVER_SCAN + 1:
		var z: int = g - k
		for x: int in range(c.x, c.y + 1):
			var t: int = tile(p, x, z)
			if Constants.is_solid(t) or (water_floor and t == Constants.T_WATER and tile(p, x, z + 1) != Constants.T_WATER):
				return maxf(-float(z) * TILE - pos.y, 0.0)
	return INF


# The column just ahead of the box in direction dir has a solid tile at any
# level the body occupies (a wall to climb, dig or phase through).
static func wall_column(p: Node, dir: float, w: float) -> int:
	var pos: Vector2 = feet(p)
	return int(floor((pos.x + dir * (w * 0.5 + 1.0)) / TILE))


static func wall_at(p: Node, dir: float, w: float, h: float) -> bool:
	var pos: Vector2 = feet(p)
	var x: int = wall_column(p, dir, w)
	for z: int in range(body_level(pos.y), head_level(pos.y, h) + 1):
		if solid(p, x, z):
			return true
	return false


static func tile_under_feet(p: Node) -> int:
	var pos: Vector2 = feet(p)
	return tile(p, int(floor(pos.x / TILE)), ground_level(pos.y))


static func tile_at_body(p: Node, h: float, frac: float) -> int:
	var pos: Vector2 = feet(p) - Vector2(0.0, h * frac)
	var cell: Vector2i = Constants.screen_to_tile(pos)
	return tile(p, cell.x, cell.y)


# The water surface a water-walker stands on: water with no water above it.
static func water_surface(p: Node, x: int, z: int) -> bool:
	return tile(p, x, z) == Constants.T_WATER and tile(p, x, z + 1) != Constants.T_WATER


# Feet resting on a floor (or a water surface for a water-walker). Flyers and
# hoverers never fall onto the floor by gravity, so the player's _on_floor
# (set only by a landing) cannot tell the controller they are standing.
static func floor_contact(p: Node, w: float, water_floor: bool) -> bool:
	return altitude(p, w, water_floor) <= 1.0


# ------------------------------------------------------------ vertical control

# Gravity + jump, the player's own feel scaled by the profile. Returns the new
# vertical velocity; the controller owns the timers it reads.
static func ground_vertical(_c: Node, d: MountDef, vy: float, delta: float, fall_k: float, bounce_launch: bool) -> float:
	vy = minf(vy + GRAVITY * d.gravity * fall_k * delta, d.max_fall * fall_k)
	# Releasing jump early cuts the rise, as on foot. A bounce is not a jump, so
	# it is never cut.
	if vy < 0.0 and not bounce_launch and not Input.is_action_pressed("jump"):
		vy += GRAVITY * d.gravity * delta * JUMP_CUT
	return vy


# -1 = up (move_up or jump held), +1 = down (move_down).
static func vertical_input() -> float:
	var v: float = 0.0
	if InputMap.has_action("move_up") and Input.is_action_pressed("move_up"):
		v -= 1.0
	if Input.is_action_pressed("jump"):
		v -= 1.0
	if InputMap.has_action("move_down") and Input.is_action_pressed("move_down"):
		v += 1.0
	return clampf(v, -1.0, 1.0)


static func fly_vertical(d: MountDef, vy: float, vin: float, delta: float) -> float:
	var vs: float = d.num("fly", "vspeed", 260.0)
	return move_toward(vy, vin * vs, d.accel * delta)


# Free hover with a ceiling of `cap` tiles above the floor. Over a drop deeper
# than the cap it sinks gently back to it: a hoverer is not a flyer.
static func hover_vertical(p: Node, d: MountDef, vy: float, vin: float, delta: float) -> float:
	var vs: float = d.num("hover", "vspeed", 160.0)
	var cap: float = d.num("hover", "cap", 0.0) * TILE
	if cap > 0.0:
		var alt: float = altitude(p, d.hitbox.x, d.has_passive("water_floor"))
		if alt >= cap and vin < 0.0:
			vin = 0.0
		if alt > cap + TILE * 0.5:
			vin = maxf(vin, 0.5)
	return move_toward(vy, vin * vs, d.accel * delta)


# Terrain-following hover: holds `follow` tiles above whatever is below.
static func follow_vertical(p: Node, d: MountDef, vy: float, delta: float) -> float:
	var vs: float = d.num("hover", "vspeed", 220.0)
	var target: float = d.num("hover", "follow", 2.0) * TILE
	var alt: float = altitude(p, d.hitbox.x, false)
	if alt == INF:
		return move_toward(vy, vs * 0.5, d.accel * delta)
	return clampf((alt - target) * FOLLOW_SPRING, -vs, vs)
