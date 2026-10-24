class_name Brute
extends Enemy
## Heavy melee archetype — Enemy AI Phase 2 batch 2.
##
## Slow, tanky, long reach. Walks in, winds up, slams, recovers.
## High knockback_resist makes it hard to interrupt.
##
## One script serves every brute: set `enemy_id` BEFORE add_child and
## _ready() pulls the stat row out of IDS.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"rock_golem": {"hp": 120, "damage": 22, "defense": 8, "box": Vector2(40.0, 56.0), "speed": 45.0, "reach": 60.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
const SPOT_TIME := 0.4
const WINDUP_TIME := 0.5
const SLAM_TIME := 0.25
const RECOVER_TIME := 0.35
const HURT_TIME := 0.25
const SLAM_FROM := 0.08
const SLAM_TO := 0.18
const DIE_FALLBACK := 1.0
## Tiles a chasing brute hops up (Terraria-style). 0 = plain walk.
const CLIMB_TILES := 2

## Animation row -> [EnemyArt state, pose length] (lengths = state timers).
const ROW_ART := {
	"idle": ["idle", 1.0],
	"walk": ["move", 1.0],
	"windup": ["windup", WINDUP_TIME],
	"slam": ["attack", SLAM_TIME],
	"recover": ["recover", RECOVER_TIME],
	"flinch": ["hurt", HURT_TIME],
}

enum State { IDLE, SPOT, CHASE, WINDUP, SLAM, RECOVER, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "rock_golem"

var hit_damage: int = 22
var walk_speed: float = 45.0
var reach: float = 60.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _struck: bool = false


func _ready() -> void:
	_apply_stats()
	super._ready()
	_play("idle")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["rock_golem"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	reach = float(row["reach"])
	contact_damage = 0
	gravity = 900.0
	knockback_resist = 0.9
	climb_tiles = CLIMB_TILES
	stride_rate = 6.5
	blood_color = EnemyArt.palette(enemy_id)[1]


func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	var art: Array = ROW_ART.get(_row, ROW_ART["idle"])
	_draw_art(enemy_id, art[0], _row_t, art[1])


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if ai_state == State.DEAD:
		_die_t -= delta
		_art_dead_tick(delta)
		if _die_t <= 0.0:
			queue_free()


func _ai(delta: float) -> void:
	_state_t += delta
	match ai_state:
		State.IDLE:
			_idle_ai(delta)
		State.SPOT:
			_spot_ai()
		State.CHASE:
			_chase_ai(delta)
		State.WINDUP:
			_windup_ai()
		State.SLAM:
			_slam_ai()
		State.RECOVER:
			_recover_ai()
		State.HURT:
			_hurt_ai()


func _idle_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if not _player_near():
		return
	ai_state = State.SPOT
	_state_t = 0.0
	_play("idle")


func _spot_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < SPOT_TIME:
		return
	ai_state = State.CHASE
	_state_t = 0.0
	_play("walk")


func _chase_ai(delta: float) -> void:
	if _player_far():
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("idle")
		return
	_face_player()
	if _in_reach():
		ai_state = State.WINDUP
		_state_t = 0.0
		_struck = false
		velocity.x = 0.0
		_play("windup")
		return
	velocity.x = float(facing) * walk_speed
	_chase_hop(float(facing))
	_play("walk")


func _windup_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < WINDUP_TIME:
		return
	ai_state = State.SLAM
	_state_t = 0.0
	_play("slam")


func _slam_ai() -> void:
	velocity.x = 0.0
	if not _struck and _state_t >= SLAM_FROM and _state_t <= SLAM_TO:
		_struck = _try_hit()
	if _state_t < SLAM_TIME:
		return
	ai_state = State.RECOVER
	_state_t = 0.0
	_play("recover")


func _recover_ai() -> void:
	velocity.x = 0.0
	if _state_t < RECOVER_TIME:
		return
	ai_state = State.CHASE
	_state_t = 0.0
	_play("walk")


func _hurt_ai() -> void:
	velocity.x = 0.0
	if _state_t < HURT_TIME:
		return
	if not _player_far():
		ai_state = State.CHASE
		_play("walk")
	else:
		ai_state = State.IDLE
		_play("idle")
	_state_t = 0.0


func _player() -> Node2D:
	var pc: Node2D = Combat.player_combat
	if pc == null or bool(pc.get("dead")):
		return null
	return pc


func _player_near() -> bool:
	var pc: Node2D = _player()
	if pc == null:
		return false
	return pc.global_position.distance_to(global_position) <= AGGRO_RANGE


func _player_far() -> bool:
	var pc: Node2D = _player()
	if pc == null:
		return true
	return pc.global_position.distance_to(global_position) > LOSE_RANGE


func _face_player() -> void:
	var pc: Node2D = _player()
	if pc == null:
		return
	var dir: float = signf(pc.global_position.x - global_position.x)
	if dir != 0.0:
		facing = int(dir)


func _in_reach() -> bool:
	var pc: Node2D = _player()
	if pc == null:
		return false
	var pr: Rect2 = pc.call("hurt_rect")
	var c: Vector2 = pr.get_center()
	var front: float = global_position.x + float(facing) * box_size.x * 0.5
	var dx: float = (c.x - front) * float(facing)
	var dy: float = absf(c.y - (global_position.y - box_size.y * 0.5))
	return dx >= -4.0 and dx <= reach and dy <= box_size.y * 0.5 + 16.0


func _try_hit() -> bool:
	var pc: Node2D = _player()
	if pc == null or not _in_reach():
		return false
	Combat.hit(pc, DamageInfo.make(hit_damage, DamageInfo.Team.ENEMY,
		Vector2(float(facing) * 280.0, -180.0), self))
	return true


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if ai_state != State.DEAD:
		ai_state = State.HURT
		_state_t = 0.0
		velocity.x = 0.0
		_play("flinch")


func _on_died(info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 18, 120.0)
	Combat.enemy_killed.emit(self, _roll_drops())
	ai_state = State.DEAD
	_die_t = _die_duration()
	_die_total = _die_t
	_play("die")


## Seconds the death takes — the sheet's die-row length, per id (EnemyInfo).
func _die_duration() -> float:
	var t: float = EnemyInfo.die_time(enemy_id)
	return t if t > 0.0 else DIE_FALLBACK
