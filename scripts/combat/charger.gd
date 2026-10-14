class_name Charger
extends Enemy
## Dash archetype — Enemy AI Phase 2 (ENEMY_DESIGN §1.4).
##
## Stalks to dash range, telegraphs, then dashes in a line it cannot leave and
## skids out of it. The dash vector is locked at the end of TELEGRAPH and never
## steered; a wall turns the dash into a 1 s stun (SKID with a long timer).
##
## The same script covers the Topsoil ceiling-hangers (web_lurker, lost_delver):
## `hang = true` starts it upside down under a ceiling cell — gravity is zeroed,
## the sheet flips, and it drops when the player passes within 2 tiles
## horizontally. The spawner picks the mode per cell (find_hang_cell).
##
## Contact damage belongs to the dash alone: _touch_player() is gated to the
## DASH state, so walking into a stalking charger is free.
##
## Design notes out of Phase 2 scope: pack orbit_radius, steal_and_flee and
## fade specials — they need ai_params rows that don't exist yet.

## Stat rows by sheet id. Both Phase 2 chargers are 64 px cells (CELL).
const IDS: Dictionary = {
	"web_lurker": {"hp": 35, "damage": 14, "defense": 0, "box": Vector2(46.0, 40.0), "speed": 54.0},
	"lost_delver": {"hp": 30, "damage": 12, "defense": 0, "box": Vector2(44.0, 40.0), "speed": 60.0},
}

const CELL := 64.0
const AGGRO_RANGE := 800.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := AGGRO_RANGE * 1.6
## Stop stalking and commit when the player is this close (9.4 tiles).
const DASH_RANGE := 150.0
const SPOT_TIME := 0.4
const TELEGRAPH_TIME := 0.36
const DASH_TIME := 0.55
const DASH_SPEED := 430.0
const SKID_TIME := 0.3
## Hitting a wall mid-dash stuns for a full second (ENEMY_DESIGN §1.4).
const STUN_TIME := 1.0
const HURT_TIME := 0.2
## The ceiling hold drops when the player is within 2 tiles horizontally.
const HANG_DX := 32.0
const DIE_FALLBACK := 1.0

enum State { IDLE, SPOT, STALK, TELEGRAPH, DASH, SKID, HURT, HANG, DROP, DEAD }

## Sheet id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "web_lurker"
## Start hanging from a ceiling: the caller places the origin CELL pixels below
## the ceiling's bottom edge, so the flipped sheet's feet grip the rock.
@export var hang: bool = false

var ai_state: int = State.IDLE

var _sprite: AnimatedSprite2D = null
var _state_t: float = 0.0
var _die_t: float = 0.0
var _skid_time: float = SKID_TIME
var _dash_dir: float = 1.0


func _ready() -> void:
	_apply_stats()
	super._ready()
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.sprite_frames = EnemySpriteFrames.build(enemy_id)
	_sprite.offset = EnemySpriteFrames.offset_for(enemy_id)
	_sprite.scale = Vector2(0.75, 0.75)
	add_child(_sprite)
	if hang:
		ai_state = State.HANG
		gravity = 0.0
		_sprite.flip_v = true
		_play("hang")
	else:
		_play("idle")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["web_lurker"])
	max_hp = int(row["hp"])
	defense = int(row["defense"])
	box_size = row["box"]
	# The dash IS the contact attack; the DASH gate in _touch_player decides
	# when this number may bite.
	contact_damage = int(row["damage"])
	gravity = 900.0
	velocity = Vector2.ZERO


## While hanging the body fills the whole 4-tile block under the ceiling, so
## the hurt box grows to the sheet cell. The bottom edge stays on the origin —
## that is what the base's position rewrite (r.end.y) assumes every frame.
func hurt_rect() -> Rect2:
	var h: float = CELL if ai_state == State.HANG else box_size.y
	return Rect2(global_position - Vector2(box_size.x * 0.5, h), Vector2(box_size.x, h))


## Contact damage only bites mid-dash: a stalking charger that rubs against you
## costs nothing, which is what makes the telegraph a real warning.
func _touch_player() -> void:
	if ai_state == State.DASH:
		super._touch_player()


## Plays a row of the sheet, ignoring a repeat request so a state's animation
## is not restarted every frame it lasts.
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
	if _sprite != null:
		_sprite.flip_h = facing < 0
	match ai_state:
		State.IDLE:
			_idle_ai(delta)
		State.SPOT:
			_spot_ai()
		State.STALK:
			_stalk_ai(delta)
		State.TELEGRAPH:
			_telegraph_ai()
		State.DASH:
			_dash_ai(delta)
		State.SKID:
			_skid_ai(delta)
		State.HANG:
			_hang_ai()
		State.DROP:
			_drop_ai()
		State.HURT:
			_hurt_ai()
		State.DEAD:
			pass  # handled in _physics_process


func _idle_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if _player_near():
		ai_state = State.SPOT
		_state_t = 0.0
		_play("idle")
	if hang:
		var pc: Node2D = _player()
		if pc != null and absf(pc.global_position.x - global_position.x) <= HANG_DX:
			ai_state = State.DROP
			_state_t = 0.0
			_play("drop")


func _spot_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < SPOT_TIME:
		return
	ai_state = State.STALK
	_state_t = 0.0
	_play("run")


func _stalk_ai(delta: float) -> void:
	if _player_far():
		ai_state = State.IDLE
		velocity.x = 0.0
		_play("idle")
		return
	_face_player()
	var pc: Node2D = _player()
	if pc != null and global_position.distance_to(pc.global_position) <= DASH_RANGE:
		ai_state = State.TELEGRAPH
		_state_t = 0.0
		velocity.x = 0.0
		_play("telegraph")
		return
	velocity.x = float(facing) * 60.0
	_play("run")


func _telegraph_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < TELEGRAPH_TIME:
		return
	_dash_dir = float(facing)
	ai_state = State.DASH
	_state_t = 0.0
	_play("dash")


func _dash_ai(delta: float) -> void:
	velocity.x = _dash_dir * DASH_SPEED
	if _state_t >= DASH_TIME:
		ai_state = State.SKID
		_state_t = 0.0
		velocity.x *= 0.3
		_play("skid")


func _skid_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	if _state_t < _skid_time:
		return
	ai_state = State.STALK
	_state_t = 0.0
	_play("run")


func _hang_ai() -> void:
	velocity = Vector2.ZERO
	var pc: Node2D = _player()
	if pc != null and absf(pc.global_position.x - global_position.x) <= HANG_DX:
		ai_state = State.DROP
		_state_t = 0.0
		_play("drop")


func _drop_ai() -> void:
	gravity = 900.0
	if on_floor:
		ai_state = State.STALK
		_state_t = 0.0
		_play("run")


func _hurt_ai() -> void:
	velocity.x = 0.0
	if _state_t < HURT_TIME:
		return
	if _player_near():
		ai_state = State.STALK
		_play("run")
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