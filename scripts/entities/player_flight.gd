class_name PlayerFlight
extends Node

# ============================================================
#	PlayerFlight — wings and movement accessories
# ============================================================
# A child of the player named "PlayerFlight". player.gd calls three hooks:
#
#   _vertical():        gravity_mult() scales gravity; vertical(delta, jumped)
#                       runs after the ground jump (jumped = it fired this frame)
#   _horizontal():      air_speed_mult() scales the target speed in the air;
#                       boost_velocity() overrides it during a wing boost
#   _resolve_axis_y():  liquid_floor(tile) lets water / lava hold the feet up
#
# PlayerMotion's dodge roll reads dash() for the dash accessories (distance,
# cooldown, mid-air, i-frames, bash damage).
#
# Wings (data/wings.json "flight"):
#   time        seconds of climb per landing (x flight_time stat); 0 = glider
#   ascent      climb speed px/s (x flight_speed stat)
#   glide       max fall speed while holding jump after the climb runs out
#   horizontal  air speed multiplier (x flight_speed stat)
#   hover       hold down + jump: hang in place, time drains x hover_drain
#   recharge    seconds to refill on the ground (0 = at once)
#   steady      hits never interrupt the climb (otherwise a hit stops it
#               until jump is pressed again)
#   boost       {speed, cost}: double-tap jump for a 0.3 s dash at speed px/s,
#               costs `cost` seconds of flight
#   swim        works underwater (other wings do not)
#
# Order in the air when jump is pressed: wall jump > extra jumps > wings > rocket.

const ASCENT_ACCEL := 2600.0        # px/s^2 toward the climb speed (steady: instant)
const WING_TAKEOVER := 0.6          # wings take over once the jump's rise drops below this x ascent
const BOOST_TIME := 0.3
const DOUBLE_TAP := 0.25
const WALL_JUMP_PUSH := 260.0
const DASH_BASH_KB := 220.0
const PLAYER_JUMP_SPEED := 420.0    # VortexPlayer.JUMP_SPEED (not readable through get())
const PLAYER_HALF_W := 7.0          # VortexPlayer.HALF_W

var player: Node2D = null

# live state (read by WingVisual, the HUD and StatsRuntime)
var flying: bool = false            # wings climbing or hovering
var gliding: bool = false
var hovering: bool = false
var rocketing: bool = false
var clinging: bool = false
var slow_falling: bool = false
var flight_left: float = 0.0
var flight_max: float = 0.0
var jumps_left: int = 0
var rocket_left: float = 0.0

var _boost_left: float = 0.0
var _boost_dir: float = 1.0
var _last_tap: float = -9.0
var _clock: float = 0.0
var _interrupted: bool = false
var _was_flying: bool = false     # the climb, once started, continues while jump is held
var _was_rocketing: bool = false
var _wing_seen: String = ""       # a newly worn wing starts full
var _bashed: Array[int] = []
var _hooked_health: bool = false


func _init() -> void:
	name = "PlayerFlight"


func _ready() -> void:
	player = get_parent() as Node2D


func _acc() -> Node:
	return player.get_node_or_null("PlayerAccessories") if player != null else null


func _stat(id: String, fallback: float) -> float:
	var st: Variant = player.get("stats") if player != null else null
	return (st as PlayerStats).value(id, fallback) if st is PlayerStats else fallback


func _ctx() -> Dictionary:
	var rt: Node = player.get_node_or_null("StatsRuntime") if player != null else null
	var c: Variant = rt.get("ctx") if rt != null else null
	return c if c is Dictionary else {}


func abilities() -> Dictionary:
	var a: Node = _acc()
	return a.call("abilities", _ctx()) if a != null else {}


# The worn wing's flight block ({} when none), with the flight stats applied.
func wing() -> Dictionary:
	var a: Node = _acc()
	if a == null:
		return {}
	var id: String = str(a.call("wing_id"))
	if id.is_empty():
		return {}
	var f: Dictionary = AccessoryCatalog.flight(id).duplicate(true)
	if f.is_empty():
		return {}
	var spd: float = _stat("flight_speed", 1.0)
	f["time"] = float(f.get("time", 0.0)) * _stat("flight_time", 1.0)
	f["ascent"] = float(f.get("ascent", 0.0)) * spd
	f["horizontal"] = 1.0 + (float(f.get("horizontal", 1.0)) - 1.0) * spd
	return f


func _in_water() -> bool:
	return bool(_ctx().get("in_water", false))


func _pressed(action: String) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


func _just(action: String) -> bool:
	return InputMap.has_action(action) and Input.is_action_just_pressed(action)


# ------------------------------------------------------------ player.gd hooks

# Gravity multiplier: low_gravity while jump is held.
func gravity_mult() -> float:
	var lg: Dictionary = abilities().get("low_gravity", {})
	if lg.is_empty() or not _pressed("jump"):
		return 1.0
	return clampf(float(lg.get("mult", 1.0)), 0.1, 1.0)


# Horizontal speed multiplier while airborne (wings only).
func air_speed_mult() -> float:
	if bool(player.get("_on_floor")):
		return 1.0
	var f: Dictionary = wing()
	if f.is_empty() or (_in_water() and not bool(f.get("swim", false))):
		return 1.0
	return maxf(float(f.get("horizontal", 1.0)), 0.1)


# During a wing boost: the horizontal velocity to use; null otherwise.
func boost_velocity() -> Variant:
	if _boost_left <= 0.0:
		return null
	var f: Dictionary = wing()
	return _boost_dir * float((f.get("boost", {}) as Dictionary).get("speed", 0.0))


# True when the tile under the falling feet holds them up (walk on water/lava).
func liquid_floor(tile: int) -> bool:
	if _pressed("move_down"):
		return false
	var a: Dictionary = abilities()
	if tile == Constants.T_WATER or tile == Constants.T_HONEY:
		return a.has("water_walk")
	if tile == Constants.T_LAVA:
		return a.has("lava_walk")
	return false


# The dash accessory that changes the dodge roll ({} = vanilla roll).
func dash() -> Dictionary:
	return abilities().get("dash", {})


# True while a fall should not build fall damage (StatsRuntime._fall).
func breaks_fall() -> bool:
	return flying or gliding or rocketing or clinging or slow_falling or hovering


# Ground contact refills everything. Called every frame from vertical().
func _refill(delta: float, f: Dictionary, a: Dictionary) -> void:
	flight_max = float(f.get("time", 0.0))
	var rech: float = float(f.get("recharge", 0.0))
	if rech <= 0.0:
		flight_left = flight_max
	else:
		flight_left = minf(flight_left + flight_max / rech * delta, flight_max)
	jumps_left = int(round(float((a.get("double_jump", {}) as Dictionary).get("jumps", 0))))
	rocket_left = float((a.get("rocket", {}) as Dictionary).get("time", 0.0))
	_interrupted = false


# Runs from player._vertical() after gravity and the ground jump.
func vertical(delta: float, jumped: bool) -> void:
	if player == null:
		return
	_hook_health()
	_clock += delta
	_boost_left = maxf(_boost_left - delta, 0.0)
	var f: Dictionary = wing()
	var a: Dictionary = abilities()
	var on_floor: bool = bool(player.get("_on_floor"))
	var v: Vector2 = player.get("velocity")
	var in_water: bool = _in_water()
	var wings_ok: bool = not f.is_empty() and float(f.get("time", 0.0)) > 0.0 \
		and (not in_water or bool(f.get("swim", false)))
	var acc: Node = _acc()
	var wid: String = str(acc.call("wing_id")) if acc != null else ""
	if wid != _wing_seen:
		_wing_seen = wid
		flight_max = float(f.get("time", 0.0))
		flight_left = flight_max
	_was_flying = flying or hovering
	_was_rocketing = rocketing
	flying = false
	gliding = false
	hovering = false
	rocketing = false
	clinging = false
	slow_falling = false
	if on_floor:
		_refill(delta, f, a)
		_dash_bash(a)
		return
	flight_max = float(f.get("time", 0.0))
	if bool(player.get("dodging")):
		v.y = minf(v.y, 0.0)          # a mid-air dash flies level
	var pressed: bool = _just("jump") and not jumped
	var holding: bool = _pressed("jump") or _just("jump")
	var jump_v: float = PLAYER_JUMP_SPEED * sqrt(maxf(_stat("jump", 1.0), 0.0))
	# boost: double-tap jump while wings are on
	if pressed and wings_ok and f.has("boost"):
		if _clock - _last_tap <= DOUBLE_TAP:
			var cost: float = float((f["boost"] as Dictionary).get("cost", 1.0))
			if flight_left >= cost:
				flight_left -= cost
				_boost_left = BOOST_TIME
				var fc: Variant = player.get("facing")
				_boost_dir = -1.0 if fc is Vector2 and (fc as Vector2).x < 0.0 else 1.0
			_last_tap = -9.0
		else:
			_last_tap = _clock
	# wall cling and wall jump
	var wc: Dictionary = a.get("wall_cling", {})
	if not wc.is_empty():
		var side: float = _wall_side()
		if side != 0.0 and v.y > 0.0:
			clinging = true
			v.y = minf(v.y, float(wc.get("slide", 80.0)))
			if pressed and bool(wc.get("jump", false)):
				v.y = -jump_v
				v.x = -side * WALL_JUMP_PUSH
				pressed = false
				_consume_press()
	# extra jumps
	if pressed and jumps_left > 0:
		jumps_left -= 1
		var power: float = float((a.get("double_jump", {}) as Dictionary).get("power", 1.0))
		v.y = -jump_v * power
		pressed = false
		_consume_press()
		_puff()
	if pressed:
		_interrupted = false
	# wings
	if wings_ok and holding and not _interrupted and flight_left > 0.0:
		var ascent: float = float(f.get("ascent", 0.0))
		if _was_flying or v.y > -ascent * WING_TAKEOVER or pressed:
			if bool(f.get("hover", false)) and _pressed("move_down"):
				hovering = true
				v.y = move_toward(v.y, 0.0, ASCENT_ACCEL * delta)
				flight_left = maxf(flight_left - delta * float(f.get("hover_drain", 1.5)), 0.0)
			else:
				flying = true
				v.y = -ascent if bool(f.get("steady", false)) else move_toward(v.y, -ascent, ASCENT_ACCEL * delta)
				flight_left = maxf(flight_left - delta, 0.0)
			_consume_press()
	# rocket boots once the wings are spent (or without wings)
	var rk: Dictionary = a.get("rocket", {})
	if not flying and not hovering and holding and not rk.is_empty() and rocket_left > 0.0 \
			and (_was_rocketing or v.y > -float(rk.get("speed", 0.0)) * WING_TAKEOVER or pressed):
		rocketing = true
		v.y = move_toward(v.y, -float(rk.get("speed", 0.0)), ASCENT_ACCEL * delta)
		rocket_left = maxf(rocket_left - delta, 0.0)
	# glide: wings / gliders once there is no climb left
	if not flying and not hovering and not rocketing and holding and not f.is_empty() \
			and (not in_water or bool(f.get("swim", false))) and v.y > 0.0:
		var g: float = float(f.get("glide", 0.0))
		if g > 0.0 and v.y > g:
			v.y = g
		gliding = g > 0.0
	# slow fall: always on, hold down to drop
	var sf: Dictionary = a.get("slow_fall", {})
	if not sf.is_empty() and not _pressed("move_down") and v.y > 0.0:
		var cap: float = float(sf.get("fall", 160.0))
		if v.y > cap:
			v.y = cap
		slow_falling = true
	if _boost_left > 0.0:
		v.y = minf(v.y, 0.0)
	player.set("velocity", v)
	_dash_bash(a)


func _consume_press() -> void:
	if "_jump_buffer" in player:
		player.set("_jump_buffer", 0.0)


# -1 / +1 when the body presses into a wall on that side, 0 otherwise.
func _wall_side() -> float:
	var axis: float = 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		axis = Input.get_axis("move_left", "move_right")
	if absf(axis) < 0.3:
		return 0.0
	var side: float = signf(axis)
	var hw: float = PLAYER_HALF_W
	var h: float = float(player.get("body_h")) if player.get("body_h") != null else 44.0
	var x: float = player.position.x + side * (hw + 1.5)
	for frac: float in [0.3, 0.7]:
		var cell: Vector2i = Constants.screen_to_tile(Vector2(x, player.position.y - h * frac))
		var w: Variant = player.get("world")
		if w != null and Constants.is_solid(int((w as Object).call("get_tile", cell.x, 0, cell.y))):
			return side
	return 0.0


# Dash accessories with "damage": the roll hits every foe it passes through, once.
func _dash_bash(a: Dictionary) -> void:
	if not bool(player.get("dodging")):
		_bashed.clear()
		return
	var dmg: int = int((a.get("dash", {}) as Dictionary).get("damage", 0))
	if dmg <= 0:
		return
	var pc: Node = player.get_node_or_null("PlayerCombat")
	if pc == null or not pc.has_method("hurt_rect"):
		return
	var combat: Node = player.get_node_or_null("/root/Combat")
	if combat == null:
		return
	var r: Rect2 = (pc.call("hurt_rect") as Rect2).grow(4.0)
	for t: Variant in combat.call("query_rect", r, DamageInfo.Team.PLAYER):
		var n: Node2D = t
		if _bashed.has(n.get_instance_id()):
			continue
		_bashed.append(n.get_instance_id())
		var dir: float = signf(n.global_position.x - player.global_position.x)
		var info := DamageInfo.make(dmg, DamageInfo.Team.PLAYER, Vector2(dir * DASH_BASH_KB, -120.0), pc)
		combat.call("hit", n, info)


func _puff() -> void:
	var combat: Node = player.get_node_or_null("/root/Combat")
	if combat != null:
		combat.call("spawn_burst", player.global_position, Color(0.9, 0.95, 1.0, 0.8), 8, 70.0)


# A hit stops a non-steady climb until jump is pressed again.
func _hook_health() -> void:
	if _hooked_health:
		return
	var h: Variant = player.get("health")
	if h is Health:
		(h as Health).damaged.connect(_on_hurt)
		_hooked_health = true


func _on_hurt(info: DamageInfo, _dealt: int) -> void:
	if info.dot:
		return
	var f: Dictionary = wing()
	if (flying or hovering) and not bool(f.get("steady", false)):
		_interrupted = true
