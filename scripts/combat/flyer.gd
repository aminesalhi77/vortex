class_name Flyer
extends Enemy
## Flying archetype — Enemy AI Phase 2 batch 2.
##
## Ignores gravity, hovers at fixed altitude above player.
## Dives at player when in range, contact damage only during dive.
##
## One script serves every flyer: set `enemy_id` BEFORE add_child and
## _ready() pulls the stat row out of IDS.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"prism_bat": {"hp": 30, "damage": 12, "defense": 0, "box": Vector2(26.0, 20.0), "speed": 120.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
const HOVER_HEIGHT := 90.0
const HOVER_SPEED := 120.0
const DIVE_TRIGGER := 150.0
const DIVE_SPEED := 400.0
const DIVE_TIME := 0.5
const RETURN_SPEED := 200.0
const SPOT_TIME := 0.4
const HURT_TIME := 0.2
const DIE_FALLBACK := 1.0
## Purely visual hover bob of the drawn body (world px); the hurt box stays put.
const BOB_PX := 1.9

## Animation row -> [EnemyArt state, pose length] (lengths = state timers).
const ROW_ART := {
	"fly": ["move", 1.0],
	"swoop": ["attack", DIVE_TIME],
	"hurt": ["hurt", HURT_TIME],
}

enum State { IDLE, SPOT, HOVER, DIVE, RETURN, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "prism_bat"

var hit_damage: int = 12
var walk_speed: float = 120.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _dive_dir: Vector2 = Vector2.ZERO
var _hover_target: Vector2 = Vector2.ZERO


func _ready() -> void:
	_apply_stats()
	super._ready()
	gravity = 0.0
	_play("fly")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["prism_bat"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	contact_damage = int(row["damage"])
	gravity = 0.0
	velocity = Vector2.ZERO
	blood_color = EnemyArt.palette(enemy_id)[1]


## A row the art has no pose for falls back to "fly" (as the old _play did).
func _play(row: String) -> void:
	super._play(row if ROW_ART.has(row) or row == "die" else "fly")


func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	var art: Array = ROW_ART.get(_row, ROW_ART["fly"])
	var bob := Vector2(0.0, -sin(_art_t * 2.4 + _art_seed) * BOB_PX)
	_draw_art(enemy_id, art[0], _row_t, art[1], bob)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if ai_state == State.DEAD:
		_die_t -= delta
		_art_dead_tick(delta)
		if _die_t <= 0.0:
			queue_free()


func _ai(delta: float) -> void:
	_state_t += delta
	var pc: Node2D = _player()
	if pc == null:
		return
	match ai_state:
		State.IDLE:
			_idle_ai()
		State.SPOT:
			_spot_ai()
		State.HOVER:
			_hover_ai(delta, pc)
		State.DIVE:
			_dive_ai(delta)
		State.RETURN:
			_return_ai(delta, pc)
		State.HURT:
			_hurt_ai()


func _idle_ai() -> void:
	velocity = Vector2.ZERO
	var pc: Node2D = _player()
	if pc == null or not _player_near():
		return
	ai_state = State.SPOT
	_state_t = 0.0
	_play("fly")


func _spot_ai() -> void:
	velocity = Vector2.ZERO
	_face_player()
	if _state_t < SPOT_TIME:
		return
	ai_state = State.HOVER
	_state_t = 0.0
	_play("fly")


func _hover_ai(delta: float, pc: Node2D) -> void:
	_hover_target = Vector2(pc.global_position.x, pc.global_position.y - HOVER_HEIGHT)
	var to_target: Vector2 = _hover_target - global_position
	var dist: float = to_target.length()
	if dist > 10.0:
		velocity = to_target.normalized() * HOVER_SPEED
	else:
		velocity = Vector2.ZERO
	_face_player()
	_play("fly")
	if dist <= DIVE_TRIGGER:
		ai_state = State.DIVE
		_state_t = 0.0
		_dive_dir = (pc.global_position - global_position).normalized()
		velocity = _dive_dir * DIVE_SPEED
		_play("swoop")


func _dive_ai(delta: float) -> void:
	velocity = _dive_dir * DIVE_SPEED
	if _state_t >= DIVE_TIME:
		ai_state = State.RETURN
		_state_t = 0.0
		_play("fly")


func _return_ai(delta: float, pc: Node2D) -> void:
	_hover_target = Vector2(pc.global_position.x, pc.global_position.y - HOVER_HEIGHT)
	var to_target: Vector2 = _hover_target - global_position
	var dist: float = to_target.length()
	if dist > 10.0:
		velocity = to_target.normalized() * RETURN_SPEED
	else:
		velocity = Vector2.ZERO
		ai_state = State.HOVER
		_state_t = 0.0
	_play("fly")


func _hurt_ai() -> void:
	velocity = Vector2.ZERO
	if _state_t < HURT_TIME:
		return
	var pc: Node2D = _player()
	if pc != null and not _player_far():
		ai_state = State.HOVER
		_play("fly")
	else:
		ai_state = State.IDLE
		_play("fly")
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


func _touch_player() -> void:
	if ai_state == State.DIVE:
		super._touch_player()


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if ai_state != State.DEAD:
		ai_state = State.HURT
		_state_t = 0.0
		velocity = Vector2.ZERO
		_play("hurt")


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
