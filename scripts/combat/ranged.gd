class_name Ranged
extends Enemy
## Ranged ground archetype — Enemy AI Phase 2 (ENEMY_DESIGN §1.3).
##
## Stands, paces to keep distance, aims, fires a projectile, reloads.
## The sheet is the tell: AIM is the wind‑up the player reads, RELEASE is the
## only frames whose hitbox exists (the projectile is spawned on RELEASE).
##
## One script serves every ranged walker: set `enemy_id` BEFORE add_child and
## _ready() pulls the sheet and the stat row out of IDS. Phase 2 ships the one
## Topsoil user (bone_thrower); ids missing from IDS fall back to the
## bone_thrower row so a new sheet never spawns a broken enemy.
##
## Design notes kept out of scope until ai_params rows exist (data/…): 
## volley, scatter, charge shot, FLEE and call-for-help.

## Stat rows by sheet id. "box" is the hurt box (feet origin, x wide, y tall).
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
## Fallback die time if the sheet ever fails to load.
const DIE_FALLBACK := 1.0

enum State { IDLE, SPOT, PACE, AIM, FIRE, RELOAD, HURT, DEAD }

## Sheet id + stat row. Set before add_child; _ready() reads it.
@export var enemy_id: String = "bone_thrower"

var hit_damage: int = 10
var walk_speed: float = 50.0
var reach: float = 0.0

var ai_state: int = State.IDLE

var _sprite: AnimatedSprite2D = null
var _state_t: float = 0.0
var _die_t: float = 0.0
var _next_fire_t: float = 0.0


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
	# is counted here: a dying ranged hangs where it fell while its die row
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
		_play("walk")
	elif dist < PACE_MIN:
		velocity.x = float(-dir) * walk_speed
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
		var dir: Vector2 = (pc.global_position - global_position).normalized()
		var p := Projectile.new()
		p.team = DamageInfo.Team.ENEMY
		p.velocity = dir * 450.0  # increased by 50% so projectiles reach the player
		p.damage = hit_damage
		p.color = Color(0.8, 0.6, 0.4)  # bone color
		p.element = ""
		p.weapon_id = ""
		p.sheet = null
		p.frames = 1
		p.glow = false
		p.radius = 4.0
		p.lifetime = 3.0  # extended so projectiles don't despawn mid-air
		Combat.root().add_child(p)
		p.global_position = global_position + Vector2(0.0, -box_size.y * 0.5)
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
## length of its die row so the death animation is actually seen.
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