extends Boss
## O5 · The Tides of Vael — the mother of wrecks, swimming at the world's edge.
## Her art is a storm of wreckage and every piece is thrown: the ship's wheel
## rolls, the oar spins back like a boomerang, the boat breaks into planks, the
## anchor swings on its chain, the bell tolls, and the drowned masks home on you
## in Soul Masks. Sailors climb out as her Drowned Crew.

const WRECK := ["wheel", "oar", "boat"]

var _throw_i: int = 0
var _anchor_on: bool = false
var _anchor_a0: float = 0.0
var _anchor_sweep: float = 0.0
var _spout: Vector2 = Vector2.ZERO


func setup_boss() -> void:
	mode = "swim"
	glow_color = Color(0.5, 0.85, 0.85, 0.45)
	glow_radius = 80.0
	light_color = Color(0.55, 0.9, 0.9)
	light_tiles = 6.0
	leash_tiles = 30.0
	enrage_time = 99999.0
	orbit_regrow = 5.0
	add_orbiters(["wheel", "oar", "boat", "bell", "anchor", "mask", "mask", "mask"], 90.0, 0.7, 0.5)


func flips() -> bool:
	return true


func _find(part: String) -> int:
	for i in orbiters.size():
		if String(orbiters[i]["part"]) == part and bool(orbiters[i]["alive"]):
			return i
	return -1


func tick_surge(delta: float) -> void:
	var a: float = fight_time * 0.5
	var want: Vector2 = ppos() + Vector2(cos(a) * 9.0 * TILE, -2.5 * TILE + sin(a * 2.0) * 1.5 * TILE)
	fly_to(want, 7 * TILE, delta, 1.8)
	face_player()


func tele_anchor_swing() -> void:
	velocity *= 0.2
	sfx("spell")


func on_anchor_swing() -> void:
	sfx("melee")
	var r: float = float(S("anchor_swing", "radius_tiles", 8)) * TILE
	var side: float = signf(pdx()) if pdx() != 0.0 else 1.0
	# a pendulum under her: from one horizontal, down through the floor, to the other
	_anchor_a0 = PI if side > 0 else 0.0
	_anchor_sweep = -PI * side
	var h: BossHazard = beam(center(), _anchor_a0, r, 18.0, float(S("anchor_swing", "dur", 1.0)), 0.0, dmg_of("anchor_swing"), _anchor_sweep, "undertow")
	h.color = Color(0.6, 0.65, 0.7)
	_anchor_on = true
	var i: int = _find("anchor")
	if i >= 0:
		(orbiters[i]["spr"] as Sprite2D).visible = false
		orbiters[i]["alive"] = false
		orbiters[i]["regrow"] = float(S("anchor_swing", "dur", 1.0)) + 0.2


func tick_anchor_swing(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, minf(4.0 * delta, 1.0))


func end_anchor_swing() -> void:
	_anchor_on = false


func on_wreck_throw() -> void:
	sfx("projectile")
	var kind: String = WRECK[_throw_i % WRECK.size()]
	_throw_i += 1
	var i: int = _find(kind)
	var from: Vector2 = orbiter_pos(i) if i >= 0 else center()
	if i >= 0:
		orbiters[i]["alive"] = false
		orbiters[i]["regrow"] = orbit_regrow
		(orbiters[i]["spr"] as Sprite2D).visible = false
	match kind:
		"wheel":
			bouncer(from, Vector2(signf(pdx()) * 240.0, -80.0), dmg_of("wreck_throw"), "wheel", 6, "", {"life": 1.0, "radius": 9.0, "min_hop": 60.0, "bounce_k": 0.3})
		"oar":
			var p: Projectile = shoot(from, aim(from, 320.0), dmg_of("wreck_throw"), "oar", "", {"tiles": false, "radius": 9.0})
			p.returns_to = self
			p.lifetime = 1.2
		_:
			for k in 5:
				shoot(from, aim(from, 280.0, (k - 2) * 9.0), int(dmg_of("wreck_throw") * 0.6), "boat", "brine_soaked", {"size": 0.6, "radius": 5.0, "gravity": 200.0})


func tele_bell_toll() -> void:
	velocity *= 0.2
	sfx("spell")


func on_bell_toll() -> void:
	var i: int = _find("bell")
	var from: Vector2 = orbiter_pos(i) if i >= 0 else center()
	sfx("aoe")
	Bosses.shake(5.0, 0.4)
	var h: BossHazard = ring(from, float(S("bell_toll", "radius_tiles", 12)), float(S("bell_toll", "dur", 0.8)), dmg_of("bell_toll"), 0, "seasick")
	h.color = Color(0.85, 0.85, 0.6)
	h.width = 8.0


func can_start(s: String) -> bool:
	if s == "claw_snap":
		return pdist() < float(S("claw_snap", "reach_tiles", 4)) * TILE + box.x * 0.5
	return true


func on_claw_snap() -> void:
	sfx("melee")
	face_player()
	melee_arc(float(S("claw_snap", "reach_tiles", 4)) * TILE + box.x * 0.3, 180.0, dmg_of("claw_snap"), 260.0, "undertow")


func tele_tidal_wash() -> void:
	sfx("roar")
	Bosses.shake(2.0, 1.5)


func on_tidal_wash() -> void:
	sfx("aoe")
	var side: float = signf(pdx()) if pdx() != 0.0 else 1.0
	var x0: float = ppos().x - side * 20.0 * TILE
	var h: BossHazard = shockwave(x0, side, 40.0, dmg_of("tidal_wash"), "brine_soaked", float(S("tidal_wash", "speed", 224)), float(S("tidal_wash", "height_tiles", 3)) * TILE)
	h.global_position.y = floor_y_at(ppos().x, ppos().y - 2 * TILE, 8)
	h.rect.position.y = h.global_position.y - float(S("tidal_wash", "height_tiles", 3)) * TILE
	h.color = Color(0.3, 0.6, 0.85)
	h.kb = Vector2(side * 260.0, -140.0)


func on_drowned_crew() -> void:
	sfx("summon")
	var n: int = mini(int(S("drowned_crew", "count", 3)), int(S("drowned_crew", "max_alive", 6)) - alive_minions())
	for k in n:
		var x: float = ppos().x + (k - 1) * 4.0 * TILE + 6.0 * TILE * (1.0 if k % 2 == 0 else -1.0)
		var y: float = floor_y_at(x, ppos().y - 4 * TILE, 12)
		summon("sailor", Vector2(x, y), int(S("drowned_crew", "minion_hp", 140)), dmg_of("drowned_crew"), "walk", {"speed": 60.0, "fx": "brine_soaked"})


func on_soul_masks() -> void:
	sfx("spell")
	var n: int = int(S("soul_masks", "count", 6))
	for k in n:
		var i: int = _find("mask")
		var p: Projectile
		if i >= 0:
			p = launch_orbiter(i, Vector2.from_angle(TAU * k / n) * 140.0, dmg_of("soul_masks"), "seasick", {"tiles": false, "life": 4.0, "glow": true, "color": Color(0.6, 0.9, 0.9)})
		else:
			p = shoot(center(), Vector2.from_angle(TAU * k / n) * 140.0, dmg_of("soul_masks"), "mask", "seasick", {"tiles": false, "life": 4.0, "glow": true, "color": Color(0.6, 0.9, 0.9)})
		if p != null:
			p.homing = 1.6
			p.upright = true


func tele_waterspout() -> void:
	_spout = Vector2(ppos().x, floor_y_at(ppos().x, ppos().y - 2 * TILE, 8))
	var h: BossHazard = zone_circle(_spout + Vector2(0, -12), 1.5 * TILE, float(st.get("tele", 1.0)), 0, "", 0.05)
	h.color = Color(0.4, 0.75, 0.95)
	sfx("spell")


func on_waterspout() -> void:
	sfx("aoe")
	var r := Rect2(_spout.x - 1.5 * TILE, _spout.y - 9 * TILE, 3 * TILE, 9 * TILE)
	if player_in_rect(r):
		hurt_player(dmg_of("waterspout"), Vector2(0, -640.0), "brine_soaked")
	for k in 20:
		Combat.spawn_burst(Vector2(_spout.x + _rng.randf_range(-TILE, TILE), _spout.y - k * 0.45 * TILE), Color(0.6, 0.85, 1.0), 2, 60.0)


func draw_fx(ci: Node2D) -> void:
	if _anchor_on and not telegraphing:
		var r: float = float(S("anchor_swing", "radius_tiles", 8)) * TILE
		var a: float = _anchor_a0 + _anchor_sweep * clampf(t / maxf(duration(), 0.01), 0.0, 1.0)
		var c: Vector2 = ci.to_local(center())
		var tip: Vector2 = c + Vector2.from_angle(a) * r
		ci.draw_line(c, tip, Color(0.45, 0.45, 0.5, 0.9), 2.0)
		var tx: Texture2D = BossData.sprite(id, "anchor")
		if tx != null:
			ci.draw_set_transform(tip, a + PI * 0.5, Vector2(1.6, 1.6))
			ci.draw_texture(tx, -tx.get_size() * 0.5)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
