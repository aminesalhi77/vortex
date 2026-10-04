extends Boss
## 8 · The Drowned Choir-Below — a ribcage-organ that swims the flooded halls.
## Art parts in the fight: the 11 pipes on its back light up in melody order and
## fire notes in that order (Pipe Sequence); coral grows as breakable spiked
## obstacles (Coral Growth) and coral shards drift around it and are thrown;
## the choristers rise and sing (each one alive = +10% boss damage).

const PIPES := 11

var _pipe_lit: int = -1
var _pipe_order: Array = []
var _fire_i: int = 0
var _fire_t: float = 0.0
var _drift_to: Vector2 = Vector2.ZERO
var _sweep_on: bool = false
var _toss_t: float = 3.0
var _base_dmg: float = 1.0


func setup_boss() -> void:
	mode = "swim"
	glow_color = Color(0.35, 0.6, 1.0, 0.45)
	glow_radius = 80.0
	light_color = Color(0.4, 0.6, 1.0)
	light_tiles = 6.0
	leash_tiles = 50.0
	enrage_time = 99999.0
	bob_amp = 3.0
	bob_rate = 0.4
	orbit_regrow = 4.0
	add_orbiters(["coral", "coral", "coral", "coral"], 80.0, 0.6, 0.45)
	_pipe_order = [0, 4, 2, 7, 5, 9, 1, 6, 10, 3, 8]
	_drift_to = global_position


func enrage_check() -> bool:
	return false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	var singing: int = alive_minions()
	dmg_mult = (1.5 if enraged else 1.0) * (1.0 + 0.1 * singing)
	if _fire_i < _pipe_order.size() and _pipe_lit == -2:
		_fire_t -= delta
		if _fire_t <= 0.0:
			_fire_t = 0.12
			var from: Vector2 = _pipe_pos(int(_pipe_order[_fire_i]))
			shoot(from, aim(from, float(S("pipe_sequence", "speed", 160)) * 1.4), dmg_of("pipe_sequence"), "note", "waterlogged",
					{"owner": "_shared", "size": 1.6, "radius": 6.0, "tiles": false, "life": 4.0, "color": Color(0.5, 0.8, 1.0), "glow": true})
			sfx("projectile")
			_fire_i += 1
			if _fire_i >= _pipe_order.size():
				_pipe_lit = -1


func _pipe_pos(i: int) -> Vector2:
	var w: float = box.x * 0.9
	return global_position + Vector2(-w * 0.5 + w * i / float(PIPES - 1), -box.y * 0.95 + absf(i - 5) * 3.0)


func tick_drift(delta: float) -> void:
	if global_position.distance_to(_drift_to) < 2 * TILE or t < delta * 1.5:
		_drift_to = ppos() + Vector2(_rng.randf_range(-9, 9) * TILE, _rng.randf_range(-7, -3) * TILE)
	fly_to(_drift_to, 4 * TILE, delta, 1.5)
	face_player()
	_toss_t -= delta
	if _toss_t <= 0.0:
		_toss_t = 3.0
		var i: int = pick_orbiter()
		if i >= 0:
			launch_orbiter(i, aim(orbiter_pos(i), 200.0), int(dmg_of("coral_growth") * 0.6), "pressure", {"tiles": false, "life": 3.0})


func tele_pipe_sequence() -> void:
	velocity *= 0.2
	_pipe_lit = 0
	sfx("spell")


func tele_tick_pipe_sequence(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, minf(4.0 * delta, 1.0))
	_pipe_lit = mini(int((float(st.get("tele", 1.2)) - tele_left) / 0.11), PIPES)


func on_pipe_sequence() -> void:
	_pipe_lit = -2
	_fire_i = 0
	_fire_t = 0.0


func tele_hymn_pressure() -> void:
	velocity = Vector2.ZERO
	var h: BossHazard = zone_circle(center(), float(S("hymn_pressure", "radius_tiles", 12)) * TILE, float(st.get("tele", 1.2)), 0, "", 0.05)
	h.color = Color(0.3, 0.45, 0.9)
	sfx("spell")


func on_hymn_pressure() -> void:
	sfx("aoe")
	Bosses.shake(5.0, 0.4)
	var h: BossHazard = ring(center(), float(S("hymn_pressure", "radius_tiles", 12)), 0.5, dmg_of("hymn_pressure"), 0, "pressure")
	h.fx_stacks = 2
	h.color = Color(0.35, 0.5, 1.0)
	h.width = 10.0


func on_coral_growth() -> void:
	sfx("summon")
	var n: int = int(S("coral_growth", "spots", 4))
	for k in n:
		var x: float = ppos().x + (k - (n - 1) * 0.5) * 3.5 * TILE + _rng.randf_range(-10, 10)
		var y: float = floor_y_at(x, ppos().y - 4 * TILE, 12)
		var warn: BossHazard = pillar_at(x, 1.0, 2.0, 0.5, dmg_of("coral_growth"), "pressure", 0.25)
		warn.color = Color(1.0, 0.5, 0.45)
		var p: BossPart = add_part("coral", Vector2(x, y - 12.0), 80, false, "coral")
		p.contact = int(dmg_of("coral_growth") * 0.5)
		p.contact_fx = "pressure"
		p.set_meta("life", float(S("coral_growth", "stay", 6.0)))
		get_tree().create_timer(float(S("coral_growth", "stay", 6.0)), false).timeout.connect(p.queue_free)


func on_wing_current() -> void:
	sfx("spell")
	pull_player(self, float(S("wing_current", "push", 64)) * 1.6, float(S("wing_current", "dur", 2.5)))


func tick_wing_current(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, minf(3.0 * delta, 1.0))
	if fmod(t, 0.06) < delta:
		Combat.spawn_burst(pcenter() + Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-20, 20)), Color(0.6, 0.8, 1.0, 0.6), 2, 50.0)


func on_whirlpool() -> void:
	sfx("aoe")
	pull_player(home, float(S("whirlpool", "pull", 48)) * 1.5, float(S("whirlpool", "dur", 4.0)))
	var h: BossHazard = hazard("circle", {"pos": home, "radius": 2.5 * TILE, "tele": 0.0, "active": float(S("whirlpool", "dur", 4.0)), "tick": 0.5, "dmg": dmg_of("whirlpool"), "fx": "waterlogged", "color": Color(0.25, 0.45, 0.85)})
	h.z_index = 39


func tick_whirlpool(delta: float) -> void:
	if fmod(t, 0.05) < delta:
		var a: float = t * 6.0
		for k in 3:
			Combat.spawn_burst(home + Vector2.from_angle(a + k * TAU / 3.0) * (3.0 * TILE * (1.0 - fmod(t, 1.0))), Color(0.5, 0.75, 1.0, 0.7), 1, 20.0)


func on_chorister_summon() -> void:
	sfx("summon")
	var n: int = mini(int(S("chorister_summon", "count", 2)), int(S("chorister_summon", "max_alive", 4)) - alive_minions())
	for k in n:
		var at: Vector2 = global_position + Vector2((k * 2 - 1) * 3.0 * TILE, -1.0 * TILE)
		var m: BossMinion = summon("chorister", at, int(S("chorister_summon", "minion_hp", 120)), dmg_of("chorister_summon"), "float", {"speed": 50.0, "fx": "waterlogged"})
		m.glow = true


func tele_screaming_sweep() -> void:
	velocity = Vector2.ZERO
	sfx("roar")


func on_screaming_sweep() -> void:
	var from: Vector2 = center() + Vector2(0, box.y * 0.1)
	var sweep: float = deg_to_rad(float(S("screaming_sweep", "sweep", 120)))
	var a0: float = (pcenter() - from).angle() - sweep * 0.5 * signf(pdx() if pdx() != 0.0 else 1.0)
	var h: BossHazard = beam(from, a0, 30 * TILE, 12.0, float(S("screaming_sweep", "dur", 2.5)), 0.25, dmg_of("screaming_sweep"), sweep * signf(pdx() if pdx() != 0.0 else 1.0), "pressure")
	h.color = Color(0.6, 0.85, 1.0)
	_sweep_on = true
	Bosses.shake(3.0, 2.5)


func end_screaming_sweep() -> void:
	_sweep_on = false


func can_start(s: String) -> bool:
	if s == "ribcage_close":
		return pdist() < float(S("ribcage_close", "radius_tiles", 3)) * TILE + box.x * 0.5
	return true


func tele_ribcage_close() -> void:
	velocity = Vector2.ZERO
	sfx("spell")


func on_ribcage_close() -> void:
	sfx("melee")
	Bosses.shake(8.0, 0.3)
	var r: float = float(S("ribcage_close", "radius_tiles", 3)) * TILE + box.x * 0.4
	if player_in_circle(center(), r):
		hurt_player(dmg_of("ribcage_close"), Vector2(signf(pdx()) * 300.0, -200.0), "pressure")
	squash = Vector2(0.8, 1.1)


func draw_fx(ci: Node2D) -> void:
	if _pipe_lit >= 0 or _pipe_lit == -2:
		var lit: int = _pipe_order.size() if _pipe_lit == -2 else _pipe_lit
		for k in mini(lit, _pipe_order.size()):
			var i: int = int(_pipe_order[k])
			if _pipe_lit == -2 and k < _fire_i:
				continue
			var p: Vector2 = ci.to_local(_pipe_pos(i))
			ci.draw_circle(p, 5.0, Color(0.5, 0.85, 1.0, 0.55))
			ci.draw_circle(p, 2.5, Color(1, 1, 1, 0.9))


func flips() -> bool:
	return true
