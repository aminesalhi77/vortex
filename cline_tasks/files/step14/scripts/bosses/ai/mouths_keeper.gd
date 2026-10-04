extends Boss
## 4 · The Mouth's Keeper — armoured bruiser of the Last Bridge (Ash Halls).
## Art parts in the fight: the pauldron spikes hover over his shoulders and are
## ripped off and thrown (Spike Volley: they stick, glow and explode); the
## banner is planted as a 200-HP part that sends fire waves; Bridge Break
## really drops a 4-tile piece of the floor into the dark for 12 s.

var _banner: BossPart = null
var _banner_t: float = 0.0
var _banner_waves: int = 0
var _charge_x0: float = 0.0
var _trail_t: float = 0.0
var _erupt_t: float = 3.0
var _break_cells: Array = []
var _break_x: float = 0.0


func setup_boss() -> void:
	mode = "ground"
	glow_color = Color(1.0, 0.55, 0.15, 0.55)
	glow_radius = 64.0
	light_color = Color(1.0, 0.55, 0.2)
	light_tiles = 5.0
	leash_tiles = 40.0
	enrage_time = 99999.0
	fire_mult = 0.6
	orbit_regrow = 6.0
	add_orbiters(["spike", "spike", "spike", "spike"], 26.0, 0.9, 0.3)
	orbit_center = Vector2(0, -box.y * 0.3)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if dead or _intro > 0.0:
		return
	if _banner != null:
		if not is_instance_valid(_banner) or _banner.health.dead:
			_drop_banner()
		else:
			_banner_t += delta
			Bosses.light_at("keeper_banner", _banner.global_position, Color(1.0, 0.5, 0.15), 4.0, 0.8)
			if _banner_waves < int(S("banner_plant", "waves", 3)) and _banner_t >= 1.0 + _banner_waves * 1.0:
				_banner_waves += 1
				for d: float in [1.0, -1.0]:
					var h: BossHazard = shockwave(_banner.global_position.x, d, 14.0, int(dmg_of("banner_plant") * 0.7), "cinderbrand", 230.0, 12.0)
					h.color = Color(1.0, 0.5, 0.1)
				sfx("spell")
			if _banner_t >= float(S("banner_plant", "dur", 8.0)):
				_banner.queue_free()
				_drop_banner()
	if phase >= 3:
		_erupt_t -= delta
		if _erupt_t <= 0.0:
			_erupt_t = float(S("eruption", "cd", 3.0))
			for k in int(S("eruption", "columns", 2)):
				var x: float = ppos().x + (k * 2 - 1) * _rng.randf_range(1.0, 4.0) * TILE
				var h2: BossHazard = pillar_at(x, 1.5, 6.0, float(S("eruption", "tele", 0.8)), dmg_of("eruption"), "cinderbrand", float(S("eruption", "dur", 0.6)))
				h2.color = Color(1.0, 0.45, 0.1)


func _drop_banner() -> void:
	_banner = null
	dmg_mult = 1.5 if enraged else 1.0
	Bosses.clear_light("keeper_banner")


# ---------------------------------------------------------------- states

func tick_advance(delta: float) -> void:
	walk_to_x(ppos().x, walk_speed, delta)


func tele_cleave() -> void:
	face_player()
	velocity.x = 0.0
	lean = -0.1


func on_cleave() -> void:
	sfx("melee")
	var r: float = float(S("cleave", "radius", 80))
	melee_arc(r, float(S("cleave", "arc", 270)), dmg_of("cleave"), 320.0, "cinderbrand")
	Combat.spawn_ring(center(), r, Color(1.0, 0.6, 0.2), 0.25)
	for k in 2:
		var x: float = global_position.x + facing * (2.0 + k * 2.0) * TILE
		var fy: float = floor_y_at(x, global_position.y - 2 * TILE, 6)
		var h: BossHazard = zone_rect(Rect2(x - TILE, fy - 6.0, 2 * TILE, 6.0), 0.0, 6, "molten_weight", 4.0, 0.5)
		h.color = Color(1.0, 0.4, 0.05)


func tele_banner_plant() -> void:
	velocity.x = 0.0
	sfx("roar")


func on_banner_plant() -> void:
	if _banner != null:
		finish()
		return
	var x: float = global_position.x - facing * 2.0 * TILE
	var y: float = floor_y_at(x, global_position.y - 3 * TILE, 8)
	_banner = add_part("banner", Vector2(x, y - 22.0), int(S("banner_plant", "banner_hp", 200)), false, "banner")
	_banner.glow_color = Color(1.0, 0.5, 0.1, 0.4)
	_banner_t = 0.0
	_banner_waves = 0
	dmg_mult *= 1.15
	sfx("aoe")
	Bosses.shake(4.0, 0.3)
	finish()


func tele_molten_charge() -> void:
	face_player()
	velocity.x = -facing * 30.0
	sfx("roar")


func on_molten_charge() -> void:
	_charge_x0 = global_position.x
	_trail_t = 0.0


func tick_molten_charge(delta: float) -> void:
	velocity.x = facing * float(S("molten_charge", "speed", 256)) * speed_mult
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.15
		var fy: float = floor_y_at(global_position.x, global_position.y - TILE, 4)
		var h: BossHazard = zone_rect(Rect2(global_position.x - 10.0, fy - 5.0, 20.0, 5.0), 0.0, 4, "molten_weight", 4.0, 0.5)
		h.color = Color(1.0, 0.4, 0.05)
	if player_in_rect(hurt_rect().grow(6.0)):
		hurt_player(dmg_of("molten_charge"), Vector2(facing * 420.0, -280.0), "cinderbrand")
	var wall: bool = Combat.is_solid_px(global_position + Vector2(facing * (box.x * 0.5 + 4.0), -box.y * 0.5))
	if wall or absf(global_position.x - _charge_x0) > 22 * TILE:
		if wall:
			Bosses.shake(6.0, 0.3)
		finish()


func end_molten_charge() -> void:
	velocity.x = 0.0


func tele_bridge_break() -> void:
	velocity.x = 0.0
	_break_x = ppos().x
	var w: float = float(S("bridge_break", "segment_tiles", 4)) * TILE
	var fy: float = floor_y_at(_break_x, ppos().y - 2 * TILE, 8)
	var h: BossHazard = zone_rect(Rect2(_break_x - w * 0.5, fy - 3.0 * TILE, w, 3.0 * TILE), float(st.get("tele", 1.5)), 0, "", 0.1)
	h.color = Color(1.0, 0.35, 0.1)
	sfx("spell")


func on_bridge_break() -> void:
	sfx("aoe")
	Bosses.shake(10.0, 0.6)
	var seg: int = int(S("bridge_break", "segment_tiles", 4))
	var fy: float = floor_y_at(_break_x, ppos().y - 2 * TILE, 8)
	var tx0: int = floori(_break_x / TILE) - seg / 2
	var ty: int = floori(fy / TILE)
	var cells: Array = []
	for k in seg:
		cells.append(Vector2i(tx0 + k, ty))
		cells.append(Vector2i(tx0 + k, ty + 1))
	Bosses.erase_tiles(cells, float(S("bridge_break", "reform", 12.0)))
	zone_rect(Rect2(_break_x - seg * TILE * 0.5, fy - 2 * TILE, seg * TILE, 2 * TILE), 0.0, dmg_of("bridge_break"), "cinderbrand", 0.2)
	for k in 10:
		Combat.spawn_burst(Vector2(_break_x + _rng.randf_range(-seg, seg) * TILE * 0.5, fy), Color(0.4, 0.3, 0.3), 6, 140.0)


func tele_core_pulse() -> void:
	velocity.x = 0.0
	glow_color = Color(1.0, 0.9, 0.7, 0.9)
	var h: BossHazard = zone_circle(center(), float(S("core_pulse", "radius_tiles", 7)) * TILE, float(st.get("tele", 1.2)), 0, "", 0.05)
	h.color = Color(1.0, 0.6, 0.2)
	sfx("spell")


func on_core_pulse() -> void:
	glow_color = Color(1.0, 0.55, 0.15, 0.55)
	Bosses.fx_flash(Color(1.0, 0.95, 0.85), 0.12)
	Bosses.shake(8.0, 0.4)
	sfx("aoe")
	zone_circle(center(), float(S("core_pulse", "radius_tiles", 7)) * TILE, 0.0, dmg_of("core_pulse"), "cinderbrand", 0.25)
	Combat.spawn_ring(center(), float(S("core_pulse", "radius_tiles", 7)) * TILE, Color(1.0, 0.8, 0.4), 0.35)


func tele_spike_volley() -> void:
	face_player()
	velocity.x = 0.0
	sfx("roar")


func on_spike_volley() -> void:
	sfx("projectile")
	var n: int = int(S("spike_volley", "count", 4))
	for k in n:
		var target: Vector2 = ppos() + Vector2((k - (n - 1) * 0.5) * 3.0 * TILE, -2.0)
		var on_end := func(at: Vector2, _ex: bool, _r: String) -> void:
			var h: BossHazard = zone_circle(at, 2.0 * TILE, 1.0, int(S("spike_volley", "explode", 20)), "cinderbrand", 0.2)
			h.color = Color(1.0, 0.5, 0.1)
			h.sfx_on_active = "aoe"
		var i: int = pick_orbiter(false)
		if i >= 0:
			lob_orbiter(i, target, 0.9 + k * 0.1, dmg_of("spike_volley"), "", {"on_end": on_end})
		else:
			lob(center(), target, 0.9 + k * 0.1, dmg_of("spike_volley"), "spike", "", {"on_end": on_end})


func on_eruption() -> void:
	finish()


func on_death() -> void:
	if _banner != null and is_instance_valid(_banner):
		_banner.queue_free()
	Bosses.clear_light("keeper_banner")
