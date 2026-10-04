extends Boss
## 3 · The Rotmother — fungal caster on her bed of roots. Art parts in the fight:
## the mushroom caps that float around her are Mushroom Mortar shells (each
## leaves a spore puff) and also grow into Spore Pods that heal her; the heart is
## the weak point that opens after Belly Flop; sporelings are her brood.

var _pod_t: float = 6.0
var _cone_t: float = 0.0
var _heart: Sprite2D
var _heart_open: float = 0.0
var _sub_x: float = 0.0


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(0.75, 0.95, 0.35, 0.45)
	glow_radius = 60.0
	light_color = Color(0.8, 1.0, 0.35)
	light_tiles = 4.0
	leash_tiles = 50.0
	enrage_time = 99999.0
	bob_amp = 2.5
	bob_rate = 0.5
	orbit_regrow = 5.0
	add_orbiters(["mushroom", "mushroom", "mushroom", "mushroom"], 48.0, 0.7, 0.35, "", 1.0)
	orbit_center = Vector2(0, -10)
	_heart = Sprite2D.new()
	_heart.texture = BossData.sprite(id, "heart")
	_heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_heart.position = Vector2(0, -box.y * 0.45)
	_heart.scale = Vector2(1.6, 1.6)
	_heart.modulate = Color(1, 1, 1, 0)
	add_child(_heart)


func enrage_check() -> bool:
	return live_parts("pod").size() >= 10


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	_pod_t -= delta
	if _pod_t <= 0.0:
		_pod_t = float(S("spore_pod", "cd", 6.0))
		_grow_pod()
	for p: Variant in live_parts("pod"):
		var bp: BossPart = p
		bp.set_meta("heal_t", float(bp.get_meta("heal_t", 2.0)) - delta)
		if float(bp.get_meta("heal_t")) <= 0.0:
			bp.set_meta("heal_t", 2.0)
			health.heal(int(S("spore_pod", "heal", 20)))
			Combat.spawn_burst(bp.global_position, Color(0.7, 1.0, 0.4), 5, 60.0)
	if _heart_open > 0.0:
		_heart_open -= delta
		_heart.modulate.a = 0.6 + 0.4 * sin(fight_time * 20.0)
		if _heart_open <= 0.0:
			health.damage_mult = 1.0
	else:
		_heart.modulate.a = move_toward(_heart.modulate.a, 0.15 + 0.1 * sin(fight_time * 5.0), delta * 2.0)
	_heart.scale = Vector2.ONE * (1.5 + 0.15 * sin(fight_time * 6.0))
	_heart.visible = not hidden_body


func _grow_pod() -> void:
	var x: float = global_position.x + _rng.randf_range(-8.0, 8.0) * TILE
	var y: float = floor_y_at(x, global_position.y - 4 * TILE, 12)
	var p: BossPart = add_part("mushroom", Vector2(x, y - 8.0), int(S("spore_pod", "pod_hp", 30)), false, "pod")
	p.tint = Color(0.8, 1.0, 0.6)
	p.glow_color = Color(0.7, 1.0, 0.3, 0.3)
	p.bob = 1.0
	Combat.spawn_burst(p.global_position, Color(0.7, 1.0, 0.4), 8, 70.0)


func on_part_destroyed(p: BossPart) -> void:
	if p.tag == "pod":
		hazard("circle", {"pos": p.global_position, "radius": 1.5 * TILE, "tele": 0.0, "active": 1.0, "tick": 0.5, "dmg": 4, "fx": "rot_bloom", "color": Color(0.6, 0.85, 0.3)})


# ---------------------------------------------------------------- states

func tick_idle_breathe(delta: float) -> void:
	face_player()
	velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)


func tele_rot_breath() -> void:
	face_player()
	sfx("spell")


func on_rot_breath() -> void:
	_cone_t = 0.0
	sfx("aoe")


func tick_rot_breath(delta: float) -> void:
	_cone_t -= delta
	var mouth: Vector2 = global_position + Vector2(facing * box.x * 0.3, -box.y * 0.7)
	var length: float = float(S("rot_breath", "length_tiles", 8)) * TILE
	var half: float = deg_to_rad(float(S("rot_breath", "angle", 60))) * 0.5
	var fwd: float = 0.0 if facing > 0 else PI
	if fmod(t, 0.08) < delta:
		var a: float = fwd + _rng.randf_range(-half, half)
		Combat.spawn_burst(mouth + Vector2.from_angle(a) * _rng.randf_range(0.2, 1.0) * length, Color(0.65, 0.85, 0.3, 0.8), 3, 30.0)
	if _cone_t <= 0.0:
		var to: Vector2 = pcenter() - mouth
		if to.length() <= length and absf(angle_difference(to.angle(), fwd)) <= half:
			_cone_t = float(S("rot_breath", "tick", 0.25))
			hurt_player(dmg_of("rot_breath"), Vector2(facing * 60.0, -30.0), "rot_bloom")
	if t >= duration() - delta:
		for k in 2:
			var c: Vector2 = mouth + Vector2.from_angle(fwd) * length * (0.45 + 0.4 * k)
			hazard("circle", {"pos": c, "radius": 1.6 * TILE, "tele": 0.0, "active": 4.0, "tick": 0.5, "dmg": 4, "fx": "rot_bloom", "color": Color(0.55, 0.8, 0.25)})


func on_mushroom_mortar() -> void:
	sfx("projectile")
	var n: int = int(S("mushroom_mortar", "count", 3))
	for k in n:
		var target: Vector2 = ppos() + Vector2((k - (n - 1) * 0.5) * 2.5 * TILE, -4.0)
		var i: int = pick_orbiter(false)
		var on_end := func(at: Vector2, _ex: bool, _r: String) -> void:
			hazard("circle", {"pos": at, "radius": 1.8 * TILE, "tele": 0.0, "active": 3.0, "tick": 0.5, "dmg": 6, "fx": "spore_sleep", "color": Color(0.7, 0.6, 0.9)})
		if i >= 0:
			lob_orbiter(i, target, 1.0 + k * 0.12, dmg_of("mushroom_mortar"), "rot_bloom", {"on_end": on_end, "radius": 8.0})
		else:
			lob(center(), target, 1.0 + k * 0.12, dmg_of("mushroom_mortar"), "mushroom", "rot_bloom", {"on_end": on_end, "radius": 8.0})


func tele_belly_flop() -> void:
	velocity.x = 0.0
	squash = Vector2(0.85, 1.2)
	sprite.position.y = -12.0


func on_belly_flop() -> void:
	sfx("aoe")
	Bosses.shake(9.0, 0.5)
	squash = Vector2(1.25, 0.8)
	var tiles: float = float(S("belly_flop", "wave_tiles", 6))
	shockwave(global_position.x, 1.0, tiles, dmg_of("belly_flop"), "rot_bloom", 220.0, 16.0)
	shockwave(global_position.x, -1.0, tiles, dmg_of("belly_flop"), "rot_bloom", 220.0, 16.0)
	_heart_open = float(S("belly_flop", "heart_open", 1.5))
	health.damage_mult = 1.5
	Bosses.fx_flash(Color(0.9, 1.0, 0.6), 0.06)


func on_sporeling_brood() -> void:
	sfx("summon")
	var n: int = mini(int(S("sporeling_brood", "count", 3)), int(S("sporeling_brood", "max_alive", 6)) - alive_minions())
	for k in n:
		var x: float = global_position.x + (k - 1) * 2.0 * TILE
		summon("sporeling", Vector2(x, global_position.y - 4.0), int(S("sporeling_brood", "minion_hp", 45)), dmg_of("sporeling_brood"), "hop",
				{"speed": 75.0, "explode": int(S("sporeling_brood", "explode", 18)), "fx": "rot_bloom"})


func tele_root_submerge() -> void:
	velocity.x = 0.0
	sfx("spell")


func on_root_submerge() -> void:
	hidden_body = true
	contact_on = false
	_sub_x = ppos().x + (6.0 if _rng.randf() < 0.5 else -6.0) * TILE


func tick_root_submerge(delta: float) -> void:
	if fmod(t, 0.1) < delta:
		var x: float = lerpf(global_position.x, _sub_x, t / maxf(duration(), 0.01))
		Combat.spawn_burst(Vector2(x, floor_y_at(x, global_position.y - 2 * TILE, 6)), Color(0.45, 0.35, 0.25), 4, 60.0)


func end_root_submerge() -> void:
	var y: float = floor_y_at(_sub_x, ppos().y - 6 * TILE, 16)
	if not Combat.box_hits(Rect2(Vector2(_sub_x - box.x * 0.5, y - box.y), box)):
		global_position = Vector2(_sub_x, y)
	hidden_body = false
	contact_on = true
	sfx("aoe")
	var r: float = float(S("root_submerge", "spike_radius_tiles", 3))
	for k in 5:
		pillar_at(global_position.x + (k - 2) * r * TILE * 0.5, 1.0, 2.0, 0.0, dmg_of("root_submerge"), "rot_bloom", 0.35)


func tele_rot_wave() -> void:
	velocity.x = 0.0
	squash = Vector2(1.1, 0.9)
	sfx("roar")


func on_rot_wave() -> void:
	sfx("aoe")
	var spd: float = float(S("rot_wave", "speed", 192))
	for d: float in [1.0, -1.0]:
		var h: BossHazard = shockwave(global_position.x, d, 22.0, dmg_of("rot_wave"), "rot_bloom", spd, 16.0)
		h.fx_stacks = 2
		h.color = Color(0.55, 0.75, 0.25)


func flips() -> bool:
	return true
