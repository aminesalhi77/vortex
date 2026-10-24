class_name Burrower
extends Enemy
## Burrowing archetype — Enemy AI Phase 2 batch 2.
##
## Travels underground, bypassing tile collision. Emerges to strike.
## While hidden, hurt_rect is empty so it cannot be targeted.
##
## One script serves every burrower: set `enemy_id` BEFORE add_child and
## _ready() pulls the stat row out of IDS.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet. Hidden, it
## is a travelling dirt mound; it rises on "emerge", bites, and sinks back.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"deep_worm": {"hp": 50, "damage": 14, "defense": 2, "box": Vector2(40.0, 20.0), "speed": 180.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
const TRAVEL_SPEED := 180.0
const WINDUP_TIME := 0.3
const STRIKE_TIME := 0.15
const RETREAT_TIME := 0.4
const HURT_TIME := 0.2
const DIE_FALLBACK := 1.0
## DIG_DOWN lasts this long (the 0.5 s in its state code).
const DIG_TIME := 0.5
## Opacity of the travelling mound while hidden (the old sprite used 0.3).
const HIDDEN_ALPHA := 1.0

## Animation row -> [EnemyArt state, pose length] (lengths = state timers).
## "dig" sinks into the ground; "emerge" plays during WINDUP as it pops up.
const ROW_ART := {
	"idle": ["idle", 1.0],
	"dig": ["recover", DIG_TIME],
	"emerge": ["emerge", WINDUP_TIME],
	"bite": ["attack", STRIKE_TIME],
	"submerge": ["recover", RETREAT_TIME],
	"hurt": ["hurt", HURT_TIME],
}

enum State { SURFACE, IDLE, DIG_DOWN, TRAVEL, EMERGE, WINDUP, STRIKE, RETREAT, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "deep_worm"

var hit_damage: int = 14
var walk_speed: float = 180.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _hidden: bool = false
var _air_t: float = 0.0


func _ready() -> void:
	_apply_stats()
	super._ready()
	_play("idle")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["deep_worm"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	contact_damage = int(row["damage"])
	gravity = 900.0
	velocity = Vector2.ZERO
	blood_color = EnemyArt.palette(enemy_id)[1]


func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	if _hidden:
		_draw_art(enemy_id, "hidden", _row_t, 1.0)
		return
	if _row == "dig" and _prev_row == "submerge":
		# already under after the submerge: keep showing the mound while it digs
		_draw_art(enemy_id, "hidden", _row_t, 1.0)
		return
	var art: Array = ROW_ART.get(_row, ROW_ART["idle"])
	_draw_art(enemy_id, art[0], _row_t, art[1])


func _physics_process(delta: float) -> void:
	if _hidden:
		_ai(delta)
		if _flash > 0.0:
			_flash -= delta
		modulate = Color(1.8, 1.8, 1.8) if _flash > 0.0 else Color.WHITE
		_tick_art(delta, 0.0)
		_redraw()
		return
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
		State.SURFACE:
			_surface_ai(delta)
		State.IDLE:
			_idle_ai(delta)
		State.DIG_DOWN:
			_dig_down_ai()
		State.TRAVEL:
			_travel_ai(delta, pc)
		State.EMERGE:
			_emerge_ai(pc)
		State.WINDUP:
			_windup_ai(delta)
		State.STRIKE:
			_strike_ai()
		State.RETREAT:
			_retreat_ai()
		State.HURT:
			_hurt_ai()


func _surface_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if not _player_near():
		return
	ai_state = State.DIG_DOWN
	_state_t = 0.0
	_play("dig")


func _idle_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if not _player_near():
		return
	ai_state = State.DIG_DOWN
	_state_t = 0.0
	_play("dig")


func _dig_down_ai() -> void:
	velocity = Vector2.ZERO
	if _state_t < DIG_TIME:
		return
	_hidden = true
	_modulate_hidden(true)
	ai_state = State.TRAVEL
	_state_t = 0.0


func _travel_ai(delta: float, pc: Node2D) -> void:
	var target_x: float = pc.global_position.x
	var dx: float = target_x - global_position.x
	var dir: float = signf(dx)
	if dir != 0.0:
		facing = int(dir)
	if absf(dx) <= 8.0:
		ai_state = State.EMERGE
		_state_t = 0.0
		return
	global_position.x += dir * TRAVEL_SPEED * delta


func _emerge_ai(pc: Node2D) -> void:
	_hidden = false
	_modulate_hidden(false)
	global_position = Vector2(global_position.x, global_position.y)
	velocity = Vector2(0.0, -250.0)
	_air_t = 0.0
	ai_state = State.WINDUP
	_state_t = 0.0
	_play("emerge")


func _windup_ai(delta: float) -> void:
	velocity.x = 0.0
	_face_player()
	_air_t += delta
	if _air_t > 0.5 and velocity.y < 0.0:
		velocity.y = 0.0
	if _state_t < WINDUP_TIME:
		return
	ai_state = State.STRIKE
	_state_t = 0.0
	_play("bite")


func _strike_ai() -> void:
	velocity = Vector2.ZERO
	if _state_t < STRIKE_TIME:
		return
	_try_hit()
	ai_state = State.RETREAT
	_state_t = 0.0
	_play("submerge")


func _retreat_ai() -> void:
	velocity = Vector2.ZERO
	if _state_t < RETREAT_TIME:
		return
	ai_state = State.DIG_DOWN
	_state_t = 0.0
	_play("dig")


func _hurt_ai() -> void:
	velocity = Vector2.ZERO
	if _state_t < HURT_TIME:
		return
	if not _player_far():
		ai_state = State.DIG_DOWN
		_play("dig")
	else:
		ai_state = State.IDLE
		_play("idle")
	_state_t = 0.0


## Hidden = the travelling mound, drawn at HIDDEN_ALPHA.
func _modulate_hidden(hidden: bool) -> void:
	self_modulate = Color(1.0, 1.0, 1.0, HIDDEN_ALPHA) if hidden else Color.WHITE


func hurt_rect() -> Rect2:
	if _hidden:
		return Rect2(global_position, Vector2.ZERO)
	return Rect2(global_position - Vector2(box_size.x * 0.5, box_size.y), box_size)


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


func _try_hit() -> bool:
	var pc: Node2D = _player()
	if pc == null:
		return false
	var pr: Rect2 = pc.call("hurt_rect")
	if not pr.intersects(hurt_rect()):
		return false
	Combat.hit(pc, DamageInfo.make(hit_damage, DamageInfo.Team.ENEMY,
		Vector2(float(facing) * 230.0, -160.0), self))
	return true


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if _hidden:
		return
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
