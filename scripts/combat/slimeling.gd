class_name Slimeling
extends Enemy
## Slimeling — the real Topsoil Caves enemy (Enemy AI Phase 1).
##
## The base Enemy owns everything an enemy needs to exist in the world: HP,
## contact damage, tile collision, knockback, despawn and the death bookkeeping
## (Combat.register / unregister, enemy_killed, drops). Slime is the code-drawn
## placeholder used by the debug key and the combat probes; this subclass is the
## same entity with its own procedural art and the hop state machine, so the
## two never diverge on rules — only on art and on the hop state machine.
##
## The same script serves every slime-archetype id (slimeling, mother_slime,
## great_sporeling, crystal_larva_swarm): set `enemy_id` before add_child for
## the look. Stats and box are the slimeling's for all of them.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet.

const ENEMY_ID := "slimeling"

## Collision box. Inset slightly so a slimeling fits through the one-tile gaps
## a topsoil worm tunnel leaves.
const BOX := Vector2(28.0, 28.0)

## Aggro radius in pixels: a player this close starts the next hop early.
const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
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
## Fallback die time if an id has no death timing.
const DIE_FALLBACK := 1.0
## The hurt flinch shown when hit (plays during the LAND that follows).
const HURT_ART_TIME := 0.2

## Animation row -> [EnemyArt state, pose length] (lengths = state timers).
const ROW_ART := {
	"idle": ["idle", 1.0],
	"crouch": ["windup", CROUCH_TIME],
	"hop": ["air", 1.0],
	"land": ["recover", LAND_TIME],
	"hurt": ["hurt", HURT_ART_TIME],
}

enum State { IDLE, CROUCH, HOP, LAND, DEAD }

## True = never start a hop on its own; only a player inside AGGRO_RANGE wakes it.
## Scripting and probes use it to hold a slimeling still while they look at it.
@export var idle_hold: bool = false
## Which slime to draw (any slime-archetype id). Set before add_child.
@export var enemy_id: String = ENEMY_ID

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _idle_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK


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
	var own_drops: Array = drops
	super._ready()
	if not EnemyInfo.has_enemy(enemy_id):
		enemy_id = ENEMY_ID
	if enemy_id == ENEMY_ID:
		# the slimeling keeps its own gel drops, as before (the base would now
		# look "slimeling" up in data/drop_tables.json because enemy_id exists)
		drops = own_drops
	blood_color = EnemyArt.palette(enemy_id)[1]
	_play("idle")


func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	var art: Array = ROW_ART.get(_row, ROW_ART["idle"])
	_draw_art(enemy_id, art[0], _row_t, art[1])


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# The base stops ticking the moment health.dead is set, so the death timer is
	# counted here rather than in _ai: a dying slimeling hangs where it fell while
	# its death animation plays, then frees itself.
	if ai_state == State.DEAD:
		_die_t -= delta
		_art_dead_tick(delta)
		if _die_t <= 0.0:
			queue_free()


func _ai(delta: float) -> void:
	_state_t += delta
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
## length of its death animation so it is actually seen. Everything else about
## the death is unchanged: one burst, one enemy_killed, the same drops.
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
