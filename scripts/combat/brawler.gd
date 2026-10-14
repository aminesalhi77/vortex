class_name Brawler
extends Enemy
## Melee ground archetype — Enemy AI Phase 2 (ENEMY_DESIGN §1.2).
##
## Walks in, winds up, swings, recovers. The sheet is the tell: WINDUP is the
## wind-up the player reads, STRIKE is the only frames whose hitbox exists,
## RECOVER is the punish window. Every hit goes through Combat.hit().
##
## One script serves every melee walker: set `enemy_id` BEFORE add_child and
## _ready() pulls the sheet and the stat row out of IDS. Phase 2 ships the two
## Topsoil users (fungal_grunt, burrow_rat); ids missing from IDS fall back to
## the fungal_grunt row so a new sheet never spawns a broken enemy.
##
## Design notes kept out of scope until ai_params rows exist (data/…): shield
## block_front, combo 1-3, mirror_player, FLEE and call-for-help.

## Stat rows by sheet id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"fungal_grunt": {"hp": 40, "damage": 12, "defense": 0, "box": Vector2(26.0, 40.0), "speed": 62.0, "reach": 34.0},
	"burrow_rat": {"hp": 16, "damage": 5, "defense": 0, "box": Vector2(26.0, 18.0), "speed": 85.0, "reach": 28.0},
}

const AGGRO_RANGE := 800.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := AGGRO_RANGE * 1.6
## Shared 0.4 s "!" pause before the first attack (ENEMY_DESIGN §1).
const SPOT_TIME := 0.4
const WINDUP_TIME := 0.36
const STRIKE_TIME := 0.18
const RECOVER_TIME := 0.24
const HURT_TIME := 0.25
## The hitbox only exists inside this slice of the strike row (frame 2).
const STRIKE_FROM := 0.05
const STRIKE_TO := 0.13
## Fallback die time if the sheet ever fails to load.
const DIE_FALLBACK := 1.0

enum State { IDLE, SPOT, CHASE, WINDUP, STRIKE, RECOVER, HURT, DEAD }

## Sheet id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "fungal_grunt"

var hit_damage: int = 12
var walk_speed: float = 62.0
var reach: float = 34.0

var ai_state: int = State.IDLE

var _sprite: AnimatedSprite2D = null
var _state_t: float = 0.0
var _die_t: float = 0.0
var _struck: bool = false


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
	var row: Dictionary = IDS.get(enemy_id, IDS["fungal_grunt"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	reach = float(row["reach"])
	# The swing is the attack: touching a brawler's body is free, unlike the
	# Slimeling's contact damage. Keep contact_damage at 0 so a hit can only
	# ever come from the STRIKE frames — that is what the probe asserts.
	contact_damage = 0
	gravity = 900.0
	# Drop tables arrive with data/drop_tables.json; none yet for these ids.


## The sprite sheet draws the body; _draw only adds the shared SPOT "!" pip,
## the player's warning that the first swing is coming.
func _draw() -> void:
	if ai_state != State.SPOT:
		return
	var top: float = -box_size.y - 18.0
	draw_rect(Rect2(-1.5, top, 3.0, 9.0), Color(1.0, 1.0, 1.0, 0.95))
	draw_rect(Rect2(-1.5, top + 12.0, 3.0, 3.0), Color(1.0, 1.0, 1.0, 0.95))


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
	# The base stops ticking the moment health.dead is set, so the death timer
	# is counted here: a dying brawler hangs where it fell while its die row
	# plays, then frees itself.
	if ai_state == State.DEAD:
		_die_t -= delta
		if _die_t <= 0.0:
			queue_free()


func _ai(delta: float) -> void:
	_state_t += delta
	_sprite.flip_h = facing < 0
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


## Standing still until a player comes within aggro range.
func _idle_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	if not _player_near():
		return
	ai_state = State.SPOT
	_state_t = 0.0
	_play("idle")


## The "!": a fixed pause, facing the player, before the commit.
func _spot_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < SPOT_TIME:
		return
	ai_state = State.CHASE
	_state_t = 0.0
	_play("walk")


func _chase_ai(delta: float) -> void:
	if not _player_far():
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("idle")
		return
	_face_player()
	if _in_reach():
		ai_state = State.WINDUP
		_state_t = 0.0
		_struck = false
		velocity.x = 0.0
		_play("windup")
		return
	velocity.x = float(facing) * walk_speed
	_play("walk")


## Wind-up: plant and telegraph. The player can still back out of range.
func _windup_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < WINDUP_TIME:
		return
	ai_state = State.STRIKE
	_state_t = 0.0
	_play("strike")


## The swing: the hitbox only exists between STRIKE_FROM and STRIKE_TO, and
## each swing connects at most once.
func _strike_ai() -> void:
	velocity.x = 0.0
	if not _struck and _state_t >= STRIKE_FROM and _state_t <= STRIKE_TO:
		_struck = _try_hit()
	if _state_t < STRIKE_TIME:
		return
	ai_state = State.RECOVER
	_state_t = 0.0
	_play("recover")


## Recovery: the punish window. No attack, no tracking, just the sheet.
func _recover_ai() -> void:
	velocity.x = 0.0
	if _state_t < RECOVER_TIME:
		return
	ai_state = State.CHASE
	_state_t = 0.0
	_play("walk")


## HURT freezes the brain for HURT_TIME, then the loop re-enters by proximity.
func _hurt_ai() -> void:
	velocity.x = 0.0
	if _state_t < HURT_TIME:
		return
	if not _player_far():
		ai_state = State.CHASE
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


## True when the player's hurt box sits inside the swing arc in front of us.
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
		_play("hurt")


## The base frees the node the instant HP hits zero; a brawler holds on for the
## length of its die row so the death animation is actually seen. Same pattern
## as Slimeling — the staging allowlist keeps these scripts independent.
func _on_died(info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 18, 120.0)
	Combat.enemy_killed.emit(self, _roll_drops())
	ai_state = State.DEAD
	_die_t = _die_duration()
	_play("die")


## Seconds the die row takes, straight from the sheet (speed 1: a frame's
## duration IS its time in seconds). Falls back if the sheet is missing.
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


