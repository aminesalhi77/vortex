class_name Enemy
extends Node2D
## Base for every enemy. Origin = bottom-center of the hurt box (same as the player).
## Subclasses set `velocity` in _ai(delta) and draw themselves in _draw().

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

var health: Health
var velocity: Vector2 = Vector2.ZERO
var on_floor: bool = false
var facing: int = 1
var _flash: float = 0.0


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
	velocity.y = minf(velocity.y + gravity * delta, max_fall)
	var res: Dictionary = Combat.move_box(hurt_rect(), velocity, delta)
	var r: Rect2 = res["rect"]
	global_position = Vector2(r.position.x + box_size.x * 0.5, r.end.y)
	velocity = res["vel"]
	on_floor = res["on_floor"]
	_touch_player()
	if _flash > 0.0:
		_flash -= delta
	modulate = Color(1.8, 1.8, 1.8) if _flash > 0.0 else Color.WHITE
	queue_redraw()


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


func _on_died(_info: DamageInfo) -> void:
	Combat.spawn_burst(global_position + Vector2(0.0, -box_size.y * 0.5), blood_color, 18, 120.0)
	Combat.enemy_killed.emit(self, _roll_drops())
	queue_free()


func _roll_drops() -> Array:
	var out: Array = []
	for d in drops:
		if Combat.rng.randf() <= float(d.get("chance", 1.0)):
			out.append({"id": String(d["id"]), "count": Combat.rng.randi_range(int(d.get("min", 1)), int(d.get("max", 1)))})
	return out
