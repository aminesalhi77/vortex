class_name Minion
extends Node2D
## Flying summon. "dash" minions ram enemies; "shoot" minions hover by you and fire.
## Minions fly through walls, like Terraria's.

signal shot_fired(projectile: Projectile)

var owner_pc: Node2D = null
var slot: int = 0
var damage: int = 12
var mode: String = "dash"
var color: Color = Color(0.6, 0.9, 1.0)
var element: String = ""
var weapon_id: String = ""
var sheet: Texture2D = null
var frames: int = 1
var fps: float = 10.0
var shot_sheet: Texture2D = null
var shot_frames: int = 1
var shot_speed: float = 320.0
var attack_rate: float = 0.9

var vel: Vector2 = Vector2.ZERO
var _cd: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	z_index = 15
	z_as_relative = false
	add_to_group("minions")


func _physics_process(delta: float) -> void:
	if owner_pc == null or not is_instance_valid(owner_pc):
		queue_free()
		return
	_t += delta
	_cd -= delta
	var side: float = -1.0 if slot % 2 == 0 else 1.0
	var row: float = floorf(slot / 2.0)
	var home: Vector2 = owner_pc.global_position + Vector2(side * (18.0 + 10.0 * row), -36.0 - 6.0 * row + sin(_t * 3.0 + slot) * 3.0)
	if global_position.distance_to(owner_pc.global_position) > 900.0:
		global_position = home
	var target: Node2D = Combat.nearest_target(owner_pc.global_position, 420.0, DamageInfo.Team.PLAYER)
	if target == null or mode == "shoot":
		vel = vel.lerp((home - global_position) * 6.0, minf(6.0 * delta, 1.0))
	else:
		var tr: Rect2 = target.call("hurt_rect")
		var to: Vector2 = tr.get_center() - global_position
		vel = vel.lerp(to.normalized() * 260.0, minf(4.0 * delta, 1.0))
		if _cd <= 0.0 and tr.grow(4.0).has_point(global_position):
			Combat.hit(target, _info(vel.normalized() * 120.0))
			_cd = attack_rate * 0.5
			vel = -vel * 0.7
	if mode == "shoot" and target != null and _cd <= 0.0:
		_shoot(target)
		_cd = attack_rate
	global_position += vel * delta
	queue_redraw()


func _info(kb: Vector2) -> DamageInfo:
	var info := DamageInfo.make(damage, DamageInfo.Team.PLAYER, kb, self)
	info.element = element
	info.weapon_id = weapon_id
	info.crit = Combat.roll(0.04)
	return info


func _shoot(target: Node2D) -> void:
	var tr: Rect2 = target.call("hurt_rect")
	var p := Projectile.new()
	p.velocity = (tr.get_center() - global_position).normalized() * shot_speed
	p.damage = damage
	p.color = color
	p.element = element
	p.weapon_id = weapon_id
	p.sheet = shot_sheet
	p.frames = shot_frames
	p.glow = shot_sheet == null
	p.radius = 3.0
	p.lifetime = 1.4
	Combat.root().add_child(p)
	p.global_position = global_position
	shot_fired.emit(p)


func _draw() -> void:
	if sheet != null:
		var fw: float = float(sheet.get_width()) / maxi(frames, 1)
		var fh: float = float(sheet.get_height())
		var f: int = int(_t * fps) % maxi(frames, 1)
		var flip: float = -1.0 if vel.x < 0.0 else 1.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
		draw_texture_rect_region(sheet, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), Rect2(f * fw, 0.0, fw, fh))
		draw_set_transform(Vector2.ZERO)
		return
	var bob: float = sin(_t * 18.0)
	draw_circle(Vector2.ZERO, 8.0, Color(color, 0.18))
	draw_rect(Rect2(-7.0, -3.0 - 2.0 * bob, 4.0, 2.0), Color(1.0, 1.0, 1.0, 0.7))
	draw_rect(Rect2(3.0, -3.0 - 2.0 * bob, 4.0, 2.0), Color(1.0, 1.0, 1.0, 0.7))
	draw_rect(Rect2(-3.0, -3.0, 6.0, 6.0), color.darkened(0.5))
	draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), color)
	draw_rect(Rect2(-1.0, -1.0, 1.0, 1.0), Color(0.05, 0.03, 0.1))
	draw_rect(Rect2(1.0, -1.0, 1.0, 1.0), Color(0.05, 0.03, 0.1))
