extends Node
## Autoload "Combat". Everything that can be hit registers here.
## Also: hit queries, tile collision for enemies/projectiles,
## damage numbers, particle bursts and shock rings.
##
## Coordinates: Vortex draws tile (x, z) at screen y = -z * TILE_H
## (Constants.tile_to_screen). This file works in "screen tiles":
## tx = floor(px / TILE), ty = floor(py / TILE), and world z = -ty.
## is_solid_tile() is the only place that converts.

signal enemy_killed(enemy: Node2D, drops: Array)
## Every hit that dealt damage. WeaponFX (task 12) listens for hit animations.
signal hit_landed(target: Node2D, info: DamageInfo, dealt: int)
signal player_died
signal player_respawned

const TILE: float = float(Constants.TILE_W)

var world: WorldData = null        # set by main.gd right after WorldData.new()
var player_combat: Node2D = null   # set by PlayerCombat
var effects_root: Node = null      # set by main.gd: the world-space node the player lives in
var rng := RandomNumberGenerator.new()
## Accessories pack: called in hit() before Health.take_damage. Each is
## func(target: Node2D, info: DamageInfo) -> bool; it may change info, and
## false cancels the hit (dodge, block, reflect, second wind). AccessoryTriggers
## adds its filter on _ready and removes it on _exit_tree.
var hit_filters: Array[Callable] = []

var _targets: Array[Node2D] = []


func _ready() -> void:
	rng.randomize()


func root() -> Node:
	if effects_root != null and is_instance_valid(effects_root):
		return effects_root
	return get_tree().current_scene


func register(t: Node2D) -> void:
	if not _targets.has(t):
		_targets.append(t)


func unregister(t: Node2D) -> void:
	_targets.erase(t)


func roll(chance: float) -> bool:
	return rng.randf() < chance


# ---------------------------------------------------------------- world

## Same rule the player's collision uses (VortexPlayer._is_solid):
## Constants.is_solid(world.get_tile(x, 0, z)), with z = -ty.
func is_solid_tile(tx: int, ty: int) -> bool:
	if world == null:
		return false
	return Constants.is_solid(world.get_tile(tx, 0, -ty))


func is_solid_px(p: Vector2) -> bool:
	return is_solid_tile(floori(p.x / TILE), floori(p.y / TILE))


## Moves an axis-aligned box through the tiles, X then Y (same order as the player).
func move_box(rect: Rect2, vel: Vector2, delta: float) -> Dictionary:
	var r: Rect2 = rect
	var v: Vector2 = vel
	var on_floor: bool = false
	var hit_wall: bool = false
	var hit_ceiling: bool = false
	r.position.x += v.x * delta
	if v.x != 0.0 and _box_hits(r):
		hit_wall = true
		if v.x > 0.0:
			r.position.x = floorf(r.end.x / TILE) * TILE - r.size.x - 0.01
		else:
			r.position.x = (floorf(r.position.x / TILE) + 1.0) * TILE + 0.01
		v.x = 0.0
	r.position.y += v.y * delta
	if v.y != 0.0 and _box_hits(r):
		if v.y > 0.0:
			r.position.y = floorf(r.end.y / TILE) * TILE - r.size.y - 0.01
			on_floor = true
		else:
			r.position.y = (floorf(r.position.y / TILE) + 1.0) * TILE + 0.01
			hit_ceiling = true
		v.y = 0.0
	elif v.y == 0.0 and _box_hits(Rect2(r.position + Vector2(0.0, 0.5), r.size)):
		on_floor = true
	return {"rect": r, "vel": v, "on_floor": on_floor, "hit_wall": hit_wall, "hit_ceiling": hit_ceiling}


func box_hits(r: Rect2) -> bool:
	return _box_hits(r)


func _box_hits(r: Rect2) -> bool:
	var x0: int = floori(r.position.x / TILE)
	var x1: int = floori((r.end.x - 0.001) / TILE)
	var y0: int = floori(r.position.y / TILE)
	var y1: int = floori((r.end.y - 0.001) / TILE)
	for tx in range(x0, x1 + 1):
		for ty in range(y0, y1 + 1):
			if is_solid_tile(tx, ty):
				return true
	return false


# ---------------------------------------------------------------- queries

func _alive_hostiles(attacker_team: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for i in range(_targets.size() - 1, -1, -1):
		if not is_instance_valid(_targets[i]):
			_targets.remove_at(i)
			continue
		var t: Node2D = _targets[i]
		var h: Health = t.get("health")
		if h == null or h.dead or h.team == attacker_team:
			continue
		out.append(t)
	return out


func _rect_dist(r: Rect2, p: Vector2) -> float:
	var c := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return c.distance_to(p)


func query_rect(rect: Rect2, attacker_team: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for t in _alive_hostiles(attacker_team):
		var r: Rect2 = t.call("hurt_rect")
		if r.intersects(rect):
			out.append(t)
	return out


func query_circle(center: Vector2, radius: float, attacker_team: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for t in _alive_hostiles(attacker_team):
		var r: Rect2 = t.call("hurt_rect")
		if _rect_dist(r, center) <= radius:
			out.append(t)
	return out


func query_segment(a: Vector2, b: Vector2, thickness: float, attacker_team: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var steps: int = maxi(1, ceili(a.distance_to(b) / 4.0))
	for t in _alive_hostiles(attacker_team):
		var r: Rect2 = t.call("hurt_rect")
		r = r.grow(thickness)
		for s in steps + 1:
			if r.has_point(a.lerp(b, float(s) / steps)):
				out.append(t)
				break
	return out


## Pie slice swept from angle a0 to a1 (radians). Used every frame by melee swings.
func query_arc(center: Vector2, radius: float, a0: float, a1: float, attacker_team: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var mid: float = a0 + angle_difference(a0, a1) * 0.5
	var half: float = absf(angle_difference(a0, a1)) * 0.5 + 0.35
	for t in _alive_hostiles(attacker_team):
		var r: Rect2 = t.call("hurt_rect")
		var d: float = _rect_dist(r, center)
		if d > radius:
			continue
		if d < 10.0 or absf(angle_difference(mid, (r.get_center() - center).angle())) <= half:
			out.append(t)
	return out


func nearest_target(from: Vector2, max_dist: float, attacker_team: int) -> Node2D:
	var best: Node2D = null
	var best_d: float = max_dist
	for t in _alive_hostiles(attacker_team):
		var d: float = from.distance_to(t.global_position)
		if d < best_d:
			best_d = d
			best = t
	return best


## The ONE damage path. Everything that hurts calls this.
func hit(target: Node2D, info: DamageInfo) -> int:
	if target == null or not is_instance_valid(target):
		return 0
	var h: Health = target.get("health")
	if h == null:
		return 0
	if info.team == DamageInfo.Team.PLAYER:
		var renown: Node = get_node_or_null("/root/Renown")
		if renown != null:
			info.amount = roundi(float(info.amount) * (1.0 + float(renown.call("stat_bonus", "damage"))))
	for f: Callable in hit_filters:
		if f.is_valid() and not bool(f.call(target, info)):
			return 0
	var dealt: int = h.take_damage(info)
	if dealt > 0:
		if target.has_method("apply_knockback"):
			target.call("apply_knockback", info.knockback)
		spawn_number(target.global_position + Vector2(0.0, -22.0), dealt, info.crit, h.team == DamageInfo.Team.PLAYER)
		hit_landed.emit(target, info, dealt)
	return dealt


# ---------------------------------------------------------------- effects

func spawn_number(at: Vector2, value: int, crit: bool, on_player: bool) -> void:
	var r: Node = root()
	if r == null:
		return
	var lbl := Label.new()
	lbl.text = str(value) + ("!" if crit else "")
	lbl.z_index = 100
	lbl.z_as_relative = false
	lbl.add_theme_font_override("font", UITheme.font())
	lbl.add_theme_font_size_override("font_size", 12 if crit else 9)
	var col := Color(1.0, 1.0, 1.0)
	if on_player:
		col = Color(1.0, 0.35, 0.35)
	elif crit:
		col = Color(1.0, 0.78, 0.25)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.08))
	lbl.add_theme_constant_override("outline_size", 3)
	r.add_child(lbl)
	lbl.global_position = at + Vector2(rng.randf_range(-6.0, 6.0) - 6.0, 0.0)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 18.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.3)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_burst(at: Vector2, color: Color, amount: int = 12, speed: float = 110.0) -> void:
	var r: Node = root()
	if r == null:
		return
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector2(0.0, 320.0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.color = color
	p.z_index = 30
	p.z_as_relative = false
	r.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


func spawn_ring(at: Vector2, max_radius: float, color: Color, duration: float = 0.3) -> void:
	var r: Node = root()
	if r == null:
		return
	var n := Node2D.new()
	n.z_index = 25
	n.z_as_relative = false
	r.add_child(n)
	n.global_position = at
	var state := {"t": 0.0}
	var painter := func() -> void:
		var k: float = state["t"]
		n.draw_arc(Vector2.ZERO, maxf(max_radius * k, 1.0), 0.0, TAU, 32, Color(color, 1.0 - k), 3.0 * (1.0 - k) + 1.0)
	n.draw.connect(painter)
	var step := func(v: float) -> void:
		state["t"] = v
		n.queue_redraw()
	var tw := n.create_tween()
	tw.tween_method(step, 0.0, 1.0, duration)
	tw.tween_callback(n.queue_free)
