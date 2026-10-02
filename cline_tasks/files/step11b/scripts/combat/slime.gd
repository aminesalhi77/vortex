class_name Slime
extends Enemy
## Hops toward the player. Drawn in code: outlined, translucent, squashes when it lands.

@export var body_color: Color = Color(0.3, 0.62, 1.0)

var _jump_timer: float = 1.2
var _hop_vx: float = 0.0   # kept while airborne, so a hop can clear a 1-3 tile step


func _init() -> void:
	max_hp = 26
	contact_damage = 9
	box_size = Vector2(14.0, 10.0)
	drops = [{"id": "gel", "min": 1, "max": 3, "chance": 1.0}]


func _ready() -> void:
	blood_color = body_color
	super._ready()


func apply_knockback(kb: Vector2) -> void:
	super.apply_knockback(kb)
	_hop_vx = 0.0


func _ai(delta: float) -> void:
	if not on_floor:
		if _hop_vx != 0.0:
			velocity.x = _hop_vx
		return
	_hop_vx = 0.0
	velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
	_jump_timer -= delta
	if _jump_timer > 0.0:
		return
	var dir: float = float(facing)
	var pc: Node2D = Combat.player_combat
	if pc != null and not bool(pc.get("dead")) and pc.global_position.distance_to(global_position) < 480.0:
		dir = signf(pc.global_position.x - global_position.x)
	if dir == 0.0:
		dir = 1.0
	facing = int(dir)
	_hop_vx = dir * Combat.rng.randf_range(70.0, 115.0)
	velocity = Vector2(_hop_vx, -Combat.rng.randf_range(230.0, 320.0))
	_jump_timer = Combat.rng.randf_range(0.8, 1.7)


func _draw() -> void:
	var s: float = clampf(-velocity.y / 900.0, -0.25, 0.3)
	if on_floor:
		s = 0.0
	var w: float = roundf(16.0 * (1.0 - s * 0.6))
	var h: float = roundf(11.0 * (1.0 + s))
	var x: float = -roundf(w * 0.5)
	var outline: Color = body_color.darkened(0.65)
	var body := Color(body_color, 0.92)
	draw_rect(Rect2(x + 2.0, -h - 1.0, w - 4.0, h + 1.0), outline)
	draw_rect(Rect2(x, -h + 2.0, w, h - 2.0), outline)
	draw_rect(Rect2(x + 1.0, -h, w - 2.0, h), outline)
	draw_rect(Rect2(x + 2.0, -h, w - 4.0, h - 1.0), body)
	draw_rect(Rect2(x + 1.0, -h + 2.0, w - 2.0, h - 3.0), body)
	draw_rect(Rect2(x + 2.0, -4.0, w - 4.0, 3.0), Color(body_color.darkened(0.25), 0.95))
	draw_rect(Rect2(-2.0, -h * 0.5 - 1.0, 4.0, 3.0), Color(body_color.lightened(0.35), 0.5))
	draw_rect(Rect2(x + 3.0, -h + 1.0, 3.0, 1.0), Color(1.0, 1.0, 1.0, 0.85))
	draw_rect(Rect2(x + 3.0, -h + 2.0, 1.0, 2.0), Color(1.0, 1.0, 1.0, 0.6))
	var ex: float = float(facing) * 2.0
	var ey: float = -h + 4.0
	draw_rect(Rect2(-4.0 + ex, ey, 2.0, 3.0), Color(0.05, 0.04, 0.1))
	draw_rect(Rect2(2.0 + ex, ey, 2.0, 3.0), Color(0.05, 0.04, 0.1))
