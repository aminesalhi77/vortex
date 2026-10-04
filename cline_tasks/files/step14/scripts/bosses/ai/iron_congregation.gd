extends Boss
## 6 · The Iron Congregation — a rolling forge-chapel. Art parts in the fight:
## the cogs that spin around its chimney are flung as rolling saw-gears (Gear
## Toss, they bounce off walls), the skulls in its furnace are Skull Furnace
## shots, congregants (skull-bots) roll out and explode. Magnet Pull drags you
## into the Saw Grab.

var _grab: bool = false
var _grinds: int = 0
var _grind_t: float = 0.0
var _vents: Array = []


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(1.0, 0.55, 0.2, 0.5)
	glow_radius = 72.0
	light_color = Color(1.0, 0.6, 0.25)
	light_tiles = 6.0
	leash_tiles = 40.0
	enrage_time = 240.0
	orbit_regrow = 4.0
	add_orbiters(["gear", "saw_gear", "gear", "saw_gear", "gear"], 30.0, 2.4, 0.4)
	orbit_center = Vector2(box.x * 0.25, -box.y * 0.45)


func flips() -> bool:
	return true


func tick_roll(delta: float) -> void:
	walk_to_x(ppos().x, walk_speed, delta, 500.0)
	if fmod(fight_time, 0.25) < delta:
		Combat.spawn_burst(global_position + Vector2(_rng.randf_range(-box.x, box.x) * 0.4, -2.0), Color(0.5, 0.45, 0.4), 2, 40.0)


func tele_hammer_slam() -> void:
	face_player()
	velocity.x = 0.0
	sfx("spell")


func on_hammer_slam() -> void:
	sfx("aoe")
	Bosses.shake(9.0, 0.5)
	var c: Vector2 = global_position + Vector2(facing * box.x * 0.45, -8.0)
	zone_circle(c, float(S("hammer_slam", "radius_tiles", 3)) * TILE, 0.0, dmg_of("hammer_slam"), "corroded", 0.2)
	Combat.spawn_ring(c, float(S("hammer_slam", "radius_tiles", 3)) * TILE, Color(1.0, 0.8, 0.5), 0.3)
	for d: float in [1.0, -1.0]:
		shockwave(c.x, d, float(S("hammer_slam", "wave_tiles", 5)), int(S("hammer_slam", "wave_dmg", 26)), "", 240.0, 12.0)


func on_gear_toss() -> void:
	sfx("projectile")
	var n: int = int(S("gear_toss", "count", 3))
	for k in n:
		var i: int = pick_orbiter(false)
		var from: Vector2 = orbiter_pos(i) if i >= 0 else center()
		var v := Vector2(signf(pdx()) * (180.0 + k * 60.0), -220.0 - k * 40.0)
		if i >= 0:
			var o: Dictionary = orbiters[i]
			o["alive"] = false
			o["regrow"] = orbit_regrow
			(o["spr"] as Sprite2D).visible = false
		bouncer(from, v, dmg_of("gear_toss"), "saw_gear", 6, "corroded", {"life": float(S("gear_toss", "life", 4.0)) / 3.0, "radius": 8.0, "min_hop": 120.0, "bounce_k": 0.4, "color": Color(0.8, 0.75, 0.7)})


func tele_steam_vent() -> void:
	velocity.x = 0.0
	_vents.clear()
	var n: int = int(S("steam_vent", "vents", 4))
	for k in n:
		_vents.append(ppos().x + (k - (n - 1) * 0.5) * 3.0 * TILE + _rng.randf_range(-8.0, 8.0))
	for x: float in _vents:
		var fy: float = floor_y_at(x, ppos().y - 3 * TILE, 10)
		Combat.spawn_burst(Vector2(x, fy), Color(0.9, 0.9, 1.0), 6, 40.0)
	sfx("spell")


func on_steam_vent() -> void:
	sfx("aoe")
	for x: float in _vents:
		var h: BossHazard = pillar_at(x, 1.2, 5.0, 0.0, dmg_of("steam_vent"), "scalded", float(S("steam_vent", "dur", 2.0)))
		h.tick = float(S("steam_vent", "tick", 0.5))
		h.color = Color(0.92, 0.95, 1.0)


func tele_magnet_pull() -> void:
	velocity.x = 0.0
	glow_color = Color(0.4, 0.6, 1.0, 0.8)
	light_color = Color(0.4, 0.6, 1.0)
	sfx("spell")


func on_magnet_pull() -> void:
	Bosses.status_apply("magnetized", self)
	pull_player(self, float(S("magnet_pull", "pull", 24)) * 4.0, float(S("magnet_pull", "dur", 3.0)))


func tick_magnet_pull(delta: float) -> void:
	face_player()
	if fmod(t, 0.1) < delta:
		var from: Vector2 = pcenter() + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-20, 20))
		Combat.spawn_burst(from, Color(0.5, 0.7, 1.0), 2, 30.0)


func end_magnet_pull() -> void:
	glow_color = Color(1.0, 0.55, 0.2, 0.5)
	light_color = Color(1.0, 0.6, 0.25)


func tele_saw_grab() -> void:
	face_player()


func on_saw_grab() -> void:
	sfx("melee")
	var reach: float = float(S("saw_grab", "reach_tiles", 4)) * TILE
	var x0: float = global_position.x + box.x * 0.3 if facing > 0 else global_position.x - box.x * 0.3 - reach
	var r := Rect2(x0, global_position.y - box.y * 0.8, reach, box.y * 0.8)
	_grab = player_in_rect(r)
	_grinds = 0
	_grind_t = 0.0
	if _grab:
		hold = true
		say("hit", 0)


func tick_saw_grab(delta: float) -> void:
	if not _grab:
		return
	var claw: Vector2 = global_position + Vector2(facing * (box.x * 0.5 + 10.0), -box.y * 0.45)
	pull_player(claw, 300.0, 0.05)
	_grind_t -= delta
	if _grind_t <= 0.0 and _grinds < int(S("saw_grab", "grinds", 3)):
		_grinds += 1
		_grind_t = 0.7
		hurt_player(dmg_of("saw_grab"), Vector2.ZERO, "corroded")
		sfx("melee")
		Combat.spawn_burst(claw, Color(1.0, 0.8, 0.4), 10, 120.0)
	elif _grinds >= int(S("saw_grab", "grinds", 3)) and _grind_t <= 0.0:
		_grab = false
		hold = false
		push_player(Vector2(facing * 420.0, -300.0), 0.25)
		finish()


func on_skull_furnace() -> void:
	sfx("projectile")
	var from: Vector2 = global_position + Vector2(-facing * box.x * 0.1, -box.y * 0.8)
	var n: int = int(S("skull_furnace", "count", 5))
	for k in n:
		var a: float = -PI * 0.5 + (k - (n - 1) * 0.5) * 0.4
		var p: Projectile = shoot(from, Vector2.from_angle(a) * 190.0, dmg_of("skull_furnace"), "skull", "scalded", {"life": 4.0, "color": Color(1.0, 0.5, 0.15), "glow": true, "radius": 6.0})
		p.homing = float(S("skull_furnace", "homing", 1.2))


func on_congregant_call() -> void:
	sfx("summon")
	var n: int = mini(int(S("congregant_call", "count", 2)), int(S("congregant_call", "max_alive", 4)) - alive_minions())
	for k in n:
		var x: float = global_position.x + (k * 2 - 1) * box.x * 0.4
		summon("congregant", Vector2(x, global_position.y - 2.0), int(S("congregant_call", "minion_hp", 70)), dmg_of("congregant_call"), "walk",
				{"speed": 85.0, "explode": int(S("congregant_call", "explode", 30)), "fx": "scalded"})


func tele_overheat() -> void:
	velocity.x = 0.0
	var h: BossHazard = zone_circle(center(), float(S("overheat", "radius_tiles", 9)) * TILE, float(st.get("tele", 1.2)), 0, "", 0.05)
	h.color = Color(1.0, 0.95, 0.9)
	sfx("roar")


func on_overheat() -> void:
	sfx("aoe")
	Bosses.fx_flash(Color(1, 1, 1), 0.18)
	Bosses.shake(11.0, 0.6)
	zone_circle(center(), float(S("overheat", "radius_tiles", 9)) * TILE, 0.0, dmg_of("overheat"), "scalded", 0.3)
	Combat.spawn_burst(center(), Color(0.95, 0.95, 1.0), 60, 300.0)
