extends Boss
## 10 · The Mouth — the vortex at the bottom of the world, flanked by two
## Watchers. Its art is full of floating rune stones, and every one of them is a
## weapon: the 14 stones orbit the maw; Rune Hurl throws one (bat it back with a
## melee hit and it slams into the core for 300), Rune Wall lines six of them
## up into a sweeping wall with one gap, The Quiet fires the last six in the
## dark. While a Watcher lives the maw takes only 10% damage.

const STONES := ["stone_00", "stone_01", "stone_02", "stone_03", "stone_04", "stone_05", "stone_06",
		"stone_07", "stone_08", "stone_09", "stone_10", "stone_11", "stone_12", "stone_13"]
const PULLS := [16.0, 24.0, 32.0, 40.0]

var watchers: Dictionary = {}
var _flying: Array = []             # [{part, vel, batted, life}]
var _beam_from: String = "watcher_left"
var _aim: Vector2 = Vector2.ZERO
var _aiming: bool = false
var _pull_t: float = 0.0
var _wall: Array = []               # [{tex, pos}]
var _wall_dir: float = 1.0
var _wall_hit: float = 0.0
var _quiet_i: int = 0
var _quiet_t: float = 0.0
var _unmake_t: float = 20.0
var _shade_i: int = 0
var _shade: BossMinion = null


func setup_boss() -> void:
	mode = "stationary"
	gravity = 0.0
	var maw: Texture2D = BossData.sprite(id, "maw")
	sprite.texture = maw
	if maw != null:
		box = Vector2(maw.get_width() * 0.6, maw.get_height() * 0.8)
		sprite.offset = Vector2(0, -maw.get_height() * 0.5)
	glow_color = Color(0.6, 0.35, 1.0, 0.55)
	glow_radius = 150.0
	light_color = Color(0.6, 0.35, 1.0)
	light_tiles = 10.0
	leash_tiles = 80.0
	enrage_time = 720.0
	bob_amp = 0.0
	orbit_regrow = 6.0
	add_orbiters(STONES, 120.0, 0.45, 0.55)
	orbit_center = Vector2(0, -10)
	for n: String in ["watcher_left", "watcher_right"]:
		var side: float = -1.0 if n == "watcher_left" else 1.0
		var p: BossPart = add_part(n, global_position + Vector2(side * 150.0, -100.0), 2500, false, n.replace("_", " "))
		p.glow_color = Color(0.7, 0.85, 1.0, 0.25)
		p.bob = 3.0
		watchers[n] = p
	health.shield = 0.1


func flips() -> bool:
	return false


func _watcher(n: String) -> BossPart:
	var p: Variant = watchers.get(n, null)
	if p != null and is_instance_valid(p) and not (p as BossPart).health.dead:
		return p
	return null


func _eye(n: String) -> Vector2:
	var p: BossPart = _watcher(n)
	return p.global_position + Vector2(0, -60.0) if p != null else center()


func on_part_destroyed(p: BossPart) -> void:
	if p.tag.begins_with("watcher"):
		sfx("hurt")
		Bosses.shake(8.0, 0.5)
		if _watcher("watcher_left") == null and _watcher("watcher_right") == null:
			health.shield = 1.0
			say("phase", 0)
			Bosses.fx_flash(Color(0.8, 0.6, 1.0), 0.2)


func on_part_damaged(p: BossPart, info: DamageInfo, _dealt: int) -> void:
	if p.tag != "rune":
		return
	for f: Dictionary in _flying:
		if f["part"] == p and not bool(f["batted"]):
			var cls: String = BossHealth.class_of(info)
			if cls == "warrior" or info.weapon_id == "":
				f["batted"] = true
				f["vel"] = (center() - p.global_position).normalized() * 420.0
				Combat.spawn_ring(p.global_position, 24.0, Color(1, 1, 1), 0.2)
				sfx("melee")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	for n: String in watchers.keys():
		var w: BossPart = _watcher(n)
		if w != null:
			Bosses.light_at("mouth_" + n, _eye(n), Color(0.75, 0.9, 1.0), 4.0, 0.8)
		else:
			Bosses.clear_light("mouth_" + n)
	# The Pull: always on, stronger every phase
	_pull_t -= delta
	if _pull_t <= 0.0 and player_alive():
		_pull_t = 0.2
		pull_player(center(), PULLS[clampi(phase - 1, 0, 3)], 0.25)
	_tick_flying(delta)
	_tick_wall(delta)
	if phase >= 4:
		_unmake_t -= delta
		if _unmake_t <= 0.0:
			_unmake_t = 20.0
			Bosses.status_apply("unmade", self)
			say("taunt")
			Bosses.fx_flash(Color(0.5, 0.2, 0.9), 0.2)


# ---------------------------------------------------------------- thrown rune stones (bat-able)

func _throw_stone(i: int, speed: float) -> void:
	if i < 0:
		return
	var o: Dictionary = orbiters[i]
	o["alive"] = false
	o["regrow"] = orbit_regrow
	(o["spr"] as Sprite2D).visible = false
	var p: BossPart = add_part(String(o["part"]), orbiter_pos(i), 99999, false, "rune")
	p.glow_color = Color(0.7, 0.5, 1.0, 0.4)
	p.health.locked = false
	_flying.append({"part": p, "vel": aim(p.global_position, speed), "batted": false, "life": 4.0})
	sfx("projectile")


func _tick_flying(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var f: Dictionary = _flying[i]
		var p: BossPart = f["part"]
		if not is_instance_valid(p):
			_flying.remove_at(i)
			continue
		f["life"] = float(f["life"]) - delta
		p.global_position += (f["vel"] as Vector2) * delta
		p.rotation += delta * 6.0
		if bool(f["batted"]):
			if p.global_position.distance_to(center()) < box.x * 0.4:
				var info := DamageInfo.make(int(S("rune_hurl", "parry", 300)), DamageInfo.Team.PLAYER)
				info.element = BossHealth.FORWARD
				health.take_damage(info)
				Combat.spawn_number(center(), int(S("rune_hurl", "parry", 300)), true, false)
				Bosses.fx_flash(Color(1, 1, 1), 0.1)
				_shatter(p, false)
				_flying.remove_at(i)
			continue
		if player_alive() and player_in_rect(p.hurt_rect()):
			hurt_player(dmg_of("rune_hurl"), (f["vel"] as Vector2).normalized() * 260.0, "")
			_shatter(p, true)
			_flying.remove_at(i)
		elif Combat.is_solid_px(p.global_position) or float(f["life"]) <= 0.0:
			_shatter(p, true)
			_flying.remove_at(i)


func _shatter(p: BossPart, fragments: bool) -> void:
	var at: Vector2 = p.global_position
	var tex_name: String = String(p.tex.resource_path.get_file().get_basename()) if p.tex != null else "stone_08"
	p.queue_free()
	Combat.spawn_burst(at, Color(0.7, 0.6, 0.9), 14, 140.0)
	sfx("aoe")
	if fragments:
		for k in int(S("rune_hurl", "fragments", 4)):
			var a: float = -PI * 0.5 + (k - 1.5) * 0.7
			shoot(at, Vector2.from_angle(a) * 200.0, 20, tex_name, "", {"size": 0.45, "radius": 4.0, "gravity": 500.0, "life": 1.5})


# ---------------------------------------------------------------- states

func tick_hum(_delta: float) -> void:
	pass


func tele_rune_hurl() -> void:
	telegraph_flash(Color(0.7, 0.5, 1.0))
	sfx("spell")


func on_rune_hurl() -> void:
	_throw_stone(pick_orbiter(), float(S("rune_hurl", "speed", 288)))


func tele_watcher_beam() -> void:
	_beam_from = "watcher_left" if _watcher("watcher_left") != null and (_watcher("watcher_right") == null or _rng.randf() < 0.5) else "watcher_right"
	if _watcher(_beam_from) == null:
		_beam_from = ""
	_aiming = _beam_from != ""
	sfx("spell")


func tele_tick_watcher_beam(_delta: float) -> void:
	if tele_left > 0.3:
		_aim = pcenter()


func on_watcher_beam() -> void:
	_aiming = false
	var from: Vector2 = _eye(_beam_from) if _beam_from != "" else center()
	var h: BossHazard = beam(from, (_aim - from).angle(), 40 * TILE, 10.0, float(S("watcher_beam", "dur", 1.2)), float(S("watcher_beam", "tick", 0.25)), dmg_of("watcher_beam"), 0.0, "")
	h.color = Color(0.75, 0.9, 1.0)
	sfx("projectile")


func on_rune_wall() -> void:
	sfx("spell")
	_wall.clear()
	_wall_dir = signf(pdx()) if pdx() != 0.0 else 1.0
	var start_x: float = global_position.x + _wall_dir * box.x * 0.6
	var fy: float = floor_y_at(start_x, ppos().y - 6 * TILE, 20)
	var gap: int = _rng.randi_range(0, 3)
	var used: int = 0
	for k in 7:
		if k == gap or k == gap + 1:
			continue
		if used >= int(S("rune_wall", "stones", 6)):
			break
		var i: int = pick_orbiter(false)
		var tx: Texture2D = BossData.sprite(id, "stone_0%d" % (k % 10))
		if i >= 0:
			tx = orbiters[i]["tex"]
			orbiters[i]["alive"] = false
			orbiters[i]["regrow"] = orbit_regrow + 2.0
			(orbiters[i]["spr"] as Sprite2D).visible = false
		_wall.append({"tex": tx, "pos": Vector2(start_x, fy - 12.0 - k * 1.6 * TILE)})
		used += 1


func _tick_wall(delta: float) -> void:
	if _wall.is_empty():
		return
	_wall_hit -= delta
	var spd: float = 7.0 * TILE * speed_mult
	var off: bool = true
	for w: Dictionary in _wall:
		var p: Vector2 = (w["pos"] as Vector2) + Vector2(_wall_dir * spd * delta, 0)
		w["pos"] = p
		if p.distance_to(ppos()) < 40 * TILE:
			off = false
		if _wall_hit <= 0.0 and player_in_rect(Rect2(p - Vector2(10, 12), Vector2(20, 24))):
			hurt_player(dmg_of("rune_wall"), Vector2(_wall_dir * 320.0, -160.0), "")
			_wall_hit = 0.5
	if off or absf((_wall[0]["pos"] as Vector2).x - global_position.x) > 45 * TILE:
		_wall.clear()


func tele_inhale() -> void:
	sfx("roar")
	Bosses.shake(3.0, 1.5)


func on_inhale() -> void:
	pull_player(center(), float(S("inhale", "pull", 64)) * 1.6, float(S("inhale", "dur", 3.0)))


func tick_inhale(delta: float) -> void:
	if fmod(t, 0.04) < delta:
		var a: float = _rng.randf() * TAU
		Combat.spawn_burst(center() + Vector2.from_angle(a) * 160.0, Color(0.6, 0.4, 1.0, 0.7), 1, 10.0)
	if player_in_rect(Rect2(center() - box * 0.3, box * 0.6)):
		hurt_player(dmg_of("inhale"), Vector2(signf(pdx()) * 500.0, -300.0), "unmade")


func on_tendril_slam() -> void:
	sfx("melee")
	var n: int = int(S("tendril_slam", "count", 3))
	for k in n:
		var x: float = ppos().x + (k - (n - 1) * 0.5) * 3.0 * TILE + _rng.randf_range(-12, 12)
		var fy: float = floor_y_at(x, ppos().y - 3 * TILE, 10)
		var cy: float = ceil_y_at(x, fy - TILE, 14)
		var r := Rect2(x - TILE * 0.75, cy, TILE * 1.5, fy - cy)
		var h: BossHazard = zone_rect(r, 0.55 + k * 0.1, dmg_of("tendril_slam"), "", 0.25)
		h.color = Color(0.45, 0.2, 0.7)
		h.sfx_on_active = "aoe"


func on_void_spawn() -> void:
	sfx("summon")
	var n: int = mini(int(S("void_spawn", "count", 3)), int(S("void_spawn", "max_alive", 6)) - alive_minions())
	for k in n:
		var at: Vector2 = center() + Vector2.from_angle(TAU * k / 3.0) * 110.0
		summon(String(STONES[(k * 5) % STONES.size()]), at, int(S("void_spawn", "minion_hp", 150)), dmg_of("void_spawn"), "float",
				{"speed": 70.0, "tint": Color(0.55, 0.3, 0.9), "fx": "unmade" if phase >= 4 else ""})


func on_echo_summon() -> void:
	if _shade != null and is_instance_valid(_shade) and not _shade.health.dead:
		finish()
		return
	sfx("summon")
	var shades: Array = [["buried_king", "body", "walk"], ["choir", "cantor", "float"], ["mouths_keeper", "body", "walk"]]
	var sh: Array = shades[_shade_i % shades.size()]
	_shade_i += 1
	var at: Vector2 = center() + Vector2(-signf(-pdx() if pdx() != 0.0 else 1.0) * 140.0, 40.0)
	_shade = summon(String(sh[1]), at, int(S("echo_summon", "shade_hp", 600)), dmg_of("echo_summon"), String(sh[2]),
			{"owner": String(sh[0]), "speed": 60.0, "tint": Color(0.6, 0.45, 1.0, 0.75)})
	say("taunt")


func tele_the_quiet() -> void:
	sfx("roar")


func on_the_quiet() -> void:
	Bosses.status_apply("long_night", self)
	Bosses.fx_flash(Color(0, 0, 0), 0.4)
	_quiet_i = 0
	_quiet_t = 0.0


func tick_the_quiet(delta: float) -> void:
	if fmod(t, 1.5) < delta:
		Bosses.status_apply("long_night", self)
	_quiet_t -= delta
	if _quiet_t <= 0.0 and _quiet_i < int(S("the_quiet", "stones", 6)):
		_quiet_t = 1.2
		_quiet_i += 1
		_throw_stone(pick_orbiter(), 300.0)


func draw_fx(ci: Node2D) -> void:
	if _aiming and telegraphing and _beam_from != "":
		var a: Vector2 = ci.to_local(_eye(_beam_from))
		ci.draw_line(a, ci.to_local(_eye(_beam_from) + (_aim - _eye(_beam_from)).normalized() * 40 * TILE), Color(0.75, 0.9, 1.0, 0.45 + 0.3 * sin(anim_t * 30.0)), 1.5)
	for w: Dictionary in _wall:
		var tx: Texture2D = w["tex"]
		var p: Vector2 = ci.to_local(w["pos"])
		if tx != null:
			ci.draw_texture(tx, p - tx.get_size() * 0.5)
		ci.draw_circle(p, 14.0, Color(0.6, 0.4, 1.0, 0.2))


func on_death() -> void:
	for f: Dictionary in _flying:
		if is_instance_valid(f["part"]):
			(f["part"] as Node).queue_free()
	_flying.clear()
	_wall.clear()
	for n: String in ["watcher_left", "watcher_right"]:
		Bosses.clear_light("mouth_" + n)
