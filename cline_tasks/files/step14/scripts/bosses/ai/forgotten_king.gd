extends Boss
## O6 · The Forgotten King of Crystal — a teleporting caster on a glass throne.
## Art parts in the fight: the five anchor crystals hang around the chamber in a
## slow ring (300 HP each; break them and he has nowhere to Blink); every
## anchor fires a shard in Shard Cascade; the courtiers are his crystal court.
## Mirror Court splits him into three, and only one casts real shards.

const ANCHORS := ["anchor_0", "anchor_1", "anchor_2", "anchor_3", "anchor_4"]

var _ring_a: float = 0.0
var _blink_i: int = 0
var _beam_aim: Vector2 = Vector2.ZERO
var _aiming: bool = false
var _decoys: Array = []
var _fakes: Array = []              # [{pos, vel, life}]
var _court_t: float = 0.0
var _crown_on: bool = false


func setup_boss() -> void:
	mode = "teleport"
	gravity = 0.0
	glow_color = Color(0.55, 0.3, 0.75, 0.5)
	glow_radius = 56.0
	light_color = Color(0.7, 0.35, 0.9)
	light_tiles = 4.0
	leash_tiles = 45.0
	enrage_time = 99999.0
	for k in ANCHORS.size():
		var p: BossPart = add_part(ANCHORS[k], home, 300, false, "anchor")
		p.glow_color = Color(0.75, 0.85, 1.0, 0.25)
		p.bob = 2.0
		p.set_meta("i", k)


func flips() -> bool:
	return true


func _anchor_pos(k: int) -> Vector2:
	var a: float = _ring_a + TAU * k / ANCHORS.size()
	return home + Vector2(cos(a) * 10.0 * TILE, -5.0 * TILE + sin(a) * 4.0 * TILE)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	_ring_a += delta * 0.15
	for p: Variant in live_parts("anchor"):
		var bp: BossPart = p
		bp.global_position = bp.global_position.lerp(_anchor_pos(int(bp.get_meta("i"))), minf(delta * 2.0, 1.0))
	for i in range(_fakes.size() - 1, -1, -1):
		var f: Dictionary = _fakes[i]
		f["pos"] = (f["pos"] as Vector2) + (f["vel"] as Vector2) * delta
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0 or Combat.is_solid_px(f["pos"]):
			Combat.spawn_burst(f["pos"], Color(0.8, 0.9, 1.0, 0.5), 3, 40.0)
			_fakes.remove_at(i)


func _on_damaged(info: DamageInfo, dealt: int) -> void:
	super._on_damaged(info, dealt)
	var cls: String = health.last_class
	if (cls == "ranger" or cls == "mage") and float(cd.get("blink", 0.0)) <= 0.0 and not telegraphing and state != "blink" and _rng.randf() < 0.3 and live_parts("anchor").size() > 0:
		go("blink")


# ---------------------------------------------------------------- states

func tick_throne_idle(_delta: float) -> void:
	face_player()


func can_start(s: String) -> bool:
	if s == "blink":
		return live_parts("anchor").size() > 0
	return true


func tele_blink() -> void:
	sfx("spell")
	glow_color = Color(0.85, 0.9, 1.0, 0.9)


func on_blink() -> void:
	var anchors: Array = live_parts("anchor")
	glow_color = Color(0.55, 0.3, 0.75, 0.5)
	if anchors.is_empty():
		return
	var a: BossPart = anchors[_blink_i % anchors.size()]
	_blink_i += 1
	Combat.spawn_burst(center(), Color(0.8, 0.9, 1.0), 20, 160.0)
	global_position = a.global_position + Vector2(0, box.y * 0.5)
	Combat.spawn_burst(center(), Color(0.8, 0.9, 1.0), 20, 160.0)
	face_player()


func on_shard_cascade() -> void:
	sfx("projectile")
	for p: Variant in live_parts("anchor"):
		var bp: BossPart = p
		shoot(bp.global_position, aim(bp.global_position, 250.0), dmg_of("shard_cascade"), String(ANCHORS[int(bp.get_meta("i"))]), "crystallized", {"size": 0.8, "color": Color(0.8, 0.9, 1.0), "glow": true})
	if live_parts("anchor").is_empty():
		for k in 5:
			shoot(center(), aim(center(), 250.0, (k - 2) * 12.0), dmg_of("shard_cascade"), "anchor_0", "crystallized", {"size": 0.8})


func tele_ice_spikes() -> void:
	face_player()
	sfx("spell")


func on_ice_spikes() -> void:
	var dir: float = signf(pdx()) if pdx() != 0.0 else 1.0
	var spd: float = float(S("ice_spikes", "speed", 192))
	var x0: float = global_position.x
	var fy0: float = floor_y_at(x0, global_position.y - 2 * TILE, 30)
	for k in 16:
		var x: float = x0 + dir * (k + 1) * TILE
		var h: BossHazard = pillar_at(x, 1.0, 2.0, 0.15 + k * TILE / spd, dmg_of("ice_spikes"), "crystallized", 0.35)
		h.color = Color(0.75, 0.9, 1.0)
		if absf(h.rect.end.y - fy0) > 6 * TILE:
			h.queue_free()


func tele_heart_beam() -> void:
	_aiming = true
	sfx("spell")


func tele_tick_heart_beam(_delta: float) -> void:
	if tele_left > 0.3:
		_beam_aim = pcenter()


func on_heart_beam() -> void:
	_aiming = false
	var from: Vector2 = center()
	var h: BossHazard = beam(from, (_beam_aim - from).angle(), 30 * TILE, 12.0, float(S("heart_beam", "dur", 1.0)), 0.3, dmg_of("heart_beam"), 0.0, "forgotten")
	h.color = Color(0.35, 0.1, 0.45)
	sfx("projectile")


func tele_royal_summons() -> void:
	sfx("roar")


func on_royal_summons() -> void:
	pull_player(global_position + Vector2(facing * 20.0, -10.0), float(S("royal_summons", "pull", 96)) * 2.0, float(S("royal_summons", "dur", 0.8)))


func end_royal_summons() -> void:
	if player_in_circle(global_position + Vector2(0, -20), 3.0 * TILE):
		hurt_player(dmg_of("royal_summons"), Vector2(0, 300.0), "crystallized")
		Bosses.shake(6.0, 0.3)


func on_courtiers() -> void:
	sfx("summon")
	var n: int = mini(int(S("courtiers", "count", 2)), int(S("courtiers", "max_alive", 4)) - alive_minions())
	for k in n:
		var x: float = global_position.x + (k * 2 - 1) * 3.0 * TILE
		var y: float = floor_y_at(x, global_position.y - 2 * TILE, 30)
		summon("courtier", Vector2(x, y), int(S("courtiers", "minion_hp", 150)), dmg_of("courtiers"), "walk",
				{"speed": 50.0, "defense": 10, "fx": "crystallized", "tint": Color(0.85, 0.9, 1.0)})


func tele_crown_prism() -> void:
	sfx("spell")


func on_crown_prism() -> void:
	_crown_on = true
	var from: Vector2 = global_position + Vector2(0, -box.y * 0.95)
	var n: int = int(S("crown_prism", "beams", 3))
	for k in n:
		var a: float = (pcenter() - from).angle() + TAU * k / n
		var h: BossHazard = beam(from, a, 24 * TILE, 6.0, float(S("crown_prism", "dur", 2.0)), 0.25, dmg_of("crown_prism"), PI * 0.6, "crystallized")
		h.color = Color(0.9, 0.6, 1.0)


func end_crown_prism() -> void:
	_crown_on = false


func on_mirror_court() -> void:
	sfx("spell")
	_decoys.clear()
	var anchors: Array = live_parts("anchor")
	for k in int(S("mirror_court", "images", 3)) - 1:
		var at: Vector2 = (anchors[k % anchors.size()] as BossPart).global_position + Vector2(0, box.y * 0.5) if not anchors.is_empty() else center() + Vector2((k * 2 - 1) * 6 * TILE, 0)
		var d: BossPart = add_part("body", at - Vector2(0, box.y * 0.5), 1, false, "")
		d.tint = Color(0.9, 0.95, 1.0, 0.85)
		_decoys.append(d)
	# the real one moves too, so you have to watch who casts real shards
	var spots: Array = [center()]
	for d: Variant in _decoys:
		spots.append((d as BossPart).global_position)
	var real: int = _rng.randi() % spots.size()
	var tmp: Vector2 = spots[real]
	if real > 0:
		(_decoys[real - 1] as BossPart).global_position = center()
		global_position = tmp + Vector2(0, box.y * 0.5)
	_court_t = 0.0


func tick_mirror_court(delta: float) -> void:
	_court_t -= delta
	if _court_t > 0.0:
		return
	_court_t = 1.0
	shoot(center(), aim(center(), 230.0), dmg_of("mirror_court"), "anchor_2", "crystallized", {"size": 0.8, "glow": true})
	for d: Variant in _decoys:
		if is_instance_valid(d):
			var dp: Vector2 = (d as BossPart).global_position
			_fakes.append({"pos": dp, "vel": (pcenter() - dp).normalized() * 230.0, "life": 2.5})


func end_mirror_court() -> void:
	for d: Variant in _decoys:
		if is_instance_valid(d):
			Combat.spawn_burst((d as BossPart).global_position, Color(0.8, 0.9, 1.0), 16, 120.0)
			(d as Node).queue_free()
	_decoys.clear()


func draw_fx(ci: Node2D) -> void:
	if _aiming and telegraphing:
		ci.draw_line(ci.to_local(center()), ci.to_local(center() + (_beam_aim - center()).normalized() * 30 * TILE), Color(0.6, 0.2, 0.7, 0.5 + 0.3 * sin(anim_t * 30.0)), 1.5)
	var tx: Texture2D = BossData.sprite(id, "anchor_2")
	for f: Dictionary in _fakes:
		if tx != null:
			ci.draw_texture(tx, ci.to_local(f["pos"]) - tx.get_size() * 0.4, Color(1, 1, 1, 0.75))


func on_death() -> void:
	end_mirror_court()
	_fakes.clear()
