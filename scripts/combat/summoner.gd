class_name Summoner
extends Enemy
## Summoner archetype — Enemy AI Phase 2 batch 3.
##
## Keeps distance and spawns Slimeling minions. Weak HP, no direct attack.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet. SUMMON is
## drawn as the channel (rune circle, charging hands) and COOLDOWN opens with
## the release burst.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"hollow_shepherd": {"hp": 55, "damage": 0, "defense": 2, "box": Vector2(40.0, 56.0), "speed": 60.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
const SPOT_TIME := 0.4
const PACE_MIN := 200.0
const PACE_MAX := 300.0
const SUMMON_COOLDOWN := 3.0
const MAX_MINIONS := 4
const HURT_TIME := 0.25
const DIE_FALLBACK := 1.0
## SUMMON and COOLDOWN both last this long (the 0.5 s in their state code).
const CAST_TIME := 0.5
## The release burst at the start of COOLDOWN (visual only).
const RELEASE_TIME := 0.16
## Tiles a pacing summoner hops up (Terraria-style). 0 = plain walk.
const CLIMB_TILES := 2

## Animation row -> [EnemyArt state, pose length].
const ROW_ART := {
	"idle": ["idle", 1.0],
	"walk": ["move", 1.0],
	"hurt": ["hurt", HURT_TIME],
}

enum State { IDLE, SPOT, PACE, SUMMON, COOLDOWN, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "hollow_shepherd"

var walk_speed: float = 60.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _summon_t: float = 0.0


func _ready() -> void:
	_apply_stats()
	super._ready()
	_play("idle")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["hollow_shepherd"])
	max_hp = int(row["hp"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	contact_damage = 0
	gravity = 900.0
	climb_tiles = CLIMB_TILES
	blood_color = EnemyArt.palette(enemy_id)[1]


func _draw() -> void:
	match ai_state:
		State.DEAD:
			_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		State.SUMMON:
			_draw_art(enemy_id, "windup", _state_t, CAST_TIME)
		State.COOLDOWN:
			if _state_t < RELEASE_TIME:
				_draw_art(enemy_id, "attack", _state_t, RELEASE_TIME)
			else:
				_draw_art(enemy_id, "recover", _state_t - RELEASE_TIME, CAST_TIME - RELEASE_TIME)
		_:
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
	_summon_t -= delta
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
		_chase_hop(dir)
		_play("walk")
	elif dist < PACE_MIN:
		velocity.x = float(-dir) * walk_speed
		_chase_hop(-dir)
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
	if _state_t < CAST_TIME:
		return
	# Count live minions. (The sheet-era check compared get_class(), which is
	# always "Node2D" for a script class, so MAX_MINIONS never applied.)
	var minion_count: int = 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Slimeling and not e.health.dead:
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
	if _state_t < CAST_TIME:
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
	_die_total = _die_t
	_play("die")


## Seconds the death takes — the sheet's die-row length, per id (EnemyInfo).
func _die_duration() -> float:
	var t: float = EnemyInfo.die_time(enemy_id)
	return t if t > 0.0 else DIE_FALLBACK
