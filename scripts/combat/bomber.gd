class_name Bomber
extends Enemy
## Suicide bomber archetype — Enemy AI Phase 2 batch 3.
##
## Runs at player. When within BLAST_RANGE, plays fuse (arm) then
## detonates. pebble_crab rows: move / arm / fizzle / hurt. NO "idle" row.

## Stat rows by sheet id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"pebble_crab": {"hp": 22, "damage": 28, "defense": 0, "box": Vector2(26.0, 26.0), "speed": 130.0},
}

const AGGRO_RANGE := 600.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := AGGRO_RANGE * 1.6
const BLAST_RANGE := 40.0
const FUSE_TIME := 0.8
const CHASE_SPEED := 130.0
const HURT_TIME := 0.2
const DIE_FALLBACK := 1.0

enum State { IDLE, CHASE, FUSE, DETONATE, HURT, DEAD }

## Sheet id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "pebble_crab"

var walk_speed: float = 130.0
var blast_damage: int = 28

var ai_state: int = State.IDLE
var _fuse_committed: bool = false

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
	_play("move")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["pebble_crab"])
	max_hp = int(row["hp"])
	blast_damage = int(row["damage"])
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
	_sprite.flip_h = facing < 0
	match ai_state:
		State.IDLE:
			_idle_ai()
		State.CHASE:
			_chase_ai(delta)
		State.FUSE:
			_fuse_ai()
		State.DETONATE:
			_detonate_ai()
		State.HURT:
			_hurt_ai()


func _idle_ai() -> void:
	velocity.x = 0.0
	if not _player_near():
		return
	ai_state = State.CHASE
	_state_t = 0.0
	_play("move")


func _chase_ai(delta: float) -> void:
	var pc: Node2D = _player()
	if pc == null:
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("move")
		return
	var dist: float = global_position.distance_to(pc.global_position)
	if dist <= BLAST_RANGE:
		ai_state = State.FUSE
		_fuse_committed = true
		_state_t = 0.0
		velocity.x = 0.0
		_play("arm")
		return
	if _player_far():
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("move")
		return
	_face_player()
	velocity.x = float(facing) * walk_speed
	_play("move")


func _fuse_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < FUSE_TIME:
		return
	ai_state = State.DETONATE
	_state_t = 0.0


func _detonate_ai() -> void:
	var hits: Array = Combat.query_circle(global_position, BLAST_RANGE, DamageInfo.Team.PLAYER)
	for t in hits:
		if t == null:
			continue
		var kb: Vector2 = (t.global_position - global_position).normalized() * 300.0
		kb.y = -200.0
		Combat.hit(t, DamageInfo.make(blast_damage, DamageInfo.Team.ENEMY, kb, self))
	Combat.spawn_ring(global_position, BLAST_RANGE, Color(1.0, 0.5, 0.0), 0.3)
	ai_state = State.DEAD
	_die_t = 0.0
	queue_free()


func _hurt_ai() -> void:
	velocity.x = 0.0
	if _fuse_committed:
		return
	if _state_t < HURT_TIME:
		return
	if not _player_far():
		ai_state = State.CHASE
		_play("move")
	else:
		ai_state = State.IDLE
		_play("move")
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
	if _fuse_committed:
		return
	if ai_state != State.DEAD:
		ai_state = State.HURT
		_state_t = 0.0
		velocity.x = 0.0
		_play("hurt")


func _on_died(info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 24, 160.0)
	Combat.enemy_killed.emit(self, _roll_drops())
	ai_state = State.DEAD
	_die_t = _die_duration()
	_play("fizzle")


func _die_duration() -> float:
	var frames: SpriteFrames = _sprite.sprite_frames if _sprite != null else null
	if frames != null and frames.has_animation("fizzle"):
		var speed: float = frames.get_animation_speed("fizzle")
		var total: float = 0.0
		for i in frames.get_frame_count("fizzle"):
			total += float(frames.get_frame_duration("fizzle", i))
		if speed > 0.0 and total > 0.0:
			return total / speed
	return DIE_FALLBACK