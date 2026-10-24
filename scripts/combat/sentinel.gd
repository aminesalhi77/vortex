class_name Sentinel
extends Enemy
## Stationary guard archetype — Enemy AI Phase 2 batch 3.
##
## Guards a spot. Does not chase. Wakes when player enters AGGRO_RANGE.
## Attacks when player enters ATTACK_RANGE. High knockback_resist.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet. DORMANT is
## drawn asleep/disguised, waking plays the wake-up, ATTACK is the telegraph
## and COOLDOWN opens with the strike itself (the hit lands as ATTACK ends).

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"iron_sentinel": {"hp": 70, "damage": 14, "defense": 6, "box": Vector2(40.0, 56.0), "speed": 0.0},
}

const AGGRO_RANGE := 300.0
const ATTACK_RANGE := 60.0
const ATTACK_TIME := 0.3
const COOLDOWN_TIME := 0.8
const HURT_TIME := 0.2
const DIE_FALLBACK := 1.0
## Visual only: the wake-up pose after DORMANT -> AWAKE, and the strike pose
## at the start of COOLDOWN.
const WAKE_ART_TIME := 0.48
const STRIKE_ART_TIME := 0.15

enum State { DORMANT, AWAKE, ATTACK, COOLDOWN, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "iron_sentinel"

var hit_damage: int = 14

var ai_state: int = State.DORMANT

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _wake_t: float = 99.0


func _ready() -> void:
	_apply_stats()
	super._ready()
	_play("idle")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["iron_sentinel"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	contact_damage = 0
	gravity = 900.0
	knockback_resist = 0.9
	blood_color = EnemyArt.palette(enemy_id)[1]


func _draw() -> void:
	match ai_state:
		State.DEAD:
			_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		State.DORMANT:
			_draw_art(enemy_id, "dormant", _state_t, 1.0)
		State.AWAKE:
			if _wake_t < WAKE_ART_TIME:
				_draw_art(enemy_id, "wake", _wake_t, WAKE_ART_TIME)
			else:
				_draw_art(enemy_id, "idle", _state_t, 1.0)
		State.ATTACK:
			_draw_art(enemy_id, "windup", _state_t, ATTACK_TIME)
		State.COOLDOWN:
			if _state_t < STRIKE_ART_TIME:
				_draw_art(enemy_id, "attack", _state_t, STRIKE_ART_TIME)
			else:
				_draw_art(enemy_id, "recover", _state_t - STRIKE_ART_TIME, COOLDOWN_TIME - STRIKE_ART_TIME)
		State.HURT:
			_draw_art(enemy_id, "hurt", _state_t, HURT_TIME)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if ai_state == State.DEAD:
		_die_t -= delta
		_art_dead_tick(delta)
		if _die_t <= 0.0:
			queue_free()


func _ai(delta: float) -> void:
	_state_t += delta
	_wake_t += delta
	var before: int = ai_state
	match ai_state:
		State.DORMANT:
			_dormant_ai()
		State.AWAKE:
			_awake_ai()
		State.ATTACK:
			_attack_ai()
		State.COOLDOWN:
			_cooldown_ai()
		State.HURT:
			_hurt_ai()
	# visual bookkeeping only: play the wake-up when it opens its eyes
	if before == State.DORMANT and ai_state == State.AWAKE:
		_wake_t = 0.0


func _dormant_ai() -> void:
	velocity.x = 0.0
	if not _player_near():
		return
	ai_state = State.AWAKE
	_state_t = 0.0
	_play("idle")


func _awake_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if not _player_near():
		ai_state = State.DORMANT
		_state_t = 0.0
		_play("idle")
		return
	if _in_attack_range():
		ai_state = State.ATTACK
		_state_t = 0.0
		_play("attack")
		return
	_play("idle")


func _attack_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < ATTACK_TIME:
		return
	_try_hit()
	ai_state = State.COOLDOWN
	_state_t = 0.0
	_play("idle")


func _cooldown_ai() -> void:
	velocity.x = 0.0
	if _state_t < COOLDOWN_TIME:
		return
	ai_state = State.AWAKE
	_state_t = 0.0
	_play("idle")


func _hurt_ai() -> void:
	velocity.x = 0.0
	if _state_t < HURT_TIME:
		return
	if _player_near():
		ai_state = State.AWAKE
		_play("idle")
	else:
		ai_state = State.DORMANT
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


func _in_attack_range() -> bool:
	var pc: Node2D = _player()
	if pc == null:
		return false
	return pc.global_position.distance_to(global_position) <= ATTACK_RANGE


func _face_player() -> void:
	var pc: Node2D = _player()
	if pc == null:
		return
	var dir: float = signf(pc.global_position.x - global_position.x)
	if dir != 0.0:
		facing = int(dir)


func _try_hit() -> bool:
	var pc: Node2D = _player()
	if pc == null or not _in_attack_range():
		return false
	Combat.hit(pc, DamageInfo.make(hit_damage, DamageInfo.Team.ENEMY,
		Vector2(float(facing) * 230.0, -160.0), self))
	return true


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if ai_state != State.DEAD:
		ai_state = State.HURT
		_state_t = 0.0
		velocity.x = 0.0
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
