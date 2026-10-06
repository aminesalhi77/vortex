class_name RaceEffects
extends Node2D

# ============================================================
#	RaceEffects — signature race moments + the race items' visuals (task 15f)
# ============================================================
# Brief §11 and 15_character_creation.md §1.3. Cosmetic only: nothing here
# touches a stat (race_probe checks the stats are identical with it on or off).
#
#   Human    a small Well-sigil glows on the palm when near a Well
#   Hollin   ore glints pulse through nearby stone as they walk past
#            (+ Grainsense: ore within 3 tiles always glints faintly, through walls)
#   Vessari  crystal shards drift into an orbit during a long idle
#            (+ Tuning Shard carried: crystal ore within 8 tiles pulses)
#   Murrow   mushrooms sprout at their feet when they stand still too long
#   Cindrel  ember sparks drift off them in water
#   Hushed   their shadow lags 0.2 s behind them
#   Ember Flask held: a small flame at the hand.  Hum-Stone held: an arrow to the nearest Well.
#
# Wells do not exist yet: until they do (task 14e), the world spawn stands in for
# "the nearest Well" (doc §1.3, Hum-Stone). Nodes in the group "wells" win when present.

const ART := "res://assets/sprites/race_effects/"
const ORE_TILES: Array[int] = [Constants.T_COPPER, Constants.T_IRON, Constants.T_GOLD, Constants.T_CRYSTAL,
	Constants.T_OBSIDIAN, Constants.T_COPPER_EXPOSED, Constants.T_IRON_EXPOSED, Constants.T_GOLD_EXPOSED,
	Constants.T_CRYSTAL_EXPOSED, Constants.T_OBSIDIAN_EXPOSED]
const CRYSTAL_TILES: Array[int] = [Constants.T_CRYSTAL, Constants.T_CRYSTAL_EXPOSED, Constants.T_CRYSTAL_FORMATION]
const ORE_RADIUS := 3
const TUNING_RADIUS := 8
const SCAN_EVERY := 0.25
const WELL_NEAR_TILES := 8.0
const IDLE_SHARDS := 4.0
const IDLE_MUSHROOMS := 3.0
const SHADOW_LAG := 0.2
const MAX_GLINTS := 48

var player: Node2D = null
var race_id: String = "human"
var enabled: bool = true

var _t: float = 0.0
var _scan_t: float = 0.0
var _idle_t: float = 0.0
var _glints: Array[Sprite2D] = []
var _glint_cells: Array = []        # [Vector2i, kind ("ore" | "crystal")]
var _shards: Array[Sprite2D] = []
var _mushrooms: Array[Sprite2D] = []
var _sigil: Sprite2D
var _flame: Sprite2D
var _arrow: Sprite2D
var _sparks: CPUParticles2D
var _history: Array = []            # [[time, global_position]] for the Hushed shadow
var _shadow_base: Vector2 = Vector2.ZERO
var _walk_pulse: float = 0.0
var _well_cache: Variant = null


func _init() -> void:
	name = "RaceEffects"
	z_index = 2


static func tex(n: String) -> Texture2D:
	var p: String = ART + n + ".png"
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _sprite(n: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex(n)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.visible = false
	return s


func _ready() -> void:
	player = get_parent() as Node2D
	var c: Variant = player.get("character") if player != null else null
	race_id = str((c as Dictionary).get("race", "human")) if c is Dictionary else "human"
	_sigil = _sprite("well_sigil")
	add_child(_sigil)
	_flame = _sprite("ember_flame")
	add_child(_flame)
	_arrow = _sprite("hum_arrow")
	add_child(_arrow)
	for i: int in 3:
		var s := _sprite("shard")
		add_child(s)
		_shards.append(s)
	for i: int in 4:
		var m := _sprite("mushroom_%d" % (i % 3))
		m.centered = false
		add_child(m)
		_mushrooms.append(m)
	for i: int in MAX_GLINTS:
		var g := _sprite("glint")
		g.top_level = true
		g.z_index = 20
		add_child(g)
		_glints.append(g)
	_sparks = CPUParticles2D.new()
	_sparks.name = "EmberSparks"
	_sparks.emitting = false
	_sparks.amount = 14
	_sparks.lifetime = 0.9
	_sparks.texture = tex("spark")
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 35.0
	_sparks.gravity = Vector2(0, -30)
	_sparks.initial_velocity_min = 12.0
	_sparks.initial_velocity_max = 28.0
	_sparks.position = Vector2(0, -24)
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sparks.emission_rect_extents = Vector2(6, 14)
	_sparks.color = Color(1.0, 0.6, 0.25)
	add_child(_sparks)
	var sh: Variant = player.get("shadow")
	if sh is Node2D:
		_shadow_base = (sh as Node2D).position


func _process(delta: float) -> void:
	if player == null or not enabled:
		return
	_t += delta
	var v: Variant = player.get("velocity")
	var moving: bool = v is Vector2 and (v as Vector2).length() > 12.0
	_idle_t = 0.0 if moving or bool(player.get("crawling")) else _idle_t + delta
	_walk_pulse = minf(_walk_pulse + delta * 3.0, 1.0) if moving else maxf(_walk_pulse - delta, 0.0)
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = SCAN_EVERY
		_scan()
	_update_glints()
	_update_sigil()
	_update_shards()
	_update_mushrooms(delta, moving)
	_update_sparks()
	_update_shadow()
	_update_items()


# ------------------------------------------------------------ helpers
func _world() -> Object:
	var w: Variant = player.get("world")
	return w if w is Object else null


func _stats_flag(f: String) -> bool:
	var st: Variant = player.get("stats")
	return st is PlayerStats and (st as PlayerStats).has_flag(f)


func _holding(id: String) -> bool:
	return player.get("_held_id") != null and str(player.get("_held_id")) == id


func _carries(id: String) -> bool:
	var inv: Variant = player.get("inventory")
	return inv is Object and (inv as Object).has_method("count_item") and int((inv as Object).call("count_item", id)) > 0


func _hand_global() -> Vector2:
	var body: Variant = player.get("body")
	if body is PlayerBody and (body as PlayerBody).rig != null:
		return player.to_global((body as PlayerBody).hand_in_player())
	var dir: float = -1.0 if (player.get("facing") as Vector2).x < 0.0 else 1.0
	return player.global_position + Vector2(7.0 * dir, -13.0)


# The nearest Well: a node in group "wells", else the world spawn (until 14e).
func nearest_well() -> Vector2:
	var best: Variant = null
	var bd: float = INF
	for n: Node in get_tree().get_nodes_in_group("wells") if is_inside_tree() else []:
		if n is Node2D:
			var d: float = (n as Node2D).global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = (n as Node2D).global_position
	if best != null:
		return best
	if _well_cache == null:
		var w: Object = _world()
		if w != null and w.has_method("find_spawn"):
			var sp: Vector3i = w.call("find_spawn")
			var top: int = w.call("get_top_solid_z", sp.x, 0)
			_well_cache = Constants.tile_to_screen(sp.x, top) + Vector2(8.0, 0.0)
		else:
			_well_cache = Vector2.ZERO
	return _well_cache


# ------------------------------------------------------------ Hollin / Vessari: glints
func _scan() -> void:
	_glint_cells.clear()
	var w: Object = _world()
	if w == null:
		return
	var center: Vector2i = Constants.screen_to_tile(player.position + Vector2(0, -22))
	var ore: bool = _stats_flag("ore_sense") or race_id == "hollin"
	var tuning: bool = _carries("tuning_shard") or _holding("tuning_shard")
	var rad: int = TUNING_RADIUS if tuning else (ORE_RADIUS if ore else 0)
	if rad == 0:
		return
	for dz: int in range(-rad, rad + 1):
		for dx: int in range(-rad, rad + 1):
			if dx * dx + dz * dz > rad * rad:
				continue
			var cx: int = center.x + dx
			var cz: int = center.y + dz
			var t: int = w.call("get_tile", cx, 0, cz)
			if tuning and CRYSTAL_TILES.has(t):
				_glint_cells.append([Vector2i(cx, cz), "crystal"])
			elif ore and ORE_TILES.has(t) and absi(dx) <= ORE_RADIUS and absi(dz) <= ORE_RADIUS and dx * dx + dz * dz <= ORE_RADIUS * ORE_RADIUS:
				_glint_cells.append([Vector2i(cx, cz), "ore"])
			if _glint_cells.size() >= MAX_GLINTS:
				return


func _update_glints() -> void:
	for i: int in _glints.size():
		var g: Sprite2D = _glints[i]
		if i >= _glint_cells.size():
			g.visible = false
			continue
		var cell: Vector2i = _glint_cells[i][0]
		var kind: String = _glint_cells[i][1]
		g.visible = true
		g.global_position = Constants.tile_to_screen(cell.x, cell.y) + Vector2(8.0, 8.0)
		var ph: float = _t * (2.4 if kind == "crystal" else 3.2) + float((cell.x * 7 + cell.y * 3) % 11)
		var base: float = 0.35 + 0.25 * sin(ph)
		var pulse: float = _walk_pulse * (0.5 + 0.5 * sin(_t * 6.0 - float(absi(cell.x) % 5)))
		g.modulate = (Color(0.6, 0.95, 1.0) if kind == "crystal" else Color(1.0, 0.86, 0.45))
		g.modulate.a = clampf(base + (pulse * 0.5 if race_id == "hollin" else 0.0), 0.0, 1.0)


# ------------------------------------------------------------ Human: palm sigil near a Well
func _update_sigil() -> void:
	var near: bool = race_id == "human" and player.global_position.distance_to(nearest_well()) <= WELL_NEAR_TILES * 16.0
	_sigil.visible = near
	if near:
		_sigil.global_position = _hand_global()
		_sigil.modulate.a = 0.55 + 0.45 * sin(_t * 3.0)


# ------------------------------------------------------------ Vessari: orbiting shards on a long idle
func _update_shards() -> void:
	var on: bool = race_id == "vessari" and _idle_t >= IDLE_SHARDS
	var k: float = clampf((_idle_t - IDLE_SHARDS) / 1.5, 0.0, 1.0)
	for i: int in _shards.size():
		var s: Sprite2D = _shards[i]
		s.visible = on
		if on:
			var a: float = _t * 0.9 + float(i) * TAU / 3.0
			s.position = Vector2(cos(a) * 15.0, -26.0 + sin(a) * 5.0)
			s.z_index = 1 if sin(a) > 0.0 else -3
			s.modulate.a = k * (0.75 + 0.25 * sin(_t * 2.0 + float(i)))


# ------------------------------------------------------------ Murrow: mushrooms when still
func _update_mushrooms(delta: float, moving: bool) -> void:
	var murrow: bool = race_id == "murrow"
	for i: int in _mushrooms.size():
		var m: Sprite2D = _mushrooms[i]
		var start: float = IDLE_MUSHROOMS + float(i) * 0.9
		var grow: float = clampf((_idle_t - start) / 0.8, 0.0, 1.0) if murrow and not moving else 0.0
		m.visible = grow > 0.0
		m.scale = Vector2.ONE * grow
		var off: Array = [-11.0, 8.0, -4.0, 13.0]
		var tex_h: float = float(m.texture.get_height()) if m.texture != null else 8.0
		m.position = Vector2(float(off[i]), -tex_h * grow + 1.0)


func mushrooms_shown() -> int:
	var n: int = 0
	for m: Sprite2D in _mushrooms:
		if m.visible:
			n += 1
	return n


# ------------------------------------------------------------ Cindrel: sparks in water
func _update_sparks() -> void:
	var rt: Node = player.get_node_or_null("StatsRuntime")
	var wet: bool = rt != null and bool((rt.get("ctx") as Dictionary).get("in_water", false))
	_sparks.emitting = race_id == "cindrel" and wet


# ------------------------------------------------------------ Hushed: the late shadow
func _update_shadow() -> void:
	var sh: Variant = player.get("shadow")
	if not (sh is Node2D):
		return
	var now: float = _t
	_history.append([now, player.global_position])
	while _history.size() > 2 and float(_history[1][0]) <= now - SHADOW_LAG:
		_history.pop_front()
	if race_id != "hushed":
		return
	var past: Vector2 = player.global_position
	if not _history.is_empty() and float(_history[0][0]) <= now - SHADOW_LAG + 0.02:
		past = _history[0][1]
	var step: Variant = player.get("_step_offset")
	(sh as Node2D).position = _shadow_base + Vector2(0.0, float(step) if step != null else 0.0) + (past - player.global_position)


func shadow_lag_offset() -> Vector2:
	var sh: Variant = player.get("shadow")
	return (sh as Node2D).position - _shadow_base if sh is Node2D else Vector2.ZERO


# ------------------------------------------------------------ held race items
func _update_items() -> void:
	_flame.visible = _holding("ember_flask")
	if _flame.visible:
		_flame.global_position = _hand_global() + Vector2(0, -6)
		_flame.modulate.a = 0.8 + 0.2 * sin(_t * 11.0)
	_arrow.visible = _holding("hum_stone")
	if _arrow.visible:
		var to: Vector2 = nearest_well() - player.global_position
		_arrow.position = Vector2(0, -58)
		_arrow.global_rotation = to.angle()
		_arrow.modulate.a = 0.7 + 0.3 * sin(_t * 2.0)


func hum_direction() -> Vector2:
	return (nearest_well() - player.global_position).normalized()


func state() -> Dictionary:
	var g: int = 0
	for s: Sprite2D in _glints:
		if s.visible:
			g += 1
	var sh: int = 0
	for s: Sprite2D in _shards:
		if s.visible:
			sh += 1
	return {"glints": g, "shards": sh, "mushrooms": mushrooms_shown(), "sparks": _sparks.emitting,
		"sigil": _sigil.visible, "flame": _flame.visible, "arrow": _arrow.visible, "shadow_lag": shadow_lag_offset()}
