class_name BossHazard
extends Node2D
## One telegraphed attack shape. It draws a warning for `tele` seconds, then is
## active for `active` seconds and hurts the player (once, or every `tick`).
## Shapes: rect, circle, ring, beam, wave, column (falling object), pillar.
## Every boss attack that isn't a projectile or a melee arc is one of these.

var boss: Node2D = null          # Boss (for hurt_player, dmg_mult)
var shape: String = "rect"
var rect: Rect2 = Rect2()        # rect / pillar (world px)
var radius: float = 32.0         # circle, ring max radius
var gaps: int = 0                # ring gaps (rotating)
var gap_size: float = 0.55       # radians
var angle: float = 0.0           # beam angle (rad)
var sweep: float = 0.0           # beam sweep (rad over the active time)
var length: float = 300.0        # beam length
var width: float = 10.0          # beam / wave thickness
var dir: float = 1.0             # wave direction
var speed: float = 200.0         # wave / column speed px/s
var travel: float = 160.0        # wave max distance
var floor_y: float = 0.0         # column landing y
var tele: float = 0.6
var active: float = 0.3
var tick: float = 0.0            # 0 = hit once
var dmg: int = 10
var fx: String = ""
var fx_stacks: int = 1
var kb: Vector2 = Vector2(0, -180)
var kb_away: float = 220.0
var color: Color = Color(1.0, 0.35, 0.25)
var tex: Texture2D = null        # column: the falling sprite; wave/pillar: optional
var tex_scale: float = 1.0
var on_done: Callable = Callable()
var sfx_on_active: String = ""

var _t: float = 0.0
var _phase: int = 0              # 0 tele, 1 active, 2 done
var _tick_left: float = 0.0
var _hit_once: bool = false
var _col_y: float = 0.0
var _start_x: float = 0.0


func _ready() -> void:
	z_index = 40
	z_as_relative = false
	_start_x = global_position.x
	_col_y = rect.position.y


func _physics_process(delta: float) -> void:
	_t += delta
	if _phase == 0:
		if _t >= tele:
			_phase = 1
			_t = 0.0
			if sfx_on_active != "" and boss != null and is_instance_valid(boss):
				boss.call("sfx", sfx_on_active)
			if shape == "column":
				_col_y = floor_y - 400.0
	elif _phase == 1:
		_tick_left -= delta
		if _can_hit() and _player_inside():
			_hit()
		if shape == "column":
			_col_y += speed * delta
			if _col_y >= floor_y:
				Combat.spawn_burst(Vector2(rect.get_center().x, floor_y), color, 10, 120.0)
				_end()
				return
		if shape != "column" and _t >= active:
			_end()
			return
	queue_redraw()


func _end() -> void:
	_phase = 2
	if on_done.is_valid():
		on_done.call()
	queue_free()


func _can_hit() -> bool:
	if tick > 0.0:
		return _tick_left <= 0.0
	return not _hit_once


func _hit() -> void:
	_hit_once = true
	_tick_left = tick
	if boss == null or not is_instance_valid(boss):
		return
	var pc: Node2D = Combat.player_combat
	var away: float = signf(pc.global_position.x - _center().x)
	if away == 0.0:
		away = 1.0
	var k: Vector2 = kb + Vector2(away * kb_away, 0.0)
	if shape == "beam" or tick > 0.0:
		k = Vector2(away * 60.0, -40.0)
	boss.call("hurt_player", dmg, k, fx, fx_stacks)


func _center() -> Vector2:
	match shape:
		"circle", "ring":
			return global_position
		"wave":
			return Vector2(_wave_x(), rect.get_center().y)
		_:
			return rect.get_center()


func _wave_x() -> float:
	return _start_x + dir * minf(speed * _t, travel)


func _player_inside() -> bool:
	var pc: Node2D = Combat.player_combat
	if pc == null or bool(pc.get("dead")):
		return false
	var pr: Rect2 = pc.call("hurt_rect")
	match shape:
		"rect", "pillar":
			return pr.intersects(rect)
		"circle":
			return _rect_dist(pr, global_position) <= radius
		"ring":
			var r: float = radius * clampf(_t / maxf(active, 0.01), 0.0, 1.0)
			var c: Vector2 = pr.get_center()
			var d: float = c.distance_to(global_position)
			if absf(d - r) > width + 8.0:
				return false
			if gaps > 0:
				var a: float = (c - global_position).angle()
				for g in gaps:
					var ga: float = _t * 1.3 + TAU * g / gaps
					if absf(angle_difference(a, ga)) < gap_size * 0.5:
						return false
			return true
		"beam":
			var a2: float = angle + sweep * clampf(_t / maxf(active, 0.01), 0.0, 1.0)
			var b: Vector2 = global_position + Vector2.from_angle(a2) * length
			return Combat.query_segment(global_position, b, width * 0.5, DamageInfo.Team.ENEMY).has(pc)
		"wave":
			var x: float = _wave_x()
			var wr := Rect2(x - 10.0, rect.end.y - width, 20.0, width)
			return pr.intersects(wr)
		"column":
			var cr := Rect2(rect.get_center().x - rect.size.x * 0.5, _col_y - 12.0, rect.size.x, 24.0)
			return pr.intersects(cr)
	return false


func _rect_dist(r: Rect2, p: Vector2) -> float:
	var c := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return c.distance_to(p)


func _draw() -> void:
	var warn_a: float = 0.18 + 0.14 * sin(_t * 18.0)
	var warn := Color(color.r, color.g, color.b, warn_a)
	var edge := Color(color.r, color.g, color.b, 0.75)
	var hot := Color(color.lightened(0.35).r, color.lightened(0.35).g, color.lightened(0.35).b, 0.85)
	match shape:
		"rect", "pillar":
			var r: Rect2 = Rect2(rect.position - global_position, rect.size)
			if _phase == 0:
				draw_rect(r, warn)
				draw_rect(r, edge, false, 1.0)
			else:
				var k: float = 1.0 - _t / maxf(active, 0.01)
				if shape == "pillar":
					var h: float = r.size.y * minf(1.0, _t / 0.12)
					r = Rect2(r.position.x, r.end.y - h, r.size.x, h)
				draw_rect(r, Color(hot, 0.5 + 0.4 * k))
				draw_rect(r.grow(-2.0), Color(1, 1, 1, 0.35 * k))
		"circle":
			if _phase == 0:
				draw_circle(Vector2.ZERO, radius, warn)
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, edge, 1.5)
			else:
				var k2: float = 1.0 - _t / maxf(active, 0.01)
				if active > 1.0:
					# a lingering cloud / pool: soft drifting puffs, not a flat disc
					var fade: float = minf(k2 * 4.0, 1.0) * minf(_t * 4.0, 1.0)
					for i in 9:
						var a: float = TAU * i / 9.0 + _t * (0.4 if i % 2 == 0 else -0.3)
						var r2: float = radius * (0.25 + 0.4 * float((i * 7) % 5) / 4.0)
						var pr: float = radius * (0.35 + 0.1 * sin(_t * 2.0 + i))
						draw_circle(Vector2.from_angle(a) * r2 * Vector2(1.0, 0.7), pr, Color(color, 0.13 * fade))
					draw_circle(Vector2.ZERO, radius * 0.45, Color(color.lightened(0.2), 0.12 * fade))
				else:
					draw_circle(Vector2.ZERO, radius, Color(hot, 0.4 * k2))
					draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.5 * k2), 2.0)
		"ring":
			if _phase == 0:
				draw_arc(Vector2.ZERO, radius * 0.25 + 8.0 * sin(_t * 10.0), 0.0, TAU, 40, edge, 2.0)
			else:
				var rr: float = radius * clampf(_t / maxf(active, 0.01), 0.0, 1.0)
				if gaps <= 0:
					draw_arc(Vector2.ZERO, maxf(rr, 1.0), 0.0, TAU, 64, hot, width)
				else:
					for g in gaps:
						var a0: float = _t * 1.3 + TAU * g / gaps + gap_size * 0.5
						var a1: float = _t * 1.3 + TAU * (g + 1) / gaps - gap_size * 0.5
						draw_arc(Vector2.ZERO, maxf(rr, 1.0), a0, a1, 48, hot, width)
		"beam":
			var a3: float = angle + (sweep * clampf(_t / maxf(active, 0.01), 0.0, 1.0) if _phase == 1 else 0.0)
			var b2: Vector2 = Vector2.from_angle(a3) * length
			if _phase == 0:
				draw_line(Vector2.ZERO, b2, edge, 1.0)
			else:
				draw_line(Vector2.ZERO, b2, Color(hot, 0.5), width * 1.6)
				draw_line(Vector2.ZERO, b2, Color(1, 1, 1, 0.9), maxf(width * 0.4, 1.0))
		"wave":
			var base: Rect2 = Rect2(rect.position - global_position, rect.size)
			if _phase == 0:
				draw_rect(Rect2(base.position.x, base.end.y - 3.0, dir * travel, 3.0).abs(), warn)
			else:
				var x: float = _wave_x() - global_position.x
				var h2: float = width
				draw_rect(Rect2(x - 8.0, base.end.y - h2, 16.0, h2), Color(hot, 0.85))
				draw_rect(Rect2(x - 3.0, base.end.y - h2 - 4.0, 6.0, h2 + 4.0), Color(1, 1, 1, 0.5))
		"column":
			var cx: float = rect.get_center().x - global_position.x
			var fy: float = floor_y - global_position.y
			if _phase == 0:
				draw_rect(Rect2(cx - rect.size.x * 0.5, fy - 3.0, rect.size.x, 3.0), warn)
				draw_line(Vector2(cx, fy - 120.0), Vector2(cx, fy), Color(color, 0.15), rect.size.x * 0.6)
			else:
				var y: float = _col_y - global_position.y
				if tex != null:
					var sz: Vector2 = tex.get_size() * tex_scale
					draw_texture_rect(tex, Rect2(Vector2(cx, y) - sz * 0.5, sz), false)
				else:
					draw_rect(Rect2(cx - 6.0, y - 8.0, 12.0, 16.0), hot)
