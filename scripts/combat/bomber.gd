class_name Bomber
extends Enemy
## Suicide bomber archetype — Enemy AI Phase 2 batch 3.
##
## Runs at player. When within BLAST_RANGE, plays fuse (arm) then
## detonates. Rows (as on the old sheet): move / arm / fizzle / hurt — no idle.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet. The arm row
## swells and flickers faster and faster until the blast.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"pebble_crab": {"hp": 22, "damage": 28, "defense": 0, "box": Vector2(26.0, 26.0), "speed": 130.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
const BLAST_RANGE := 40.0
const FUSE_TIME := 0.8
const CHASE_SPEED := 130.0
const HURT_TIME := 0.2
const DIE_FALLBACK := 1.0
## Tiles a chasing bomber hops up (Terraria-style). 0 = plain walk.
const CLIMB_TILES := 2

## Animation row -> [EnemyArt state, pose length] (lengths = state timers).
const ROW_ART := {
	"move": ["move", 1.0],
	"arm": ["windup", FUSE_TIME],
	"hurt": ["hurt", HURT_TIME],
}

enum State { IDLE, CHASE, FUSE, DETONATE, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "pebble_crab"

var walk_speed: float = 130.0
var blast_damage: int = 28

var ai_state: int = State.IDLE
var _fuse_committed: bool = false

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK


func _ready() -> void:
	_apply_stats()
	super._ready()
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
	climb_tiles = CLIMB_TILES
	stride_rate = 13.0
	blood_color = EnemyArt.palette(enemy_id)[1]


func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	var art: Array = ROW_ART.get(_row, ROW_ART["move"])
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
	_chase_hop(float(facing))
	_play("move")


func _fuse_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < FUSE_TIME:
		return
	ai_state = State.DETONATE
	_state_t = 0.0


func _detonate_ai() -> void:
	# The third argument is the ATTACKER's team: targets on it are skipped.
	# (The sheet-era call passed PLAYER, so the blast could never hit the player.)
	var hits: Array = Combat.query_circle(global_position, BLAST_RANGE, DamageInfo.Team.ENEMY)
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
	_die_total = _die_t
	_play("fizzle")


## Seconds the fizzle takes — the sheet's fizzle-row length, per id (EnemyInfo).
func _die_duration() -> float:
	var t: float = EnemyInfo.die_time(enemy_id)
	return t if t > 0.0 else DIE_FALLBACK
