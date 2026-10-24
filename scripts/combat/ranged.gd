class_name Ranged
extends Enemy
## Ranged ground archetype — Enemy AI Phase 2 (ENEMY_DESIGN §1.3).
##
## Stands, paces to keep distance, aims, fires a projectile, reloads.
## The pose is the tell: AIM is the wind-up the player reads (bow drawn, magic
## charging), RELEASE spawns the projectile.
##
## One script serves every ranged walker: set `enemy_id` BEFORE add_child and
## _ready() pulls the stat row out of IDS. Ids missing from IDS fall back to the
## bone_thrower row so a new id never spawns a broken enemy.
## Art: procedural (EnemyArt), drawn in _draw() — no sprite sheet. The shot is
## an EnemyProjectile designed per enemy (arrow, bolt, bone, orb, fireball...)
## with its own trail and impact.
##
## Design notes kept out of scope until ai_params rows exist (data/…):
## volley, scatter, charge shot, FLEE and call-for-help.

## Stat rows by enemy id. "box" is the hurt box (feet origin, x wide, y tall).
const IDS: Dictionary = {
	"bone_thrower": {"hp": 30, "damage": 10, "defense": 0, "box": Vector2(26.0, 30.0), "speed": 50.0, "reach": 0.0},
}

const AGGRO_RANGE := 300.0
## Give-up range (1.6x notice): once aggroed, enemy chases until player is this far.
const LOSE_RANGE := 500.0
## Shared 0.4 s "!" pause before the first attack (ENEMY_DESIGN §1).
const SPOT_TIME := 0.4
const PACE_MIN := 100.0
const PACE_MAX := 260.0
const FIRE_COOLDOWN := 1.8
const AIM_TIME := 0.35
const FIRE_TIME := 0.2
const RELOAD_TIME := 0.4
const HURT_TIME := 0.25
## Fallback die time if an id has no death timing.
const DIE_FALLBACK := 1.0
## Shot flight, unchanged from the sheet era: straight, 450 px/s, radius 4, 3 s.
const SHOT_SPEED := 450.0
const SHOT_RADIUS := 4.0
const SHOT_LIFETIME := 3.0
## true = use each projectile's designed flight instead (arrows faster, rocks
## and boulders lobbed on an arc). false keeps the exact old shot.
const DESIGNED_FLIGHT := false
## Tiles a pacing ranged enemy hops up (Terraria-style). 0 = plain walk.
const CLIMB_TILES := 2

## Animation row -> [EnemyArt state, pose length] (lengths = state timers).
## "release" covers the shot and the reload that follows it.
const ROW_ART := {
	"idle": ["idle", 1.0],
	"walk": ["move", 1.0],
	"aim": ["windup", AIM_TIME],
	"release": ["attack", FIRE_TIME],
	"hurt": ["hurt", HURT_TIME],
}

enum State { IDLE, SPOT, PACE, AIM, FIRE, RELOAD, HURT, DEAD }

## Enemy id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "bone_thrower"

var hit_damage: int = 10
var walk_speed: float = 50.0
var reach: float = 0.0

var ai_state: int = State.IDLE

var _state_t: float = 0.0
var _die_t: float = 0.0
var _die_total: float = DIE_FALLBACK
var _next_fire_t: float = 0.0


func _ready() -> void:
	_apply_stats()
	super._ready()
	_play("idle")


func _apply_stats() -> void:
	var row: Dictionary = IDS.get(enemy_id, IDS["bone_thrower"])
	max_hp = int(row["hp"])
	hit_damage = int(row["damage"])
	defense = int(row["defense"])
	box_size = row["box"]
	walk_speed = float(row["speed"])
	reach = float(row["reach"])
	# Ranged enemies use projectile damage, not contact.
	contact_damage = 0
	gravity = 900.0
	climb_tiles = CLIMB_TILES
	blood_color = EnemyArt.palette(enemy_id)[1]


## The body, then the shared SPOT "!" pip — the player's warning that the
## first shot is coming.
func _draw() -> void:
	if ai_state == State.DEAD:
		_draw_art(enemy_id, "die", _die_total - _die_t, _die_total)
		return
	if _row == "release" and _row_t >= FIRE_TIME:
		# after the shot: the reload / follow-through pose
		_draw_art(enemy_id, "recover", _row_t - FIRE_TIME, RELOAD_TIME - FIRE_TIME)
	else:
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
	# is counted here: a dying ranged hangs where it fell while its death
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
		State.PACE:
			_pace_ai(delta)
		State.AIM:
			_aim_ai()
		State.FIRE:
			_fire_ai()
		State.RELOAD:
			_reload_ai()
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
	ai_state = State.PACE
	_state_t = 0.0
	_play("walk")


func _pace_ai(delta: float) -> void:
	# Maintain distance band [PACE_MIN, PACE_MAX] from player.
	var pc: Node2D = _player()
	if pc == null:
		ai_state = State.IDLE
		_state_t = 0.0
		velocity.x = 0.0
		_play("idle")
		return
	var dir: float = signf(pc.global_position.x - global_position.x)
	var dist: float = absf(pc.global_position.x - global_position.x)
	# Walk toward player if too far, away if too close, else stand.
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
	# Check fire cooldown.
	_state_t += delta
	if _state_t >= FIRE_COOLDOWN:
		_state_t = 0.0
		ai_state = State.AIM
		_play("aim")


func _aim_ai() -> void:
	velocity.x = 0.0
	_face_player()
	if _state_t < AIM_TIME:
		return
	ai_state = State.FIRE
	_state_t = 0.0
	_play("release")


func _fire_ai() -> void:
	velocity.x = 0.0
	_face_player()
	var pc: Node2D = _player()
	if pc != null:
		var from: Vector2 = global_position + Vector2(0.0, -box_size.y * 0.5)
		var dir: Vector2 = (pc.global_position - global_position).normalized()
		var p: EnemyProjectile = EnemyProjectile.make(enemy_id, from, pc.global_position, hit_damage)
		if not DESIGNED_FLIGHT:
			p.velocity = dir * SHOT_SPEED
			p.gravity = 0.0
			p.radius = SHOT_RADIUS
		p.lifetime = SHOT_LIFETIME
		p.element = ""
		p.weapon_id = ""
		Combat.root().add_child(p)
		p.global_position = from
	# After firing, go to reload.
	ai_state = State.RELOAD
	_state_t = 0.0
	_play("release")


func _reload_ai() -> void:
	velocity.x = 0.0
	if _state_t < RELOAD_TIME:
		return
	ai_state = State.PACE
	_state_t = 0.0
	_play("idle")


## HURT freezes the brain for HURT_TIME, then the loop re-enters by proximity.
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


## The base frees the node the instant HP hits zero; a ranged holds on for the
## length of its death animation so it is actually seen.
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
