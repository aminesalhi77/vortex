class_name PlayerAnimation
extends RefCounted

# ============================================================
#	PlayerAnimation v2 — which frame the rig shows (tasks 15c / 15e)
# ============================================================
# 15_character_creation.md §6.1 / §7.1 / §7.2. Same class name as before; the
# old API (update / texture / flipped) is kept unchanged as the last-resort
# fallback when no character art is installed (PlayerSprite).
#
# v2: step(player, delta) reads the player and picks
#   lower, lower_frame   locomotion (legs)
#   upper, upper_frame   locomotion, or an action pose while a tool/weapon is used
#   eyes, mouth, sway    secondary motion (blink, grimace, hair/neckwear sway)
#
# Drivers (doc §7.1): idle 4 fps (race idle_fps), walk 1 frame / 15 world px,
# run 1 / 19 px, crawl 1 / 8 px, climb 1 / 10 px, fall 6 fps, swim 8 fps,
# jump by phase, land 0.1 s after a fall > 3 tiles, swing by swing progress,
# hurt 0.2 s, dodge 0.32 s, die once (8 fps), aim by cursor angle.
# Tier-2/3 states read optional player properties (dodging, hurt_time, dead,
# action, climbing, swimming) and simply never trigger until 15e/15f add them.

const SpriteGen := preload("res://scripts/entities/player_sprite.gd")

const IDLE_CYCLE := 0.7
const WALK_CYCLE := 0.6
const WALK_PX := 15.0
const RUN_PX := 19.0
const CRAWL_PX := 8.0
const CLIMB_PX := 10.0
const RUN_SPEED := 170.0          # above this |vx| the run cycle plays (sprint is 262)
const LAND_FALL_PX := 48.0        # a fall of more than 3 tiles lands with the land anim
const LAND_TIME := 0.1
const HURT_TIME := 0.2
const DODGE_TIME := 0.32
const BLINK_TIME := 0.12
const STOP_SWING := 0.2           # hair swings forward ~2 frames after stopping

# ---- v1 (fallback) state
var _time: float = 0.0
var _dir: int = 0
var _frame: int = 0
var flipped: bool = false

# ---- v2 state
var lower: String = "idle"
var lower_frame: int = 0
var upper: String = "idle"
var upper_frame: int = 0
var eyes: String = ""
var mouth: String = ""
var sway: String = "rest"
var on_footstep: Callable = func(): pass
var _prev_footstep_frame: int = -1

var idle_fps: float = 4.0
var reaction_delay: float = 0.0

var _dist: float = 0.0
var _anim_t: float = 0.0
var _last_lower: String = "idle"
var _last_x: float = 0.0
var _have_x: bool = false
var _was_floor: bool = true
var _air_top: float = 0.0
var _land_t: float = 0.0
var _jump_t: float = 0.0
var _blink_t: float = 0.0
var _blink_next: float = 3.0
var _moving_t: float = 0.0
var _stop_t: float = 9.0
var _rng := RandomNumberGenerator.new()
var _die_t: float = 0.0
var _hurt_seen: float = -1.0
var _pending_t: float = 0.0


func _init() -> void:
	_rng.seed = 1507
	_blink_next = _rng.randf_range(2.5, 6.0)


# ------------------------------------------------------------ v1 (unchanged)
func update(delta: float, facing: Vector2, moving: bool) -> void:
	SpriteGen.build()
	_dir = SpriteGen.dir_from_facing(facing)
	flipped = SpriteGen.is_flipped(facing)
	_time += delta
	if moving:
		var step: float = WALK_CYCLE / float(SpriteGen.WALK_FRAMES)
		_frame = SpriteGen.IDLE_FRAMES + (int(_time / step) % SpriteGen.WALK_FRAMES)
	else:
		_frame = int(_time / (IDLE_CYCLE * 0.5)) % SpriteGen.IDLE_FRAMES


func texture() -> Texture2D:
	return SpriteGen.frame(_dir, _frame)


# ------------------------------------------------------------ v2
func set_race_posture(posture: Dictionary) -> void:
	idle_fps = float(posture.get("idle_fps", 4.0))
	reaction_delay = float(posture.get("reaction_delay", 0.0))


static func _b(p: Object, prop: String) -> bool:
	var v: Variant = p.get(prop)
	return bool(v) if v != null else false


static func _fl(p: Object, prop: String, fallback: float = 0.0) -> float:
	var v: Variant = p.get(prop)
	return float(v) if v != null else fallback


func _frames(anim: String) -> int:
	return CharacterRig.frame_count(anim)


func step(p: Object, delta: float) -> void:
	var pos: Vector2 = (p as Node2D).position if p is Node2D else Vector2.ZERO
	var vel: Variant = p.get("velocity")
	var v: Vector2 = vel if vel is Vector2 else Vector2.ZERO
	var on_floor: bool = _b(p, "_on_floor")
	var crawling: bool = _b(p, "crawling")
	var ghost: bool = p.has_method("is_ghost") and bool(p.call("is_ghost"))
	if not _have_x:
		_last_x = pos.x
		_have_x = true
	var dx: float = absf(pos.x - _last_x)
	_last_x = pos.x
	_dist += dx
	var moving: bool = absf(v.x) > 12.0
	# ---- land detection: a fall of more than 3 tiles ends with the land anim
	if not on_floor:
		if _was_floor:
			_air_top = pos.y
			_jump_t = 0.0
		_air_top = minf(_air_top, pos.y)
		_jump_t += delta
	elif not _was_floor and pos.y - _air_top > LAND_FALL_PX:
		_land_t = LAND_TIME
	_was_floor = on_floor
	_land_t = maxf(_land_t - delta, 0.0)
	# ---- lower (locomotion)
	var l: String = "idle"
	var lf: int = 0
	var dead: bool = _b(p, "dead")
	var dodging: bool = _b(p, "dodging")
	var dodge_t: float = _fl(p, "dodge_time", 0.0)
	if dead:
		_die_t += delta
		l = "die"
		lf = mini(int(_die_t * 8.0), _frames("die") - 1)
	elif dodging:
		l = "dodge"
		lf = clampi(int(dodge_t / DODGE_TIME * 6.0), 0, 5)
	elif crawling:
		l = "crawl"
		lf = int(_dist / CRAWL_PX) % 6
	elif _b(p, "swimming") and not on_floor:
		l = "swim"
		lf = int(_anim_t * 8.0) % 6
	elif _b(p, "climbing"):
		l = "climb"
		lf = int(_dist / CLIMB_PX + absf(pos.y) / CLIMB_PX) % 4
	elif ghost:
		l = "fall"
		lf = int(_anim_t * 6.0) % 2
	elif not on_floor:
		if v.y < 0.0:
			l = "jump"
			lf = 0 if _jump_t < 0.08 else 1
		else:
			l = "fall"
			lf = int(_anim_t * 6.0) % 2
	elif _land_t > 0.0:
		l = "land"
		lf = 0 if _land_t > LAND_TIME * 0.5 else 1
	elif moving:
		if absf(v.x) > RUN_SPEED:
			l = "run"
			lf = int(_dist / RUN_PX) % 8
		else:
			l = "walk"
			lf = int(_dist / WALK_PX) % 8
	else:
		l = "idle"
		lf = int(_anim_t * idle_fps) % 4
	if l != _last_lower:
		if l in ["walk", "run", "crawl", "climb"] and not (_last_lower in ["walk", "run", "crawl", "climb"]):
			_dist = 0.0
			lf = 0
		_anim_t = 0.0
		_last_lower = l
	_anim_t += delta
	if not dead:
		_die_t = 0.0
	# Footstep callback on frame change for locomotion animations
	if on_footstep != null and l in ["walk", "run", "crawl", "climb"]:
		if lf != _prev_footstep_frame:
			_prev_footstep_frame = lf
			on_footstep.call(l, lf)
	# ---- upper: locomotion, or the action pose
	var u: String = l
	var uf: int = lf
	var action: String = str(p.get("action")) if p.get("action") != null else ""
	var swinging: bool = _b(p, "_swinging")
	var hurt_t: float = _fl(p, "hurt_time", -1.0)
	if dead or dodging:
		pass
	elif hurt_t >= reaction_delay and hurt_t < HURT_TIME + reaction_delay:
		u = "hurt"
		uf = 0 if hurt_t - reaction_delay < HURT_TIME * 0.5 else 1
		if l == "idle":
			l = "hurt"
			lf = uf
	elif not crawling and (swinging or not action.is_empty()):
		var kind: String = action if not action.is_empty() else "swing"
		u = kind
		match kind:
			"swing":
				var period: float = _fl(p, "SWING_PERIOD", 0.32)
				var k: float = clampf(_fl(p, "_swing_t", 0.0) / maxf(period, 0.001), 0.0, 0.999)
				var eased: float = 1.0 - pow(1.0 - k, 3.0)
				uf = clampi(int(eased * 4.0), 0, 3)
			"thrust":
				uf = clampi(int(_fl(p, "action_progress", 0.0) * 3.0), 0, 2)
			"aim":
				var ang: float = _fl(p, "aim_angle", 0.0)          # radians, + = up
				uf = 0 if ang > deg_to_rad(30.0) else (2 if ang < -deg_to_rad(30.0) else 1)
			"cast":
				var ph: float = _fl(p, "action_progress", 0.0)
				uf = 0 if ph < 0.25 else (1 if ph < 0.85 else 2)
			_:
				u = "swing"
				uf = 0
	lower = l
	lower_frame = lf
	upper = u
	upper_frame = uf
	# ---- eyes: blink every 2.5-6 s (half, closed, half); hurt closes them (frame data)
	_blink_t += delta
	eyes = ""
	if _blink_t >= _blink_next:
		var bt: float = _blink_t - _blink_next
		if bt < BLINK_TIME:
			eyes = "closed" if bt > BLINK_TIME / 3.0 and bt < BLINK_TIME * 2.0 / 3.0 else "half"
		else:
			_blink_t = 0.0
			_blink_next = _rng.randf_range(2.5, 6.0)
	if u in ["hurt", "die", "dodge"]:
		eyes = ""
	mouth = ""
	# ---- hair / neckwear sway: moving or airborne -> trail; stopping -> swing ~2 frames; then rest
	if moving or not on_floor or crawling:
		_moving_t += delta
		_stop_t = 0.0
		sway = "trail"
	else:
		if _moving_t > 0.15:
			_stop_t = 0.0
		_moving_t = 0.0
		_stop_t += delta
		sway = "swing" if _stop_t < STOP_SWING else "rest"
