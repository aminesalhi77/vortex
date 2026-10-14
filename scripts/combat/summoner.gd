class_name Summoner
extends Enemy
## Summoner archetype — Enemy AI Phase 2 batch 3.
##
## Keeps distance and spawns Slimeling minions. Weak HP, no direct attack.

## Stat rows by sheet id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"hollow_shepherd": {"hp": 55, "damage": 0, "defense": 2, "box": Vector2(40.0, 56.0), "speed": 60.0},
}

const AGGRO_RANGE := 800.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := AGGRO_RANGE * 1.6
const SPOT_TIME := 0.4
const PACE_MIN := 200.0
const PACE_MAX := 300.0
const SUMMON_COOLDOWN := 3.0
const MAX_MINIONS := 4
const HURT_TIME := 0.25
const DIE_FALLBACK := 1.0

enum State { IDLE, SPOT, PACE, SUMMON, COOLDOWN, HURT, DEAD }

## Sheet id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "hollow_shepherd"

var walk_speed: float = 60.0

var ai_state: int = State.IDLE

var _sprite: AnimatedSprite2D = null
var _state_t: float = 0.0
var _die_t: float = 0.0
var _summon_t: float = 0.0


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
	var row: Dictionary = IDS.get(enemy_id, IDS["hollow_shepherd"])
	max_hp = int(row["hp"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	contact_damage = 0
	gravity = 900.0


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
	_summon_t -= delta
	_sprite.flip_h = facing < 0
	match ai_state:
		State.IDLE:
			_idle_ai(delta)
		State.SPOT:
			_spot_ai()
		State.PACE:
			_pace_ai(delta)
		State.SUMMON:
			_summon_ai()
		State.COOLDOWN:
			_cooldown_ai()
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
	ai_state = State.PACE
	_state_t = 0.0
	_play("walk")


func _pace_ai(delta: float) -> void:
	var pc: Node2D = _player()
	if pc == null:
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("idle")
		return
	var dir: float = signf(pc.global_position.x - global_position.x)
	var dist: float = absf(pc.global_position.x - global_position.x)
	if dist > PACE_MAX:
		velocity.x = float(dir) * walk_speed
		_play("walk")
	elif dist < PACE_MIN:
		velocity.x = float(-dir) * walk_speed
		_play("walk")
	else:
		velocity.x = 0.0
		_play("idle")
	# Give up if player is too far.
	if _player_far():
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("idle")
		return
	if _summon_t <= 0.0:
		ai_state = State.SUMMON
		_state_t = 0.0


func _summon_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < 0.5:
		return
	var minion_count: int = 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get_class() == "Slimeling":
			minion_count += 1
	if minion_count < MAX_MINIONS:
		for i in range(2):
			var s: Node2D = (load("res://scripts/combat/slimeling.gd") as GDScript).new()
			Combat.root().add_child(s)
			s.global_position = global_position + Vector2(32.0 * (1.0 if i == 0 else -1.0), 0.0)
	_summon_t = SUMMON_COOLDOWN
	ai_state = State.COOLDOWN
	_state_t = 0.0


func _cooldown_ai() -> void:
	velocity.x = 0.0
	if _state_t < 0.5:
		return
	ai_state = State.PACE
	_state_t = 0.0
	_play("walk")


func _hurt_ai() -> void:
	velocity.x = 0.0
	if _state_t < HURT_TIME:
		return
	if not _player_far():
		ai_state = State.PACE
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