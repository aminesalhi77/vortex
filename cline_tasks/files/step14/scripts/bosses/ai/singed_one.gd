extends Boss
## O3 · The Singed One — the last lamplighter, burning in the Ash Halls. Art parts
## in the fight: her lantern hangs from her hand and is the main light of the
## room (Lantern Sweep is its beam; Burnout puts it out); ember-moths circle her
## and peel off in Moth Swarm; burning map pages flutter around her and fall in
## Page Rain.

var lantern: Sprite2D
var _mark: Vector2 = Vector2.ZERO
var _marking: bool = false
var _drift_to: Vector2 = Vector2.ZERO
var _cold_hits: int = 0
var _burn_t: float = 0.0
var _lantern_out: bool = false
var _bursts: int = 0
var _burst_t: float = 0.0


func setup_boss() -> void:
	mode = "fly"
	glow_color = Color(1.0, 0.6, 0.25, 0.4)
	glow_radius = 44.0
	light_color = Color(1.0, 0.75, 0.45)
	light_tiles = 7.0
	leash_tiles = 50.0
	enrage_time = 300.0
	fire_mult = 0.5
	orbit_regrow = 5.0
	lantern = Sprite2D.new()
	lantern.texture = BossData.sprite(id, "lantern")
	lantern.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lantern.position = Vector2(-box.x * 0.55, -box.y * 0.45)
	add_child(lantern)
	add_orbiters(["moth", "moth", "moth", "moth", "moth", "moth", "moth", "moth", "page", "page", "page"], 48.0, 1.7, 0.7)


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if info.element in ["frost", "tide"]:
		_cold_hits += 1


func enrage_check() -> bool:
	return _cold_hits >= 20


func _lantern_pos() -> Vector2:
	return lantern.global_position


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	lantern.position = Vector2(-facing * box.x * 0.55, -box.y * 0.45 + sin(fight_time * 3.0) * 2.0)
	lantern.rotation = sin(fight_time * 2.0) * 0.2
	lantern.visible = not hidden_body
	lantern.modulate = Color(0.35, 0.3, 0.3) if _lantern_out else Color(1.3, 1.2, 1.0)
	light_tiles = 2.0 if _lantern_out else 7.0
	if _bursts > 0:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_burst_t = 0.4
			_bursts -= 1
			for k in int(S("ember_bolts", "per", 3)):
				shoot(_lantern_pos(), aim(_lantern_pos(), 300.0, (k - 1) * 8.0), dmg_of("ember_bolts"), "ember", "ignited", {"owner": "_shared", "size": 1.4, "glow": true, "color": Color(1.0, 0.55, 0.15)})
			sfx("projectile")


func tick_drift(delta: float) -> void:
	if global_position.distance_to(_drift_to) < TILE or t < delta * 1.5:
		var side: float = -signf(pdx()) if pdx() != 0.0 else 1.0
		_drift_to = ppos() + Vector2(side * 10.0 * TILE + _rng.randf_range(-3, 3) * TILE, -_rng.randf_range(2.0, 5.0) * TILE)
	fly_to(_drift_to, 6 * TILE, delta, 2.0)
	face_player()


func on_ember_bolts() -> void:
	_bursts = int(S("ember_bolts", "bursts", 3))
	_burst_t = 0.0


func tele_lantern_sweep() -> void:
	velocity *= 0.2
	sfx("spell")
	lantern.scale = Vector2(1.4, 1.4)


func on_lantern_sweep() -> void:
	lantern.scale = Vector2.ONE
	var sweep: float = deg_to_rad(float(S("lantern_sweep", "sweep", 90)))
	var base: float = (pcenter() - _lantern_pos()).angle()
	var h: BossHazard = beam(_lantern_pos(), base - sweep * 0.5, 22 * TILE, 10.0, float(S("lantern_sweep", "dur", 1.5)), float(S("lantern_sweep", "tick", 0.25)), dmg_of("lantern_sweep"), sweep, "ignited")
	h.color = Color(1.0, 0.85, 0.5)


func tick_lantern_sweep(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, minf(4.0 * delta, 1.0))


func on_moth_swarm() -> void:
	sfx("summon")
	var sent: int = 0
	for i in orbiters.size():
		if String(orbiters[i]["part"]) != "moth" or not bool(orbiters[i]["alive"]) or sent >= int(S("moth_swarm", "count", 8)):
			continue
		var from: Vector2 = orbiter_pos(i)
		var p: Projectile = launch_orbiter(i, (from - center()).normalized() * 120.0, dmg_of("moth_swarm"), "smoke_blind",
				{"life": float(S("moth_swarm", "dur", 4.0)), "tiles": false, "explode": 1.5 * TILE, "color": Color(1.0, 0.6, 0.2), "glow": true, "regrow": 6.0})
		if p != null:
			p.homing = 1.1
			p.upright = true
		sent += 1


func tele_pillar_step() -> void:
	_marking = true
	var side: float = -signf(pdx()) if pdx() != 0.0 else 1.0
	_mark = ppos() + Vector2(side * _rng.randf_range(6.0, 11.0) * TILE, -3.0 * TILE)
	if Combat.box_hits(Rect2(_mark - Vector2(box.x * 0.5, box.y), box)):
		_mark = ppos() + Vector2(0, -5.0 * TILE)
	sfx("spell")


func on_pillar_step() -> void:
	_marking = false
	var h: BossHazard = pillar_at(global_position.x, 2.0, 6.0, 0.0, dmg_of("pillar_step"), "ignited", 1.0)
	h.color = Color(1.0, 0.5, 0.15)
	Combat.spawn_burst(center(), Color(1.0, 0.6, 0.2), 30, 180.0)
	global_position = _mark
	velocity = Vector2.ZERO
	Combat.spawn_burst(center(), Color(1.0, 0.6, 0.2), 30, 180.0)
	sfx("aoe")


func on_page_rain() -> void:
	sfx("spell")
	var n: int = int(S("page_rain", "count", 10))
	for k in n:
		var x: float = ppos().x + (k - (n - 1) * 0.5) * 2.2 * TILE + _rng.randf_range(-10, 10)
		var h: BossHazard = drop_at(x, 0.4 + k * 0.22, dmg_of("page_rain"), "page", "ignited")
		h.speed = 170.0
		h.tex_scale = 1.6
		h.color = Color(1.0, 0.6, 0.2)


func on_magma_vents() -> void:
	sfx("aoe")
	var n: int = int(S("magma_vents", "count", 4))
	for k in n:
		var x: float = ppos().x + (k - (n - 1) * 0.5) * 3.0 * TILE
		var h: BossHazard = pillar_at(x, 1.5, 5.0, float(S("magma_vents", "tele", 0.8)), dmg_of("magma_vents"), "ignited", float(S("magma_vents", "dur", 0.6)))
		h.color = Color(1.0, 0.4, 0.05)


func tele_burnout() -> void:
	sfx("roar")


func on_burnout() -> void:
	_lantern_out = true
	Bosses.darkness(0.75, float(S("burnout", "dur", 4.0)) + 0.5)
	_burn_t = 0.0


func tick_burnout(delta: float) -> void:
	var a: float = fight_time * 1.3
	fly_to(ppos() + Vector2(cos(a) * 9.0 * TILE, -4.0 * TILE + sin(a * 2.0) * 2.0 * TILE), 10 * TILE, delta, 3.0)
	_burn_t -= delta
	if _burn_t <= 0.0:
		_burn_t = float(S("burnout", "rate", 0.33))
		shoot(center(), aim(center(), 280.0), dmg_of("burnout"), "ember", "ignited", {"owner": "_shared", "size": 1.4, "glow": true, "color": Color(1.0, 0.55, 0.15)})


func end_burnout() -> void:
	_lantern_out = false


func draw_fx(ci: Node2D) -> void:
	if _marking:
		var p: Vector2 = ci.to_local(_mark)
		ci.draw_arc(p + Vector2(0, -box.y * 0.5), 18.0 + 4.0 * sin(anim_t * 20.0), 0.0, TAU, 24, Color(1.0, 0.6, 0.2, 0.7), 2.0)


func flips() -> bool:
	return true
