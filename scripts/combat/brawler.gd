class_name Brawler
extends Enemy
## Melee ground archetype — Enemy AI Phase 2 (ENEMY_DESIGN §1.2).
##
## Walks in, winds up, swings, recovers. The pose is the tell: WINDUP is the
## wind-up the player reads, STRIKE is the only window whose hitbox exists,
## RECOVER is the punish window. Every hit goes through Combat.hit().
##
## One script serves every melee walker: set `enemy_id` BEFORE add_child and
## _ready() pulls the stat row out of IDS. Ids missing from IDS fall back to
## the fungal_grunt row so a new id never spawns a broken enemy.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet.
##
## Design notes kept out of scope until ai_params rows exist (data/…): shield
## block_front, combo 1-3, mirror_player, FLEE and call-for-help.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"fungal_grunt": {"hp": 40, "damage": 12, "defense": 0, "box": Vector2(26.0, 40.0), "speed": 62.0, "reach": 34.0},
	"burrow_rat": {"hp": 16, "damage": 5, "defense": 0, "box": Vector2(26.0, 18.0), "speed": 85.0, "reach": 28.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
## Shared 0.4 s "!" pause before the first attack (ENEMY_DESIGN §1).
const SPOT_TIME := 0.4
const WINDUP_TIME := 0.36
const STRIKE_TIME := 0.18
const RECOVER_TIME := 0.24
const HURT_TIME := 0.25
## The hitbox only exists inside this slice of the strike (frame 2 of the old row).
const STRIKE_FROM := 0.05
const STRIKE_TO := 0.13
## Fallback die time if an id has no death timing.
const DIE_FALLBACK := 1.0
## Tiles a chasing brawler hops up (Terraria-style). 0 = plain walk.
const CLIMB_TILES := 3

## Animation row -> [EnemyArt state, pose length]. The lengths are the state
## timers above, so the drawn swing lines up exactly with the hit window.
const ROW_ART := {
	"idle": ["idle", 1.0],
	"walk": ["move", 1.0],
	"windup": ["windup", WINDUP_TIME],
	"strike": ["attack", STRIKE_TIME],
	"recover": ["recover", RECOVER_TIME],
	"hurt": ["hurt", HURT_TIME],
}

enum State { IDLE, SPOT, CHASE, WINDUP, STRIKE, RECOVER, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "fungal_grunt"

var hit_damage: int = 12
var walk_speed: float = 62.0
var reach: float = 34.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _struck: bool = false


func _ready() -> void:
	_apply_stats()
	super._ready()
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
	# ever come from the STRIKE window — that is what the probe asserts.
	contact_damage = 0
	gravity = 900.0
	climb_tiles = CLIMB_TILES
	blood_color = EnemyArt.palette(enemy_id)[1]
	# Drop tables arrive with data/drop_tables.json; none yet for these ids.


## The body, then the shared SPOT "!" pip — the player's warning that the
## first swing is coming.
func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	var art: Array = ROW_ART.get(_row, ROW_ART["idle"])
	_draw_art(enemy_id, art[0], _row_t, art[1])
	if ai_state != State.SPOT:
		return
	var top: float = -box_size.y - 18.0
	draw_rect(Rect2(-1.5, top, 3.0, 9.0), Color(1.0, 1.0, 1.0, 0.95))
	draw_rect(Rect2(-1.5, top + 12.0, 3.0, 3.0), Color(1.0, 1.0, 1.0, 0.95))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	# The base stops ticking the moment health.dead is set, so the death timer
	# is counted here: a dying brawler hangs where it fell while its die
	# animation plays, then frees itself.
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
	# Give up only once the player is past LOSE_RANGE (the sheet-era script had
	# this test inverted, which dropped every brawler out of CHASE at once).
	if _player_far():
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
	_chase_hop(float(facing))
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


## Recovery: the punish window. No attack, no tracking, just the follow-through.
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
## length of its death animation so it is actually seen. Same pattern as
## Slimeling — the staging allowlist keeps these scripts independent.
func _on_died(info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 18, 120.0)
	Combat.enemy_killed.emit(self, _roll_drops())
	ai_state = State.DEAD
	_die_t = _die_duration()
	_die_total = _die_t
	_play("die")


## Seconds the death takes — the same length the sheet's die row had
## (EnemyInfo carries it per id). Falls back for an unknown id.
func _die_duration() -> float:
	var t: float = EnemyInfo.die_time(enemy_id)
	return t if t > 0.0 else DIE_FALLBACK
