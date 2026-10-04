extends Boss
## 9 · The First Visitor — the one who came before you; it fights in YOUR class.
## Art parts in the fight: the great ring behind it turns slowly and opens into
## the Arrival portal; the seven trophies it took from earlier heroes (crown,
## banner, helmet, blades, sword, dagger) orbit it — Trophy Throw hurls them,
## Blade Ring spins them out to 4 tiles; star orbs are Starfinger's fans.

const TROPHIES := ["trophy_sword", "trophy_helmet", "trophy_banner", "trophy_crown", "trophy_blade", "trophy_dagger", "trophy_broken_blade"]
const ECHOES := ["grave_grasp", "halo_pulse", "rot_breath", "molten_charge", "spear_dive"]

var ring_sprite: Sprite2D
var _cls: String = "warrior"
var _echo_i: int = 0
var _throw_i: int = 0
var _blade_ring: bool = false
var _blade_hit: float = 0.0
var _weapon: String = ""
var _weapon_t: float = 0.0
var _swap_glow: bool = false
var _dash_dir: float = 0.0
var _dash_trail: float = 0.0


func setup_boss() -> void:
	mode = "fly"
	glow_color = Color(0.65, 0.4, 1.0, 0.5)
	glow_radius = 60.0
	light_color = Color(0.7, 0.45, 1.0)
	light_tiles = 6.0
	leash_tiles = 50.0
	enrage_time = 99999.0
	orbit_regrow = 5.0
	ring_sprite = Sprite2D.new()
	ring_sprite.texture = BossData.sprite(id, "ring")
	ring_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring_sprite.z_index = -2
	ring_sprite.position = Vector2(0, -box.y * 0.55)
	ring_sprite.modulate = Color(1, 1, 1, 0.85)
	add_child(ring_sprite)
	add_orbiters(TROPHIES, 52.0, 0.8, 0.5)
	_cls = Bosses._player_class()


func on_hit_player(dealt: int) -> void:
	super.on_hit_player(dealt)
	Bosses.status_apply("hollowing", self)


func enrage_check() -> bool:
	var inv: PlayerInventory = Bosses.inventory()
	if inv == null:
		return false
	var slot: Variant = inv.get_hotbar_selected()
	var held: String = String((slot as Dictionary)["item_id"]) if slot != null else ""
	if held != _weapon:
		_weapon = held
		_weapon_t = 0.0
	_weapon_t += get_physics_process_delta_time()
	return held != "" and _weapon_t > 60.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	ring_sprite.rotation += delta * (0.3 if state != "arrival" else 3.0)
	var open: float = 1.25 if state == "arrival" else 1.0
	ring_sprite.scale = ring_sprite.scale.lerp(Vector2.ONE * open, minf(delta * 4.0, 1.0))
	ring_sprite.visible = not hidden_body
	if fmod(fight_time, 2.0) < delta:
		_cls = Bosses._player_class()
		light_color = {"warrior": Color(1.0, 0.45, 0.4), "ranger": Color(0.5, 1.0, 0.5), "mage": Color(0.6, 0.5, 1.0), "summoner": Color(1.0, 0.8, 0.4)}.get(_cls, Color(0.7, 0.45, 1.0))
	if _blade_ring:
		_blade_hit -= delta
		for i in orbiters.size():
			if bool(orbiters[i]["alive"]) and _blade_hit <= 0.0 and player_in_circle(orbiter_pos(i), 10.0):
				hurt_player(dmg_of("blade_ring"), (pcenter() - center()).normalized() * 200.0, "")
				_blade_hit = 0.4


func _want_dist() -> float:
	return {"warrior": 2.0, "ranger": 12.0, "mage": 9.0, "summoner": 10.0}.get(_cls, 8.0) * TILE


func tick_drift(delta: float) -> void:
	var side: float = -signf(pdx()) if pdx() != 0.0 else 1.0
	var want: Vector2 = pcenter() + Vector2(side * _want_dist(), -2.0 * TILE)
	fly_to(want, 9 * TILE, delta, 3.0)
	face_player()


# ---------------------------------------------------------------- class mirror

func tele_mirror_strike() -> void:
	face_player()
	velocity *= 0.3
	sfx("spell")


func on_mirror_strike() -> void:
	match _cls:
		"warrior":
			var to: Vector2 = ppos() + Vector2(-signf(pdx()) * 1.5 * TILE, 0)
			Combat.spawn_burst(center(), glow_color, 14, 120.0)
			global_position = to
			face_player()
			Combat.spawn_burst(center(), glow_color, 14, 120.0)
			sfx("melee")
			melee_arc(56.0, 200.0, dmg_of("mirror_strike"), 300.0, "forgotten_slot")
		"ranger":
			sfx("projectile")
			for k in 3:
				shoot(center(), aim(center(), 330.0, (k - 1) * 10.0), 44, "star_orb", "forgotten_slot", {"color": Color(0.6, 1.0, 0.6), "glow": true})
		"mage":
			sfx("spell")
			var p: Projectile = shoot(center(), aim(center(), 170.0), dmg_of("mirror_strike"), "star_orb", "forgotten_slot", {"size": 2.4, "radius": 9.0, "explode": 2.5 * TILE, "life": 2.5, "tiles": true, "color": Color(0.6, 0.4, 1.0), "glow": true})
			p.homing = 0.5
		_:
			sfx("summon")
			for k in 2:
				var w: BossMinion = summon("star_orb", center() + Vector2((k * 2 - 1) * 20.0, 0), 30, 30, "fly", {"speed": 120.0, "life": 7.0, "fx": "forgotten_slot", "tint": Color(0.8, 0.6, 1.0)})
				w.glow = true


func on_trophy_throw() -> void:
	sfx("projectile")
	var kinds: Array = ["trophy_sword", "trophy_helmet", "trophy_banner", "trophy_crown"]
	var kind: String = kinds[_throw_i % kinds.size()]
	_throw_i += 1
	var idx: int = -1
	for i in orbiters.size():
		if String(orbiters[i]["part"]) == kind and bool(orbiters[i]["alive"]):
			idx = i
	if idx < 0:
		idx = pick_orbiter()
	if idx < 0:
		return
	var from: Vector2 = orbiter_pos(idx)
	match kind:
		"trophy_sword":
			launch_orbiter(idx, aim(from, 420.0), 44, "forgotten_slot", {"tiles": false, "life": 2.0})
		"trophy_helmet":
			var o: Dictionary = orbiters[idx]
			o["alive"] = false
			o["regrow"] = orbit_regrow
			(o["spr"] as Sprite2D).visible = false
			bouncer(from, aim(from, 260.0) + Vector2(0, -120), 40, "trophy_helmet", 3, "", {"life": 1.8, "radius": 8.0})
		"trophy_banner":
			launch_orbiter(idx, Vector2(signf(pdx()) * 60.0, 300.0), 0, "", {"life": 0.6, "tiles": true})
			var fy: float = floor_y_at(from.x, from.y, 20)
			var h: BossHazard = shockwave(from.x, signf(pdx()), 18.0, 40, "", 240.0, 18.0)
			h.global_position.y = fy
			h.color = Color(0.75, 0.5, 1.0)
		_:
			var p: Projectile = launch_orbiter(idx, aim(from, 300.0), 38, "forgotten_slot", {"tiles": false, "radius": 9.0})
			if p != null:
				p.returns_to = self
				p.lifetime = 1.2


func on_starfinger() -> void:
	sfx("projectile")
	var n: int = int(S("starfinger", "count", 10))
	for hand in 2:
		var from: Vector2 = center() + Vector2((hand * 2 - 1) * box.x * 0.5, -10.0)
		for k in n / 2:
			var a: float = (pcenter() - from).angle() + (k - (n / 2 - 1) * 0.5) * 0.16 + (hand * 2 - 1) * 0.08
			shoot(from, Vector2.from_angle(a) * 240.0, dmg_of("starfinger"), "star_orb", "", {"color": Color(0.85, 0.75, 1.0), "glow": true, "tiles": false, "life": 3.0})


# ---------------------------------------------------------------- echo: other bosses' signatures

func tele_echo() -> void:
	velocity *= 0.2
	sfx("spell")
	glow_color = Color(1, 1, 1, 0.8)


func on_echo() -> void:
	glow_color = Color(0.65, 0.4, 1.0, 0.5)
	var e: String = ECHOES[_echo_i % ECHOES.size()]
	_echo_i += 1
	match e:
		"grave_grasp":
			for k in 3:
				var h: BossHazard = pillar_at(ppos().x + (k - 1) * 3 * TILE, 1.5, 3.0, 0.5, 40, "gravebound", 0.45)
				h.color = Color(0.75, 0.8, 0.6)
		"halo_pulse":
			ring(center(), 14.0, 1.0, 44, 2, "resonance")
		"rot_breath":
			for k in 3:
				hazard("circle", {"pos": pcenter() + Vector2((k - 1) * 2.5 * TILE, 0), "radius": 1.6 * TILE, "tele": 0.4, "active": 1.5, "tick": 0.25, "dmg": 12, "fx": "rot_bloom", "color": Color(0.6, 0.85, 0.3)})
		"molten_charge":
			_dash_dir = signf(pdx()) if pdx() != 0.0 else 1.0
			global_position.y = ppos().y - 4.0
			velocity = Vector2(_dash_dir * 300.0, 0)
			_dash_trail = 0.0
			hold = true
		_:
			velocity = (pcenter() - center()).normalized() * 400.0
			hold = true
	say("taunt")


func tick_echo(delta: float) -> void:
	if not hold:
		return
	if player_in_rect(hurt_rect().grow(4.0)):
		hurt_player(50 if _dash_dir != 0.0 else 52, velocity.normalized() * 300.0, "cinderbrand" if _dash_dir != 0.0 else "frostbite")
	if _dash_dir != 0.0:
		_dash_trail -= delta
		if _dash_trail <= 0.0:
			_dash_trail = 0.15
			var fy: float = floor_y_at(global_position.x, global_position.y - TILE, 6)
			zone_rect(Rect2(global_position.x - 10.0, fy - 5.0, 20.0, 5.0), 0.0, 4, "molten_weight", 3.0, 0.5)
	if t > 1.2 or Combat.is_solid_px(center() + velocity.normalized() * box.x * 0.6):
		velocity = Vector2.ZERO
		_dash_dir = 0.0
		hold = false
		finish()


# ---------------------------------------------------------------- phase 3/4

func tele_place_swap() -> void:
	_swap_glow = true
	sfx("spell")


func on_place_swap() -> void:
	_swap_glow = false
	var me: Vector2 = global_position
	var p: Node2D = Bosses.player()
	if p == null:
		return
	var you: Vector2 = p.global_position
	if p.has_method("set_tile_pos"):
		p.call("set_tile_pos", Vector2(me.x / TILE, roundf(-me.y / TILE)))
	global_position = you
	Bosses.status_apply("mirror_mark", self)
	Bosses.fx_flash(Color(0.8, 0.6, 1.0), 0.12)
	Combat.spawn_burst(me, glow_color, 20, 140.0)
	Combat.spawn_burst(you, glow_color, 20, 140.0)


func on_blade_ring() -> void:
	_blade_ring = true
	sfx("melee")
	for o: Dictionary in orbiters:
		o["r_base"] = o["r"]
		o["r"] = 4.0 * TILE
		o["speed"] = 3.2
		o["ell"] = 1.0


func tick_blade_ring(delta: float) -> void:
	fly_to(pcenter() + Vector2(0, -TILE), 5 * TILE, delta, 1.5)


func end_blade_ring() -> void:
	_blade_ring = false
	for o: Dictionary in orbiters:
		o["r"] = o.get("r_base", 52.0)
		o["speed"] = 0.8
		o["ell"] = 0.5


func tele_arrival() -> void:
	velocity = Vector2.ZERO
	sfx("roar")


func on_arrival() -> void:
	pull_player(center(), 64.0 * 1.8, 2.0)
	Bosses.fx_flash(Color(0.5, 0.3, 0.9), 0.15)


func tick_arrival(delta: float) -> void:
	if t >= 2.0 and t - delta < 2.0:
		sfx("projectile")
		for k in 10:
			var p: Projectile = shoot(center(), Vector2.from_angle(TAU * k / 10.0) * 160.0, dmg_of("arrival"), "star_orb", "", {"color": Color(0.85, 0.7, 1.0), "glow": true, "tiles": false, "life": 4.0})
			p.homing = 1.4
	if t < 2.0 and fmod(t, 0.05) < delta:
		var a: float = _rng.randf() * TAU
		Combat.spawn_burst(center() + Vector2.from_angle(a) * 70.0, Color(0.7, 0.5, 1.0), 1, 10.0)


func draw_fx(ci: Node2D) -> void:
	if _swap_glow:
		var a: float = 0.4 + 0.4 * sin(anim_t * 25.0)
		ci.draw_rect(Rect2(ci.to_local(global_position - Vector2(box.x * 0.5, box.y)), box), Color(0.8, 0.6, 1.0, a), false, 2.0)
		var pr: Rect2 = pc().call("hurt_rect")
		ci.draw_rect(Rect2(ci.to_local(pr.position), pr.size), Color(0.8, 0.6, 1.0, a), false, 2.0)


func flips() -> bool:
	return true
