class_name MinecartRider
extends Node2D

# ============================================================
#	MinecartRider (rails pack) — riding a minecart on rails.
# ============================================================
#	A child of the player (named "Minecart"). The player stays the only
#	CharacterBody2D; the cart is visual. While riding, VortexPlayer.
#	_physics_process hands the whole step to physics_tick() and skips its own
#	_horizontal/_vertical, exactly like ghost mode does.
#
#	States
#	  OFF       not riding; nothing here runs
#	  RAILED    on a rail: one signed horizontal speed, the position is DERIVED
#	            from the rail under the cart (no collision sweep needed)
#	  AIRBORNE  jumped or flew off a track end: ballistic, using the player's
#	            own move_and_slide() + tile resolver; catches any rail it falls
#	            onto, and dismounts on solid ground
#
#	The cart is an item the player keeps (it is never consumed): boarding uses
#	the held cart if the hotbar holds one, else the best cart in the inventory.
#	Nothing about riding is saved: a loaded game starts on foot.
# ============================================================

enum State { OFF, RAILED, AIRBORNE }

const CART_FLOOR := 7.0			# rider's feet above the rail head, px
const SLOPE_GRAVITY := 520.0	# px/s^2 along a 45-degree ramp
const ROLL_FRICTION := 36.0		# px/s^2 while coasting
const BRAKE_TRACK_DECEL := 2400.0	# a Brake Track stops a coasting cart (~6 tiles from 700 px/s)
const BOOST_ACCEL := 900.0
const BOOST_SPEED_MULT := 1.25	# a booster pushes to 125% of the cart's top speed
const BUMPER_RESTITUTION := 0.35
const TRACK_SPEED_CAP := 960.0	# nothing ever goes faster on rails
const AIR_GRAVITY := 1400.0		# = VortexPlayer.GRAVITY
const AIR_MAX_FALL := 900.0		# = VortexPlayer.MAX_FALL
const SUBSTEP := 6.0			# px; a step never skips a column
const CATCH_COOLDOWN := 0.18	# s after a jump before a rail can catch the cart
const BOARD_REACH := 1			# columns either side of the feet to look for a rail
const RIDER_ROWS := 4			# rows that must be clear above the rail to board
const TILT_RATE := 10.0
const TILT_MAX := 0.62			# rad (~35 deg): a 45-degree ramp reads as a climb
const WHEEL_R := 4.0
const WHEEL_X := 9.5
const WHEEL_Y := -4.0
const ART_DIR := "res://assets/sprites/minecarts/"
const LIGHT_KEY := "minecart"

signal boarded(cart_id: String)
signal dismounted()

var player: CharacterBody2D = null
var world: WorldData = null
# WorldRenderer (set by main.gd) for the headlamp; null = no lamp.
var light_sink: Node = null

var state: int = State.OFF
var cart_id: String = ""
var stats: Dictionary = {}
var speed: float = 0.0			# signed horizontal px/s while RAILED
var cell: Vector2i = Vector2i.ZERO
var tile: int = Constants.T_AIR
var air_vel: Vector2 = Vector2.ZERO
var air_jumps: int = 0
var facing_dir: float = 1.0
var last_message: String = ""

var _catch_cd: float = 0.0
var _tilt: float = 0.0
var _wheel_angle: float = 0.0
var _get: Callable
var _visual: Node2D = null
var _back: Sprite2D = null
var _front: Sprite2D = null
var _wheels: Array[Sprite2D] = []


func _init() -> void:
	name = "Minecart"
	_build_visual()


func _ready() -> void:
	player = get_parent() as CharacterBody2D


# Called by the player right after add_child(); also resolves the parent, so
# the rider works before the tree is live (headless probes).
func set_world(w: WorldData) -> void:
	if player == null:
		player = get_parent() as CharacterBody2D
	world = w
	_get = func(x: int, z: int) -> int: return world.get_tile(x, 0, z)


func is_riding() -> bool:
	return state != State.OFF


func is_railed() -> bool:
	return state == State.RAILED


# ------------------------------------------------------------
#	Carts
# ------------------------------------------------------------

static func is_cart(item_id: String) -> bool:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	return def != null and def.raw.has("minecart")


static func cart_stats(item_id: String) -> Dictionary:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null:
		return {}
	var m: Variant = def.raw.get("minecart", null)
	return m if m is Dictionary else {}


# The held cart wins; otherwise the highest-tier cart anywhere in the bag.
static func best_cart(inv: PlayerInventory) -> String:
	if inv == null:
		return ""
	var held: Variant = inv.get_hotbar_selected()
	if held != null and is_cart(str((held as Dictionary)["item_id"])):
		return str((held as Dictionary)["item_id"])
	var best: String = ""
	var best_tier: int = -1
	for list: Array in [inv.hotbar, inv.slots]:
		for s: Variant in list:
			if s == null:
				continue
			var id: String = str((s as Dictionary).get("item_id", ""))
			if not is_cart(id):
				continue
			var t: int = int(cart_stats(id).get("tier", 0))
			if t > best_tier:
				best_tier = t
				best = id
	return best


# ------------------------------------------------------------
#	Boarding
# ------------------------------------------------------------

# The B key: board the nearest rail at the feet, or get out.
func toggle() -> bool:
	if is_riding():
		dismount()
		return true
	return try_board_near()


func try_board_near() -> bool:
	if world == null or player == null:
		return false
	var feet: Vector2 = player.position
	var col: int = floori(feet.x / Constants.TILE_W)
	var best := Vector3i(0, Constants.T_AIR, 0)
	var best_d: float = 1.0e9
	for dx in range(-BOARD_REACH, BOARD_REACH + 1):
		var x: int = col + dx
		var stand: int = int(ceilf(-(feet.y + 1.5) / float(Constants.TILE_H)))
		for z in range(stand - 1, stand + 3):
			var t: int = world.get_tile(x, 0, z)
			if not Constants.is_rail(t):
				continue
			var px: float = clampf(feet.x, float(x * Constants.TILE_W) + 0.5, float((x + 1) * Constants.TILE_W) - 0.5)
			var sy: float = RailShapes.surface_y(t, x, z, px)
			var d: float = absf(sy - CART_FLOOR - feet.y) + absf(px - feet.x)
			if d < best_d:
				best_d = d
				best = Vector3i(x, t, z)
	if best.y == Constants.T_AIR:
		last_message = "No track here"
		return false
	return board_at(Vector2i(best.x, best.z))


# Board onto rail cell `c` (right-click on a rail lands here too).
func board_at(c: Vector2i) -> bool:
	if world == null or player == null:
		return false
	var t: int = world.get_tile(c.x, 0, c.y)
	if not Constants.is_rail(t):
		return false
	var inv: PlayerInventory = player.get("inventory")
	var id: String = best_cart(inv)
	if id.is_empty():
		last_message = "You need a minecart"
		return false
	for k in RIDER_ROWS:
		if Constants.is_solid(world.get_tile(c.x, 0, c.y + k)):
			last_message = "No room to ride here"
			return false
	cart_id = id
	stats = cart_stats(id)
	cell = c
	tile = t
	var px: float = clampf(player.position.x, float(c.x * Constants.TILE_W) + 0.5, float((c.x + 1) * Constants.TILE_W) - 0.5)
	speed = clampf(player.velocity.x * 0.5, -_max_speed(), _max_speed())
	air_vel = Vector2.ZERO
	air_jumps = int(stats.get("air_jumps", 0))
	_set_position_on_rail(px)
	state = State.RAILED
	_set_skin(id)
	_visual.visible = true
	last_message = ""
	boarded.emit(id)
	return true


func dismount() -> void:
	if state == State.OFF:
		return
	var v := Vector2(speed, 0.0) if state == State.RAILED else air_vel
	state = State.OFF
	if _visual != null:
		_visual.visible = false
	if light_sink != null and light_sink.has_method("clear_dynamic_light"):
		light_sink.call("clear_dynamic_light", LIGHT_KEY)
	if player != null:
		player.velocity = v
	dismounted.emit()


# Death, respawn, teleport: out of the cart with nothing carried over.
func force_exit() -> void:
	if state == State.OFF:
		return
	speed = 0.0
	air_vel = Vector2.ZERO
	dismount()
	if player != null:
		player.velocity = Vector2.ZERO


# ------------------------------------------------------------
#	Physics
# ------------------------------------------------------------

func _max_speed() -> float:
	return float(stats.get("max_speed", 300.0))


func physics_tick(delta: float) -> void:
	if state == State.RAILED:
		_tick_railed(delta)
	elif state == State.AIRBORNE:
		_tick_air(delta)
	_update_lamp()


func _input_axis() -> float:
	return Input.get_axis("move_left", "move_right") if InputMap.has_action("move_left") else 0.0


func _steer() -> int:
	var up: bool = InputMap.has_action("move_up") and Input.is_action_pressed("move_up")
	var down: bool = InputMap.has_action("move_down") and Input.is_action_pressed("move_down")
	return (1 if up else 0) - (1 if down else 0)


func _jump_pressed() -> bool:
	return InputMap.has_action("jump") and Input.is_action_just_pressed("jump")


# Pure speed update for one rail tick; kept separate so probes can drive it.
func step_speed(delta: float, axis: float) -> void:
	var top: float = _max_speed()
	var accel: float = float(stats.get("accel", 360.0))
	var brake: float = float(stats.get("brake", 700.0))
	if absf(axis) > 0.1:
		var want: float = signf(axis)
		if speed * want >= 0.0:
			if absf(speed) < top:
				speed = move_toward(speed, want * top, accel * delta)
		else:
			speed = move_toward(speed, 0.0, brake * delta)
	else:
		speed = move_toward(speed, 0.0, ROLL_FRICTION * delta)
	speed -= SLOPE_GRAVITY * float(RailShapes.slope(tile)) * delta
	match RailShapes.special(tile):
		"boost_e":
			speed = move_toward(speed, top * BOOST_SPEED_MULT, BOOST_ACCEL * delta)
		"boost_w":
			speed = move_toward(speed, -top * BOOST_SPEED_MULT, BOOST_ACCEL * delta)
		"brake":
			if absf(axis) <= 0.1:
				speed = move_toward(speed, 0.0, BRAKE_TRACK_DECEL * delta)
	speed = clampf(speed, -TRACK_SPEED_CAP, TRACK_SPEED_CAP)


func _tick_railed(delta: float) -> void:
	var axis: float = _input_axis()
	step_speed(delta, axis)
	if _jump_pressed():
		_take_off(Vector2(speed, -float(stats.get("jump", 400.0))))
		return
	advance(speed * delta, _steer())
	if state == State.RAILED:
		_publish(delta)


# Moves the cart `dist` px along the track. Public so probes can drive it
# without a SceneTree tick. Leaves RAILED (AIRBORNE) at an open track end.
func advance(dist: float, steer: int) -> void:
	var x: float = player.position.x
	var remaining: float = dist
	while absf(remaining) > 0.0001 and state == State.RAILED:
		var d: float = clampf(remaining, -SUBSTEP, SUBSTEP)
		remaining -= d
		var nx: float = x + d
		var dir: int = 1 if d > 0.0 else -1
		# Bumper: the cart may not pass the centre toward its open side.
		if RailShapes.special(tile) == "bumper" and not RailShapes.connected(_get, cell.x, cell.y, tile, dir > 0):
			var mid: float = (float(cell.x) + 0.5) * Constants.TILE_W
			if (dir > 0 and nx > mid) or (dir < 0 and nx < mid):
				nx = mid
				speed = -speed * BUMPER_RESTITUTION
				remaining = 0.0
		var col: int = floori(nx / Constants.TILE_W)
		if col != cell.x:
			var cands: Array[Vector3i] = RailShapes.successors(_get, cell.x, cell.y, tile, dir)
			var pick: Vector3i = RailShapes.pick_successor(cands, tile, steer)
			if pick.z == 0:
				# Open end: fly off with the rail's slope.
				_set_position_on_rail(x)
				var exit_x: float = float(cell.x + (1 if dir > 0 else 0)) * Constants.TILE_W
				player.position.x = exit_x + float(dir) * 0.01
				_take_off(Vector2(speed, -speed * float(RailShapes.slope(tile))))
				return
			var nz: int = pick.x
			var nt: int = pick.y
			# Head check: a solid tile where the rider's body would be stops the cart.
			var blocked: bool = false
			for k in RIDER_ROWS:
				if Constants.is_solid(world.get_tile(col, 0, nz + k)):
					blocked = true
					break
			if blocked:
				speed = 0.0
				remaining = 0.0
				nx = float(cell.x + (1 if dir > 0 else 0)) * Constants.TILE_W - float(dir) * 0.01
			else:
				cell = Vector2i(col, nz)
				tile = nt
		x = nx
	if state == State.RAILED:
		_set_position_on_rail(x)


func _set_position_on_rail(px: float) -> void:
	var y: float = RailShapes.surface_y(tile, cell.x, cell.y, px) - CART_FLOOR
	player.position = Vector2(px, y)


func _publish(delta: float) -> void:
	player.velocity = Vector2(speed, -speed * float(RailShapes.slope(tile)))
	player.set("_on_floor", true)
	if absf(speed) > 6.0:
		facing_dir = signf(speed)
		player.set("facing", Vector2(facing_dir, 0.0))
	var target: float = -atan(float(RailShapes.slope(tile))) * (TILT_MAX / (PI * 0.25))
	_animate(delta, target)


func _take_off(v: Vector2) -> void:
	air_vel = v
	state = State.AIRBORNE
	_catch_cd = CATCH_COOLDOWN


func _tick_air(delta: float) -> void:
	_catch_cd = maxf(_catch_cd - delta, 0.0)
	if _jump_pressed() and air_jumps > 0:
		air_jumps -= 1
		air_vel.y = -float(stats.get("jump", 400.0)) * 0.85
		_catch_cd = CATCH_COOLDOWN
	air_vel.y = minf(air_vel.y + AIR_GRAVITY * delta, AIR_MAX_FALL)
	var prev_wheel: float = player.position.y + CART_FLOOR
	player.velocity = air_vel
	player.move_and_slide()
	if player.has_method("_resolve_collision"):
		player.call("_resolve_collision")
	air_vel = player.velocity
	var landed: bool = bool(player.get("_on_floor"))
	if _catch_cd <= 0.0 and air_vel.y >= 0.0 and _try_catch(prev_wheel):
		return
	if landed:
		# Solid ground under the cart: the ride is over.
		air_vel.y = 0.0
		dismount()
		return
	if absf(air_vel.x) > 6.0:
		facing_dir = signf(air_vel.x)
	_animate(delta, clampf(atan2(air_vel.y, absf(air_vel.x) + 1.0) * facing_dir * 0.5, -TILT_MAX, TILT_MAX))


# A rail whose head the wheels crossed this frame catches the cart.
func _try_catch(prev_wheel: float) -> bool:
	var px: float = player.position.x
	var wheel: float = player.position.y + CART_FLOOR
	var col: int = floori(px / Constants.TILE_W)
	var z_hi: int = int(ceilf(-(minf(prev_wheel, wheel) - 20.0) / float(Constants.TILE_H)))
	var z_lo: int = int(floorf(-(maxf(prev_wheel, wheel) + 4.0) / float(Constants.TILE_H)))
	for z in range(z_hi, z_lo - 1, -1):
		var t: int = world.get_tile(col, 0, z)
		if not Constants.is_rail(t):
			continue
		var sy: float = RailShapes.surface_y(t, col, z, px)
		if prev_wheel <= sy + 1.0 and wheel >= sy - 1.0:
			cell = Vector2i(col, z)
			tile = t
			speed = clampf(air_vel.x, -TRACK_SPEED_CAP, TRACK_SPEED_CAP)
			air_jumps = int(stats.get("air_jumps", 0))
			state = State.RAILED
			_set_position_on_rail(px)
			_publish(0.0)
			return true
	return false


# ------------------------------------------------------------
#	Visual
# ------------------------------------------------------------

func _build_visual() -> void:
	_visual = Node2D.new()
	_visual.name = "CartVisual"
	_visual.position = Vector2(0.0, CART_FLOOR)
	_visual.visible = false
	add_child(_visual)
	_back = _make_sprite(-1)
	_front = _make_sprite(2)
	for i in 2:
		var w := Sprite2D.new()
		w.z_as_relative = true
		w.z_index = 3
		w.scale = Vector2.ONE / 3.0
		w.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		w.position = Vector2((-WHEEL_X if i == 0 else WHEEL_X), WHEEL_Y)
		_visual.add_child(w)
		_wheels.append(w)


func _make_sprite(z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.z_as_relative = true
	s.z_index = z
	s.centered = false
	# Canvas is 40 x 28 world px with the wheel contact at (20, 26).
	s.offset = Vector2(-60.0, -78.0)
	s.scale = Vector2.ONE / 3.0
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_visual.add_child(s)
	return s


static var _tex_cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var out: Texture2D = null
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		var img: Image = t.get_image() if t != null else null
		if img != null:
			img.generate_mipmaps()
			out = ImageTexture.create_from_image(img)
		else:
			out = t
	_tex_cache[path] = out
	return out


func _set_skin(id: String) -> void:
	var skin: String = str(stats.get("skin", id))
	_back.texture = _tex(ART_DIR + skin + "_back.png")
	_front.texture = _tex(ART_DIR + skin + "_front.png")
	var wheel: Texture2D = _tex(ART_DIR + skin + "_wheel.png")
	for w: Sprite2D in _wheels:
		w.texture = wheel


func _animate(delta: float, target_tilt: float) -> void:
	_tilt = lerpf(_tilt, target_tilt, 1.0 - exp(-TILT_RATE * delta)) if delta > 0.0 else target_tilt
	_visual.scale = Vector2(facing_dir, 1.0)
	_visual.rotation = _tilt * facing_dir
	var v: float = speed if state == State.RAILED else air_vel.x
	_wheel_angle += v * delta / WHEEL_R
	for w: Sprite2D in _wheels:
		w.rotation = _wheel_angle * facing_dir


func _update_lamp() -> void:
	if light_sink == null or not light_sink.has_method("set_dynamic_light") or player == null:
		return
	var radius: float = float(stats.get("lamp_radius", 0.0))
	if radius <= 0.0:
		return
	var col: Color = ItemDef.parse_color(str(stats.get("lamp_color", "#ffd27a")))
	var tp: Vector2 = Vector2(player.position.x / Constants.TILE_W + facing_dir * 1.5,
		-player.position.y / Constants.TILE_H + 1.0)
	light_sink.call("set_dynamic_light", LIGHT_KEY, tp, col, radius, 0.85)
