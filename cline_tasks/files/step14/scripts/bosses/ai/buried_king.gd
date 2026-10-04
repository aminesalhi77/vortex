extends Boss
## 1 · The Buried King — ground bruiser, Stonebeds. Art parts used in the fight:
## crown (thrown like a boomerang in Crown Toss), bone (Bone Scatter shards and,
## in phase 2, a ring of bones circling him that he flings while he stalks),
## courtier (risen in Raise the Court).

var _charge_x0: float = 0.0
var _stun: float = 0.0
var _crown_out: Projectile = null
var _bone_throw: float = 2.5
var _quake_t: float = 6.0


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(0.95, 0.45, 0.2, 0.55)
	glow_radius = 56.0
	light_color = Color(1.0, 0.45, 0.25)
	light_tiles = 4.0
	leash_tiles = 40.0
	enrage_time = 180.0
	orbit_regrow = 3.0


func on_phase(p: int) -> void:
	if p == 2:
		add_orbiters(["bone", "bone", "bone", "bone", "bone"], 58.0, 1.6, 0.5)


func on_enrage() -> void:
	Combat.spawn_burst(home, Color(0.6, 0.55, 0.5), 30, 200.0)


# ---------------------------------------------------------------- states

func tick_stalk(delta: float) -> void:
	if _stun > 0.0:
		_stun -= delta
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		if _stun <= 0.0:
			health.damage_mult = 1.0
		return
	walk_to_x(ppos().x, walk_speed, delta)
	if not orbiters.is_empty():
		_bone_throw -= delta
		if _bone_throw <= 0.0 and pdist() < 18 * TILE:
			_bone_throw = 2.2
			var i: int = pick_orbiter()
			if i >= 0:
				launch_orbiter(i, aim(orbiter_pos(i), 260.0), int(S("bone_scatter", "bone_dmg", 14)), "", {"gravity": 120.0})
				sfx("projectile")
	if enraged:
		_quake_t -= delta
		if _quake_t <= 0.0:
			_quake_t = 6.0
			_quake(3)


func tele_grave_sweep() -> void:
	face_player()
	velocity.x = 0.0


func on_grave_sweep() -> void:
	sfx("melee")
	var r: float = float(S("grave_sweep", "radius", 64))
	melee_arc(r, float(S("grave_sweep", "arc", 180)), dmg_of("grave_sweep"), 300.0, "crowns_tithe")
	Combat.spawn_ring(center() + Vector2(facing * 20.0, 0.0), r, Color(0.9, 0.85, 0.7), 0.25)
	for i in 6:
		var a: float = (0.0 if facing > 0 else PI) + (i - 2.5) * 0.45
		Combat.spawn_burst(center() + Vector2.from_angle(a) * r * 0.8, Color(0.85, 0.8, 0.65), 3, 60.0)


func tele_charge() -> void:
	face_player()
	velocity.x = -facing * 40.0
	sfx("roar")


func on_charge() -> void:
	_charge_x0 = global_position.x
	sfx("melee")


func tick_charge(delta: float) -> void:
	if t > duration():
		return
	var spd: float = float(S("charge", "speed", 192)) * 1.4
	velocity.x = facing * spd * speed_mult
	if fmod(t, 0.1) < delta:
		Combat.spawn_burst(global_position + Vector2(-facing * box.x * 0.4, -4.0), Color(0.55, 0.5, 0.45), 4, 70.0)
	if player_in_rect(hurt_rect().grow(6.0)):
		hurt_player(dmg_of("charge"), Vector2(facing * 420.0, -260.0), "gravebound")
	var far: bool = absf(global_position.x - _charge_x0) > float(S("charge", "max_tiles", 14)) * TILE
	if far or (on_floor and Combat.is_solid_px(global_position + Vector2(facing * (box.x * 0.5 + 4.0), -box.y * 0.5))):
		if not far:
			Bosses.shake(7.0, 0.4)
			Combat.spawn_burst(global_position + Vector2(facing * box.x * 0.5, -box.y * 0.5), Color(0.6, 0.55, 0.5), 18, 160.0)
		_stun = float(S("charge", "self_stun", 1.0))
		health.damage_mult = 1.25
		finish()


func end_charge() -> void:
	velocity.x = 0.0


func tele_bone_scatter() -> void:
	velocity.x = 0.0
	squash = Vector2(0.9, 1.12)


func on_bone_scatter() -> void:
	sfx("aoe")
	Bosses.shake(6.0, 0.35)
	Bosses.fx_flash(Color(1.0, 0.95, 0.75), 0.08)
	var tiles: float = float(S("bone_scatter", "wave_tiles", 8))
	shockwave(global_position.x, 1.0, tiles, dmg_of("bone_scatter"), "gravebound")
	shockwave(global_position.x, -1.0, tiles, dmg_of("bone_scatter"), "gravebound")
	var n: int = int(S("bone_scatter", "bones", 6))
	for i in n:
		var a: float = -PI * 0.5 + (i - (n - 1) * 0.5) * 0.32
		shoot(center() + Vector2(0, -20), Vector2.from_angle(a) * 300.0, int(S("bone_scatter", "bone_dmg", 14)), "bone", "", {"gravity": 600.0, "life": 2.5})


func on_royal_guard() -> void:
	face_player()
	velocity.x = 0.0
	health.guard_front = float(S("royal_guard", "block", 0.8))
	health.guard_reflect = float(S("royal_guard", "reflect", 0.3))
	glow_color = Color(1.0, 0.85, 0.35, 0.7)
	sfx("spell")


func tick_royal_guard(_delta: float) -> void:
	face_player()


func end_royal_guard() -> void:
	health.guard_front = 0.0
	health.guard_reflect = 0.0
	glow_color = Color(0.95, 0.45, 0.2, 0.55)


func tele_grave_grasp() -> void:
	velocity.x = 0.0


func on_grave_grasp() -> void:
	sfx("spell")
	var n: int = int(S("grave_grasp", "columns", 3))
	for i in n:
		var x: float = ppos().x + (i - (n - 1) * 0.5) * 3.0 * TILE
		var h: BossHazard = pillar_at(x, 1.5, 3.0, 0.55, dmg_of("grave_grasp"), "gravebound", 0.45)
		h.color = Color(0.75, 0.8, 0.6)


func tele_crown_toss() -> void:
	face_player()
	velocity.x = 0.0


func on_crown_toss() -> void:
	sfx("projectile")
	var from: Vector2 = global_position + Vector2(0, -box.y + 6)
	var range_px: float = float(S("crown_toss", "range_tiles", 16)) * TILE
	var v: Vector2 = aim(from, range_px / 0.9)
	_crown_out = shoot(from, v, dmg_of("crown_toss"), "crown", "crowns_tithe", {"tiles": false, "radius": 10.0, "glow": true, "color": Color(1.0, 0.85, 0.3)})
	_crown_out.returns_to = self
	_crown_out.lifetime = 1.1
	health.damage_mult = 1.0 + float(S("crown_toss", "vuln", 0.2))
	say("hit", 1)


func tick_crown_toss(delta: float) -> void:
	walk_to_x(ppos().x, walk_speed * 0.5, delta)
	if _crown_out != null and not is_instance_valid(_crown_out):
		_crown_out = null
		health.damage_mult = 1.0
		hold = false
	elif _crown_out != null:
		hold = true
		Bosses.light_at("king_crown", _crown_out.global_position, Color(1.0, 0.8, 0.3), 3.0)


func end_crown_toss() -> void:
	health.damage_mult = 1.0
	Bosses.clear_light("king_crown")


func tele_raise_court() -> void:
	velocity.x = 0.0
	sfx("roar")


func on_raise_court() -> void:
	sfx("summon")
	var n: int = mini(int(S("raise_court", "count", 2)), int(S("raise_court", "max_alive", 4)) - alive_minions())
	for i in n:
		var x: float = global_position.x + (-1.0 if i % 2 == 0 else 1.0) * (3 + i) * TILE
		var y: float = floor_y_at(x, global_position.y - 3 * TILE, 10)
		summon("courtier", Vector2(x, y), int(S("raise_court", "minion_hp", 60)), dmg_of("raise_court"), "walk", {"speed": 55.0, "fx": "crowns_tithe"})
		pillar_at(x, 2.0, 1.0, 0.0, 0, "", 0.3)


func tele_throne_quake() -> void:
	velocity.x = 0.0
	squash = Vector2(1.1, 0.88)
	Bosses.shake(2.0, float(st.get("tele", 1.2)))


func on_throne_quake() -> void:
	_quake(int(S("throne_quake", "columns", 5)))


func _quake(n: int) -> void:
	sfx("aoe")
	Bosses.shake(9.0, 0.8)
	for i in n:
		var x: float = ppos().x + (i - (n - 1) * 0.5) * 2.5 * TILE + _rng.randf_range(-8.0, 8.0)
		drop_at(x, 0.6 + i * 0.08, dmg_of("throne_quake"), "rock", "", "_shared")


func on_death() -> void:
	if _crown_out != null and is_instance_valid(_crown_out):
		_crown_out.queue_free()
	Bosses.clear_light("king_crown")
