class_name Enemy
extends Node2D
## Base for every enemy. Origin = bottom-center of the hurt box (same as the player).
## Subclasses set `velocity` in _ai(delta) and draw themselves in _draw().
##
## Art: every archetype is drawn in code by EnemyArt (scripts/combat/art/) —
## no sprite sheets. Archetypes keep calling _play(row) with the same row names
## the sheets used ("walk", "windup", "strike"...); the base remembers the row
## and how long it has been showing, and _draw_art() turns that into a pose.
##
## Pursuit: walking archetypes call _chase_hop(dir) while they chase, which hops
## a blocking step (up to climb_tiles high) or at a target standing on a ledge
## right above — Terraria-style. climb_tiles = 0 turns it off.

@export var max_hp: int = 30
@export var defense: int = 0
@export var contact_damage: int = 10
@export var knockback_resist: float = 0.0
@export var box_size: Vector2 = Vector2(14.0, 10.0)
@export var gravity: float = 900.0
@export var max_fall: float = 600.0
@export var despawn_distance: float = 1800.0
@export var blood_color: Color = Color(0.4, 0.8, 1.0)

## [{"id": "gel", "min": 1, "max": 3, "chance": 1.0}]
var drops: Array = []

static var _DROP_TABLES: Dictionary = {}

static func _load_drop_tables() -> void:
	if not _DROP_TABLES.is_empty():
		return
	if not FileAccess.file_exists("res://data/drop_tables.json"):
		return
	var f: FileAccess = FileAccess.open("res://data/drop_tables.json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_DROP_TABLES = parsed

func _enemy_id_for_drops() -> String:
	if "enemy_id" in self:
		return String(get("enemy_id"))
	return ""

var health: Health
var velocity: Vector2 = Vector2.ZERO
var on_floor: bool = false
var facing: int = 1
var _flash: float = 0.0

# ---------------------------------------------------------------- art + pursuit
## Enemies further than this outside the view (screen px) skip their _draw.
const ART_CULL_MARGIN := 256.0

## Tiles a chasing enemy will hop up instead of grinding against (0 = never).
var climb_tiles: int = 0
## Stride speed in rad/s at a 60 px/s walk; the legs follow the real speed.
var stride_rate: float = 8.5
## True on the frame Combat.move_box stopped us against a wall.
var hit_wall: bool = false

var _row: String = ""          # animation row on show (the sheets' row names)
var _prev_row: String = ""
var _row_t: float = 0.0        # seconds since _row started
var _art_t: float = 0.0        # free-running clock: breathing, flames, glints
var _stride: float = 0.0       # walk-cycle phase
var _art_seed: float = 0.0     # per-enemy offset so a crowd never moves in sync
var _hop_cd: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	z_index = 5
	health = Health.new()
	health.name = "Health"
	health.max_hp = max_hp
	health.defense = defense
	health.team = DamageInfo.Team.ENEMY
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	Combat.register(self)
	_load_drop_tables()
	var id: String = _enemy_id_for_drops()
	if _DROP_TABLES.has(id):
		drops = _DROP_TABLES[id]
	# per-instance animation offset; taken from the instance id so it never
	# consumes Combat.rng (spawns, hops and drops stay on the same sequence)
	_art_seed = float(get_instance_id() % 997) * 0.0103


func _exit_tree() -> void:
	Combat.unregister(self)


func hurt_rect() -> Rect2:
	return Rect2(global_position - Vector2(box_size.x * 0.5, box_size.y), box_size)


func apply_knockback(kb: Vector2) -> void:
	velocity = kb * (1.0 - knockback_resist)


func _ai(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if health.dead:
		return
	var pc: Node2D = Combat.player_combat
	if pc != null and pc.global_position.distance_to(global_position) > despawn_distance:
		queue_free()
		return
	_ai(delta)
	var want_vx: float = velocity.x
	velocity.y = minf(velocity.y + gravity * delta, max_fall)
	var res: Dictionary = Combat.move_box(hurt_rect(), velocity, delta)
	var r: Rect2 = res["rect"]
	global_position = Vector2(r.position.x + box_size.x * 0.5, r.end.y)
	velocity = res["vel"]
	on_floor = res["on_floor"]
	hit_wall = res["hit_wall"]
	_touch_player()
	if _flash > 0.0:
		_flash -= delta
	modulate = Color(1.8, 1.8, 1.8) if _flash > 0.0 else Color.WHITE
	_tick_art(delta, want_vx)
	_redraw()


func _touch_player() -> void:
	var pc: Node2D = Combat.player_combat
	if pc == null or contact_damage <= 0 or bool(pc.get("dead")):
		return
	var pr: Rect2 = pc.call("hurt_rect")
	if not pr.intersects(hurt_rect()):
		return
	var dir: float = signf(pc.global_position.x - global_position.x)
	if dir == 0.0:
		dir = float(facing)
	Combat.hit(pc, DamageInfo.make(contact_damage, DamageInfo.Team.ENEMY, Vector2(dir * 230.0, -200.0), self))


func _on_damaged(_info: DamageInfo, _dealt: int) -> void:
	_flash = 0.12
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 5, 80.0)
	# Hurt sound based on enemy type
	if AudioManager != null:
		var hurt_sfx: String = _get_hurt_sfx()
		if hurt_sfx != "":
			AudioManager.play_sfx(hurt_sfx, global_position)


func _on_died(_info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 18, 120.0)
	# Death sound based on enemy type
	if AudioManager != null:
		var death_sfx: String = _get_death_sfx()
		if death_sfx != "":
			AudioManager.play_sfx(death_sfx, global_position)
	Combat.enemy_killed.emit(self, _roll_drops())
	# Award renown for the kill
	var renown: Node = get_node_or_null("/root/Renown")
	if renown != null and renown.has_method("on_enemy_killed"):
		var depth: int = 0
		var world: Object = Combat.world
		if world != null and world.has_method("get_surface_z"):
			var tx: int = int(global_position.x / 16.0)
			depth = world.call("get_surface_z", tx, 0) - int(global_position.y / 16.0)
		renown.call("on_enemy_killed", max_hp, depth)
	queue_free()


func _roll_drops() -> Array:
	var out: Array = []
	for d in drops:
		if Combat.rng.randf() <= float(d.get("chance", 1.0)):
			out.append({"id": String(d["id"]), "count": Combat.rng.randi_range(int(d.get("min", 1)), int(d.get("max", 1)))})
	return out


func _get_hurt_sfx() -> String:
	var et: String = str(get("enemy_type"))
	if et == "None":
		et = ""
	match et:
		"slime": return "slime_hurt"
		"brute": return "brute_hurt"
		"caster": return "caster_hurt"
		"beast": return "beast_hurt"
		_: return "enemy_poof"


func _get_death_sfx() -> String:
	var et: String = str(get("enemy_type"))
	if et == "None":
		et = ""
	match et:
		"slime": return "slime_death"
		"brute": return "brute_death"
		"caster": return "caster_death"
		"beast": return "beast_death"
		_: return "enemy_poof"


# ---------------------------------------------------------------- art

## Show an animation row. Same contract the AnimatedSprite2D had: asking for the
## row already on show does not restart it.
func _play(row: String) -> void:
	if row == _row:
		return
	_prev_row = _row
	_row = row
	_row_t = 0.0


## Advance the art clocks. `want_vx` is the speed the AI asked for this frame
## (before collision), so legs keep pumping against a wall like Terraria's.
func _tick_art(delta: float, want_vx: float) -> void:
	_row_t += delta
	_art_t += delta
	if _hop_cd > 0.0:
		_hop_cd -= delta
	var sp: float = absf(want_vx)
	if sp > 1.0:
		_stride += delta * stride_rate * clampf(sp / 60.0, 0.6, 1.8)


## The base stops ticking once health.dead is set; archetypes call this while
## their die row plays so the death animation keeps moving (and the hit flash
## of the killing blow fades instead of sticking).
func _art_dead_tick(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
	modulate = Color(1.8, 1.8, 1.8) if _flash > 0.0 else Color.WHITE
	_tick_art(delta, 0.0)
	_redraw()


## Redraw only while on (or near) the screen — off-screen enemies cost no art.
func _redraw() -> void:
	if get_viewport_rect().grow(ART_CULL_MARGIN).has_point(get_global_transform_with_canvas().origin):
		queue_redraw()


## Draw enemy `id` in EnemyArt `state` (idle | move | windup | attack | recover |
## hurt | die | air | dormant | wake | hidden | emerge), `t` seconds into a pose
## lasting `dur`. `upside_down` hangs it from a ceiling `hang_h` px above.
func _draw_art(id: String, state: String, t: float, dur: float, origin: Vector2 = Vector2.ZERO, upside_down: bool = false, hang_h: float = 64.0) -> void:
	var mv: float = 1.0 if state == "move" else 0.0
	var a: Dictionary = EnemyArt.anim(state, t, dur, _art_t, _stride, mv, _art_seed, velocity.y, not on_floor)
	EnemyArt.draw(self, id, a, facing, EnemyArt.WORLD_SCALE, origin, upside_down, hang_h)


# ---------------------------------------------------------------- pursuit

## Terraria-style chase step: call right after setting the walk velocity.
## Hops a wall ahead that is at most climb_tiles high (if there is room to land
## on it), or hops at the player when they stand on a ledge right above.
func _chase_hop(dir: float) -> void:
	if climb_tiles <= 0 or dir == 0.0 or not on_floor or _hop_cd > 0.0 or gravity <= 0.0:
		return
	var tiles: int = _step_ahead(dir)
	var fwd: float = dir
	if tiles == 0:
		var pc: Node2D = Combat.player_combat
		if pc == null or bool(pc.get("dead")):
			return
		var dy: float = global_position.y - pc.global_position.y
		if dy < Combat.TILE * 1.5 or absf(pc.global_position.x - global_position.x) > Combat.TILE * 3.0:
			return
		tiles = mini(climb_tiles, ceili(dy / Combat.TILE))
		fwd = 0.0
	elif tiles > climb_tiles:
		return
	if not _room_above(tiles, fwd):
		return
	velocity.y = -sqrt(2.0 * gravity * (float(tiles) * Combat.TILE + 4.0))
	_hop_cd = 0.45


## Height in tiles of the solid column right in front of the feet
## (0 = open floor ahead, > climb_tiles = too tall to hop).
func _step_ahead(dir: float) -> int:
	var tx: int = floori((global_position.x + dir * (box_size.x * 0.5 + 2.0)) / Combat.TILE)
	var ty: int = floori((global_position.y - 1.0) / Combat.TILE)
	var n: int = 0
	while n <= climb_tiles and Combat.is_solid_tile(tx, ty - n):
		n += 1
	return n


## Free space to rise `tiles` tiles, and (if fwd != 0) to stand on the step.
func _room_above(tiles: int, fwd: float) -> bool:
	var r := Rect2(global_position - Vector2(box_size.x * 0.5, box_size.y), box_size)
	r.position.y -= float(tiles) * Combat.TILE + 2.0
	if Combat.box_hits(r):
		return false
	if fwd != 0.0:
		r.position.x += fwd * (box_size.x * 0.5 + 4.0)
		return not Combat.box_hits(r)
	return true
