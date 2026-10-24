class_name Brawler
extends Enemy
## Melee ground archetype — drawn in code like Slime.

## Stat rows by sheet id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"fungal_grunt": {"hp": 40, "damage": 12, "defense": 0, "box": Vector2(26.0, 40.0), "speed": 62.0, "reach": 34.0},
	"burrow_rat": {"hp": 16, "damage": 5, "defense": 0, "box": Vector2(26.0, 18.0), "speed": 85.0, "reach": 28.0},
	"roadside_bandit": {"hp": 35, "damage": 11, "defense": 0, "box": Vector2(26.0, 40.0), "speed": 64.0, "reach": 34.0},
	"hollow_farmer": {"hp": 38, "damage": 12, "defense": 0, "box": Vector2(26.0, 40.0), "speed": 62.0, "reach": 34.0},
	"bone_thrower": {"hp": 32, "damage": 10, "defense": 0, "box": Vector2(26.0, 40.0), "speed": 64.0, "reach": 34.0},
}

const AGGRO_RANGE := 300.0
const LOSE_RANGE := 500.0
const SPOT_TIME := 0.4
const WINDUP_TIME := 0.36
const STRIKE_TIME := 0.18
const RECOVER_TIME := 0.24
const HURT_TIME := 0.25
const STRIKE_FROM := 0.05
const STRIKE_TO := 0.13
const DIE_FALLBACK := 0.6

enum State { IDLE, SPOT, CHASE, WINDUP, STRIKE, RECOVER, HURT, DEAD }

@export var enemy_id: String = "fungal_grunt"

var hit_damage: int = 12
var walk_speed: float = 62.0
var reach: float = 34.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _struck: bool = false

var body_color: Color = Color(0.45, 0.32, 0.24)
var clothes_color: Color = Color(0.28, 0.22, 0.18)
var skin_color: Color = Color(0.72, 0.58, 0.48)


func _ready() -> void:
	_apply_stats()
	blood_color = skin_color
	super._ready()
	ai_state = State.IDLE
	_state_t = 0.0


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["fungal_grunt"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	reach = float(row["reach"])
	contact_damage = 0
	gravity = 900.0


func _draw() -> void:
	var s: float = clampf(-velocity.y / 900.0, -0.25, 0.4)
	if on_floor:
		if ai_state == State.WINDUP:
			s = 0.12
		elif ai_state == State.RECOVER:
			s = -0.08
		elif ai_state == State.STRIKE:
			s = 0.05
		else:
			s = 0.0
	var w: float = roundf(box_size.x * (1.0 - s * 0.5))
	var h: float = roundf(box_size.y * (1.0 + s))
	var x: float = -roundf(w * 0.5)
	var outline: Color = Color(0.08, 0.06, 0.05)
	
	# Legs
	draw_rect(Rect2(x + 4.0, -6.0, 6.0, 6.0), outline)
	draw_rect(Rect2(x + w - 10.0, -6.0, 6.0, 6.0), outline)
	draw_rect(Rect2(x + 5.0, -5.0, 4.0, 5.0), clothes_color.darkened(0.2))
	draw_rect(Rect2(x + w - 9.0, -5.0, 4.0, 5.0), clothes_color.darkened(0.2))
	
	# Body
	draw_rect(Rect2(x + 2.0, -h, w - 4.0, h - 10.0), outline)
	draw_rect(Rect2(x + 3.0, -h + 1.0, w - 6.0, h - 12.0), clothes_color)
	draw_rect(Rect2(x + 4.0, -h + 2.0, w - 8.0, 4.0), clothes_color.lightened(0.15))
	
	# Arms
	if ai_state == State.WINDUP:
		var ax: float = float(facing) * 6.0
		draw_rect(Rect2(-2.0 + ax, -h + 6.0, 10.0, 4.0), outline)
		draw_rect(Rect2(-1.0 + ax, -h + 7.0, 8.0, 2.0), skin_color)
	elif ai_state == State.STRIKE:
		var ax2: float = float(facing) * 10.0
		draw_rect(Rect2(0.0 + ax2, -h + 4.0, 12.0, 4.0), outline)
		draw_rect(Rect2(1.0 + ax2, -h + 5.0, 10.0, 2.0), skin_color)
	else:
		draw_rect(Rect2(x + 2.0, -h + 8.0, 5.0, 4.0), outline)
		draw_rect(Rect2(x + w - 7.0, -h + 8.0, 5.0, 4.0), outline)
		draw_rect(Rect2(x + 3.0, -h + 9.0, 3.0, 2.0), skin_color)
		draw_rect(Rect2(x + w - 6.0, -h + 9.0, 3.0, 2.0), skin_color)
	
	# Head
	draw_rect(Rect2(x + 4.0, -h - 10.0, w - 8.0, 12.0), outline)
	draw_rect(Rect2(x + 5.0, -h - 9.0, w - 10.0, 10.0), skin_color)
	draw_rect(Rect2(x + 6.0, -h - 8.0, w - 12.0, 3.0), skin_color.lightened(0.2))
	
	# Eyes
	var ex: float = float(facing) * 3.0
	draw_rect(Rect2(-2.0 + ex, -h - 4.0, 2.0, 3.0), Color(0.05, 0.04, 0.1))
	draw_rect(Rect2(1.0 + ex, -h - 4.0, 2.0, 3.0), Color(0.05, 0.04, 0.1))
	
	if ai_state == State.SPOT:
		var top: float = -h - 16.0
		draw_rect(Rect2(-1.5, top, 3.0, 9.0), Color(1.0, 1.0, 1.0, 0.95))
		draw_rect(Rect2(-1.5, top + 12.0, 3.0, 3.0), Color(1.0, 1.0, 1.0, 0.95))


func _play(_name: String) -> void:
	pass


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if ai_state == State.DEAD:
		_die_t -= delta
		if _die_t <= 0.0:
			queue_free()
	queue_redraw()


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
		State.STRIKE:
			_strike_ai()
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


func _spot_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < SPOT_TIME:
		return
	ai_state = State.CHASE
	_state_t = 0.0


func _chase_ai(delta: float) -> void:
	if not _player_far():
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		return
	_face_player()
	if _in_reach():
		ai_state = State.WINDUP
		_state_t = 0.0
		_struck = false
		velocity.x = 0.0
		return
	velocity.x = float(facing) * walk_speed


func _windup_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < WINDUP_TIME:
		return
	ai_state = State.STRIKE
	_state_t = 0.0


func _strike_ai() -> void:
	velocity.x = 0.0
	if not _struck and _state_t >= STRIKE_FROM and _state_t <= STRIKE_TO:
		_struck = _try_hit()
	if _state_t < STRIKE_TIME:
		return
	ai_state = State.RECOVER
	_state_t = 0.0


func _recover_ai() -> void:
	velocity.x = 0.0
	if _state_t < RECOVER_TIME:
		return
	ai_state = State.CHASE
	_state_t = 0.0


func _hurt_ai() -> void:
	velocity.x = 0.0
	if _state_t < HURT_TIME:
		return
	if not _player_far():
		ai_state = State.CHASE
	else:
		ai_state = State.IDLE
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
		Vector2(float(facing) * 230.0, -160.0), self))
	return true


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if ai_state != State.DEAD:
		ai_state = State.HURT
		_state_t = 0.0
		velocity.x = 0.0


func _on_died(info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 18, 120.0)
	Combat.enemy_killed.emit(self, _roll_drops())
	ai_state = State.DEAD
	_die_t = DIE_FALLBACK
