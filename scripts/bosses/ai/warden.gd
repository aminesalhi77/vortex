extends Boss
## 5 · Warden of the Deep Verdant — burrowing forest beast. The creatures living
## on its crown (two birds, the squirrel, a mushroom and a flower) circle it
## and fight for it: the birds are launched in Bird Swoop and come back, the
## squirrel's acorns bounce in Acorn Barrage, petals blow off the flower in
## Petal Storm. Root Cage builds 8 breakable root pillars around you.

var _target_x: float = 0.0
var _whip_side: int = 0
var _cage_center: Vector2 = Vector2.ZERO
var _cage_r: float = 0.0
var _cage_on: bool = false
var _tree_rage: bool = false


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(0.45, 0.95, 0.4, 0.4)
	glow_radius = 64.0
	light_color = Color(0.5, 1.0, 0.45)
	light_tiles = 4.0
	leash_tiles = 50.0
	enrage_time = 180.0
	orbit_regrow = 5.0
	add_orbiters(["bird", "bird", "squirrel", "flower", "mushroom"], 46.0, 1.0, 0.35)
	orbit_center = Vector2(0, -box.y * 0.35)


func on_tree_chopped() -> void:
	_tree_rage = true


func enrage_check() -> bool:
	return _tree_rage


func on_phase(p: int) -> void:
	if p == 2:
		light_tiles = 6.0
		glow_color = Color(0.55, 1.0, 0.45, 0.6)


func on_hit_player(dealt: int) -> void:
	super.on_hit_player(dealt)
	if state == "root_grab":
		pull_player(self, 110.0, 2.0)
		health.heal(int(S("root_grab", "dmg", 6)))


# ---------------------------------------------------------------- burrow / emerge

func tele_burrow() -> void:
	velocity.x = 0.0
	squash = Vector2(1.2, 0.8)
	sfx("spell")


func on_burrow() -> void:
	hidden_body = true
	contact_on = false
	_target_x = global_position.x


func tick_burrow(delta: float) -> void:
	_target_x = move_toward(_target_x, ppos().x, 11 * TILE * delta * speed_mult)
	global_position.x = _target_x
	var fy: float = floor_y_at(_target_x, ppos().y - 6 * TILE, 16)
	global_position.y = fy
	if fmod(t, 0.08) < delta:
		Combat.spawn_burst(Vector2(_target_x + _rng.randf_range(-12, 12), fy), Color(0.45, 0.32, 0.2), 4, 90.0)
		Bosses.shake(1.5, 0.1)
	if absf(_target_x - ppos().x) < TILE and t > 1.5:
		finish()


func tele_emerge() -> void:
	var fy: float = floor_y_at(global_position.x, ppos().y - 6 * TILE, 16)
	global_position.y = fy
	var h: BossHazard = zone_circle(Vector2(global_position.x, fy - 8.0), float(S("emerge", "radius_tiles", 3)) * TILE, 0.0, 0, "", 0.05)
	h.tele = float(st.get("tele", 0.9))
	h.color = Color(0.5, 0.9, 0.3)


func on_emerge() -> void:
	hidden_body = false
	contact_on = true
	sfx("roar")
	Bosses.shake(9.0, 0.5)
	var r: float = float(S("emerge", "radius_tiles", 3)) * TILE
	if player_in_circle(global_position + Vector2(0, -8), r):
		hurt_player(dmg_of("emerge"), Vector2(signf(pdx()) * 120.0, -560.0), "hay_fever")
	for k in 14:
		Combat.spawn_burst(global_position + Vector2(_rng.randf_range(-r, r), -4.0), Color(0.5, 0.35, 0.2), 5, 200.0)
	Combat.spawn_burst(center(), Color(1.0, 0.95, 0.5), 24, 160.0)


func can_start(s: String) -> bool:
	# never burrow twice in a row; emerge only right after a burrow
	if s == "emerge":
		return state == "burrow"
	return true


# ---------------------------------------------------------------- attacks

func tele_root_whip() -> void:
	face_player()
	velocity.x = 0.0
	sfx("melee")


func on_root_whip() -> void:
	var reach: float = float(S("root_whip", "reach_tiles", 6)) * TILE
	for k in 2:
		var side: float = float(facing) if k == 0 else -float(facing)
		var fy: float = floor_y_at(global_position.x + side * reach * 0.5, global_position.y - 2 * TILE, 6)
		var r := Rect2(global_position.x if side > 0 else global_position.x - reach, fy - 1.5 * TILE, reach, 1.5 * TILE)
		var h: BossHazard = zone_rect(r, 0.12 + k * 0.3, dmg_of("root_whip"), "entangled", 0.25)
		h.color = Color(0.45, 0.75, 0.3)
		h.sfx_on_active = "melee"


func tele_acorn_barrage() -> void:
	face_player()
	velocity.x = 0.0


func on_acorn_barrage() -> void:
	sfx("projectile")
	var from: Vector2 = _squirrel_pos()
	var n: int = int(S("acorn_barrage", "count", 6))
	for k in n:
		var v: Vector2 = aim(from, 260.0, (k - (n - 1) * 0.5) * 9.0) + Vector2(0, -140.0)
		bouncer(from, v, dmg_of("acorn_barrage"), "acorn", int(S("acorn_barrage", "bounces", 2)), "", {"owner": "_shared", "life": 2.4, "radius": 5.0, "color": Color(0.7, 0.5, 0.25)})


func _squirrel_pos() -> Vector2:
	for i in orbiters.size():
		if String(orbiters[i]["part"]) == "squirrel":
			return orbiter_pos(i)
	return center()


func on_bird_swoop() -> void:
	sfx("projectile")
	var sent: int = 0
	for i in orbiters.size():
		if String(orbiters[i]["part"]) == "bird" and bool(orbiters[i]["alive"]) and sent < int(S("bird_swoop", "birds", 2)):
			var from: Vector2 = orbiter_pos(i)
			var pr: Projectile = launch_orbiter(i, Vector2((pcenter().x - from.x) * 0.6, -220.0), dmg_of("bird_swoop"), "", {"homing": 3.2, "life": 1.6, "tiles": false, "regrow": 3.0})
			if pr != null:
				pr.upright = true
			sent += 1


func tele_root_grab() -> void:
	face_player()
	velocity.x = 0.0


func on_root_grab() -> void:
	sfx("spell")
	var h: BossHazard = shockwave(global_position.x, float(facing), 18.0, dmg_of("root_grab"), "entangled", float(S("root_grab", "speed", 160)), 10.0)
	h.color = Color(0.4, 0.7, 0.25)


func on_petal_storm() -> void:
	sfx("spell")
	var n: int = int(S("petal_storm", "count", 12))
	var from: Vector2 = global_position + Vector2(0, -box.y)
	for k in n:
		var a: float = -PI * 0.5 + (k - (n - 1) * 0.5) * 0.24
		var p: Projectile = shoot(from, Vector2.from_angle(a) * 150.0, dmg_of("petal_storm"), "petal", "hay_fever", {"owner": "_shared", "life": 4.0, "tiles": false, "color": Color(1.0, 0.7, 0.85)})
		p.homing = 1.2


func tele_root_cage() -> void:
	_cage_center = pcenter()
	sfx("roar")


func on_root_cage() -> void:
	_cage_on = true
	_cage_r = 5.0 * TILE
	for k in int(S("root_cage", "pillars", 8)):
		var a: float = TAU * k / 8.0
		var p: BossPart = add_part("", _cage_center + Vector2.from_angle(a) * _cage_r, int(S("root_cage", "pillar_hp", 60)), false, "cage")
		p.tint = Color(0.4, 0.3, 0.18)
		p.box_size = Vector2(10, 22)
		p.set_meta("a", a)


func tick_root_cage(_delta: float) -> void:
	var cage: Array = live_parts("cage")
	_cage_r = lerpf(5.0 * TILE, 1.0 * TILE, clampf(t / duration(), 0.0, 1.0))
	for p: Variant in cage:
		var bp: BossPart = p
		bp.global_position = _cage_center + Vector2.from_angle(float(bp.get_meta("a"))) * _cage_r


func end_root_cage() -> void:
	var cage: Array = live_parts("cage")
	if cage.size() >= int(S("root_cage", "pillars", 8)) and player_in_circle(_cage_center, 2.0 * TILE):
		hurt_player(dmg_of("root_cage"), Vector2(0, -200), "entangled")
		Bosses.shake(5.0, 0.3)
	for p: Variant in cage:
		(p as BossPart).queue_free()
	_cage_on = false


func draw_fx(ci: Node2D) -> void:
	if _cage_on:
		var pts: Array = []
		for p: Variant in live_parts("cage"):
			pts.append(ci.to_local((p as BossPart).global_position))
		for k in pts.size():
			ci.draw_line(pts[k], pts[(k + 1) % pts.size()], Color(0.45, 0.7, 0.3, 0.6), 2.0)
