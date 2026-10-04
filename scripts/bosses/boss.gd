class_name Boss
extends Node2D
## Base for all 16 bosses. Data (stats, states, patterns, effects, dialogue,
## sfx, music) comes from data/bosses.json; a subclass in scripts/bosses/ai/
## only writes what each state DOES:
##   tele_<state>()        once, when the telegraph starts (optional)
##   on_<state>()          once, when the attack starts
##   tick_<state>(delta)   every frame while it runs (optional)
##   end_<state>()         when it ends (optional)
## The base runs the state machine (telegraph -> active -> cooldown -> next in
## the phase pattern; never random per tick), phases, enrage, despawn, contact
## damage, movement modes, the procedural animation and the death sequence.
## Origin = bottom-centre of the body (feet), like the player and Enemy.

signal phase_changed(phase: int)
signal died_boss(boss: Boss)

const TILE: float = 16.0
const SHADER_CODE := """
shader_type canvas_item;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0);
float h(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	c.rgb *= tint.rgb;
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	c.rgb += glow.rgb * glow.a * c.a;
	float n = h(UV * vec2(textureSize(TEXTURE, 0)));
	if (n < dissolve) { c.a = 0.0; }
	else if (n < dissolve + 0.08 && dissolve > 0.0) { c.rgb = mix(c.rgb, vec3(1.0, 0.85, 0.6), 0.8); }
	COLOR = c;
}
"""

var id: String = ""
var data: Dictionary = {}
var states: Dictionary = {}
var health: BossHealth
var velocity: Vector2 = Vector2.ZERO
var facing: int = -1
var on_floor: bool = false
var phase: int = 1
var state: String = ""
var st: Dictionary = {}
var t: float = 0.0
var tele_left: float = 0.0
var telegraphing: bool = false
var hold: bool = false              # subclass keeps the state running past its duration
var cd: Dictionary = {}
var enraged: bool = false
var fight_time: float = 0.0
var home: Vector2 = Vector2.ZERO
var mode: String = "ground"         # ground, fly, burrow, swim, stationary, teleport
var box: Vector2 = Vector2(40, 90)
var gravity: float = 1200.0
var walk_speed: float = 60.0
var speed_mult: float = 1.0
var dmg_mult: float = 1.0
var fire_mult: float = 1.0
var dead: bool = false
var targetable: bool = true
var hidden_body: bool = false       # burrowed / phased into stone
var contact_on: bool = true
var leash_tiles: float = 60.0
var enrage_time: float = 240.0
var minions: Array = []
var parts: Array = []
var sprite: Sprite2D
var glow_sprite: Sprite2D
var glow_color: Color = Color(1, 0.6, 0.3, 0.6)
var glow_radius: float = 48.0
var light_color: Color = Color(1, 0.6, 0.3)
var light_tiles: float = 5.0
var anim: String = "idle"           # idle, move, tele, attack, hurt, roar, dead
var anim_t: float = 0.0
var turn_speed: float = 12.0        # how fast the body turns to face the player
var _turn_sx: float = 1.0           # current visual mirror of the body: 1 = art as drawn
var bob_amp: float = 1.5
var bob_rate: float = 1.4
var squash: Vector2 = Vector2.ONE
var lean: float = 0.0
var shake_px: float = 0.0
var pocketed: int = 0               # coins taken by Crown's Tithe, given back on death
var _flash: float = 0.0
var _pat_i: int = 0
var _death_t: float = -1.0
var _away_t: float = 0.0
var _win_t: float = -1.0
var _taunt_t: float = 10.0
var _low_said: bool = false
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _intro: float = 1.4             # rising out of the ground / fading in: no attacks, no damage
var overlay: Node2D                 # subclasses draw aim lines, chains, beams here (draw_fx)


# ---------------------------------------------------------------- setup

func setup(boss_id: String) -> void:
	id = boss_id
	data = BossData.get_boss(id)
	states = data.get("states", {})


func _ready() -> void:
	if data.is_empty():
		setup(id)
	_rng.seed = hash(id)
	add_to_group("bosses")
	z_index = 6
	var stt: Dictionary = data.get("stats", {})
	health = BossHealth.new()
	health.name = "Health"
	health.max_hp = int(stt.get("hp", 1000))
	health.defense = int(stt.get("defense", 0))
	health.team = DamageInfo.Team.ENEMY
	health.owner_node = self
	health.class_mult = data.get("class_mult", {})
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	walk_speed = float(stt.get("move", 4.0)) * TILE
	turn_speed = float(data.get("turn_speed", 12.0))
	_build_visuals()
	if home == Vector2.ZERO:
		home = global_position
	Combat.register(self)
	setup_boss()
	if state == "":
		_pat_i = 1
		go(_first_state())


## Subclass hook: set mode, box, glow, extra parts. Called once in _ready().
func setup_boss() -> void:
	pass


func _exit_tree() -> void:
	Combat.unregister(self)
	for m: Variant in minions:
		if is_instance_valid(m):
			(m as Node).queue_free()
	for p: Variant in parts:
		if is_instance_valid(p):
			(p as Node).queue_free()


func _build_visuals() -> void:
	var tex: Texture2D = BossData.sprite(id, "body")
	glow_sprite = Sprite2D.new()
	glow_sprite.texture = _radial_tex()
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_sprite.material = gm
	glow_sprite.z_index = -1
	add_child(glow_sprite)
	sprite = Sprite2D.new()
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat.shader = sh
	sprite.material = _mat
	add_child(sprite)
	overlay = Node2D.new()
	overlay.z_index = 35
	overlay.z_as_relative = false
	overlay.draw.connect(_on_overlay_draw)
	add_child(overlay)
	if tex != null:
		box = Vector2(tex.get_width() * 0.55, tex.get_height() * 0.85)
		sprite.offset = Vector2(0, -tex.get_height() * 0.5)


static var _radial: Texture2D = null


static func _radial_tex() -> Texture2D:
	if _radial != null:
		return _radial
	# Soft falloff (bright core, long faint tail) so the additive glow reads as
	# light, not as a flat disc.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_radial = gt
	return gt


# ---------------------------------------------------------------- Combat target API

func hurt_rect() -> Rect2:
	if not targetable or hidden_body:
		return Rect2(Vector2(-999999, -999999), Vector2.ONE)
	return Rect2(global_position - Vector2(box.x * 0.5, box.y), box)


func apply_knockback(kb: Vector2) -> void:
	var r: float = float((data.get("stats", {}) as Dictionary).get("kb", 1.0))
	if mode == "ground":
		velocity += kb * (1.0 - r)


func allow_hit(_info: DamageInfo) -> bool:
	return targetable and not hidden_body and not dead


func center() -> Vector2:
	return global_position + Vector2(0.0, -box.y * 0.5)


# ---------------------------------------------------------------- player helpers

func pc() -> Node2D:
	return Combat.player_combat


func player_alive() -> bool:
	var p: Node2D = pc()
	return p != null and not bool(p.get("dead"))


func ppos() -> Vector2:
	var p: Node2D = pc()
	return p.global_position if p != null else global_position


func pcenter() -> Vector2:
	return ppos() + Vector2(0.0, -13.0)


func pdist() -> float:
	return ppos().distance_to(global_position)


func pdx() -> float:
	return ppos().x - global_position.x


func face_player() -> void:
	facing = 1 if pdx() > 0.0 else -1


func hurt_player(dmg: int, kb: Vector2 = Vector2.ZERO, fx: String = "", fx_stacks: int = 1) -> int:
	if not player_alive() or dmg <= 0 and fx == "":
		return 0
	var dealt: int = 0
	if dmg > 0:
		var info := DamageInfo.make(maxi(int(roundf(dmg * dmg_mult)), 1), DamageInfo.Team.ENEMY, kb, self)
		dealt = Combat.hit(pc(), info)
	if (dealt > 0 or dmg <= 0) and fx != "":
		for i in fx_stacks:
			Bosses.status_apply(fx, self)
	if dealt > 0:
		on_hit_player(dealt)
	return dealt


func on_hit_player(_dealt: int) -> void:
	if _rng.randf() < 0.25:
		say("hit")


func player_in_rect(r: Rect2) -> bool:
	return player_alive() and (pc().call("hurt_rect") as Rect2).intersects(r)


func player_in_circle(c: Vector2, r: float) -> bool:
	if not player_alive():
		return false
	var pr: Rect2 = pc().call("hurt_rect")
	var q := Vector2(clampf(c.x, pr.position.x, pr.end.x), clampf(c.y, pr.position.y, pr.end.y))
	return q.distance_to(c) <= r


## Melee arc in front (degrees). Returns true if it hit.
func melee_arc(radius: float, arc_deg: float, dmg: int, kb: float = 260.0, fx: String = "", from: Vector2 = Vector2.INF) -> bool:
	var c: Vector2 = center() if from == Vector2.INF else from
	if not player_in_circle(c, radius):
		return false
	var a: float = (pcenter() - c).angle()
	var fwd: float = 0.0 if facing > 0 else PI
	if absf(angle_difference(a, fwd)) > deg_to_rad(arc_deg) * 0.5 + 0.2 and c.distance_to(pcenter()) > 18.0:
		return false
	return hurt_player(dmg, Vector2(facing * kb, -kb * 0.6), fx) > 0


# ---------------------------------------------------------------- numbers from data

func S(s: String, key: String, def: Variant = 0.0) -> Variant:
	return (states.get(s, {}) as Dictionary).get(key, def)


func dmg_of(s: String) -> int:
	return int(S(s, "dmg", 0))


func stat(key: String, def: Variant = 0) -> Variant:
	return (data.get("stats", {}) as Dictionary).get(key, def)


# ---------------------------------------------------------------- state machine

func _first_state() -> String:
	var pat: Array = _pattern()
	return String(pat[0]) if not pat.is_empty() else ""


func _pattern() -> Array:
	var pats: Dictionary = data.get("pattern", {})
	var key: String = str(phase)
	while not pats.has(key) and int(key) > 1:
		key = str(int(key) - 1)
	return pats.get(key, [])


func go(s: String) -> void:
	if s == "" or dead:
		return
	if has_method("end_" + state) and state != "":
		call("end_" + state)
	state = s
	st = states.get(s, {})
	t = 0.0
	hold = false
	var k: float = 1.0 / speed_mult
	if enraged:
		k *= 0.8
	tele_left = float(st.get("tele", 0.0)) * k
	telegraphing = tele_left > 0.0
	if telegraphing:
		anim = "tele"
		anim_t = 0.0
		if has_method("tele_" + s):
			call("tele_" + s)
	else:
		_begin()


func _begin() -> void:
	telegraphing = false
	t = 0.0
	anim = "attack" if float(st.get("dmg", 0)) > 0 and state != _idle_state() else "idle"
	anim_t = 0.0
	if has_method("on_" + state):
		call("on_" + state)


func _idle_state() -> String:
	var pat: Array = _pattern()
	for s: Variant in pat:
		if String(s) in ["stalk", "orbit", "idle_breathe", "advance", "roll", "hover", "drift", "surge", "sidle", "crawl", "throne_idle", "hum", "submerged"]:
			return String(s)
	return ""


func duration() -> float:
	var k: float = 1.0 / speed_mult
	return float(st.get("dur", 1.0)) * (1.0 if state == _idle_state() else 1.0) * (k if state == _idle_state() else 1.0)


func _run_state(delta: float) -> void:
	if state == "":
		return
	if telegraphing:
		tele_left -= delta
		if has_method("tele_tick_" + state):
			call("tele_tick_" + state, delta)
		elif mode != "ground" and mode != "stationary":
			velocity = velocity.lerp(Vector2.ZERO, minf(3.0 * delta, 1.0))
		if tele_left <= 0.0:
			_begin()
		return
	t += delta
	if has_method("tick_" + state):
		call("tick_" + state, delta)
	elif mode != "ground" and mode != "stationary":
		velocity = velocity.lerp(Vector2.ZERO, minf(3.0 * delta, 1.0))
	if not hold and t >= duration():
		finish()


## End the current state now: start its cooldown and go to its "next".
func finish() -> void:
	var s: String = state
	cd[s] = float(st.get("cd", 0.0)) / speed_mult
	var nxt: String = String(st.get("next", "pattern"))
	if nxt == "pattern" or nxt == "—" or not states.has(nxt) or not phase_allows(nxt):
		nxt = choose_next()
	go(nxt)


func phase_allows(s: String) -> bool:
	return int(S(s, "phase", 1)) <= phase


## Next state from the phase pattern, skipping ones still cooling down.
## Subclasses override for distance rules (still deterministic).
func choose_next() -> String:
	var pat: Array = _pattern()
	if pat.is_empty():
		return state
	for i in pat.size():
		var s: String = String(pat[(_pat_i + i) % pat.size()])
		if s == state and s == _idle_state():
			continue
		if float(cd.get(s, 0.0)) <= 0.0 and phase_allows(s) and can_start(s):
			_pat_i = (_pat_i + i + 1) % pat.size()
			return s
	_pat_i = (_pat_i + 1) % pat.size()
	var idle: String = _idle_state()
	return idle if idle != "" else String(pat[0])


## Subclass veto (e.g. "only Ribcage Close when the player is near").
func can_start(_s: String) -> bool:
	return true


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	if _death_t >= 0.0:
		_tick_death(delta)
		return
	if _intro > 0.0:
		_tick_intro(delta)
		return
	fight_time += delta
	anim_t += delta
	_flash = maxf(_flash - delta, 0.0)
	for k: Variant in cd.keys():
		cd[k] = float(cd[k]) - delta
	if health.locked and _roar_left > 0.0:
		_roar_left -= delta
		if _roar_left <= 0.0:
			health.locked = false
	_check_phase()
	_check_enrage(delta)
	if _check_despawn(delta):
		return
	_run_state(delta)
	_move(delta)
	# Facing is a logic value and must be current on the same frame it is read:
	# knockback (hurt_player), melee_arc and the tele_* reaches all use it. It is
	# resolved after _move() because walk_to_x()/fly_to() set facing from the
	# direction of travel. Unconditional for every boss, including the no-flip
	# ones: flips() gates how the body sprite mirrors, never the logic value.
	# Guarded on a live player because ppos() collapses to the boss origin when
	# the player is gone, which would otherwise pin facing to -1.
	if player_alive():
		face_player()
	if contact_on and not hidden_body:
		_touch()
	_taunts(delta)
	_animate(delta)
	_tick_orbiters(delta)
	overlay.queue_redraw()
	Bosses.boss_light(self)


var _roar_left: float = 0.0


func _tick_intro(delta: float) -> void:
	_intro -= delta
	health.locked = _intro > 0.0
	var k: float = clampf(_intro / 1.4, 0.0, 1.0)
	_mat.set_shader_parameter("dissolve", k * 0.9)
	_mat.set_shader_parameter("glow", Color(glow_color.r, glow_color.g, glow_color.b, 0.6 * k))
	sprite.position = Vector2(_rng.randf_range(-1.0, 1.0) * 2.0 * k, 10.0 * k)
	glow_sprite.modulate = Color(glow_color, glow_color.a * (1.0 - k))
	if fmod(_intro, 0.2) < delta:
		Combat.spawn_burst(global_position + Vector2(_rng.randf_range(-box.x, box.x) * 0.5, -4.0), glow_color, 8, 120.0)
	if mode == "ground":
		_move(delta)
	if _intro <= 0.0:
		_mat.set_shader_parameter("dissolve", 0.0)
		sprite.position = Vector2.ZERO
		sfx("roar")
		Bosses.shake(5.0, 0.5)
	Bosses.boss_light(self)


## Crown's Tithe and friends: coins taken from the player, dropped back on death.
func pocket_coins(n: int) -> void:
	pocketed += n
	if player_alive():
		Combat.spawn_burst(pcenter(), Color(1.0, 0.85, 0.3), mini(4 + n / 10, 14), 120.0)


func _check_phase() -> void:
	var ranges: Array = data.get("phases", [])
	var ratio: float = float(health.hp) / maxf(float(health.max_hp), 1.0)
	var p: int = 1
	for i in ranges.size():
		var r: Array = ranges[i]
		if ratio <= float(r[0]) + 0.0001:
			p = i + 1
	if p > phase:
		phase = p
		_pat_i = 0
		_roar_left = 1.5
		health.locked = true
		_flash = 0.4
		anim = "roar"
		anim_t = 0.0
		sfx("phase")
		Bosses.fx_flash(Color(1, 1, 1), 0.35)
		Bosses.shake(8.0, 0.6)
		say("phase", phase - 2)
		on_phase(phase)
		phase_changed.emit(phase)


## Subclass hook (speed-ups, new parts...).
func on_phase(_p: int) -> void:
	pass


func _check_enrage(delta: float) -> void:
	if enraged:
		return
	var far: bool = player_alive() and ppos().distance_to(home) > leash_tiles * TILE
	if fight_time > enrage_time or (far and _away_grace(delta)) or enrage_check():
		enraged = true
		dmg_mult *= 1.5
		speed_mult *= 1.25
		say("enrage")
		sfx("roar")
		Bosses.fx_flash(Color(1, 0.2, 0.15), 0.3)
		Bosses.shake(6.0, 0.5)
		on_enrage()


var _far_t: float = 0.0


func _away_grace(delta: float) -> bool:
	_far_t += delta
	return _far_t > 6.0


func enrage_check() -> bool:
	return false


func on_enrage() -> void:
	pass


func _check_despawn(delta: float) -> bool:
	if not player_alive():
		if _win_t < 0.0:
			_win_t = 0.0
			say("player_death")
		_win_t += delta
		if _win_t > 4.0:
			Bosses.boss_despawned(self, "player_died")
			queue_free()
			return true
		velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
		_move(delta)
		_animate(delta)
		return true
	_win_t = -1.0
	if pdist() > 160.0 * TILE:
		_away_t += delta
		if _away_t > 10.0:
			Bosses.boss_despawned(self, "left")
			queue_free()
			return true
	else:
		_away_t = 0.0
	return false


# ---------------------------------------------------------------- movement

func _move(delta: float) -> void:
	match mode:
		"ground":
			velocity.y = minf(velocity.y + gravity * delta, 900.0)
			var r := Rect2(global_position - Vector2(box.x * 0.5, box.y), box)
			var res: Dictionary = Combat.move_box(r, velocity, delta)
			var nr: Rect2 = res["rect"]
			global_position = Vector2(nr.position.x + box.x * 0.5, nr.end.y)
			on_floor = res["on_floor"]
			if bool(res["hit_wall"]) and on_floor and absf(velocity.x) > 1.0:
				velocity.y = -340.0     # climb a step
			else:
				velocity = res["vel"]
		"stationary":
			velocity = Vector2.ZERO
		_:
			global_position += velocity * delta


func walk_to_x(x: float, speed: float, delta: float, accel: float = 900.0) -> void:
	var dir: float = signf(x - global_position.x)
	if absf(x - global_position.x) < 6.0:
		dir = 0.0
	velocity.x = move_toward(velocity.x, dir * speed * speed_mult, accel * delta)
	if dir != 0.0:
		facing = int(dir)


func fly_to(p: Vector2, speed: float, delta: float, accel: float = 6.0) -> void:
	var to: Vector2 = p - global_position
	var want: Vector2 = to.limit_length(speed * speed_mult) if to.length() > 2.0 else Vector2.ZERO
	velocity = velocity.lerp(want, minf(accel * delta, 1.0))
	if absf(velocity.x) > 5.0:
		facing = 1 if velocity.x > 0.0 else -1


## Ground y (screen px) under x, scanning down from y_from. Used to land things on floors.
func floor_y_at(x: float, y_from: float, max_tiles: int = 40) -> float:
	var tx: int = floori(x / TILE)
	var ty: int = floori(y_from / TILE)
	for i in max_tiles:
		if Combat.is_solid_tile(tx, ty + i):
			return (ty + i) * TILE
	return y_from + max_tiles * TILE


func ceil_y_at(x: float, y_from: float, max_tiles: int = 30) -> float:
	var tx: int = floori(x / TILE)
	var ty: int = floori(y_from / TILE)
	for i in max_tiles:
		if Combat.is_solid_tile(tx, ty - i):
			return (ty - i + 1) * TILE
	return y_from - max_tiles * TILE


func _touch() -> void:
	if not player_alive():
		return
	var dmg: int = int(stat("contact", 0))
	if dmg <= 0:
		return
	if player_in_rect(hurt_rect().grow(-4.0)):
		hurt_player(dmg, Vector2(signf(pdx()) * 260.0, -200.0), contact_fx())


func contact_fx() -> String:
	return ""


# ---------------------------------------------------------------- attack helpers

func shoot(from: Vector2, vel: Vector2, dmg: int, tex_name: String = "", fx: String = "", opts: Dictionary = {}) -> Projectile:
	var p := Projectile.new()
	p.team = DamageInfo.Team.ENEMY
	p.velocity = vel
	p.damage = maxi(int(roundf(dmg * dmg_mult)), 1)
	p.crit_chance = 0.0
	p.knockback = float(opts.get("kb", 160.0))
	p.lifetime = float(opts.get("life", 3.0))
	p.gravity = float(opts.get("gravity", 0.0))
	p.radius = float(opts.get("radius", 6.0))
	p.hits_tiles = bool(opts.get("tiles", true))
	p.homing = float(opts.get("homing", 0.0))
	p.pierce = int(opts.get("pierce", 1))
	p.upright = bool(opts.get("upright", false))
	p.explode_radius = float(opts.get("explode", 0.0))
	p.color = opts.get("color", glow_color)
	p.glow = bool(opts.get("glow", false))
	p.draw_trail = bool(opts.get("trail", true))
	p.size = float(opts.get("size", 1.0))
	if tex_name != "":
		var tx: Texture2D = BossData.sprite(String(opts.get("owner", id)), tex_name)
		if tx != null:
			p.sheet = tx
			p.frames = 1
	if fx != "":
		p.set_meta("boss_fx", fx)
	p.set_meta("boss", self)
	p.add_to_group("boss_hazards_" + id)
	if opts.has("on_end"):
		p.expired.connect(opts["on_end"])
	Combat.root().add_child(p)
	p.global_position = from
	return p


## Lob a projectile so it lands at `target` after `time` seconds.
func lob(from: Vector2, target: Vector2, time: float, dmg: int, tex_name: String = "", fx: String = "", opts: Dictionary = {}) -> Projectile:
	var g: float = float(opts.get("gravity", 700.0))
	var v := Vector2((target.x - from.x) / time, (target.y - from.y - 0.5 * g * time * time) / time)
	var o: Dictionary = opts.duplicate()
	o["gravity"] = g
	o["life"] = time + 1.5
	return shoot(from, v, dmg, tex_name, fx, o)


## A projectile that bounces off floors and walls `bounces` times (acorns,
## saw-gears, wagon wheels, coins). Floors kick it up, walls reverse it.
func bouncer(from: Vector2, vel: Vector2, dmg: int, tex_name: String, bounces: int, fx: String = "", opts: Dictionary = {}) -> Projectile:
	var o: Dictionary = opts.duplicate()
	if not o.has("gravity"):
		o["gravity"] = 650.0
	var p: Projectile = shoot(from, vel, dmg, tex_name, fx, o)
	if bounces <= 0:
		return p
	var cb := func(at: Vector2, _ex: bool, reason: String) -> void:
		if reason != "wall" or dead:
			return
		var v: Vector2 = p.velocity
		var floor_hit: bool = v.y > 0.0 and Combat.is_solid_px(at + Vector2(0, 3))
		var back: Vector2 = at - v.normalized() * 4.0
		var nv: Vector2
		if floor_hit:
			nv = Vector2(v.x * 0.92, -maxf(absf(v.y) * float(opts.get("bounce_k", 0.55)), float(opts.get("min_hop", 160.0))))
		else:
			nv = Vector2(-v.x * 0.8, v.y)
		bouncer(back, nv, int(roundf(dmg / maxf(dmg_mult, 0.01))), tex_name, bounces - 1, fx, opts)
	p.expired.connect(cb)
	return p


func aim(from: Vector2, speed: float, spread_deg: float = 0.0) -> Vector2:
	var a: float = (pcenter() - from).angle() + deg_to_rad(spread_deg)
	return Vector2.from_angle(a) * speed


func hazard(shape: String, props: Dictionary) -> BossHazard:
	var h := BossHazard.new()
	h.boss = self
	h.shape = shape
	h.color = props.get("color", glow_color)
	for k: Variant in props.keys():
		if k == "pos":
			continue
		if k in h:
			h.set(k, props[k])
	h.dmg = maxi(int(props.get("dmg", 10)), 0)
	h.add_to_group("boss_hazards_" + id)
	Combat.root().add_child(h)
	h.global_position = props.get("pos", global_position)
	if shape in ["rect", "pillar", "wave", "column"]:
		h._start_x = h.global_position.x
	return h


func zone_circle(c: Vector2, r: float, tele: float, dmg: int, fx: String = "", active: float = 0.3) -> BossHazard:
	return hazard("circle", {"pos": c, "radius": r, "tele": tele, "dmg": dmg, "fx": fx, "active": active})


func zone_rect(r: Rect2, tele: float, dmg: int, fx: String = "", active: float = 0.3, tick: float = 0.0) -> BossHazard:
	return hazard("rect", {"pos": r.get_center(), "rect": r, "tele": tele, "dmg": dmg, "fx": fx, "active": active, "tick": tick})


## Pillar rising from the floor at x (eruptions, spikes, vents, root hands).
func pillar_at(x: float, w_tiles: float, h_tiles: float, tele: float, dmg: int, fx: String = "", active: float = 0.4) -> BossHazard:
	var fy: float = floor_y_at(x, pcenter().y - 4 * TILE, 30)
	var r := Rect2(x - w_tiles * TILE * 0.5, fy - h_tiles * TILE, w_tiles * TILE, h_tiles * TILE)
	return hazard("pillar", {"pos": r.get_center(), "rect": r, "tele": tele, "dmg": dmg, "fx": fx, "active": active})


## Something falls from the ceiling onto x.
func drop_at(x: float, tele: float, dmg: int, tex_name: String = "", fx: String = "", owner_id: String = "") -> BossHazard:
	var fy: float = floor_y_at(x, pcenter().y - 3 * TILE, 30)
	var tx: Texture2D = BossData.sprite(owner_id if owner_id != "" else id, tex_name) if tex_name != "" else BossData.sprite("_shared", "rock")
	var r := Rect2(x - 10.0, fy - 20.0, 20.0, 20.0)
	return hazard("column", {"pos": Vector2(x, fy - 200.0), "rect": r, "floor_y": fy, "tele": tele, "dmg": dmg, "fx": fx, "speed": 520.0, "tex": tx})


## Ground shockwave from x along the floor in dir (1/-1).
func shockwave(x: float, dir: float, tiles: float, dmg: int, fx: String = "", speed: float = 260.0, height: float = 14.0) -> BossHazard:
	var fy: float = floor_y_at(x, global_position.y - 2 * TILE, 8)
	var r := Rect2(x, fy - height, 1.0, height)
	return hazard("wave", {"pos": Vector2(x, fy), "rect": r, "dir": dir, "travel": tiles * TILE, "speed": speed, "width": height, "tele": 0.0, "active": tiles * TILE / speed, "dmg": dmg, "fx": fx})


func ring(c: Vector2, r_tiles: float, time: float, dmg: int, gaps: int = 0, fx: String = "", tele: float = 0.0) -> BossHazard:
	return hazard("ring", {"pos": c, "radius": r_tiles * TILE, "active": time, "dmg": dmg, "gaps": gaps, "fx": fx, "tele": tele, "width": 6.0})


func beam(from: Vector2, ang: float, len_px: float, w: float, time: float, tick_s: float, dmg: int, sweep_rad: float = 0.0, fx: String = "", tele: float = 0.0) -> BossHazard:
	return hazard("beam", {"pos": from, "angle": ang, "length": len_px, "width": w, "active": time, "tick": tick_s, "dmg": dmg, "sweep": sweep_rad, "fx": fx, "tele": tele})


func summon(sprite_name: String, at: Vector2, hp: int, contact_dmg: int, behavior: String = "walk", opts: Dictionary = {}) -> BossMinion:
	var m := BossMinion.new()
	m.tex = BossData.sprite(String(opts.get("owner", id)), sprite_name)
	m.max_hp = hp
	m.contact_damage = maxi(int(roundf(contact_dmg * dmg_mult)), 1)
	m.behavior = behavior
	m.speed = float(opts.get("speed", 70.0))
	m.boss = self
	m.on_hit_fx = String(opts.get("fx", ""))
	m.explode_dmg = int(opts.get("explode", 0))
	m.life = float(opts.get("life", 0.0))
	m.tint = opts.get("tint", Color.WHITE)
	m.defense = int(opts.get("defense", 0))
	m.drops = opts.get("drops", [])
	Combat.root().add_child(m)
	m.global_position = at
	minions.append(m)
	Combat.spawn_burst(at + Vector2(0, -8), glow_color, 12, 90.0)
	return m


func alive_minions() -> int:
	var n: int = 0
	for m: Variant in minions:
		if is_instance_valid(m) and not (m as Enemy).health.dead:
			n += 1
	return n


func on_minion_died(_m: Node) -> void:
	pass


func add_part(sprite_name: String, at: Vector2, hp: int, forward: bool = false, tag_name: String = "") -> BossPart:
	var p := BossPart.new()
	p.boss = self
	p.tex = BossData.sprite(id, sprite_name)
	p.max_hp = hp
	p.forward = forward
	p.tag = tag_name
	if p.tex != null:
		p.box_size = p.tex.get_size() * 0.85
	Combat.root().add_child(p)
	p.global_position = at
	parts.append(p)
	return p


func live_parts(tag_name: String = "") -> Array:
	var out: Array = []
	for p: Variant in parts:
		if is_instance_valid(p) and not (p as BossPart).health.dead and (tag_name == "" or (p as BossPart).tag == tag_name):
			out.append(p)
	return out


func pull_player(to: Variant, speed: float, time: float) -> void:
	Bosses.status_pull(to, speed, time)


func push_player(v: Vector2, time: float) -> void:
	Bosses.status_push(v, time)


func sfx(slot: String) -> void:
	Bosses.play_sfx(id, slot, global_position)


func say(kind: String, index: int = -1) -> void:
	Bosses.say(self, kind, index)


func telegraph_flash(c: Color = Color(1, 0.3, 0.2)) -> void:
	_mat.set_shader_parameter("glow", Color(c.r, c.g, c.b, 0.22))
	shake_px = 1.5


# ---------------------------------------------------------------- orbiting debris (art particles used as attacks)
## Many boss pictures float things around the body: The Mouth's rune stones,
## the First Visitor's trophies, the Singed One's moths and pages, the Trader's
## coins. They orbit the boss as sprites and the boss THROWS them: a launched
## orbiter becomes a projectile with the same picture and regrows a few seconds later.

var orbiters: Array = []            # [{tex, owner, part, a, r, speed, ell, spr, alive, regrow, scale}]
var orbit_center: Vector2 = Vector2.ZERO   # offset from center()
var orbit_regrow: float = 4.0


func add_orbiters(part_names: Array, radius: float, speed: float, ellipse: float = 0.55, owner_id: String = "", scale: float = 1.0) -> void:
	var n: int = part_names.size()
	for i in n:
		var o_owner: String = owner_id if owner_id != "" else id
		var tx: Texture2D = BossData.sprite(o_owner, String(part_names[i]))
		var spr := Sprite2D.new()
		spr.texture = tx
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2.ONE * scale
		spr.z_index = 1
		add_child(spr)
		orbiters.append({"tex": tx, "owner": o_owner, "part": String(part_names[i]), "a": TAU * i / maxf(n, 1),
				"r": radius * (0.85 + 0.3 * float(i % 3) / 2.0), "speed": speed * (1.0 if i % 2 == 0 else 0.85),
				"ell": ellipse, "spr": spr, "alive": true, "regrow": 0.0, "scale": scale})


func _tick_orbiters(delta: float) -> void:
	if orbiters.is_empty():
		return
	var c: Vector2 = Vector2(0.0, -box.y * 0.5) + orbit_center
	for o: Dictionary in orbiters:
		o["a"] = float(o["a"]) + float(o["speed"]) * delta * speed_mult
		var a: float = o["a"]
		var spr: Sprite2D = o["spr"]
		spr.position = c + Vector2(cos(a) * float(o["r"]), sin(a) * float(o["r"]) * float(o["ell"]))
		spr.z_index = 1 if sin(a) > 0.0 else -1
		spr.rotation = sin(a * 0.5 + anim_t) * 0.25
		if not bool(o["alive"]):
			o["regrow"] = float(o["regrow"]) - delta
			if float(o["regrow"]) <= 0.0:
				o["alive"] = true
				spr.visible = true
				spr.modulate.a = 0.0
		if bool(o["alive"]) and spr.modulate.a < 1.0:
			spr.modulate.a = minf(spr.modulate.a + delta * 2.0, 1.0)
		spr.visible = bool(o["alive"]) and not hidden_body


## Index of a live orbiter (nearest the player when nearest = true), or -1.
func pick_orbiter(nearest: bool = true) -> int:
	var best: int = -1
	var bd: float = INF
	for i in orbiters.size():
		var o: Dictionary = orbiters[i]
		if not bool(o["alive"]):
			continue
		var d: float = (o["spr"] as Sprite2D).global_position.distance_to(pcenter())
		if not nearest:
			return i
		if d < bd:
			bd = d
			best = i
	return best


func live_orbiters() -> int:
	var n: int = 0
	for o: Dictionary in orbiters:
		if bool(o["alive"]):
			n += 1
	return n


func orbiter_pos(i: int) -> Vector2:
	return (orbiters[i]["spr"] as Sprite2D).global_position


## Throws orbiter i: it leaves the ring as a projectile with its own picture.
func launch_orbiter(i: int, vel: Vector2, dmg: int, fx: String = "", opts: Dictionary = {}) -> Projectile:
	if i < 0 or i >= orbiters.size() or not bool(orbiters[i]["alive"]):
		return null
	var o: Dictionary = orbiters[i]
	o["alive"] = false
	o["regrow"] = float(opts.get("regrow", orbit_regrow))
	(o["spr"] as Sprite2D).visible = false
	var op: Dictionary = opts.duplicate()
	op["owner"] = o["owner"]
	if not op.has("radius"):
		var tx: Texture2D = o["tex"]
		op["radius"] = clampf((tx.get_width() + tx.get_height()) * 0.2 * float(o["scale"]), 4.0, 14.0) if tx != null else 6.0
	if not op.has("size"):
		op["size"] = float(o["scale"])
	return shoot(orbiter_pos(i), vel, dmg, String(o["part"]), fx, op)


## Lobs orbiter i so it lands on target after time seconds.
func lob_orbiter(i: int, target: Vector2, time: float, dmg: int, fx: String = "", opts: Dictionary = {}) -> Projectile:
	if i < 0 or i >= orbiters.size() or not bool(orbiters[i]["alive"]):
		return null
	var from: Vector2 = orbiter_pos(i)
	var g: float = float(opts.get("gravity", 700.0))
	var v := Vector2((target.x - from.x) / time, (target.y - from.y - 0.5 * g * time * time) / time)
	var o: Dictionary = opts.duplicate()
	o["gravity"] = g
	o["life"] = time + 1.5
	return launch_orbiter(i, v, dmg, fx, o)


# ---------------------------------------------------------------- dialogue, damage, death

func _taunts(delta: float) -> void:
	_taunt_t -= delta
	if _taunt_t <= 0.0:
		_taunt_t = _rng.randf_range(9.0, 14.0)
		say("taunt")
	if not _low_said and player_alive():
		var h: Health = pc().get("health")
		if h.hp < h.max_hp * 0.3:
			_low_said = true
			say("low")


func _on_damaged(_info: DamageInfo, _dealt: int) -> void:
	_flash = 0.1
	if anim != "attack" and anim != "tele":
		anim = "hurt"
		anim_t = 0.0
	if _rng.randf() < 0.3:
		sfx("hurt")
	Combat.spawn_burst(center(), glow_color.lightened(0.3), 6, 90.0)


func _on_died(_info: DamageInfo) -> void:
	dead = true
	_death_t = 0.0
	velocity = Vector2.ZERO
	telegraphing = false
	Combat.unregister(self)
	for m: Variant in minions:
		if is_instance_valid(m):
			(m as Enemy).health.take_damage(DamageInfo.make(99999, DamageInfo.Team.NEUTRAL))
	for p: Variant in parts:
		if is_instance_valid(p):
			(p as Node).queue_free()
	for n: Node in get_tree().get_nodes_in_group("boss_hazards_" + id):
		n.queue_free()
	say("death")
	sfx("death")
	Bosses.boss_dying(self)
	on_death()


func on_death() -> void:
	pass


func _tick_death(delta: float) -> void:
	_death_t += delta
	var k: float = clampf(_death_t / 3.0, 0.0, 1.0)
	shake_px = 3.0 * (1.0 - k)
	sprite.position = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * shake_px
	_mat.set_shader_parameter("dissolve", clampf((_death_t - 0.8) / 2.2, 0.0, 1.0))
	_mat.set_shader_parameter("flash", 0.5 * (1.0 - k) * (0.5 + 0.5 * sin(_death_t * 30.0)))
	glow_sprite.modulate.a = 1.0 - k
	if fmod(_death_t, 0.35) < delta:
		Combat.spawn_burst(center() + Vector2(_rng.randf_range(-box.x, box.x) * 0.5, _rng.randf_range(-box.y, 0) * 0.5), glow_color, 14, 160.0)
	if _death_t >= 3.0:
		Bosses.boss_defeated(self)
		died_boss.emit(self)
		queue_free()


# ---------------------------------------------------------------- procedural animation (replaces the hand-drawn frames until art exists)

func _animate(delta: float) -> void:
	var bob: float = 0.0
	var sq := Vector2.ONE
	var rot: float = 0.0
	match anim:
		"idle":
			bob = sin(anim_t * bob_rate * TAU) * bob_amp
			sq = Vector2(1.0 - 0.012 * sin(anim_t * bob_rate * TAU), 1.0 + 0.015 * sin(anim_t * bob_rate * TAU))
		"tele":
			var k: float = sin(anim_t * 40.0)
			sq = Vector2(1.04, 0.96)
			rot = -0.04 * facing
			sprite.position.x = k * 0.8
		"attack":
			var a: float = clampf(anim_t / 0.18, 0.0, 1.0)
			sq = Vector2(1.0 + 0.08 * (1.0 - a), 1.0 - 0.06 * (1.0 - a))
			rot = 0.06 * facing * (1.0 - a)
			if anim_t > 0.4:
				anim = "idle"
		"hurt":
			sq = Vector2(0.97, 1.03)
			if anim_t > 0.15:
				anim = "idle"
		"roar":
			sq = Vector2(1.0 + 0.05 * sin(anim_t * 30.0), 1.06)
			if anim_t > 1.4:
				anim = "idle"
	if mode == "ground" and absf(velocity.x) > 20.0 and anim == "idle":
		bob = absf(sin(anim_t * 8.0)) * -2.0
		rot = 0.03 * signf(velocity.x)
	if mode in ["fly", "swim", "teleport"]:
		bob += sin(anim_t * 2.1) * 3.0
		rot += clampf(velocity.x / 900.0, -0.12, 0.12)
	squash = squash.lerp(sq, minf(12.0 * delta, 1.0))
	# The cut art faces left, so scale.x is -1 while the boss faces right. The
	# mirror is tweened rather than snapped so the body turns instead of
	# pivoting. flip_h must stay off here: on top of a negative scale.x it would
	# mirror a second time and cancel the turn out.
	var target_sx: float = -1.0 if facing > 0 else 1.0
	if not flips():
		target_sx = 1.0
	_turn_sx = lerpf(_turn_sx, target_sx, minf(turn_speed * delta, 1.0))
	sprite.scale = Vector2(squash.x * _turn_sx, squash.y)
	sprite.flip_h = false
	sprite.rotation = lerp_angle(sprite.rotation, rot, minf(10.0 * delta, 1.0))
	sprite.position.y = bob
	if anim != "tele":
		sprite.position.x = move_toward(sprite.position.x, 0.0, 30.0 * delta)
		var g: Color = _mat.get_shader_parameter("glow")
		_mat.set_shader_parameter("glow", Color(g.r, g.g, g.b, maxf(g.a - delta * 2.0, 0.0)))
	elif fmod(anim_t, 0.2) < delta:
		telegraph_flash(glow_color)
	_mat.set_shader_parameter("flash", 0.85 if _flash > 0.0 else 0.0)
	sprite.visible = not hidden_body
	glow_sprite.visible = not hidden_body
	var pulse: float = 1.0 + 0.08 * sin(anim_t * 3.0) + (0.4 if anim == "tele" else 0.0)
	glow_sprite.modulate = Color(glow_color.r, glow_color.g, glow_color.b, glow_color.a)
	glow_sprite.scale = Vector2.ONE * glow_radius * 2.0 / 128.0 * pulse
	glow_sprite.position = Vector2(0, -box.y * 0.5)


func _on_overlay_draw() -> void:
	if not dead:
		draw_fx(overlay)


## Subclass hook: draw telegraph lines etc. on `ci` (local to the boss; use ci.to_local()).
func draw_fx(_ci: Node2D) -> void:
	pass


## The art faces left; mirror it when the boss faces right. Symmetric bosses return false.
func flips() -> bool:
	return true
