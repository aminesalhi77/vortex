class_name Sentinel
extends Enemy
## Stationary guard archetype — Enemy AI Phase 2 batch 3.
##
## Guards a spot. Does not chase. Wakes when player enters AGGRO_RANGE.
## Attacks when player enters ATTACK_RANGE. High knockback_resist.

## Stat rows by sheet id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"iron_sentinel": {"hp": 70, "damage": 14, "defense": 6, "box": Vector2(40.0, 56.0), "speed": 0.0},
}

const AGGRO_RANGE := 400.0
const ATTACK_RANGE := 60.0
const ATTACK_TIME := 0.3
const COOLDOWN_TIME := 0.8
const HURT_TIME := 0.2
const DIE_FALLBACK := 1.0

enum State { DORMANT, AWAKE, ATTACK, COOLDOWN, HURT, DEAD }

## Sheet id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "iron_sentinel"

var hit_damage: int = 14

var ai_state: int = State.DORMANT

var _sprite: AnimatedSprite2D = null
var _state_t: float = 0.0
var _die_t: float = 0.0


func _ready() -> void:
	_apply_stats()
	super._ready()
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.sprite_frames = EnemySpriteFrames.build(enemy_id)
	_sprite.offset = EnemySpriteFrames.offset_for(enemy_id)
	_sprite.scale = Vector2(0.75, 0.75)
	add_child(_sprite)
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


func _play(name: String) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(name):
		return
	if _sprite.animation != name:
		_sprite.play(name)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if ai_state == State.DEAD:
		_die_t -= delta
		if _die_t <= 0.0:
			queue_free()


func _ai(delta: float) -> void:
	_state_t += delta
	_sprite.flip_h = facing < 0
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
	_play("die")


func _die_duration() -> float:
	var frames: SpriteFrames = _sprite.sprite_frames if _sprite != null else null
	if frames != null and frames.has_animation("die"):
		var speed: float = frames.get_animation_speed("die")
		var total: float = 0.0
		for i in frames.get_frame_count("die"):
			total += float(frames.get_frame_duration("die", i))
		if speed > 0.0 and total > 0.0:
			return total / speed
	return DIE_FALLBACK