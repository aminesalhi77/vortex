class_name PlayerAnimation
extends RefCounted

const CharacterSprite := preload("res://scripts/entities/character_sprite.gd")
const SpriteGen := preload("res://scripts/entities/player_sprite.gd")

var _time: float = 0.0
var _dir: int = 0
var _frame: int = 0
var flipped: bool = false

var lower: String = "idle"
var lower_frame: int = 0
var upper: String = "idle"
var upper_frame: int = 0
var eyes: String = ""
var mouth: String = ""
var sway: String = "rest"

var idle_fps: float = 4.0
var reaction_delay: float = 0.0

var _last_x: float = 0.0
var _have_x: bool = false
var _dist: float = 0.0
var _anim_t: float = 0.0
var _last_lower: String = "idle"
var _last_lower_for_phase: String = "idle"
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

var run_anim_speed: float = 140.0
var land_anim_fall_px: float = 40.0
var hard_land_fall_px: float = 160.0
var anim_fps_reference: Dictionary = {"walk": 100.0, "run": 180.0, "crawl": 50.0}
var turn_skid_speed: float = 120.0

func _init() -> void:
	_rng.seed = 1507
	_blink_next = _rng.randf_range(2.5, 6.0)
	_load_cfg()

func _load_cfg() -> void:
	var path := "res://data/movement_feel.json"
	if not FileAccess.file_exists(path):
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if v is Dictionary:
		run_anim_speed = float(v.get("run_anim_speed", run_anim_speed))
		land_anim_fall_px = float(v.get("land_anim_fall_px", land_anim_fall_px))
		hard_land_fall_px = float(v.get("hard_land_fall_px", hard_land_fall_px))
		anim_fps_reference = v.get("anim_fps_reference", anim_fps_reference) as Dictionary
		var dust: Dictionary = v.get("dust", {}) as Dictionary
		turn_skid_speed = float(dust.get("turn_skid_speed", turn_skid_speed))

func update(delta: float, facing: Vector2, moving: bool) -> void:
	SpriteGen.build()
	_dir = SpriteGen.dir_from_facing(facing)
	flipped = SpriteGen.is_flipped(facing)
	_time += delta
	if moving:
		var step: float = 0.6 / float(SpriteGen.WALK_FRAMES)
		_frame = SpriteGen.IDLE_FRAMES + (int(_time / step) % SpriteGen.WALK_FRAMES)
	else:
		_frame = int(_time / 0.35) % SpriteGen.IDLE_FRAMES

func texture() -> Texture2D:
	return SpriteGen.frame(_dir, _frame)

func set_race_posture(posture: Dictionary) -> void:
	idle_fps = float(posture.get("idle_fps", 4.0))
	reaction_delay = float(posture.get("reaction_delay", 0.0))

static func _b(p: Object, prop: String) -> bool:
	var v: Variant = p.get(prop)
	return bool(v) if v != null else false

static func _fl(p: Object, prop: String, fallback: float = 0.0) -> float:
	var v: Variant = p.get(prop)
	return float(v) if v != null else fallback

func _fc(anim: String) -> int:
	var cs := CharacterSprite.new()
	if cs.has_method("frame_count"):
		return cs.frame_count(anim)
	return 4

func step(p: Object, delta: float) -> void:
	var pos: Vector2 = (p as Node2D).position if p is Node2D else Vector2.ZERO
	var vel: Variant = p.get("velocity")
	var v: Vector2 = vel if vel is Vector2 else Vector2.ZERO
	var on_floor: bool = _b(p, "_on_floor")
	var crawling: bool = _b(p, "crawling")
	var ghost: bool = p.has_method("is_ghost") and bool(p.call("is_ghost"))
	var dead: bool = _b(p, "dead")
	var dodging: bool = _b(p, "dodging")
	var dodge_t: float = _fl(p, "dodge_time", 0.0)
	var swimming: bool = _b(p, "swimming")
	var climbing: bool = _b(p, "climbing")
	var action_anim: String = str(p.get("action_anim")) if p.get("action_anim") != null else ""
	var action_frame: Variant = p.get("action_frame")
	var attacking: bool = not action_anim.is_empty()

	if not _have_x:
		_last_x = pos.x
		_have_x = true
	var dx: float = absf(pos.x - _last_x)
	_last_x = pos.x
	_dist += dx

	var fv: Variant = p.get("facing")
	var facing: Vector2 = Vector2(1, 0)
	if fv is Vector2:
		facing = fv

	if not on_floor:
		if _was_floor:
			_air_top = pos.y
			_jump_t = 0.0
			_land_t = 0.0
		_air_top = minf(_air_top, pos.y)
		_jump_t += delta
	elif not _was_floor and pos.y - _air_top > land_anim_fall_px:
		var fall_px: float = pos.y - _air_top
		_land_t = 0.12
		if p.has_method("set"):
			p.set("landed_fall_px", fall_px)
	_was_floor = on_floor
	_land_t = maxf(_land_t - delta, 0.0)

	if dead:
		_die_t += delta
		lower = "die"
		var df: int = max(1, _fc("die"))
		lower_frame = mini(int(_die_t * 8.0), df - 1)
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if dodging:
		lower = "roll"
		var rf: int = max(1, _fc("roll"))
		var rt: float = clampf(dodge_t, 0.0, 0.32)
		lower_frame = clampi(int(rt / 0.32 * float(rf)), 0, rf - 1)
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	var hurt_t: float = _fl(p, "hurt_time", -1.0)
	if hurt_t >= reaction_delay and hurt_t < 0.2 + reaction_delay:
		lower = "hurt"
		upper = "hurt"
		lower_frame = 0 if hurt_t - reaction_delay < 0.1 else 1
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if attacking and not action_anim.is_empty():
		lower = action_anim
		upper = action_anim
		var af: int = 0
		if action_frame is float or action_frame is int:
			af = int(action_frame)
		var afc: int = max(1, _fc(action_anim))
		lower_frame = clampi(af, 0, afc - 1)
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if crawling:
		if absf(v.x) > 12.0:
			lower = "crawl"
			var cpx: float = float(anim_fps_reference.get("crawl", 50.0))
			lower_frame = int(_anim_t * 8.0 * (absf(v.x) / maxf(50.0, cpx))) % max(1, _fc("crawl"))
		else:
			lower = "crouch"
			lower_frame = 0
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if swimming and not on_floor:
		if absf(v.x) <= 5.0:
			lower = "swim_idle"
		else:
			lower = "swim"
		lower_frame = int(_anim_t * 8.0) % max(1, _fc("swim"))
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if climbing:
		lower = "climb"
		lower_frame = int((_dist + absf(pos.y)) / 6.0) % max(1, _fc("climb"))
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if not on_floor:
		if v.y < -220.0:
			lower = "jump"
			lower_frame = 1
		elif v.y < -60.0:
			lower = "jump"
			lower_frame = 2
		elif v.y < 80.0:
			lower = "jump"
			lower_frame = 3
		else:
			lower = "fall"
			lower_frame = int(_anim_t * 6.0) % max(1, _fc("fall"))
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return

	if _land_t > 0.0:
		lower = "land"
		lower_frame = 0 if _land_t > 0.06 else 1
		upper = lower
		upper_frame = lower_frame
		_anim_t += delta
		_anim_eyes(p, delta)
		return	# take-off crouch if just started jumping while on floor
	if on_floor:
		var js: Variant = p.get("jump_started") if p.has_method("get") else false
		if js is bool and js:
			lower = "jump"
			lower_frame = 0
			upper = lower; upper_frame = lower_frame
			_anim_t += delta; _anim_eyes(p, delta)
			return


	var vxm: float = absf(v.x)
	if vxm > run_anim_speed:
		lower = "run"
		var ref_run: float = float(anim_fps_reference.get("run", 180.0))
		var fps_run: float = 8.0 * vxm / maxf(1.0, ref_run)
		lower_frame = int(_anim_t * fps_run) % max(1, _fc("run"))
	elif vxm > 12.0:
		lower = "walk"
		var ref_walk: float = float(anim_fps_reference.get("walk", 100.0))
		var fps_walk: float = 8.0 * vxm / maxf(1.0, ref_walk)
		lower_frame = int(_anim_t * fps_walk) % max(1, _fc("walk"))
	else:
		lower = "idle"
		lower_frame = int(_anim_t * idle_fps) % max(1, _fc("idle"))

	var was_runwalk: bool = _last_lower in ["walk", "run"]
	var is_runwalk: bool = lower in ["walk", "run"]
	if not (was_runwalk and is_runwalk):
		_anim_t = 0.0
	_last_lower = lower
	if is_runwalk:
		_last_lower_for_phase = lower
	_anim_t += delta
	upper = lower
	upper_frame = lower_frame
	_anim_eyes(p, delta)

func _anim_eyes(p: Object, delta: float) -> void:
	_blink_t += delta
	eyes = ""
	if _blink_t >= _blink_next:
		var bt: float = _blink_t - _blink_next
		if bt < 0.12:
			if bt > 0.04 and bt < 0.08:
				eyes = "closed"
			else:
				eyes = "half"
		else:
			_blink_t = 0.0
			_blink_next = _rng.randf_range(2.5, 6.0)
	if lower in ["hurt", "die", "dodge", "roll"]:
		eyes = ""
	mouth = ""
	var vel: Variant = p.get("velocity") if p.has_method("get") else Vector2.ZERO
	var v: Vector2 = vel if vel is Vector2 else Vector2.ZERO
	var on_floor: bool = _b(p, "_on_floor")
	var crawling: bool = _b(p, "crawling")
	var moving: bool = absf(v.x) > 12.0
	if moving or not on_floor or crawling:
		_moving_t += delta
		_stop_t = 0.0
		sway = "trail"
	else:
		if _moving_t > 0.15:
			_stop_t = 0.0
		_moving_t = 0.0
		_stop_t += delta
		if _stop_t < 0.2:
			sway = "swing"
		else:
			sway = "rest"
