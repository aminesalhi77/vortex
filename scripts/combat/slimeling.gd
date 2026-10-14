class_name Slimeling
extends Enemy
## Sprite-backed slimeling — the real Topsoil Caves enemy (Enemy AI Phase 1).
##
## The base Enemy owns everything an enemy needs to exist in the world: HP,
## contact damage, tile collision, knockback, despawn and the death bookkeeping
## (Combat.register / unregister, enemy_killed, drops). Slime is the code-drawn
## placeholder used by the debug key and the combat probes; this subclass is the
## same entity driven by the installed sprite sheet, so the two never diverge on
## rules — only on art and on the hop state machine.
##
## Sheet: data/enemy_sheets.json "slimeling", cell 32x32, pivot at the feet.
## Rows: idle (loop), crouch, hop, land, hurt, die, spawn.

const ENEMY_ID := "slimeling"

## Collision box, tied to the 32x32 cell. Inset slightly so a slimeling fits
## through the one-tile gaps a topsoil worm tunnel leaves.
const BOX := Vector2(28.0, 28.0)

## Aggro radius in pixels: a player this close starts the next hop early.
const AGGRO_RANGE := 700.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := AGGRO_RANGE * 1.6
## How long the crouch wind-up plays before the hop launches (seconds).
const CROUCH_TIME := 0.25
## How long the landing squash plays before the next idle (seconds).
const LAND_TIME := 0.2
## Seconds between hops while waiting on the floor.
const IDLE_TIME_MIN := 0.6
const IDLE_TIME_MAX := 1.2
## Hop feel, matched to Slime so the two read the same in play.
const HOP_SPEED_MIN := 70.0
const HOP_SPEED_MAX := 115.0
const JUMP_MIN := 230.0
const JUMP_MAX := 320.0
## Fallback die time if the sheet ever fails to load.
const DIE_FALLBACK := 1.0

enum State { IDLE, CROUCH, HOP, LAND, DEAD }

## True = never start a hop on its own; only a player inside AGGRO_RANGE wakes it.
## Scripting and probes use it to hold a slimeling still while they look at it.
@export var idle_hold: bool = false

var ai_state: int = State.IDLE

var _sprite: AnimatedSprite2D = null
var _state_t: float = 0.0
var _idle_t: float = 0.0
var _die_t: float = 0.0


func _init() -> void:
	max_hp = 30
	contact_damage = 10
	defense = 0
	box_size = BOX
	# The base Enemy's gravity is 900, which is what Slime's hop arc is tuned to;
	# keeping it makes a slimeling's hop and a debug slime's hop identical.
	gravity = 900.0
	drops = [{"id": "gel", "min": 1, "max": 3, "chance": 1.0}]
	_idle_t = IDLE_TIME_MIN


func _ready() -> void:
	super._ready()
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.sprite_frames = EnemySpriteFrames.build(ENEMY_ID)
	_sprite.offset = EnemySpriteFrames.offset_for(ENEMY_ID)
	_sprite.scale = Vector2(0.75, 0.75)
	add_child(_sprite)
	_play("idle")


## The base Slime draws its art in code; a sprite sheet replaces that entirely.
func _draw() -> void:
	pass


## Plays a row of the sheet, ignoring a repeat request so a hop is not restarted
## every frame it is airborne.
func _play(name: String) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(name):
		return
	if _sprite.animation != name:
		_sprite.play(name)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# The base stops ticking the moment health.dead is set, so the death timer is
	# counted here rather than in _ai: a dying slimeling hangs where it fell while
	# its death row plays, then frees itself.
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
		State.CROUCH:
			_crouch_ai()
		State.HOP:
			_hop_ai()
		State.LAND:
			_land_ai()


## Standing still, waiting for the hop timer or for a player to come close.
## idle_hold makes a slimeling hold its ground forever: it only ever crouches
## when a player is inside AGGRO_RANGE, which is what the probe and the
## scripting hooks use to keep one still while they look at it.
func _idle_ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	_idle_t -= delta
	if not _player_close() and (_idle_t > 0.0 or idle_hold):
		return
	ai_state = State.CROUCH
	_state_t = 0.0
	velocity.x = 0.0
	_play("crouch")


## Wind-up: turn to face the player, commit the hop direction and speed.
func _crouch_ai() -> void:
	var dir: float = 1.0
	if _player_close():
		var pc: Node2D = Combat.player_combat
		if pc != null:
			dir = signf(pc.global_position.x - global_position.x)
			if dir == 0.0:
				dir = float(facing)
	if dir == 0.0:
		dir = 1.0
	facing = int(dir)
	if _state_t < CROUCH_TIME:
		return
	velocity = Vector2(dir * Combat.rng.randf_range(HOP_SPEED_MIN, HOP_SPEED_MAX),
		-Combat.rng.randf_range(JUMP_MIN, JUMP_MAX))
	ai_state = State.HOP
	_state_t = 0.0
	_play("hop")


## Airborne. The base applies gravity and Combat.move_box, so the only thing to
## watch for is landing: velocity.y is zeroed by the resolver on the frame the
## feet touch down, so the next tick sees on_floor with a non-negative fall speed.
func _hop_ai() -> void:
	if on_floor and velocity.y >= 0.0:
		ai_state = State.LAND
		_state_t = 0.0
		velocity.x = 0.0
		_play("land")


## Squash on impact, then back to waiting.
func _land_ai() -> void:
	if _state_t < LAND_TIME:
		return
	ai_state = State.IDLE
	_state_t = 0.0
	velocity.x = 0.0
	_idle_t = Combat.rng.randf_range(IDLE_TIME_MIN, IDLE_TIME_MAX)
	_play("idle")


func _player_close() -> bool:
	var pc: Node2D = Combat.player_combat
	if pc == null or bool(pc.get("dead")):
		return false
	return pc.global_position.distance_to(global_position) <= AGGRO_RANGE


func _player_far() -> bool:
	var pc: Node2D = Combat.player_combat
	if pc == null or bool(pc.get("dead")):
		return true
	return pc.global_position.distance_to(global_position) > LOSE_RANGE


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if ai_state != State.DEAD:
		ai_state = State.LAND
		_state_t = 0.0
		velocity.x = 0.0
	_play("hurt")


## The base frees the node the instant HP hits zero; a slimeling holds on for the
## length of its die row so the death animation is actually seen. Everything else
## about the death is unchanged: one burst, one enemy_killed, the same drops.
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
