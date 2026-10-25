class_name MountController
extends Node

# ============================================================
#	MountController — the mount state machine (child "Mount" of the player)
# ============================================================
# While a mount is active the player's _horizontal()/_vertical() and the dodge
# and crawl updates do not run: physics_tick() writes the player's velocity
# instead, and the player still calls move_and_slide() and its own tile
# resolver. The player stays the only CharacterBody2D; only its box changes.
#
#   OFF ──(mount key, item held, room)──► SUMMONING ──0.22 s──► RIDING
#    ▲                                                            │
#    ├────────── mount key again (dismount, 0.35 s re-summon) ◄───┤
#    └── knocked out after `hits` hits (dismount, 12 s cooldown) ◄─┘
#   Death or ghost mode dismounts without a cooldown.
#
# The mount item is never consumed. Destruction is a cooldown, not a loss.

signal mounted(mount_id: String)
signal dismounted(mount_id: String, forced: bool)
signal active_changed(mount_id: String)

enum State { OFF, SUMMONING, RIDING }

const NODE_NAME := "Mount"
const SUMMON_TIME := 0.22
const RESUMMON_DELAY := 0.35
const KO_COOLDOWN := 12.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.10
const STAND_W := 14.0                 # VortexPlayer.HALF_W * 2
const STAND_H := 44.0                 # VortexPlayer.BODY_H
const KO_HOP := 220.0
const CLING_PUSH := 30.0
const WALL_KICK_LOCK := 0.18
const LIGHT_KEY := "mount"
const POOF_KEY := "mount_poof"
const MOVING_MIN := 20.0

var player: Node2D = null
var active_id: String = ""
var unlocked: Array[String] = []
var def: MountDef = null
var state: int = State.OFF
var cooldown: float = 0.0
var hits_left: int = 0
var absorb_left: int = 0
var visual: MountVisual = null
var fx: MountFx = null

# Motion state. Public so MountVisual, MountFx and the probe can read it.
var coyote: float = 0.0
var jump_buffer: float = 0.0
var air_jumps: int = 0
var fuel: float = 0.0
var charges: int = 0
var charge_t: float = 0.0
var ability_cd: float = 0.0
var dash_t: float = 0.0
var dash_dir: float = 1.0
var shell_on: bool = false
var shell_t: float = 0.0
var leap_hold: float = -1.0
var climbing: bool = false
var cling_dir: float = 0.0
var kick_lock: float = 0.0
var in_water: bool = false
var on_water: bool = false
var digging: bool = false
var vmode: String = "ground"
var grounded: bool = false
var bounce_launch: bool = false
var air_vy: float = 0.0
var travel: float = 0.0
var summon_t: float = 0.0
var hit_flash: float = 0.0

var _dash_hit: Dictionary = {}
var _contact_t: float = 0.0
var _trail_t: float = 0.0
var _dig_t: float = 0.0
var _was_grounded: bool = false
var _step_phase: int = 0
var _clock: float = 0.0
var _sfx_n: int = 0
var _audio: AudioStreamPlayer2D = null
var _main: Node = null
var _health_hooked: Object = null


# ============================================================
#	Setup
# ============================================================

func _ready() -> void:
	player = get_parent() as Node2D
	# Siblings cannot be added while the player is still adding its own children.
	_attach.call_deferred()


func _attach() -> void:
	if player == null:
		return
	fx = MountFx.new()
	fx.name = "MountFx"
	fx.controller = self
	player.add_child(fx)
	visual = MountVisual.new()
	visual.name = "MountVisual"
	visual.controller = self
	player.add_child(visual)
	# Draw under the held item, like PlayerBody, so a weapon stays in front.
	var held: Variant = player.get("_held_pivot")
	if held is Node and (held as Node).get_parent() == player:
		player.move_child(visual, (held as Node).get_index())
		player.move_child(fx, visual.get_index())
	_audio = AudioStreamPlayer2D.new()
	_audio.name = "MountAudio"
	if AudioServer.get_bus_index("SFX") >= 0:
		_audio.bus = "SFX"
	add_child(_audio)
	var inv: Variant = player.get("inventory")
	if inv is Object and (inv as Object).has_signal("changed"):
		(inv as Object).connect("changed", _on_inventory_changed)
	var combat: Node = get_node_or_null("/root/Combat")
	if combat != null and combat.has_signal("player_died"):
		combat.connect("player_died", _on_player_died)
	_on_inventory_changed()


func is_active() -> bool:
	return state != State.OFF and def != null


func is_riding() -> bool:
	return state == State.RIDING and def != null


func riding_id() -> String:
	return def.id if def != null else ""


# ============================================================
#	Active mount + unlocks (inventory right-click, save)
# ============================================================

func set_active(id: String) -> bool:
	if not MountRegistry.is_mount_item(id):
		return false
	active_id = id
	_unlock(id)
	active_changed.emit(id)
	return true


func get_state() -> Dictionary:
	return {"active_mount": active_id, "mounts_unlocked": unlocked.duplicate()}


# Old saves pass "" and [] (the keys are missing): nothing is active, nothing
# unlocked, and the first mount item picked up fills both in.
func load_state(active: String, list: Array) -> void:
	unlocked.clear()
	for v: Variant in list:
		var id: String = str(v)
		if MountRegistry.has_mount(id) and not unlocked.has(id):
			unlocked.append(id)
	active_id = active if MountRegistry.has_mount(active) else ""
	for id: String in _inventory_ids():
		_unlock(id)


func _unlock(id: String) -> void:
	if not unlocked.has(id):
		unlocked.append(id)


func _inventory_ids() -> Array[String]:
	var out: Array[String] = []
	var inv: Variant = player.get("inventory") if player != null else null
	if not (inv is Object):
		return out
	for area: String in ["hotbar", "slots"]:
		var list: Variant = (inv as Object).get(area)
		if not (list is Array):
			continue
		for s: Variant in (list as Array):
			if s is Dictionary:
				var id: String = str((s as Dictionary).get("item_id", ""))
				if MountRegistry.is_mount_item(id) and not out.has(id):
					out.append(id)
	return out


func _on_inventory_changed() -> void:
	var held: Array[String] = _inventory_ids()
	for id: String in held:
		_unlock(id)
	# Dropping or moving the mount item away from the player ends the ride.
	if is_active() and not held.has(def.id):
		dismount(false)


# The mount the key summons: the chosen one while it is held, else the first
# mount item in the hotbar, then the bag (which also becomes the active one).
func resolve_mount() -> String:
	var held: Array[String] = _inventory_ids()
	if not active_id.is_empty() and held.has(active_id):
		return active_id
	if held.is_empty():
		return ""
	set_active(held[0])
	return held[0]


# ============================================================
#	Lifecycle
# ============================================================

func toggle() -> void:
	if is_active():
		dismount(false)
	else:
		summon()


# "" when a summon can go ahead, otherwise why not (the probe reads it).
func summon_block_reason() -> String:
	if player == null:
		return "no player"
	if bool(player.get("dead")):
		return "dead"
	if player.has_method("is_ghost") and bool(player.call("is_ghost")):
		return "ghost"
	if bool(player.get("dodging")):
		return "dodging"
	if cooldown > 0.0:
		return "cooldown"
	var id: String = resolve_mount()
	if id.is_empty():
		return "no mount item"
	var d: MountDef = MountRegistry.get_def(id)
	if d == null:
		return "no profile"
	if not MountMotion.fits_box(player, d.hitbox.x, d.hitbox.y):
		return "no room"
	return ""


func summon() -> bool:
	var reason: String = summon_block_reason()
	if not reason.is_empty():
		if fx != null and reason == "no room":
			fx.deny(MountMotion.feet(player))
		return false
	def = MountRegistry.get_def(resolve_mount())
	state = State.SUMMONING
	summon_t = SUMMON_TIME
	hits_left = def.hits
	absorb_left = def.absorb
	_reset_motion()
	_apply_box(def.hitbox.x, def.hitbox.y)
	player.set("crawling", false)
	_set_rider_hidden(true)
	_hook_health(true)
	if visual != null:
		visual.show_mount(def)
	if fx != null:
		fx.begin(def)
		fx.event("summon")
	_poof_light()
	_play("summon")
	mounted.emit(def.id)
	return true


# forced = the mount was knocked out (12 s cooldown) or the player died / went
# ghost (no cooldown when `ko` is false).
func dismount(forced: bool, ko: bool = false) -> void:
	if not is_active():
		return
	var id: String = def.id
	if fx != null:
		fx.event("ko" if ko else "dismount")
		fx.end()
	_clear_light()
	_poof_light()
	_apply_box(STAND_W, STAND_H)
	player.set("crawling", false)
	_set_rider_hidden(false)
	_hook_health(false)
	if visual != null:
		visual.hide_mount()
	state = State.OFF
	def = null
	climbing = false
	dash_t = 0.0
	shell_on = false
	cooldown = KO_COOLDOWN if ko else RESUMMON_DELAY
	if ko:
		var v: Vector2 = player.get("velocity")
		player.set("velocity", Vector2(v.x * 0.3, -KO_HOP))
	dismounted.emit(id, forced)


func knock_out() -> void:
	dismount(true, true)


func _reset_motion() -> void:
	coyote = 0.0
	jump_buffer = 0.0
	air_jumps = 0
	fuel = _fuel_max()
	charges = int(def.ability.get("charges", 1))
	charge_t = 0.0
	ability_cd = 0.0
	dash_t = 0.0
	shell_on = false
	shell_t = 0.0
	leap_hold = -1.0
	climbing = false
	kick_lock = 0.0
	bounce_launch = false
	travel = 0.0
	hit_flash = 0.0
	_dash_hit.clear()
	_was_grounded = bool(player.get("_on_floor"))


func _fuel_max() -> float:
	if def == null:
		return 0.0
	if def.archetype == "flying":
		return def.num("fly", "fuel", 0.0)
	if def.archetype == "hovering":
		return def.num("hover", "fuel", 0.0)
	return 0.0


# Resizes the player's collision box around the feet. Width goes through the
# player's half_w (read by its resolver); height through PlayerMotion so
# body_h and the shape stay in step exactly as crawling does it.
func _apply_box(w: float, h: float) -> void:
	player.set("half_w", w * 0.5)
	PlayerMotion._set_height(player, h)
	for c: Node in player.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			var r: RectangleShape2D = (c as CollisionShape2D).shape
			r.size = Vector2(w, h)


# While riding, the HD rig (PlayerBody) stays visible: MountVisual seats it on
# the saddle. Only the legacy single sprite is hidden, and the body is hidden
# only when the rig is inactive (MountVisual then draws its fallback rider).
func _set_rider_hidden(hidden: bool) -> void:
	var spr: Variant = player.get("sprite")
	var body: Variant = player.get("body")
	var rig_on: bool = body is Object and bool((body as Object).get("active"))
	if hidden:
		if spr is CanvasItem:
			(spr as CanvasItem).visible = false
		if body is CanvasItem:
			(body as CanvasItem).visible = rig_on
		return
	if body is CanvasItem:
		(body as CanvasItem).visible = true
	if spr is CanvasItem:
		(spr as CanvasItem).visible = not rig_on


# ============================================================
#	Damage (Health.absorber) and knockback (PlayerCombat)
# ============================================================

func _health() -> Object:
	var h: Variant = player.get("health") if player != null else null
	return h as Object if h is Object else null


func _hook_health(on: bool) -> void:
	var h: Object = _health()
	if h == null:
		return
	if on:
		if "absorber" in h:
			h.set("absorber", self)
		if h.has_signal("damaged") and not h.is_connected("damaged", _on_player_damaged):
			h.connect("damaged", _on_player_damaged)
		_health_hooked = h
	else:
		if "absorber" in h and h.get("absorber") == self:
			h.set("absorber", null)
		if h.has_signal("damaged") and h.is_connected("damaged", _on_player_damaged):
			h.disconnect("damaged", _on_player_damaged)
		_health_hooked = null


# Called by Health.take_damage() before any damage math, after its dead / team /
# i-frame checks. true = the mount takes this hit instead of the rider (no
# damage, normal i-frames). The math itself is never touched.
func absorb_hit(info: DamageInfo) -> bool:
	if not is_active() or info == null or info.dot:
		return false
	if shell_on:
		_flash_hit()
		return true
	if absorb_left > 0:
		absorb_left -= 1
		_mount_struck()
		return true
	return false


# A hit the rider took (Health.damaged): it still wears the mount down.
func _on_player_damaged(info: DamageInfo, dealt: int) -> void:
	if not is_active() or dealt <= 0 or (info != null and info.dot):
		return
	_mount_struck()


func _mount_struck() -> void:
	hits_left -= 1
	_flash_hit()
	if hits_left <= 0:
		knock_out.call_deferred()


func _flash_hit() -> void:
	hit_flash = 0.15
	if fx != null:
		fx.event("hit")
	_play("hit")


# PlayerCombat.apply_knockback() asks this before moving the player.
func blocks_knockback() -> bool:
	if not is_active():
		return false
	if shell_on or def.has_passive("knockback_immune"):
		return true
	return dash_t > 0.0 and def.has_passive("dash_knockback_immune")


# The player's water-surface floor hook (its _resolve_axis_y, landing only).
func is_floor_tile(x: int, z: int) -> bool:
	if not is_active() or not def.has_passive("water_floor"):
		return false
	return MountMotion.water_surface(player, x, z)


# The camera keeps tracking height while airborne on purpose (flight, hover,
# climbing, swimming) instead of holding the last grounded height.
func camera_tracks_air() -> bool:
	if not is_active():
		return false
	return def.archetype == "flying" or def.archetype == "hovering" or climbing or in_water


func _on_player_died() -> void:
	if is_active():
		dismount(true, false)


# ============================================================
#	Per frame (outside physics_tick: cooldowns, ghost, light)
# ============================================================

func _physics_process(delta: float) -> void:
	_clock += delta
	if cooldown > 0.0:
		cooldown = maxf(cooldown - delta, 0.0)
	if is_active() and player != null and player.has_method("is_ghost") and bool(player.call("is_ghost")):
		dismount(true, false)


func _process(delta: float) -> void:
	hit_flash = maxf(hit_flash - delta, 0.0)
	if is_active():
		_update_light()


# ============================================================
#	physics_tick — called by VortexPlayer._physics_process instead of
#	_horizontal() + _vertical() while a mount is active
# ============================================================

func physics_tick(delta: float) -> void:
	if not is_active():
		return
	_tick_timers(delta)
	var v: Vector2 = player.get("velocity")
	var on_floor: bool = bool(player.get("_on_floor"))
	var wf: bool = def.has_passive("water_floor")
	grounded = on_floor or MountMotion.floor_contact(player, def.hitbox.x, wf)
	in_water = MountMotion.tile_at_body(player, def.hitbox.y, 0.5) == Constants.T_WATER
	on_water = wf and MountMotion.tile_under_feet(player) == Constants.T_WATER
	if grounded:
		coyote = COYOTE_TIME
		air_jumps = 0
		if not climbing:
			fuel = _fuel_max()

	var fxn: Node = player.get_node_or_null("StatusEffects")
	var input: float = Input.get_axis("move_left", "move_right")
	var move_k: float = 1.0
	var jump_k: float = 1.0
	var fall_k: float = 1.0
	if fxn != null:
		input *= float(fxn.call("input_sign"))
		move_k = float(fxn.call("move_mult"))
		jump_k = float(fxn.call("jump_mult"))
		fall_k = float(fxn.call("fall_mult"))
		if bool(fxn.call("rooted")):
			input = 0.0
	if state == State.SUMMONING:
		summon_t -= delta
		input = 0.0
		if summon_t <= 0.0:
			state = State.RIDING
	if kick_lock > 0.0:
		input = 0.0

	_ability_input(v, on_floor)
	if shell_on:
		input = 0.0

	# --- horizontal
	var spd: float = _speed() * move_k
	if dash_t > 0.0:
		v.x = dash_dir * float(def.ability.get("speed", 600.0))
	elif kick_lock > 0.0:
		pass
	elif absf(input) > 0.01:
		v.x = move_toward(v.x, input * spd, def.accel * delta)
		player.set("facing", Vector2(-1.0 if input < 0.0 else 1.0, 0.0))
	else:
		v.x = move_toward(v.x, 0.0, def.friction * delta)

	# --- vertical, by archetype
	vmode = _pick_vmode(on_floor, v)
	match vmode:
		"fly":
			v.y = MountMotion.fly_vertical(def, v.y, MountMotion.vertical_input(), delta)
			if def.num("fly", "fuel", 0.0) > 0.0 and not grounded:
				fuel = maxf(fuel - delta, 0.0)
			if grounded and v.y > 0.0 and MountMotion.vertical_input() <= 0.0:
				v.y = 0.0
		"hover":
			if def.num("hover", "follow", 0.0) > 0.0:
				v.y = MountMotion.follow_vertical(player, def, v.y, delta)
			else:
				v.y = MountMotion.hover_vertical(player, def, v.y, MountMotion.vertical_input(), delta)
				if grounded and v.y > 0.0 and MountMotion.vertical_input() <= 0.0:
					v.y = 0.0
		"hold":
			v.y = move_toward(v.y, 0.0, MountMotion.GRAVITY * 3.0 * delta)
			fuel = maxf(fuel - delta, 0.0)
		"swim":
			var ws: float = float(def.special.get("water_speed", def.speed))
			v.y = move_toward(v.y, MountMotion.vertical_input() * ws * 0.8, def.accel * delta)
		"climb":
			v = _climb(v, input, delta)
		_:
			v.y = _ground_vertical(v.y, delta, on_floor, jump_k, fall_k)

	player.set("velocity", v)
	_pre_move(v, input, delta)


func _tick_timers(delta: float) -> void:
	# PlayerMotion.update_dodge() normally counts these down; it does not run
	# while mounted, so the timers would freeze.
	if player.get("iframes") != null:
		player.set("iframes", maxf(float(player.get("iframes")) - delta, 0.0))
	player.set_meta("dodge_cd", maxf(float(player.get_meta("dodge_cd", 0.0)) - delta, 0.0))
	ability_cd = maxf(ability_cd - delta, 0.0)
	kick_lock = maxf(kick_lock - delta, 0.0)
	if dash_t > 0.0:
		dash_t = maxf(dash_t - delta, 0.0)
		if dash_t <= 0.0:
			_end_dash()
	var max_c: int = int(def.ability.get("charges", 1))
	if charges < max_c:
		charge_t += delta
		if charge_t >= float(def.ability.get("cooldown", 1.0)):
			charge_t = 0.0
			charges += 1


func _pick_vmode(on_floor: bool, v: Vector2) -> String:
	match def.archetype:
		"flying":
			if def.num("fly", "fuel", 0.0) <= 0.0:
				return "fly"
			var up: bool = MountMotion.vertical_input() < 0.0
			if not on_floor and fuel > 0.0 and (up or vmode == "fly"):
				return "fly"
			return "ground"
		"hovering":
			if def.num("hover", "fuel", 0.0) > 0.0:
				var down: bool = InputMap.has_action("move_down") and Input.is_action_pressed("move_down")
				if not grounded and v.y >= 0.0 and fuel > 0.0 and not down:
					return "hold"
				return "ground"
			return "hover"
		"special":
			match def.special_mode():
				"swim":
					return "swim" if in_water else "ground"
				"wall_climb":
					return "climb" if climbing else "ground"
	return "ground"


func _speed() -> float:
	var s: float = def.speed
	var mode: String = def.special_mode()
	if mode == "swim" and in_water:
		s = float(def.special.get("water_speed", s))
	elif mode == "water_ride" and on_water:
		s = float(def.special.get("water_speed", s))
	var home: Variant = def.passive("home_layer")
	if home is Dictionary:
		var w: Object = MountMotion.world_of(player)
		if w != null and w.has_method("layer_at"):
			var pos: Vector2 = MountMotion.feet(player)
			var layer: int = int(w.call("layer_at", int(floor(pos.x / MountMotion.TILE)), MountMotion.body_level(pos.y)))
			if ((home as Dictionary).get("layers", []) as Array).has(layer):
				s *= float((home as Dictionary).get("speed_mult", 1.0))
	var terrain: Variant = def.passive("terrain_speed")
	if terrain is Dictionary and grounded:
		if Constants.in_mount_tile_set(str((terrain as Dictionary).get("set", "")), MountMotion.tile_under_feet(player)):
			s *= float((terrain as Dictionary).get("speed_mult", 1.0))
	return s


func _ground_vertical(vy: float, delta: float, on_floor: bool, jump_k: float, fall_k: float) -> float:
	vy = MountMotion.ground_vertical(self, def, vy, delta, fall_k, bounce_launch)
	if Input.is_action_just_pressed("jump"):
		jump_buffer = JUMP_BUFFER
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	if not on_floor:
		coyote = maxf(coyote - delta, 0.0)
	var can_jump: bool = def.jump > 0.0 and jump_k > 0.0 and not shell_on
	var kind: String = def.ability_kind()

	if kind == "leap" and can_jump:
		if on_floor and Input.is_action_just_pressed("jump"):
			leap_hold = 0.0
			jump_buffer = 0.0
		if leap_hold >= 0.0:
			var max_hold: float = float(def.ability.get("max_hold", 0.6))
			if not on_floor and coyote <= 0.0:
				leap_hold = -1.0
			elif Input.is_action_pressed("jump") and leap_hold < max_hold:
				leap_hold += delta
			else:
				var t: float = clampf(leap_hold / max_hold, 0.0, 1.0)
				vy = -def.jump * sqrt(jump_k) * lerpf(1.0, float(def.ability.get("mult", 1.3)), t)
				leap_hold = -1.0
				coyote = 0.0
				if t > 0.5 and fx != null:
					fx.event("ability")
		return vy

	if jump_buffer > 0.0 and coyote > 0.0 and can_jump:
		vy = -def.jump * sqrt(jump_k)
		jump_buffer = 0.0
		coyote = 0.0
		bounce_launch = false
	elif kind == "double_jump" and jump_buffer > 0.0 and coyote <= 0.0 and not on_floor \
			and air_jumps < int(def.ability.get("count", 1)) and jump_k > 0.0:
		vy = -float(def.ability.get("jump", def.jump)) * sqrt(jump_k)
		air_jumps += 1
		jump_buffer = 0.0
		bounce_launch = false
		if fx != null:
			fx.event("ability")
		_play("ability")
	return vy


# Wall climbing (special "wall_climb"): push into a wall to stick; up / toward
# the wall climbs, Down slides, no input clings, Jump kicks off.
func _climb(v: Vector2, input: float, delta: float) -> Vector2:
	var cs: float = float(def.special.get("climb_speed", 180.0))
	if Input.is_action_just_pressed("jump"):
		climbing = false
		kick_lock = WALL_KICK_LOCK
		v.x = -cling_dir * def.speed * 0.8
		v.y = -def.jump
		player.set("facing", Vector2(-cling_dir, 0.0))
		return v
	var vin: float = MountMotion.vertical_input()
	if absf(input) > 0.01 and signf(input) == cling_dir:
		vin = minf(vin, -1.0)
	v.y = move_toward(v.y, vin * cs, def.accel * 2.0 * delta)
	v.x = cling_dir * CLING_PUSH
	return v


# ============================================================
#	Abilities (Dodge key) — dash, blink, phase, shell (hold Down)
# ============================================================

func _ability_input(v: Vector2, on_floor: bool) -> void:
	var kind: String = def.ability_kind()
	var pressed: bool = InputMap.has_action("dodge") and Input.is_action_just_pressed("dodge")
	var facing: Vector2 = player.get("facing")
	var dir: float = -1.0 if facing.x < 0.0 else 1.0
	var axis: float = Input.get_axis("move_left", "move_right")
	if absf(axis) > 0.01:
		dir = signf(axis)
	match kind:
		"dash":
			if pressed and charges > 0 and dash_t <= 0.0 and (on_floor or coyote > 0.0) and state == State.RIDING:
				charges -= 1
				dash_t = float(def.ability.get("time", 0.25))
				dash_dir = dir
				_dash_hit.clear()
				player.set("facing", Vector2(dir, 0.0))
				if fx != null:
					fx.event("ability")
				_play("ability")
		"blink":
			if pressed and ability_cd <= 0.0 and state == State.RIDING:
				_blink(dir)
		"phase":
			if pressed and ability_cd <= 0.0 and state == State.RIDING:
				_phase(dir)
		"shell":
			var down: bool = InputMap.has_action("move_down") and Input.is_action_pressed("move_down")
			if shell_on:
				shell_t += get_physics_process_delta_time()
				if not down or shell_t >= float(def.ability.get("max_time", 3.0)):
					shell_on = false
					ability_cd = float(def.ability.get("cooldown", 4.0))
			elif down and on_floor and ability_cd <= 0.0 and absf(v.x) < 40.0:
				shell_on = true
				shell_t = 0.0
				if fx != null:
					fx.event("ability")
	# Wall climbing starts here too: it is the special's "ability".
	if def.special_mode() == "wall_climb" and kick_lock <= 0.0:
		var push: float = signf(axis) if absf(axis) > 0.01 else 0.0
		if push != 0.0 and MountMotion.wall_at(player, push, def.hitbox.x, def.hitbox.y):
			climbing = true
			cling_dir = push
		elif climbing and not MountMotion.wall_at(player, cling_dir, def.hitbox.x, def.hitbox.y):
			climbing = false
		elif climbing and on_floor and MountMotion.vertical_input() > 0.0:
			climbing = false


func _end_dash() -> void:
	var v: Vector2 = player.get("velocity")
	v.x = clampf(v.x, -def.speed, def.speed)
	player.set("velocity", v)
	_dash_hit.clear()


func _blink(dir: float) -> void:
	var tiles: int = int(def.ability.get("tiles", 6))
	var from: Vector2 = MountMotion.feet(player)
	for k: int in range(tiles, 0, -1):
		var dx: float = dir * float(k) * MountMotion.TILE
		for dy: float in [0.0, -MountMotion.TILE, MountMotion.TILE]:
			if MountMotion.fits_box(player, def.hitbox.x, def.hitbox.y, dx, dy):
				_teleport(from, Vector2(dx, dy))
				ability_cd = float(def.ability.get("cooldown", 3.0))
				return
	if fx != null:
		fx.deny(from)


# Through a wall at most `tiles` thick, only if the box fits beyond it.
func _phase(dir: float) -> void:
	var from: Vector2 = MountMotion.feet(player)
	if not MountMotion.wall_at(player, dir, def.hitbox.x, def.hitbox.y):
		return
	var x1: int = MountMotion.wall_column(player, dir, def.hitbox.x)
	var half: float = def.hitbox.x * 0.5
	for t: int in range(1, int(def.ability.get("tiles", 1)) + 1):
		var x_last: int = x1 + (t - 1) * int(dir)
		var dest_x: float = float(x_last + 1) * MountMotion.TILE + half + 0.5 if dir > 0.0 \
			else float(x_last) * MountMotion.TILE - half - 0.5
		if MountMotion.fits_box(player, def.hitbox.x, def.hitbox.y, dest_x - from.x, 0.0):
			_teleport(from, Vector2(dest_x - from.x, 0.0))
			ability_cd = float(def.ability.get("cooldown", 0.6))
			return
	if fx != null:
		fx.deny(from)


func _teleport(from: Vector2, d: Vector2) -> void:
	if fx != null:
		fx.event("ability")
	player.position = from + d
	player.set("_step_offset", 0.0)
	if player.has_method("_sync_from_screen"):
		player.call("_sync_from_screen")
	if fx != null:
		fx.arrive(player.position)
	_play("ability")


# ============================================================
#	Before move_and_slide: tall steps, digging
# ============================================================

func _pre_move(v: Vector2, input: float, delta: float) -> void:
	digging = false
	var dir: float = signf(input) if absf(input) > 0.01 else 0.0
	var step_tiles: int = int(def.passive("step_tiles")) if def.passive("step_tiles") != null else 1
	if step_tiles >= 2 and dir != 0.0 and bool(player.get("_on_floor")):
		_try_tall_step(dir)
	var dig: Variant = def.passive("dig")
	if dig is Dictionary:
		_dig_t = maxf(_dig_t - delta, 0.0)
		_try_dig(dig as Dictionary, dir, v)


# A wall exactly two tiles tall with room on top is walked up in one go (the
# player's own resolver already takes one-tile steps).
func _try_tall_step(dir: float) -> void:
	var pos: Vector2 = MountMotion.feet(player)
	var x: int = MountMotion.wall_column(player, dir, def.hitbox.x)
	var bz: int = MountMotion.body_level(pos.y)
	if not (MountMotion.solid(player, x, bz) and MountMotion.solid(player, x, bz + 1)):
		return
	if MountMotion.solid(player, x, bz + 2):
		return
	var lift: float = 2.0 * MountMotion.TILE
	if not MountMotion.fits_box(player, def.hitbox.x, def.hitbox.y, 0.0, -lift):
		return
	if not MountMotion.fits_box(player, def.hitbox.x, def.hitbox.y, dir * MountMotion.TILE, -lift):
		return
	player.position.y -= lift
	player.set("_step_offset", float(player.get("_step_offset")) + lift)


func _try_dig(spec: Dictionary, dir: float, _v: Vector2) -> void:
	if _dig_t > 0.0:
		digging = dir != 0.0 and MountMotion.wall_at(player, dir, def.hitbox.x, def.hitbox.y)
		return
	var tile_set: String = str(spec.get("set", "soft"))
	var pos: Vector2 = MountMotion.feet(player)
	var cells: Array[Vector2i] = []
	if dir != 0.0:
		var x: int = MountMotion.wall_column(player, dir, def.hitbox.x)
		for z: int in range(MountMotion.body_level(pos.y), MountMotion.head_level(pos.y, def.hitbox.y) + 1):
			cells.append(Vector2i(x, z))
	elif str(spec.get("dirs", "horizontal")) == "all":
		var vin: float = MountMotion.vertical_input()
		var c: Vector2i = MountMotion.cols(pos.x, def.hitbox.x - 2.0)
		var z_row: int = MountMotion.ground_level(pos.y) if vin > 0.0 else MountMotion.head_level(pos.y, def.hitbox.y) + 1
		if vin != 0.0:
			for x: int in range(c.x, c.y + 1):
				cells.append(Vector2i(x, z_row))
	for cell: Vector2i in cells:
		var t: int = MountMotion.tile(player, cell.x, cell.y)
		if not Constants.is_solid(t):
			continue
		if not Constants.in_mount_tile_set(tile_set, t):
			return
		_break_tile(cell, t)
		digging = true
		_dig_t = float(spec.get("interval", 0.14))
		return


# Through the pickaxe's own path (MiningController.tile_broken -> main.gd's
# _on_tile_broken), so the drop, renderer, chunk props and renown all happen
# exactly as when mining. With no main (a probe), WorldData.dig() alone.
func _break_tile(cell: Vector2i, t: int) -> void:
	var main: Node = _find_main()
	var mining: Variant = main.get("mining") if main != null else null
	if mining is Object and (mining as Object).has_signal("tile_broken"):
		(mining as Object).emit_signal("tile_broken", Vector3i(cell.x, 0, cell.y), t)
		return
	var w: Object = MountMotion.world_of(player)
	if w != null:
		w.call("dig", cell.x, 0, cell.y)


# ============================================================
#	After move_and_slide + the tile resolver
# ============================================================

func post_move(delta: float) -> void:
	if not is_active():
		return
	var v: Vector2 = player.get("velocity")
	var on_floor: bool = bool(player.get("_on_floor"))
	var landed: bool = on_floor and not _was_grounded
	if landed:
		_on_land(air_vy)
	if not on_floor:
		air_vy = v.y
	else:
		bounce_launch = false if not landed else bounce_launch
	_was_grounded = on_floor
	if dash_t > 0.0:
		_dash_damage()
		if is_zero_approx(v.x):
			dash_t = 0.0
			_end_dash()
	_contact_damage(delta, v)
	_trail_damage(delta)
	var g: bool = on_floor or MountMotion.floor_contact(player, def.hitbox.x, def.has_passive("water_floor"))
	if g:
		travel += absf(v.x) * delta
		var phase: int = int(travel / 18.0) % 2
		if phase != _step_phase and absf(v.x) > MOVING_MIN:
			_step_phase = phase
			if fx != null:
				fx.event("step")
			if not def.sfx.is_empty():
				_play("step")
	elif def.archetype == "flying" or def.archetype == "hovering":
		travel += v.length() * delta
	if fx != null:
		fx.tick(delta)


func _on_land(impact_vy: float) -> void:
	if impact_vy < 60.0:
		return
	var kind: String = def.ability_kind()
	var stomped: bool = false
	if kind == "stomp" and impact_vy >= float(def.ability.get("min_fall", 350.0)):
		stomped = true
		var feet: Vector2 = player.global_position
		var dmg: int = int(def.ability.get("damage", 15))
		var kb: float = float(def.ability.get("knockback", 200.0))
		for t: Node2D in _query("query_circle", [feet, float(def.ability.get("radius", 48.0))]):
			var dirx: float = signf(t.global_position.x - feet.x)
			_hit(t, dmg, Vector2(dirx * kb, -kb * 0.5))
	if fx != null:
		fx.event("land", stomped)
	_play("land")
	if def.archetype == "bouncing":
		_bounce(impact_vy)


func _bounce(impact_vy: float) -> void:
	var down: bool = InputMap.has_action("move_down") and Input.is_action_pressed("move_down")
	if down:
		return
	var moving: bool = absf(Input.get_axis("move_left", "move_right")) > 0.01
	if not bool(def.bounce.get("idle", true)) and not moving:
		return
	var b: float = maxf(impact_vy * float(def.bounce.get("restitution", 0.7)), float(def.bounce.get("min", 300.0)))
	if Input.is_action_pressed("jump"):
		b = maxf(b * 1.15, def.jump)
	b = minf(b, float(def.bounce.get("max", 600.0)))
	var v: Vector2 = player.get("velocity")
	v.y = -b
	player.set("velocity", v)
	player.set("_on_floor", false)
	_was_grounded = false
	bounce_launch = true


# Combat is reached by path, not by its autoload name, so this file compiles in
# the -s probes (they load scripts before the autoloads exist). Every hit still
# goes through Combat.hit(), the one damage path.
func _combat() -> Node:
	return get_node_or_null("/root/Combat")


func _query(method: String, args: Array) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var c: Node = _combat()
	if c == null:
		return out
	var found: Variant = c.callv(method, args + [DamageInfo.Team.PLAYER])
	if found is Array:
		for t: Variant in (found as Array):
			if t is Node2D and is_instance_valid(t):
				out.append(t as Node2D)
	return out


func _hit(t: Node2D, dmg: int, kb: Vector2) -> void:
	var c: Node = _combat()
	if c != null:
		c.call("hit", t, DamageInfo.make(dmg, DamageInfo.Team.PLAYER, kb, player))


func _hurt_rect() -> Rect2:
	var pos: Vector2 = player.global_position
	return Rect2(pos - Vector2(def.hitbox.x * 0.5, def.hitbox.y), def.hitbox)


func _dash_damage() -> void:
	var dmg: int = int(def.ability.get("damage", 0))
	if dmg <= 0:
		return
	var kb: float = float(def.ability.get("knockback", 200.0))
	for t: Node2D in _query("query_rect", [_hurt_rect()]):
		if _dash_hit.has(t.get_instance_id()):
			continue
		_dash_hit[t.get_instance_id()] = true
		_hit(t, dmg, Vector2(dash_dir * kb, -kb * 0.4))


func _contact_damage(delta: float, v: Vector2) -> void:
	var c: Variant = def.passive("contact")
	if not (c is Dictionary):
		return
	var spec: Dictionary = c
	_contact_t = maxf(_contact_t - delta, 0.0)
	if _contact_t > 0.0 or absf(v.x) < def.speed * float(spec.get("min_speed_frac", 0.9)):
		return
	var kb: float = float(spec.get("knockback", 200.0))
	var any: bool = false
	for t: Node2D in _query("query_rect", [_hurt_rect()]):
		_hit(t, int(spec.get("damage", 10)), Vector2(signf(v.x) * kb, -kb * 0.4))
		any = true
	if any:
		_contact_t = float(spec.get("interval", 0.5))


func _trail_damage(delta: float) -> void:
	var c: Variant = def.passive("trail_damage")
	if not (c is Dictionary) or fx == null:
		return
	_trail_t = maxf(_trail_t - delta, 0.0)
	if _trail_t > 0.0:
		return
	_trail_t = float((c as Dictionary).get("interval", 0.5))
	var seen: Dictionary = {}
	for r: Rect2 in fx.hazard_rects():
		for t: Node2D in _query("query_rect", [r]):
			if seen.has(t.get_instance_id()):
				continue
			seen[t.get_instance_id()] = true
			_hit(t, int((c as Dictionary).get("damage", 6)), Vector2.ZERO)


# ============================================================
#	Light + sound
# ============================================================

func _find_main() -> Node:
	if _main != null and is_instance_valid(_main):
		return _main
	var n: Node = player.get_parent() if player != null else null
	while n != null and n.get("world_renderer") == null and n.get("mining") == null:
		n = n.get_parent()
	_main = n
	return n


func _renderer() -> Object:
	var m: Node = _find_main()
	var r: Variant = m.get("world_renderer") if m != null else null
	return r as Object if r is Object else null


func _update_light() -> void:
	var l: Dictionary = def.fx.get("light", {})
	if l.is_empty():
		return
	var r: Object = _renderer()
	if r == null or not r.has_method("set_dynamic_light"):
		return
	var col: Color = def.color(str(l.get("color", "#ffffff")))
	var hue_cycle: float = float(l.get("hue_cycle", 0.0))
	if hue_cycle > 0.0:
		col = Color.from_hsv(fmod(col.h + _clock * hue_cycle, 1.0), col.s, col.v)
	var radius: float = float(l.get("radius", 2.0))
	var flicker: float = float(l.get("flicker", 0.0))
	if flicker > 0.0:
		radius *= 1.0 + flicker * (0.5 * sin(_clock * 23.0) + 0.3 * sin(_clock * 37.0 + 1.3))
	var c: Vector2 = MountMotion.feet(player) - Vector2(0.0, def.hitbox.y * 0.5)
	r.call("set_dynamic_light", LIGHT_KEY, Vector2(c.x / MountMotion.TILE, -c.y / MountMotion.TILE), col, radius, float(l.get("strength", 0.5)))


# Short light pulse for the summon / dismount smoke puff. Uses its own key
# and simply lets the renderer's TTL (0.3 s) expire it.
func _poof_light() -> void:
	var r: Object = _renderer()
	if r == null or not r.has_method("set_dynamic_light") or def == null:
		return
	var l: Dictionary = def.fx.get("light", {})
	var col: Color = def.color(str(l.get("color", "#fff4dc")))
	var c: Vector2 = MountMotion.feet(player) - Vector2(0.0, def.hitbox.y * 0.5)
	r.call("set_dynamic_light", POOF_KEY, Vector2(c.x / MountMotion.TILE, -c.y / MountMotion.TILE), col.lerp(Color.WHITE, 0.4), 3.5, 0.7)


func _clear_light() -> void:
	var r: Object = _renderer()
	if r != null and r.has_method("clear_dynamic_light"):
		r.call("clear_dynamic_light", LIGHT_KEY)


# Optional sound: def.sfx[key] names an audio_catalog sfx id. Missing id or
# file = silence (Phase 2 renders the mount sounds).
func _play(key: String) -> void:
	if _audio == null or def == null:
		return
	var files: Array = MountRegistry.sfx_files(str(def.sfx.get(key, "")))
	if files.is_empty():
		return
	_sfx_n += 1
	var path: String = str(files[_sfx_n % files.size()])
	if not ResourceLoader.exists(path):
		return
	var s: AudioStream = load(path) as AudioStream
	if s == null:
		return
	_audio.stream = s
	_audio.play()
