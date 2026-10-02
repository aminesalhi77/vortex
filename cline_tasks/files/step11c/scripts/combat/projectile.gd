class_name Projectile
extends Node2D
## Arrows, bullets, spells, rockets, chakrams. Sub-steps so fast shots
## never skip through a tile or an enemy.

## Fired once when the projectile ends. reason: "wall", "pierce", "lifetime" or "return".
signal expired(at: Vector2, exploded: bool, reason: String)

var velocity: Vector2 = Vector2.ZERO
var gravity: float = 0.0
var damage: int = 10
var knockback: float = 140.0
var crit_chance: float = 0.04
var pierce: int = 1
var lifetime: float = 1.4
var team: int = DamageInfo.Team.PLAYER
var homing: float = 0.0           # turn speed in rad/s, 0 = straight
var radius: float = 4.0
var hits_tiles: bool = true
var element: String = ""
var weapon_id: String = ""
var color: Color = Color(1.0, 0.85, 0.5)
var explode_radius: float = 0.0   # > 0 = area damage when it dies
var returns_to: Node2D = null     # chakram / boomerang
var size: float = 1.0
var upright: bool = false        # true = never turn with the flight (censer clouds)
var sheet: Texture2D = null       # horizontal strip of frames, drawn pointing right
var frames: int = 1
var fps: float = 14.0
var glow: bool = true
var draw_trail: bool = true
var quiet_burst: bool = false     # WeaponFX sets this when it plays the weapon's own hit animation

var _age: float = 0.0
var _dead: bool = false
var _returning: bool = false
var _hit_ids: Array[int] = []
var _trail: Array[Vector2] = []


func _ready() -> void:
	z_index = 20
	z_as_relative = false
	if glow:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m


func age() -> float:
	return _age


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_age += delta
	if returns_to == null and _age >= lifetime:
		_die(true, "lifetime")
		return
	if returns_to != null and _age >= lifetime * 3.0:
		_die(false, "return")
		return
	_steer(delta)
	if _dead:
		return
	velocity.y += gravity * delta
	var travel: Vector2 = velocity * delta
	var steps: int = maxi(1, ceili(travel.length() / 6.0))
	for i in steps:
		global_position += travel / float(steps)
		if hits_tiles and not _returning and Combat.is_solid_px(global_position):
			if returns_to != null:
				_returning = true
				break
			_die(true, "wall")
			return
		if _check_hits():
			return
	if velocity.length_squared() > 0.01 and not upright:
		rotation = velocity.angle()
	_trail.push_front(global_position)
	if _trail.size() > 7:
		_trail.pop_back()
	queue_redraw()


func _steer(delta: float) -> void:
	if returns_to != null:
		if not is_instance_valid(returns_to):
			_die(false, "return")
			return
		if _age > lifetime * 0.5:
			_returning = true
		if _returning:
			var to: Vector2 = returns_to.global_position + Vector2(0.0, -14.0) - global_position
			if to.length() < 12.0:
				_die(false, "return")
				return
			velocity = velocity.lerp(to.normalized() * maxf(velocity.length(), 320.0), minf(8.0 * delta, 1.0))
		return
	if homing > 0.0:
		var t: Node2D = Combat.nearest_target(global_position, 300.0, team)
		if t != null:
			var tr: Rect2 = t.call("hurt_rect")
			var want: float = (tr.get_center() - global_position).angle()
			velocity = Vector2.from_angle(rotate_toward(velocity.angle(), want, homing * delta)) * velocity.length()


func _check_hits() -> bool:
	for t in Combat.query_circle(global_position, radius, team):
		var id: int = t.get_instance_id()
		if _hit_ids.has(id):
			continue
		_hit_ids.append(id)
		var info := DamageInfo.make(damage, team, velocity.normalized() * knockback + Vector2(0.0, -80.0), self)
		info.crit = Combat.roll(crit_chance)
		info.element = element
		info.weapon_id = weapon_id
		Combat.hit(t, info)
		if returns_to != null:
			_returning = true
			continue
		pierce -= 1
		if pierce <= 0:
			_die(true, "pierce")
			return true
	return false


func _die(burst: bool = true, reason: String = "lifetime") -> void:
	if _dead:
		return
	_dead = true
	var exploded: bool = explode_radius > 0.0
	if exploded:
		for t in Combat.query_circle(global_position, explode_radius, team):
			var away: Vector2 = (t.global_position - global_position).normalized()
			var info := DamageInfo.make(damage, team, away * knockback * 1.5 + Vector2(0.0, -120.0), self)
			info.element = element
			info.weapon_id = weapon_id
			Combat.hit(t, info)
		Combat.spawn_ring(global_position, explode_radius, color, 0.25)
		Combat.spawn_burst(global_position, color, 32, explode_radius * 2.5)
	elif burst and not quiet_burst:
		Combat.spawn_burst(global_position, color, 7, 90.0)
	expired.emit(global_position, exploded, reason)
	queue_free()


func _draw() -> void:
	if draw_trail:
		for i in range(_trail.size() - 1):
			var a: Vector2 = to_local(_trail[i])
			var b: Vector2 = to_local(_trail[i + 1])
			var k: float = 1.0 - float(i) / _trail.size()
			draw_line(a, b, Color(color, 0.45 * k), clampf(radius * k, 1.0, 3.0))
	if sheet != null:
		var fw: float = float(sheet.get_width()) / maxi(frames, 1)
		var fh: float = float(sheet.get_height())
		var f: int = int(_age * fps) % maxi(frames, 1)
		var dst := Rect2(Vector2(-fw, -fh) * 0.5 * size, Vector2(fw, fh) * size)
		draw_texture_rect_region(sheet, dst, Rect2(f * fw, 0.0, fw, fh))
	else:
		draw_circle(Vector2.ZERO, radius * size + 2.0, Color(color, 0.25))
		draw_rect(Rect2(-4.0 * size, -1.5 * size, 8.0 * size, 3.0 * size), color)
		draw_rect(Rect2(-1.0 * size, -1.0 * size, 4.0 * size, 2.0 * size), Color(1.0, 1.0, 1.0, 0.9))
