extends Boss
## 7 · The Frozen Vigil — flying duelist of the Tundra night. Art parts in the
## fight: the ice shards circling it are the ring it throws on every dive
## landing and the icicles of Icicle Rain; its spear is planted as a 300-HP
## turret in phase 3. Ice Pillars raise real snow walls for 5 s.

var _dive_dir: Vector2 = Vector2.ZERO
var _dive_from: Vector2 = Vector2.ZERO
var _diving: bool = false
var _dives_left: int = 0
var _aim_line: bool = false
var _turret: BossPart = null
var _turret_t: float = 1.0
var _gale_t: float = 0.0
var _night_t: float = 0.0
var _grasp_hit: bool = false


func setup_boss() -> void:
	mode = "fly"
	glow_color = Color(0.55, 0.85, 1.0, 0.5)
	glow_radius = 56.0
	light_color = Color(0.55, 0.8, 1.0)
	light_tiles = 4.0
	leash_tiles = 60.0
	enrage_time = 99999.0
	orbit_regrow = 3.0
	add_orbiters(["ice_shard", "ice_shard", "ice_shard", "ice_shard", "ice_shard", "ice_shard"], 44.0, 1.8, 0.5)


func enrage_check() -> bool:
	return not Bosses.test_mode and Bosses.hour() >= 18.0 and fight_time > 5.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	if _turret != null and is_instance_valid(_turret) and not _turret.health.dead:
		_turret_t -= delta
		Bosses.light_at("vigil_spear", _turret.global_position, Color(0.6, 0.9, 1.0), 3.0, 0.7)
		if _turret_t <= 0.0:
			_turret_t = float(S("spear_turret", "rate", 1.0))
			shoot(_turret.global_position, aim(_turret.global_position, 240.0), dmg_of("spear_turret"), "ice_shard", "frostbite", {"color": Color(0.7, 0.9, 1.0)})
	elif _turret != null:
		_turret = null
		Bosses.clear_light("vigil_spear")
	if phase >= 3:
		_night_t -= delta
		if _night_t <= 0.0:
			_night_t = 1.5
			Bosses.status_apply("long_night", self)


func _hover_point() -> Vector2:
	var h: float = float(S("hover", "height_tiles", 8)) * TILE
	return ppos() + Vector2(sin(fight_time * 0.8) * 6.0 * TILE, -h)


func tick_hover(delta: float) -> void:
	fly_to(_hover_point(), 10 * TILE, delta, 3.0)
	face_player()


# ---------------------------------------------------------------- dives

func tele_spear_dive() -> void:
	velocity *= 0.3
	_aim_line = true
	sfx("spell")


func tele_tick_spear_dive(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, minf(6.0 * delta, 1.0))
	if tele_left > 0.2:
		_dive_dir = (pcenter() - center()).normalized()
	face_player()


func on_spear_dive() -> void:
	_start_dive()


func _start_dive() -> void:
	_aim_line = false
	_diving = true
	_dive_from = global_position
	velocity = _dive_dir * float(S("spear_dive", "speed", 384)) * speed_mult
	sfx("melee")
	hold = true


func tick_spear_dive(delta: float) -> void:
	_tick_dive(delta)


func _tick_dive(_delta: float) -> void:
	if not _diving:
		return
	if player_in_rect(hurt_rect().grow(4.0)):
		hurt_player(dmg_of("spear_dive"), _dive_dir * 300.0 + Vector2(0, -150), "frostbite")
	var tip: Vector2 = global_position + _dive_dir * 6.0
	if Combat.is_solid_px(tip) or global_position.distance_to(_dive_from) > 26 * TILE:
		_land()


func _land() -> void:
	_diving = false
	velocity = Vector2.ZERO
	sfx("aoe")
	Bosses.shake(7.0, 0.35)
	var n: int = int(S("spear_dive", "shards", 6))
	var thrown: int = 0
	for i in orbiters.size():
		if thrown >= n:
			break
		if bool(orbiters[i]["alive"]):
			var a: float = PI + PI * thrown / maxf(n - 1, 1)
			launch_orbiter(i, Vector2.from_angle(a) * 220.0, int(S("spear_dive", "shard_dmg", 18)), "frostbite", {"gravity": 300.0, "color": Color(0.7, 0.9, 1.0)})
			thrown += 1
	for k in n - thrown:
		var a2: float = PI + PI * k / maxf(n - 1, 1)
		shoot(center(), Vector2.from_angle(a2) * 220.0, int(S("spear_dive", "shard_dmg", 18)), "ice_shard", "frostbite", {"gravity": 300.0})
	Combat.spawn_burst(global_position, Color(0.8, 0.95, 1.0), 20, 160.0)
	if state == "triple_dive" and _dives_left > 0:
		_dives_left -= 1
		_aim_line = true
		get_tree().create_timer(0.4, false).timeout.connect(_next_dive)
		return
	global_position.y -= 2.0
	hold = false
	finish()


func _next_dive() -> void:
	if not dead and state == "triple_dive":
		_dive_dir = (pcenter() - center()).normalized()
		_start_dive()


func tele_triple_dive() -> void:
	tele_spear_dive()


func tele_tick_triple_dive(delta: float) -> void:
	tele_tick_spear_dive(delta)


func on_triple_dive() -> void:
	_dives_left = int(S("triple_dive", "dives", 3)) - 1
	_start_dive()


func tick_triple_dive(delta: float) -> void:
	_tick_dive(delta)


# ---------------------------------------------------------------- weather

func on_icicle_rain() -> void:
	sfx("spell")
	var n: int = int(S("icicle_rain", "count", 8))
	for k in n:
		var x: float = ppos().x + (k - (n - 1) * 0.5) * 1.6 * TILE + _rng.randf_range(-6.0, 6.0)
		var h: BossHazard = drop_at(x, 0.5 + k * 0.07, dmg_of("icicle_rain"), "ice_shard", "frostbite")
		h.color = Color(0.7, 0.9, 1.0)
		h.tex_scale = 1.3


func tick_icicle_rain(delta: float) -> void:
	fly_to(_hover_point(), 8 * TILE, delta, 2.0)


func on_cape_gale() -> void:
	sfx("spell")
	_gale_t = 0.0
	push_player(Vector2(signf(pdx()) * float(S("cape_gale", "push", 64)) * 2.5, 0.0), float(S("cape_gale", "dur", 2.5)))


func tick_cape_gale(delta: float) -> void:
	velocity = velocity.lerp(Vector2.ZERO, minf(4.0 * delta, 1.0))
	_gale_t -= delta
	if _gale_t <= 0.0:
		_gale_t = 1.0
		hurt_player(0, Vector2.ZERO, "frostbite")
	if fmod(t, 0.05) < delta:
		var y: float = pcenter().y + _rng.randf_range(-3, 3) * TILE
		Combat.spawn_burst(Vector2(global_position.x, y), Color(0.9, 0.95, 1.0, 0.7), 2, 60.0)


func tele_frost_nova() -> void:
	velocity = Vector2.ZERO
	sfx("spell")


func on_frost_nova() -> void:
	sfx("aoe")
	Bosses.fx_flash(Color(0.75, 0.9, 1.0), 0.08)
	var h: BossHazard = ring(center(), float(S("frost_nova", "radius_tiles", 7)), 0.4, dmg_of("frost_nova"), 0, "frostbite")
	h.fx_stacks = 2
	h.color = Color(0.7, 0.9, 1.0)


func tele_ice_pillars() -> void:
	sfx("spell")


func on_ice_pillars() -> void:
	sfx("aoe")
	var n: int = int(S("ice_pillars", "pillars", 4))
	for k in n:
		var x: float = ppos().x + (-1.0 if k % 2 == 0 else 1.0) * (2 + k) * TILE * 1.2
		var h: BossHazard = pillar_at(x, 1.0, 4.0, 0.0, dmg_of("ice_pillars"), "frostbite", 0.3)
		h.color = Color(0.75, 0.92, 1.0)
		var fy: float = floor_y_at(x, ppos().y - 3 * TILE, 10)
		var tx: int = floori(x / TILE)
		var ty: int = floori(fy / TILE)
		var cells: Array = []
		for j in 4:
			cells.append(Vector2i(tx, ty - 1 - j))
		Bosses.place_temp_tiles(cells, Constants.T_SNOW, float(S("ice_pillars", "stay", 5.0)))


func tele_spear_turret() -> void:
	sfx("roar")


func on_spear_turret() -> void:
	if _turret != null and is_instance_valid(_turret):
		finish()
		return
	var x: float = ppos().x + signf(-pdx()) * 5.0 * TILE
	var y: float = floor_y_at(x, ppos().y - 4 * TILE, 10)
	_turret = add_part("spear", Vector2(x, y - 14.0), int(S("spear_turret", "turret_hp", 300)), false, "spear")
	_turret.glow_color = Color(0.6, 0.9, 1.0, 0.4)
	_turret_t = 1.0
	Combat.spawn_burst(_turret.global_position, Color(0.8, 0.95, 1.0), 16, 140.0)
	finish()


func tele_glacial_grasp() -> void:
	_dive_dir = (pcenter() - center()).normalized()
	sfx("spell")


func on_glacial_grasp() -> void:
	velocity = _dive_dir * 340.0 * speed_mult
	_grasp_hit = false


func tick_glacial_grasp(_delta: float) -> void:
	if not _grasp_hit and player_in_rect(hurt_rect().grow(8.0)):
		_grasp_hit = true
		hurt_player(dmg_of("glacial_grasp"), Vector2.ZERO, "frozen")
		velocity = Vector2.ZERO
	if Combat.is_solid_px(center() + _dive_dir * box.x * 0.5):
		velocity = Vector2.ZERO


func end_glacial_grasp() -> void:
	velocity *= 0.3


func draw_fx(ci: Node2D) -> void:
	if _aim_line and (telegraphing or (state == "triple_dive" and not _diving)):
		var a: Vector2 = ci.to_local(center())
		var b: Vector2 = ci.to_local(center() + _dive_dir * 26 * TILE)
		ci.draw_line(a, b, Color(0.7, 0.9, 1.0, 0.4 + 0.3 * sin(anim_t * 25.0)), 1.5)


func on_death() -> void:
	if _turret != null and is_instance_valid(_turret):
		_turret.queue_free()
	Bosses.clear_light("vigil_spear")
