extends Boss
## O2 · Hive Mother — the queen of the Hive. Art parts in the fight: the bees
## buzzing around her are real: Bee Swarm sends them (and more from the comb) at
## you as minions; larvae are lobbed and hatch into bees if you don't squash
## them in 2 s; drones form her Royal Guard; her crown spikes are Spike Volley.

var _larvae: Array = []             # [{m, t}]
var _heal_left: float = 0.0
var _heal_hits: int = 0
var _dive_phase: int = 0
var _dive_to: Vector2 = Vector2.ZERO
var _guards: Array = []


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(1.0, 0.8, 0.3, 0.45)
	glow_radius = 60.0
	light_color = Color(1.0, 0.8, 0.35)
	light_tiles = 4.0
	leash_tiles = 50.0
	enrage_time = 99999.0
	orbit_regrow = 4.0
	add_orbiters(["bee", "bee", "bee", "bee", "bee", "bee"], 70.0, 2.6, 0.5)


func flips() -> bool:
	return true


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	for i in range(_larvae.size() - 1, -1, -1):
		var e: Dictionary = _larvae[i]
		var m: Variant = e["m"]
		if not is_instance_valid(m) or (m as BossMinion).health.dead:
			_larvae.remove_at(i)
			continue
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0:
			var at: Vector2 = (m as Node2D).global_position
			(m as Node).queue_free()
			_larvae.remove_at(i)
			_bee(at + Vector2(0, -6))
	for g: Variant in _guards:
		if is_instance_valid(g) and not (g as BossMinion).health.dead:
			var gm: BossMinion = g
			var k: float = 0.35 + 0.3 * float(_guards.find(g))
			var want: Vector2 = center().lerp(pcenter(), k) + Vector2(0, -10)
			gm.global_position = gm.global_position.lerp(want, minf(4.0 * delta, 1.0))
	if _heal_left > 0.0:
		_heal_left -= delta
		health.heal(maxi(int(health.max_hp * float(S("jelly_heal", "heal", 0.03)) * delta / 1.5), 1))
		if fmod(_heal_left, 0.2) < delta:
			Combat.spawn_burst(center(), Color(1.0, 0.9, 0.5), 3, 50.0)


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	if _heal_left > 0.0:
		_heal_hits += 1
		if _heal_hits >= 3:
			_heal_left = 0.0
			sfx("hurt")
			say("hit", 0)


func _bee(at: Vector2) -> BossMinion:
	var m: BossMinion = summon("bee", at, int(S("bee_swarm", "minion_hp", 25)), dmg_of("bee_swarm"), "fly", {"speed": 110.0, "fx": "venom"})
	return m


# ---------------------------------------------------------------- states

func tick_crawl(delta: float) -> void:
	walk_to_x(ppos().x, walk_speed, delta)


func tele_spike_volley() -> void:
	face_player()
	velocity.x = 0.0


func on_spike_volley() -> void:
	sfx("projectile")
	var n: int = int(S("spike_volley", "count", 7))
	var from: Vector2 = global_position + Vector2(0, -box.y * 0.85)
	for k in n:
		var a: float = (pcenter() - from).angle() + (k - (n - 1) * 0.5) * 0.14
		shoot(from, Vector2.from_angle(a) * 280.0, dmg_of("spike_volley"), "stinger", "venom", {"owner": "_shared", "color": Color(1.0, 0.85, 0.3)})


func on_honey_bomb() -> void:
	sfx("projectile")
	var n: int = int(S("honey_bomb", "count", 3))
	for k in n:
		var target: Vector2 = ppos() + Vector2((k - 1) * 3.0 * TILE, -2.0)
		var cb := func(at: Vector2, _ex: bool, _r: String) -> void:
			var fy: float = floor_y_at(at.x, at.y - TILE, 6)
			var h: BossHazard = zone_rect(Rect2(at.x - 1.5 * TILE, fy - 6.0, 3.0 * TILE, 6.0), 0.0, 3, "honeyed", float(S("honey_bomb", "stay", 6.0)), 0.5)
			h.color = Color(1.0, 0.7, 0.15)
		lob(center(), target, 0.9 + k * 0.1, dmg_of("honey_bomb"), "honey", "honeyed", {"owner": "_shared", "size": 1.8, "radius": 7.0, "on_end": cb})


func on_larva_lob() -> void:
	sfx("summon")
	for k in int(S("larva_lob", "count", 2)):
		var x: float = ppos().x + (k * 2 - 1) * 2.0 * TILE
		var fy: float = floor_y_at(x, ppos().y - 3 * TILE, 10)
		var m: BossMinion = summon("larva", center(), 20, 0, "static", {})
		var tw := m.create_tween()
		tw.tween_property(m, "global_position", Vector2(x, fy), 0.6).set_trans(Tween.TRANS_QUAD)
		_larvae.append({"m": m, "t": float(S("larva_lob", "hatch", 2.0)) + 0.6})


func on_bee_swarm() -> void:
	sfx("summon")
	var n: int = mini(int(S("bee_swarm", "count", 6)), int(S("bee_swarm", "max_alive", 12)) - alive_minions())
	for k in n:
		var i: int = pick_orbiter()
		var at: Vector2 = center() + Vector2(_rng.randf_range(-30, 30), _rng.randf_range(-30, 0))
		if i >= 0:
			at = orbiter_pos(i)
			orbiters[i]["alive"] = false
			orbiters[i]["regrow"] = orbit_regrow
			(orbiters[i]["spr"] as Sprite2D).visible = false
		_bee(at)


func on_royal_guard() -> void:
	sfx("summon")
	_guards.clear()
	for k in int(S("royal_guard", "count", 2)):
		var g: BossMinion = summon("drone", center() + Vector2(0, -20 - k * 16), int(S("royal_guard", "minion_hp", 120)), dmg_of("royal_guard"), "static", {"fx": "venom"})
		g.gravity = 0.0
		_guards.append(g)


func on_jelly_heal() -> void:
	sfx("spell")
	_heal_left = float(S("jelly_heal", "dur", 1.5))
	_heal_hits = 0


func tele_buzz_dive() -> void:
	velocity.x = 0.0
	sfx("roar")


func on_buzz_dive() -> void:
	mode = "fly"
	_dive_phase = 0
	velocity = Vector2(0, -420.0)
	hold = true


func tick_buzz_dive(delta: float) -> void:
	if _dive_phase == 0:
		velocity.y = move_toward(velocity.y, 0.0, 900.0 * delta)
		if t > 0.35:
			_dive_phase = 1
			_dive_to = ppos()
			velocity = (_dive_to - global_position).normalized() * 460.0
			sfx("melee")
	else:
		if player_in_rect(hurt_rect().grow(4.0)):
			hurt_player(dmg_of("buzz_dive"), velocity.normalized() * 300.0, "venom", 2)
		var land: bool = Combat.box_hits(Rect2(global_position - Vector2(box.x * 0.4, 6.0), Vector2(box.x * 0.8, 8.0)))
		if land or t > 1.6:
			mode = "ground"
			velocity = Vector2.ZERO
			Bosses.shake(6.0, 0.3)
			shockwave(global_position.x, 1.0, 4.0, int(dmg_of("buzz_dive") * 0.6), "venom")
			shockwave(global_position.x, -1.0, 4.0, int(dmg_of("buzz_dive") * 0.6), "venom")
			hold = false
			finish()


func end_buzz_dive() -> void:
	mode = "ground"
