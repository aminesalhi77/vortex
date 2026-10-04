extends Boss
## 2 · The Choir — three flying singers (Cantor, Alto, Basso) that share one life
## bar. Each singer is a BossPart cut from the art; their damage goes to the
## Choir's HP. Art particles: the crystal shards circling the trio are the
## ammunition of Shard Volley (they leave the ring and regrow); shardlings are
## Basso's brood; the Cantor's halo is the Halo Pulse ring.

const SINGERS := ["cantor", "alto", "basso"]
const COLORS := {"cantor": Color(1.0, 0.95, 0.7), "alto": Color(0.55, 0.9, 1.0), "basso": Color(0.85, 0.6, 1.0)}

var singers: Dictionary = {}        # name -> BossPart
var dead_singers: Array = []
var _orbit_a: float = 0.0
var _aim: Vector2 = Vector2.ZERO
var _aim_from: Vector2 = Vector2.ZERO
var _aiming: bool = false
var _tri_hit: float = 0.0
var _tri_a: float = 0.0
var _tri_on: bool = false
var _hunt: Dictionary = {}


func setup_boss() -> void:
	mode = "fly"
	targetable = false
	contact_on = false
	glow_color = Color(0.6, 0.9, 1.0, 0.25)
	glow_radius = 40.0
	light_color = Color(0.6, 0.9, 1.0)
	light_tiles = 4.0
	box = Vector2(40, 40)
	enrage_time = 240.0
	leash_tiles = 70.0
	orbit_regrow = 3.5
	var per: int = int(health.max_hp / 3.0) + 1
	for n: String in SINGERS:
		_make_singer(n, per)
	add_orbiters(["shard", "shard", "shard", "shard", "shard", "shard", "shard"], 34.0, 2.2, 0.8)


func _make_singer(n: String, hp: int) -> void:
	var p: BossPart = add_part(n, global_position, hp, true, n)
	p.tint = Color.WHITE
	p.glow_color = Color(COLORS[n], 0.35)
	p.bob = 2.0
	p.contact = int(stat("contact", 22))
	p.contact_fx = "resonance"
	singers[n] = p


func singer(n: String) -> BossPart:
	var p: Variant = singers.get(n, null)
	if p != null and is_instance_valid(p) and not (p as BossPart).health.dead:
		return p
	return null


func spos(n: String) -> Vector2:
	var p: BossPart = singer(n)
	return p.global_position if p != null else center()


func enrage_check() -> bool:
	var d: int = Bosses.player_depth()
	if Bosses.test_mode:
		return false
	return d < 100 or d > 200


func on_phase(p: int) -> void:
	if p == 3:
		speed_mult *= 1.2


# ---------------------------------------------------------------- movement of the trio

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	_orbit_a += delta * (1.4 if phase < 3 else 2.2) * speed_mult
	var hover: Vector2 = Vector2(ppos().x, floor_y_at(ppos().x, ppos().y - 2 * TILE, 12) - 8 * TILE)
	if phase == 1 or state == "triangle_crescendo":
		fly_to(hover, 7 * TILE, delta, 3.0)
	else:
		fly_to(hover + Vector2(sin(fight_time * 0.6) * 5 * TILE, 0), 9 * TILE, delta, 2.0)
	var r: float = 5.0 * TILE
	if state == "triangle_crescendo" and not telegraphing:
		r = lerpf(5.0, 7.0, minf(t / 0.6, 1.0)) * TILE
	var i: int = 0
	for n: String in SINGERS:
		var p: BossPart = singer(n)
		if p == null:
			i += 1
			continue
		var a: float = (_tri_a if state == "triangle_crescendo" else _orbit_a) + TAU * i / 3.0
		var want: Vector2 = global_position + Vector2(cos(a) * r, sin(a) * r * (0.55 if state != "triangle_crescendo" else 1.0))
		if phase >= 2 and state != "triangle_crescendo":
			# Harmony: each hunts on its own around the player
			var off: Vector2 = Vector2.from_angle(fight_time * 0.9 + i * 2.1) * (6.0 + i) * TILE
			want = pcenter() + off * Vector2(1.0, 0.6) + Vector2(0, -3 * TILE)
		p.global_position = p.global_position.lerp(want, minf(delta * (5.0 if phase == 1 else 2.2), 1.0))
		p.flip = p.global_position.x < ppos().x
		Bosses.light_at("choir_" + n, p.global_position, COLORS[n], 5.0, 0.8)
		i += 1


# ---------------------------------------------------------------- states

func tele_halo_pulse() -> void:
	var p: BossPart = singer("cantor")
	if p != null:
		p.glow_color = Color(1, 0.95, 0.6, 0.9)
	sfx("spell")


func on_halo_pulse() -> void:
	var from: Vector2 = spos("cantor") if singer("cantor") != null else center()
	ring(from, float(S("halo_pulse", "radius_tiles", 14)), 1.0, dmg_of("halo_pulse"), int(S("halo_pulse", "gaps", 2)), "resonance")
	Bosses.fx_flash(Color(1, 0.95, 0.75), 0.06)
	var p: BossPart = singer("cantor")
	if p != null:
		p.glow_color = Color(COLORS["cantor"], 0.35)


func tele_prism_beam() -> void:
	_aiming = true
	sfx("spell")


func tele_tick_prism_beam(_delta: float) -> void:
	_aim_from = spos("alto")
	if tele_left > 0.3:
		_aim = pcenter()


func on_prism_beam() -> void:
	_aiming = false
	var from: Vector2 = spos("alto")
	var ang: float = (_aim - from).angle()
	var h: BossHazard = beam(from, ang, 34 * TILE, 8.0, float(S("prism_beam", "dur", 0.6)), float(S("prism_beam", "tick", 0.2)), dmg_of("prism_beam"), 0.0, "resonance")
	h.color = Color(0.6, 0.95, 1.0)
	sfx("projectile")


func tele_shard_volley() -> void:
	sfx("spell")


func on_shard_volley() -> void:
	var n: int = int(S("shard_volley", "count", 5))
	var spread: float = float(S("shard_volley", "spread", 20))
	var spd: float = float(S("shard_volley", "speed", 224))
	var from: Vector2 = spos("basso")
	for k in n:
		var a: float = (pcenter() - from).angle() + deg_to_rad((k - (n - 1) * 0.5) * spread / maxf(n - 1, 1) * 2.0)
		var i: int = pick_orbiter()
		if i >= 0:
			launch_orbiter(i, Vector2.from_angle(a) * spd, dmg_of("shard_volley"), "resonance", {"color": COLORS["basso"]})
		else:
			shoot(from, Vector2.from_angle(a) * spd, dmg_of("shard_volley"), "shard", "resonance", {"color": COLORS["basso"]})
	sfx("projectile")


func tele_chord() -> void:
	for n: String in SINGERS:
		var p: BossPart = singer(n)
		if p != null:
			p.glow_color = Color(COLORS[n], 0.9)
	sfx("roar")


func on_chord() -> void:
	Bosses.shake(4.0, 0.3)
	var target: Vector2 = pcenter()
	for n: String in SINGERS:
		if singer(n) == null:
			continue
		var from: Vector2 = spos(n)
		var pr: Projectile = shoot(from, (target - from).normalized() * 200.0, dmg_of("chord"), "note", "dissonance", {"owner": "_shared", "size": 2.2, "radius": 9.0, "color": COLORS[n], "glow": true, "tiles": false, "life": 3.0})
		pr.homing = 0.6
		var p: BossPart = singer(n)
		p.glow_color = Color(COLORS[n], 0.35)
	sfx("spell")


func on_shardling_brood() -> void:
	sfx("summon")
	var n: int = mini(int(S("shardling_brood", "count", 3)), int(S("shardling_brood", "max_alive", 6)) - alive_minions())
	var from: Vector2 = spos("basso")
	for k in n:
		var m: BossMinion = summon("shardling", from + Vector2((k - 1) * 12.0, 0), int(S("shardling_brood", "minion_hp", 40)), dmg_of("shardling_brood"), "hop", {"speed": 90.0, "fx": "resonance"})
		m.velocity = Vector2((k - 1) * 80.0, -100.0)


func on_triangle_crescendo() -> void:
	_tri_on = true
	sfx("roar")


func tick_triangle_crescendo(delta: float) -> void:
	_tri_a += float(S("triangle_crescendo", "spin", 1.4)) * delta * speed_mult
	_tri_hit -= delta
	if t < 0.6 or _tri_hit > 0.0:
		return
	var pts: Array = []
	for n: String in SINGERS:
		if singer(n) != null:
			pts.append(spos(n))
	for k in pts.size():
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % pts.size()]
		if pts.size() >= 2 and Combat.query_segment(a, b, 5.0, DamageInfo.Team.ENEMY).has(pc()):
			hurt_player(dmg_of("triangle_crescendo"), Vector2(0, -120), "resonance")
			_tri_hit = 0.35
			break


func end_triangle_crescendo() -> void:
	_tri_on = false


# ---------------------------------------------------------------- revive hymn

func on_part_destroyed(p: BossPart) -> void:
	if dead or not (p.tag in SINGERS):
		return
	dead_singers.append(p.tag)
	singers.erase(p.tag)
	Bosses.clear_light("choir_" + p.tag)
	sfx("hurt")
	if live_parts().size() > 0 and state != "revive":
		say("phase", 0)
		go("revive")


func on_revive() -> void:
	hold = true
	for n: String in SINGERS:
		var p: BossPart = singer(n)
		if p != null:
			p.glow_color = Color(1, 1, 1, 0.8)


func tick_revive(_delta: float) -> void:
	if fmod(t, 0.5) < get_physics_process_delta_time():
		for n: String in SINGERS:
			if singer(n) != null:
				Combat.spawn_burst(spos(n), COLORS[n], 4, 50.0)
	if live_parts().is_empty():
		dead_singers.clear()
		hold = false
		return
	if t >= float(S("revive", "window", 10.0)):
		for n: String in dead_singers:
			var per: int = int(health.max_hp / 3.0) + 1
			_make_singer(n, per)
			var np: BossPart = singer(n)
			np.global_position = center()
			np.health.hp = per / 2
			Combat.spawn_ring(center(), 60.0, COLORS[n], 0.5)
		dead_singers.clear()
		say("revive")
		hold = false


func end_revive() -> void:
	for n: String in SINGERS:
		var p: BossPart = singer(n)
		if p != null:
			p.glow_color = Color(COLORS[n], 0.35)


func draw_fx(ci: Node2D) -> void:
	if _aiming and telegraphing:
		var a: Vector2 = ci.to_local(_aim_from)
		var b: Vector2 = ci.to_local(_aim_from + (_aim - _aim_from).normalized() * 34 * TILE)
		ci.draw_line(a, b, Color(0.6, 0.95, 1.0, 0.35 + 0.3 * sin(anim_t * 30.0)), 1.0)
	if _tri_on:
		var pts: Array = []
		for n: String in SINGERS:
			if singer(n) != null:
				pts.append(ci.to_local(spos(n)))
		if pts.size() >= 2:
			for k in pts.size():
				var c := Color(0.75, 0.95, 1.0, 0.85) if t > 0.6 else Color(0.75, 0.95, 1.0, 0.3)
				ci.draw_line(pts[k], pts[(k + 1) % pts.size()], c, 3.0 if t > 0.6 else 1.0)
				ci.draw_line(pts[k], pts[(k + 1) % pts.size()], Color(1, 1, 1, 0.8), 1.0)


func flips() -> bool:
	return false


func on_death() -> void:
	for n: String in SINGERS:
		Bosses.clear_light("choir_" + n)
