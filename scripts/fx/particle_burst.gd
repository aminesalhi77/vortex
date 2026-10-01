class_name ParticleBurst
extends Node2D

# ============================================================
#	Break particles
# ============================================================
# Small squares thrown out of a tile when it breaks, plus the finer dust that
# puffs while a tile is being mined. Drawn directly rather than as Sprite2D
# nodes: a burst is a dozen pixels for a fraction of a second, so a pool of
# nodes would cost more in churn than the drawing does.

# Bursts are capped so a fast player mining a wide seam cannot spawn without
# bound; the oldest is dropped when the cap is hit.
const MAX_PARTICLES := 400
const BREAK_LIFE := 0.4
const DUST_LIFE := 0.25
const DUST_INTERVAL := 0.15
const GRAVITY := 900.0
const BREAK_SPEED := 90.0
const DUST_SPEED := 30.0

# Array of dictionaries: {pos, vel, life, max_life, size, color}
var _parts: Array[Dictionary] = []
var _dust_timer: float = 0.0


func _process(delta: float) -> void:
	if _parts.is_empty():
		return
	var alive: Array[Dictionary] = []
	for p: Dictionary in _parts:
		var life: float = float(p["life"]) - delta
		if life <= 0.0:
			continue
		p["life"] = life
		var vel: Vector2 = p["vel"]
		vel.y += GRAVITY * delta
		p["vel"] = vel
		p["pos"] = (p["pos"] as Vector2) + vel * delta
		alive.append(p)
	_parts = alive
	queue_redraw()


# Throw 8-12 squares out of the middle of a broken tile, tinted with its
# dominant colour.
func burst(center: Vector2, color: Color, count: int = 10) -> void:
	for i in count:
		if _parts.size() >= MAX_PARTICLES:
			_parts.pop_front()
		var ang: float = randf() * TAU
		var speed: float = BREAK_SPEED * (0.4 + randf() * 0.6)
		_parts.append({
			"pos": center + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)),
			"vel": Vector2(cos(ang), sin(ang)) * speed,
			"life": BREAK_LIFE * (0.7 + randf() * 0.3),
			"max_life": BREAK_LIFE,
			"size": 1.0 + randf() * 1.5,
			"color": color,
		})
	queue_redraw()


# A couple of smaller motes, emitted on a timer while a tile is being mined.
func dust(center: Vector2, color: Color) -> void:
	for i in 3:
		if _parts.size() >= MAX_PARTICLES:
			return
		var ang: float = randf() * TAU
		_parts.append({
			"pos": center + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)),
			"vel": Vector2(cos(ang), sin(ang)) * DUST_SPEED * (0.3 + randf() * 0.7),
			"life": DUST_LIFE,
			"max_life": DUST_LIFE,
			"size": 1.0,
			"color": color,
		})
	queue_redraw()


# Drives the dust cadence for the tile currently being mined. Passing an
# invalid cell stops the emission.
func tick_dust(delta: float, cell: Vector3i, color: Color, active: bool) -> void:
	if not active:
		_dust_timer = 0.0
		return
	_dust_timer += delta
	if _dust_timer < DUST_INTERVAL:
		return
	_dust_timer = 0.0
	var center: Vector2 = Constants.tile_rect(cell.x, cell.z).get_center()
	dust(center, color)


func clear_all() -> void:
	_parts.clear()
	queue_redraw()


func particle_count() -> int:
	return _parts.size()


func _draw() -> void:
	for p: Dictionary in _parts:
		var life: float = float(p["life"])
		var max_life: float = float(p["max_life"])
		var c: Color = p["color"]
		# Fade out over the last half of the life so the burst does not pop.
		c.a = clampf(life / maxf(max_life * 0.5, 0.001), 0.0, 1.0)
		var pos: Vector2 = p["pos"]
		var s: float = float(p["size"])
		draw_rect(Rect2(pos - Vector2(s, s) * 0.5, Vector2(s, s)), c, true)
