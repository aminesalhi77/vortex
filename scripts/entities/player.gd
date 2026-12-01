class_name VortexPlayer
extends CharacterBody2D

# ============================================================
#	Vortex player — 2D side-view, infinite horizontal world
# ============================================================
# The node's position IS the screen position: X is world X, Y is world Z with
# the sign flipped by Constants.tile_to_screen(). Physics runs in pixels with
# real gravity and jumping; the tile layer only decides what is solid and what
# level the player is standing on.

const WALK_SPEED := 150.0
const SPRINT_MULT := 1.75
const ACCEL := 1400.0
const FRICTION := 1800.0

const GRAVITY := 1400.0
const JUMP_SPEED := 420.0
const MAX_FALL := 900.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.10

# How fast the step offset decays back to zero. Exponential rather than linear
# so the ease looks the same at any frame rate, and framerate-independent:
# at 20 the half-life is about 35ms, so a step is visually done well inside a
# sixth of a second without ever lagging a whole tile behind the collision box.
const STEP_SMOOTH := 20.0

# Half-width and height of the collision box, in pixels. Slightly narrower than
# a tile so the player can walk down a one-tile shaft without catching on it.
const HALF_W := 7.0
const BODY_H := 44.0          # task 15c: 14 x 44 (doc D3); crawl 14 x 28

# Mounts pack: the live half width of the collision box. HALF_W while on foot;
# MountController sets it to the mount's hitbox while riding. The resolver
# reads this, never the constant.
var half_w: float = HALF_W

const ZOOM_MIN := 0.7
const ZOOM_MAX := 2.5
# Zoom units per second while + / - is held. A tap lands well under one notch,
# a hold sweeps the whole range in about a second and a half.
const ZOOM_HOLD_RATE := 1.5
const ZOOM_DEFAULT := 1.3
const ZOOM_SMOOTH := 20.0

# Ghost mode (debug only, toggled from the * menu). Faster than a sprint and it
# ignores the jump arc entirely, so flying through a cave reads as flight
# rather than as a very high jump.
const GHOST_SPEED := 320.0
const GHOST_ACCEL := 2400.0
const GHOST_BRAKE := 3200.0
# Meta key, kept as a literal so the player never has to reach into DebugMenu.
const GHOST_MODE_META := "debug_ghost_mode"

const SHADOW_COLOR := Color(0, 0, 0, 0.32)
const SPRITE_SCRIPT := preload("res://scripts/entities/player_sprite.gd")

signal zoom_changed
signal inventory_toggle_requested
signal crafting_toggle_requested
signal drop_requested(item_id: String)
signal biome_changed(new_biome: String)

var sprite: Sprite2D
# Task 15c: the HD player. body owns the CharacterRig; sprite stays as the fallback.
var body: PlayerBody
var character: Dictionary = {}
var body_h: float = BODY_H
var crawling: bool = false
# Global speed multiplier (set from debug menu / main.gd). Multiplies horizontal
# movement only — gravity and jump are untouched so the player never clips
# through the floor.
var game_speed_mult: float = 1.0
# Task 15f: live stats (PlayerStats.compute every tick, PlayerStatsRuntime) and the
# once-only starting item flag (task 07's save keeps it).
var stats: PlayerStats = PlayerStats.new()
var starting_items_given: bool = false
# Task 15g: the race + gender voice (a child node named "Voice").
var voice: PlayerVoice = null
# Task 14l: the biome the player is currently in (for effects / music / etc.).
var current_biome: String = ""
# Task 15h: voice lines + speech bubble + the V radial menu (child "Speech").
var speech: PlayerSpeech = null
# Task 37: armor equipment (slots, defense, set bonuses, save/load).
var equipment: PlayerEquipment = null
# Accessories pack: accessory / wing / vanity / dye slots, and the movement
# abilities they give (wings, extra jumps, dash, wall cling, liquid walking).
var accessories: PlayerAccessories = null
var flight: PlayerFlight = null
# Mounts pack: the mount state machine (child "Mount").
var mount: MountController = null
# Rails pack: the minecart ride (a child named "Minecart"). While it reports
# is_riding(), it owns the physics step the way ghost mode does.
var minecart: MinecartRider = null
# Task 15e: dodge roll, hurt/die and action-pose state (read by PlayerAnimation v2).
var can_dash: bool = false
var dodging: bool = false
var dodge_time: float = 0.0
var iframes: float = 0.0
var hurt_time: float = -1.0
var dead: bool = false
var action: String = ""
var action_progress: float = 0.0
var aim_angle: float = 0.0
# Task 15e: 11A's Health lives on the PlayerCombat child; PlayerBody's hurt / die
# hooks and PlayerMotion's dodge i-frame bridge both find it via player.get("health").
var health: Health:
	get:
		var pc: Node = get_node_or_null("PlayerCombat")
		if pc == null:
			return null
		return pc.get("health") as Health
var shadow: Sprite2D
var camera: Camera2D

# Only the horizontal component matters in a side view; it drives the flip.
var facing: Vector2 = Vector2.RIGHT

var anim: PlayerAnimation

# The selected hotbar item, drawn in the front hand and swung while mining.
# HAND is the hand's position relative to the feet when facing right.
const HAND := Vector2(7.0, -13.0)
# Where a 32x32 icon is gripped: its handles run out of the bottom-left corner.
const GRIP_OFFSET := Vector2(10.0, -10.0)
const SWING_PERIOD := 0.32
const SWING_FROM := -2.0
const SWING_TO := 0.7
const REST_ANGLE := 0.45
var _held_pivot: Node2D
var _held_sprite: Sprite2D
var _held_id: String = ""
var _swinging: bool = false
var _swing_t: float = 0.0

var world: WorldData = null

# Tile-space position: x is the world column, y is the world Z the body sits in.
var tile_pos: Vector2 = Vector2.ZERO
var current_z: int = 0

var zoom_target: float = ZOOM_DEFAULT

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _on_floor: bool = false

# Visual-only vertical offset, in pixels, that eases a step back to zero.
#
# Stepping up a block has to move the collision box immediately, or the player
# would clip into the block they are walking onto. Doing that by moving `position`
# outright teleports the sprite up a full 16px in one frame, which is what makes
# a staircase read as a stutter. So the logical position snaps and the body is
# DRAWN this far below where it logically is, decaying to zero over a few frames:
# the collision stays exact and the motion reads as a climb. Always >= 0.
var _step_offset: float = 0.0
var _sprite_base_y: float = 0.0
var _shadow_base_y: float = 0.0
var _fall_peak_y: float = 0.0


# Checks if player sounds should play based on the "player_sounds_mode" setting.
# Modes: "none" = no sounds, "hurt_only" = ONLY hurt sound, "all" = all sounds.
func _should_play_sound(sound_type: String) -> bool:
	var mode: String = InputBindings.get_setting("player_sounds_mode", "hurt_only")
	if mode == "none":
		return false
	if mode == "hurt_only":
		# Only allow hurt sound (sound_type == "hurt")
		return sound_type == "hurt"
	# mode == "all"
	return true


# ============================================================
#	Public API
# ============================================================

func get_tile_pos() -> Vector2:
	return tile_pos


func set_tile_pos(p: Vector2) -> void:
	# The argument is authoritative. This is called before the node enters the
	# tree, so position is still (0, 0) and syncing from it would wipe the spawn
	# point out — the screen position has to be derived FROM the tile position
	# here, never the other way round.
	tile_pos = p
	# p.y is a float Z; snap it so the inverse conversion below reproduces it
	# exactly and current_z cannot sit between two tiles.
	tile_pos.y = roundf(tile_pos.y)
	current_z = int(tile_pos.y)
	# A teleport is not a step: any ease in flight belonged to the old position.
	_step_offset = 0.0
	_refresh_screen_position()


func get_surface_z() -> int:
	return current_z


func is_underground() -> bool:
	if world == null:
		return false
	return current_z <= world.get_surface_z(int(floor(tile_pos.x)), 0) - 2


# ============================================================
#	Tile / screen conversion
# ============================================================
# The node origin is at the player's FEET and the body extends upward from
# there. So the body occupies the tile just above the feet point, and current_z
# is that tile — not the one the feet are resting on. The two conversions below
# are exact inverses, so a round-trip is stable and current_z cannot flicker
# between two levels while standing still.

func _refresh_screen_position() -> void:
	# current_z IS the ground tile: the feet rest on its top edge, which is at
	# -current_z*TILE_H. Lifted by the epsilon to match the landing snap.
	var base: Vector2 = Constants.tile_to_screen(int(floor(tile_pos.x)), current_z)
	base.x += (tile_pos.x - floorf(tile_pos.x)) * float(Constants.TILE_W)
	base.y -= FOOT_EPS
	position = base


# current_z is the STAND level — the level the player's body occupies — which is
# one ABOVE the solid tile the feet rest on. Sampling 1px below the feet lands
# unambiguously inside that ground tile, so it gives the ground level directly.
func _sync_from_screen() -> void:
	# The fraction is kept in tile_pos so horizontal motion stays smooth; only
	# current_z is quantised, and it is the value the rest of the game reads.
	var below_feet: Vector2 = position + Vector2(0.0, FOOT_SAMPLE)
	tile_pos = Vector2(
		below_feet.x / float(Constants.TILE_W),
		-below_feet.y / float(Constants.TILE_H),
	)
	# For a point inside tile g, -y/TILE_H lands in (g-1, g], so the index comes
	# from ceil, not floor. Floor names the tile one level too low, which is what
	# left the player a full tile above the block it was standing on.
	current_z = int(ceilf(-below_feet.y / float(Constants.TILE_H)))


# How far above the feet point to sample when deciding which tile the body is
# in. Must exceed FOOT_EPS or the sample falls into the tile below.
const FOOT_SAMPLE := 1.5

# Sub-pixel offset that keeps a resting player from re-colliding with the tile
# it is standing on. Paired with FOOT_SAMPLE above.
const FOOT_EPS := 0.5



# ============================================================
#	Per-frame
# ============================================================

func _ready() -> void:
	_build()
	# Position was already derived from tile_pos by set_tile_pos(). Syncing back
	# from the screen here would overwrite the spawn point, because the node has
	# only just entered the tree and its transform is not authoritative yet.
	_refresh_screen_position()
	# Restored zoom applies instantly — no glide on load.
	zoom_target = clampf(float(InputBindings.get_setting("zoom", ZOOM_DEFAULT)), ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2.ONE * zoom_target
	# Task 15f: the race's starting item, on the first world load only.
	RaceItems.grant_once(self)
	# Task 15i: reset the dodge/crouch pose on death + respawn. The combat module
	# (off-limits here) only rewinds position/physics/visibility, leaving the
	# pose frozen on the frame of death.
	var _combat: Node = get_node_or_null("/root/Combat")
	if _combat is Object:
		if _combat.has_signal("player_died"):
			_combat.connect("player_died", Callable(self, "_on_player_died"))
		if _combat.has_signal("player_respawned"):
			_combat.connect("player_respawned", Callable(self, "_on_player_respawned"))
	# Task 14l: biome tracking (biome_changed, 1 s hysteresis).
	var tracker := Node.new()
	tracker.name = "BiomeTracker"
	tracker.set_script(load("res://scripts/entities/biome_tracker.gd"))
	add_child(tracker)


func _on_player_died() -> void:
	_reset_locomotion_state()


func _on_player_respawned() -> void:
	_reset_locomotion_state()
	# PlayerBody.on_revived() (which would reset this) is never connected, so
	# PlayerAnimation's live-read "die" branch would otherwise freeze too.
	dead = false


# Task 15i: clears the dodge/crouch pose, height and timers the rig carries into a
# respawn, so the next frame reads idle (PlayerAnimation v2, driven live by
# PlayerBody._process; the dodge roll has no tween/timer to kill — it is tick-based).
func _reset_locomotion_state() -> void:
	if minecart != null:
		minecart.force_exit()
	dodging = false
	crawling = false
	dodge_time = 0.0
	iframes = 0.0
	velocity = Vector2.ZERO
	PlayerMotion._set_height(self, BODY_H)   # 14 x 44 standing box + body_h
	# dodge roll double-tap / cooldown metas (a fresh roll starts clean next)
	set_meta("dodge_done", 0.0)
	set_meta("dodge_cd", 0.0)
	set_meta("tap_clock", 0.0)
	set_meta("tap_move_left", -9.0)
	set_meta("tap_move_right", -9.0)


func _physics_process(delta: float) -> void:
	# Ghost mode replaces the whole step: no gravity, no move_and_slide, no tile
	# resolver. It is checked first so nothing below can pull the player back.
	if bool(get_meta(GHOST_MODE_META, false)):
		_ghost_physics(delta)
		return
	# Rails pack: riding a minecart replaces the whole step. No dodge, crawl,
	# gravity or status force while the cart has the body.
	if minecart != null and minecart.is_riding():
		minecart.physics_tick(delta)
		_sync_from_screen()
		anim.update(delta, facing, false)
		sprite.texture = anim.texture()
		sprite.flip_h = anim.flipped
		return
	# Mounts pack: while a mount is active it owns the step (no dodge, no crawl,
	# no _horizontal/_vertical); move_and_slide() and the resolver still run.
	var riding: bool = mount != null and mount.is_active()
	if riding:
		mount.physics_tick(delta)
	else:
		# Accessories pack: a worn dash accessory enables the dodge roll.
		can_dash = flight != null and flight.dash() != {}
		PlayerMotion.update_dodge(self, delta)
		PlayerMotion.update_crawl(self)
		_horizontal(delta)
		_vertical(delta)
	# Task 14l: emit biome_changed when crossing into a new biome (via tracker).
	if world != null:
		var n := world.biome_at(int(floor(tile_pos.x)), current_z)
		var tracker: Node = get_node_or_null("BiomeTracker")
		if tracker != null:
			tracker.call("observe", n, delta)
	# Boss pulls and pushes (StatusEffects.force, task 14) ride on top of the
	# player's own velocity for this step only, so they never accumulate.
	var ext: Vector2 = _status_force()
	velocity += ext
	move_and_slide()
	# Hard world boundaries
	var ww: float = float(world.width * Constants.TILE_W) if world != null else 9000.0
	var wh: float = float(world.depth * Constants.TILE_H) if world != null else 4000.0
	var clamped_x: bool = false
	var clamped_y: bool = false
	var left_bound: float = float(world.min_x) * float(Constants.TILE_W) + 16.0 if world != null else 16.0
	var right_bound: float = float(world.max_x) * float(Constants.TILE_W) - 16.0 if world != null else 9000.0 * 16.0 - 16.0
	if global_position.x < left_bound:
		global_position.x = left_bound
		velocity.x = 0.0
		clamped_x = true
	elif global_position.x > right_bound:
		global_position.x = right_bound
		velocity.x = 0.0
		clamped_x = true
	var bottom_y: float = -(wh - 16.0)
	var top_y: float = -16.0
	if global_position.y < bottom_y:
		global_position.y = bottom_y
		velocity.y = 0.0
		clamped_y = true
	elif global_position.y > top_y:
		global_position.y = top_y
		velocity.y = 0.0
		clamped_y = true
	_resolve_collision()
	if ext != Vector2.ZERO:
		if velocity.x != 0.0:
			velocity.x -= ext.x
		if velocity.y != 0.0:
			velocity.y -= ext.y
	if riding:
		mount.post_move(delta)
	# position is the authority during play: move_and_slide() and the tile
	# resolver both write it. tile_pos/current_z are read back out of it, and are
	# never written back into position — doing so would discard sub-tile motion
	# every frame and make the player sink through the floor.
	_sync_from_screen()

	var moving: bool = absf(velocity.x) > 12.0
	anim.update(delta, facing, moving)
	sprite.texture = anim.texture()
	sprite.flip_h = anim.flipped


func is_ghost() -> bool:
	return bool(get_meta(GHOST_MODE_META, false))


# Debug flight. Reads the four direction actions directly and moves the body
# without consulting the world, so walls, floors and ceilings simply do not
# exist. Position is still the authority (it is written here and read back by
# _sync_from_screen) so the camera, chunk streaming and the minimap all keep
# tracking a real tile position while flying.
func _ghost_physics(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down"),
	)
	# Space lifts and Shift sinks, matching the jump and sprint bindings the
	# player already knows, so WASD/arrows fly and Space/Shift change altitude.
	var lift: float = Input.get_action_strength("jump") - Input.get_action_strength("sprint")
	dir.y = clampf(dir.y - lift, -1.0, 1.0)
	if dir.length() > 1.0:
		dir = dir.normalized()

	if dir.length_squared() > 0.0001:
		velocity = velocity.move_toward(dir * GHOST_SPEED, GHOST_ACCEL * delta)
		if absf(dir.x) > 0.01:
			# Guard the sign: a zero X reads as "facing right" and would snap the
			# sprite when the axis dips inside its deadzone.
			var face: float = -1.0 if dir.x < 0.0 else 1.0
			facing = Vector2(face, 0.0)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, GHOST_BRAKE * delta)

	# No move_and_slide and no _resolve_collision: the body goes exactly where
	# it was told, through anything in the way.
	position += velocity * delta
	# Staying airborne keeps the camera from re-acquiring a floor each frame.
	_on_floor = true
	_sync_from_screen()

	var moving: bool = velocity.length() > 12.0
	anim.update(delta, facing, moving)
	sprite.texture = anim.texture()
	sprite.flip_h = anim.flipped


# Walk speed with the Renown move-speed perk (task 16D; 15a's stats take over later).
func move_speed() -> float:
	var renown: Node = get_node_or_null("/root/Renown")
	if renown == null:
		return WALK_SPEED
	return WALK_SPEED * (1.0 + float(renown.call("stat_bonus", "move_speed")))


func _horizontal(delta: float) -> void:
	# A side view has one horizontal axis; up/down are jump and fall.
	if dodging:
		velocity.x = PlayerMotion.dodge_velocity(self, delta)
		return
	var input: float = Input.get_axis("move_left", "move_right")
	var speed: float = move_speed() * PlayerMotion.move_mult(self) * game_speed_mult
	# Accessories pack: wings speed up air movement; a wing boost overrides it.
	if flight != null:
		speed *= flight.air_speed_mult()
		var boost: Variant = flight.boost_velocity()
		if boost != null and not _on_floor:
			velocity.x = boost.x
	if Input.is_action_pressed("sprint") and not crawling:
		speed *= SPRINT_MULT
	# Boss status effects (task 14): Dissonance/Seasick swap left and right,
	# slows scale the speed, roots and freezes stop the legs.
	# (looked up by name, not by type: tests compile this file before the autoloads exist)
	var fx: Node = get_node_or_null("StatusEffects")
	if fx != null:
		input *= float(fx.call("input_sign"))
		speed *= float(fx.call("move_mult"))
		if bool(fx.call("rooted")):
			input = 0.0
	# Task 14l: floor effects (ice slides, mud drags; data/biomes.json).
	var under := _floor_tile()
	speed *= BiomeEffects.move_mult(under)
	if absf(input) > 0.01:
		velocity.x = move_toward(velocity.x, input * speed, ACCEL * BiomeEffects.accel_mult(under) * delta)
		# Guard the sign: a clamped axis could otherwise produce a zero here,
		# and dir_from_facing reads a zero X as "facing right", which would snap
		# the sprite back the instant the axis dipped inside its deadzone.
		var dir: float = -1.0 if input < 0.0 else 1.0
		facing = Vector2(dir, 0.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * BiomeEffects.friction_mult(under) * delta)


func _vertical(delta: float) -> void:
	var fx: Node = get_node_or_null("StatusEffects")
	var jump_k: float = float(fx.call("jump_mult")) if fx != null else 1.0
	var fall_k: float = float(fx.call("fall_mult")) if fx != null else 1.0
	# Task 14l: low gravity in Space (data/biomes.json "space" effects).
	var here := _biome_here(delta)
	var grav_k := BiomeEffects.gravity_mult(here)
	# Accessories pack: wings / glider / rocket reduce gravity mid-flight.
	if flight != null and not _on_floor:
		grav_k *= flight.gravity_mult()
	velocity.y = minf(velocity.y + GRAVITY * fall_k * grav_k * delta, MAX_FALL * fall_k * BiomeEffects.max_fall_mult(here))
	# Track fall peak for land sound
	if not _on_floor:
		_fall_peak_y = minf(_fall_peak_y, global_position.y)
	else:
		_fall_peak_y = global_position.y

	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _on_floor:
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	if _jump_buffer > 0.0 and _coyote > 0.0 and jump_k > 0.0 and not crawling and not dodging:
		velocity.y = -JUMP_SPEED * sqrt(jump_k) * PlayerMotion.jump_mult(self)
		_jump_buffer = 0.0
		_coyote = 0.0
		_on_floor = false
		# Jump sound
		if AudioManager != null:
			var gender: String = "male"
			if character != null and character.has("appearance"):
				var app: Variant = character.get("appearance", {})
				if app is Dictionary:
					gender = str(app.get("gender", "male"))
			var jump_sfx: String = "jump_female" if gender == "female" else "jump_male"
			# Muted: player action sound (hurt kept). Jump SFX disabled.
			# if _should_play_sound("jump"):
			# 	AudioManager.play_sfx_2d(jump_sfx)

	# Releasing jump early cuts the rise, which is what makes the arc feel
	# controllable rather than fixed.
	if velocity.y < 0.0 and not Input.is_action_pressed("jump"):
		velocity.y += GRAVITY * delta * 0.9

	# Accessories pack: PlayerFlight owns jump climb, wing ascent, glide,
	# rocket boots and slow fall when wings are worn. It reads the velocity
	# set above and overrides it while airborne with wings.
	if flight != null and not _on_floor:
		flight.vertical(delta, true)


func _status_force() -> Vector2:
	var fx: Node = get_node_or_null("StatusEffects")
	return fx.get("force") if fx != null else Vector2.ZERO


# Tile queries use the y = 0 slice: the 2D world is a single vertical sheet, so
# there is no second axis to collide against.
func _is_solid(tile_x: int, tile_z: int) -> bool:
	if world == null:
		return false
	return Constants.is_solid(world.get_tile(tile_x, 0, tile_z))


# Task 14l: the biome the player's feet are currently in.
func _get_biome_name() -> String:
	if world == null:
		return ""
	var tx: int = floori(global_position.x / 16.0)
	var tz: int = -floori(global_position.y / 16.0)
	return world.biome_id_at(tx, tz)


# Task 14l: the solid block the feet rest on, T_AIR in mid-air. current_z is
# sampled 1 px under the feet, so it is the floor tile when standing; the tile
# below it is checked too so a step down mid-frame still reads the floor.
func _floor_tile() -> int:
	if world == null:
		return Constants.T_AIR
	var x := int(floor(tile_pos.x))
	for z: int in [current_z, current_z - 1]:
		var t := world.get_tile(x, 0, z)
		if Constants.is_solid(t):
			return t
	return Constants.T_AIR


# Task 14l: the biome at the player's body, fed to the BiomeTracker child
# (biome_changed, 1 s hysteresis). Returns the raw biome num for this step.
func _biome_here(delta: float) -> int:
	if world == null:
		return WorldGenConfig.BIOME_NONE
	var n := world.biome_at(int(floor(tile_pos.x)), current_z)
	var tracker: Node = get_node_or_null("BiomeTracker")
	if tracker != null:
		tracker.call("observe", n, delta)
	return n


# Sweeps one axis at a time and stops at the first blocking tile. Resolving X
# and Y separately is what lets the player slide along a wall instead of
# sticking to it.
func _resolve_collision() -> void:
	_on_floor = false
	if world == null:
		return
	var was_falling: bool = velocity.y >= 0.0

	# Task 15c: while falling, land first. A falling body that sank a few px into
	# the floor would otherwise see that floor as a wall (or a step) in the X sweep
	# and be thrown sideways or up (worse with the 44 px body in jagged caves).
	if velocity.y > 0.0:
		_resolve_axis_y(was_falling)
		_resolve_axis_x()
	else:
		_resolve_axis_x()
		_resolve_axis_y(was_falling)


func _resolve_axis_x() -> void:
	if is_zero_approx(velocity.x):
		return
	# Screen Y is negative going up, so the body's Z range comes from
	# -position.y.
	#
	# The tile the feet rest on is the ground the player is standing ON, not a
	# wall. It sits just below the body, and including it makes the player
	# permanently embedded in the floor sideways: every frame the wall test
	# finds it, snaps flush and zeroes velocity, which is the walk-in-place
	# stutter. So the lowest level tested is current_z — the level the body
	# itself occupies — and anything at or above it counts as a real wall.
	var body_z: int = int(ceilf(-position.y / float(Constants.TILE_H)))
	# Task 15c: test every level the body occupies, feet to head (3 standing,
	# 2 crawling). The old range only ever tested the feet level, so the head
	# could slide into an overhang (known issue #1, doc D3).
	var z_hi: int = int(ceilf(-(position.y - body_h) / float(Constants.TILE_H)))
	var x: int = int(floor((position.x + signf(velocity.x) * half_w) / float(Constants.TILE_W)))
	for z in range(body_z, z_hi + 1):
		if not _is_solid(x, z):
			continue
		# A single-tile step is walked up rather than treated as a wall, which is
		# what keeps uneven ground from fencing the player in. Anything taller
		# than that is a real wall.
		if _try_step_up(x, z, body_z):
			return
		# Snap flush against the blocking tile's face.
		if velocity.x > 0.0:
			position.x = float(x) * float(Constants.TILE_W) - half_w - 0.01
		else:
			position.x = float(x + 1) * float(Constants.TILE_W) + half_w + 0.01
		velocity.x = 0.0
		return


# True when the obstruction is exactly one tile tall with clear air above it,
# in which case the player is lifted onto it and keeps their horizontal speed.
func _try_step_up(x: int, z: int, body_z: int) -> bool:
	# Only a block at the body's own level blocks a step; anything at head height
	# is too tall to walk onto.
	if z != body_z:
		return false
	var step_z: int = z + 1
	if _is_solid(x, step_z):
		return false
	# Task 15c: the tiles the body would occupy after rising are
	# PlayerMotion.tiles_for(body_h) levels tall (3 standing, 2 crawling), so
	# every one of them must be clear, not just two.
	var levels: int = PlayerMotion.tiles_for(body_h)
	for k in range(levels):
		if _is_solid(x, step_z + k):
			return false
	var x_lo: int = int(floor((position.x - half_w + 1.0) / float(Constants.TILE_W)))
	var x_hi: int = int(floor((position.x + half_w - 1.0) / float(Constants.TILE_W)))
	for cx in range(x_lo, x_hi + 1):
		for k in range(levels):
			if _is_solid(cx, step_z + k):
				return false
	# The collision box moves now, so the body is standing on the step this frame.
	# The drawn position is left behind and eased up in _process(), which is what
	# turns the teleport into a climb.
	position.y -= float(Constants.TILE_H)
	_step_offset += float(Constants.TILE_H)
	return true


func _resolve_axis_y(was_falling: bool) -> void:
	if is_zero_approx(velocity.y):
		return
	var x_lo: int = int(floor((position.x - half_w + 1.0) / float(Constants.TILE_W)))
	var x_hi: int = int(floor((position.x + half_w - 1.0) / float(Constants.TILE_W)))
	# The tile underfoot is the one the feet rest on, found with the same
	# below-feet sample and the same ceil that _sync_from_screen() uses.
	var ground_z: int = int(ceilf(-(position.y + FOOT_SAMPLE) / float(Constants.TILE_H)))
	var z: int = ground_z
	if velocity.y < 0.0:
		# Rising. The head is body_h above the feet, so the level that can block
		# the jump is the one the head is in, not the one the feet are in.
		var head_z: int = int(ceilf(-(position.y - body_h) / float(Constants.TILE_H)))
		z = head_z
	var blocked: bool = false
	for x in range(x_lo, x_hi + 1):
		if _is_solid(x, z):
			blocked = true
			break
		# Mounts pack: a water-walking mount lands on the water surface.
		if velocity.y > 0.0 and mount != null and mount.is_floor_tile(x, z):
			blocked = true
			break
		# Accessories pack: wings / liquid walking count as floor while flying.
		if velocity.y > 0.0 and flight != null:
			var t: int = world.get_tile(x, 0, z) if world != null else Constants.T_AIR
			if flight.liquid_floor(t):
				blocked = true
				break
	if not blocked:
		return
	if velocity.y > 0.0:
		# Landed. The top edge of tile z is at -z*TILE_H, so the feet rest exactly
		# there (lifted by the epsilon). Adding a tile here would leave the player
		# floating a full tile above the ground.
		position.y = -float(z) * float(Constants.TILE_H) - FOOT_EPS
		_on_floor = true
		# Land sound
		if AudioManager != null:
			var fall_dist_tiles: float = (_fall_peak_y - global_position.y) / float(Constants.TILE_H)
			var tile_x: int = floori(global_position.x / 16.0)
			var tile_z: int = -floori(global_position.y / 16.0)
			var tile: int = world.get_tile(tile_x, 0, tile_z) if world != null else Constants.T_AIR
			var material: String = AudioManager.get_material_for_tile(tile)
			var land_sfx: String = AudioManager.get_land_sfx(material, fall_dist_tiles)
			# Muted: player action sound (hurt kept). Land SFX disabled.
			# if land_sfx != "" and _should_play_sound("land"):
			# 	AudioManager.play_sfx(land_sfx, global_position)
		_fall_peak_y = global_position.y
	elif velocity.y < 0.0:
		# Ran into a ceiling. (This used to be `elif was_falling`, which is never
		# true while rising, so the head was never snapped out of the tile.) The head stops just below the blocking tile's
		# bottom edge, which is at -(z-1)*TILE_H, so the feet sit body_h below
		# that.
		position.y = -float(z - 1) * float(Constants.TILE_H) + body_h + FOOT_EPS
	velocity.y = 0.0



# ============================================================
#	Zoom
# ============================================================

func _process(delta: float) -> void:
	_apply_step_offset(delta)
	_apply_held_zoom(delta)
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom_target, 1.0 - exp(-ZOOM_SMOOTH * delta))
	_update_camera_offset(delta)
	_update_held(delta)


# Called by main.gd every frame: what is in the hand, and is it being used.
func set_held(item_id: String, swinging: bool) -> void:
	if item_id != _held_id:
		_held_id = item_id
		_held_sprite.visible = not item_id.is_empty()
		if not item_id.is_empty():
			_held_sprite.texture = ItemRegistry.icon(item_id)
			var def: ItemDef = ItemRegistry.get_item(item_id)
			# Tools and weapons are held full size; blocks and the rest smaller.
			var weapon: bool = def != null and def.raw.has("rig")
			var big: bool = def != null and (weapon or def.category == "weapon" or not def.tool_kind.is_empty())
			_held_sprite.scale = Vector2.ONE * (0.75 if big else 0.5)
			# Special weapons carry their grip point (icon pixels) in the catalog
			# rig, so a gun is held by its handle and a staff by its shaft.
			_held_sprite.offset = GRIP_OFFSET
			if weapon:
				var grip: Variant = (def.raw.get("rig", {}) as Dictionary).get("grip", null)
				if grip is Array and (grip as Array).size() == 2:
					_held_sprite.offset = Vector2(16.0 - float(grip[0]), 16.0 - float(grip[1]))
	if swinging and not _swinging:
		_swing_t = 0.0
	_swinging = swinging


func _update_held(delta: float) -> void:
	if _held_pivot == null:
		return
	var dir: float = -1.0 if anim != null and anim.flipped else 1.0
	_held_pivot.position = Vector2(HAND.x * dir, HAND.y)
	_held_pivot.scale = Vector2(dir, 1.0)
	if _swinging:
		_swing_t = fmod(_swing_t + delta, SWING_PERIOD)
		var k: float = _swing_t / SWING_PERIOD
		# Fast downward chop, then a quicker reset: reads as effort.
		var eased: float = 1.0 - pow(1.0 - k, 3.0)
		_held_pivot.rotation = lerpf(SWING_FROM, SWING_TO, eased) * dir
	else:
		_held_pivot.rotation = lerp_angle(_held_pivot.rotation, REST_ANGLE * dir, 1.0 - exp(-14.0 * delta))


# Eases the drawn body back onto its true position after a step up. Runs in
# _process so it is frame-rate independent of the physics step, and so a jump
# clears the offset at once — a leap is not a step and should not trail the
# collision box down the screen.
func _apply_step_offset(delta: float) -> void:
	if _step_offset <= 0.0:
		return
	if not _on_floor:
		_step_offset = 0.0
		return
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-STEP_SMOOTH * delta))
	if _step_offset < 0.05:
		_step_offset = 0.0
	_apply_visual_offset()


func _apply_visual_offset() -> void:
	# Sprite and shadow move together: the shadow is a contact shadow, so it has
	# to stay under the feet rather than lag behind them.
	sprite.position.y = _sprite_base_y + _step_offset
	shadow.position.y = _shadow_base_y + _step_offset


func _on_footstep(anim_name: String, frame: int) -> void:
	if AudioManager == null:
		return
	# Get tile under feet
	var tile_x: int = floori(global_position.x / 16.0)
	var tile_z: int = -floori(global_position.y / 16.0)
	var tile: int = world.get_tile(tile_x, 0, tile_z) if world != null else Constants.T_AIR
	var material: String = AudioManager.get_material_for_tile(tile)
	if material == "":
		return
	var step_sfx: String = AudioManager.get_step_sfx(material)
	if step_sfx == "":
		return
	# Muted: player action sound (hurt kept). Footstep SFX disabled.
	# if _should_play_sound("step"):
	# 	AudioManager.play_sfx(step_sfx, global_position)


# The camera is a CHILD of the player, so it would inherit the player's
# transform rigidly: the view would move with the player instantly and could
# only ever be nudged by `offset`, never lag. top_level (set in _build) detaches
# it so it holds an independent world position and can be smoothed here.
func _update_camera_offset(delta: float) -> void:
	if camera == null:
		return
	var target: Vector2 = _follow_target(delta)
	# First frame: snap, so the view does not fly in from the origin on spawn.
	if not _cam_ready:
		_cam_ready = true
		_cam_pos = target
		camera.global_position = _cam_pos
		return
	# Horizontal: light lag, with the look-ahead leading the way.
	_cam_pos.x = lerpf(_cam_pos.x, target.x, 1.0 - exp(-FOLLOW_X * delta))

	# Vertical is deliberately the slower of the two, so a one-tile step up or
	# down eases across instead of jumping 16px. Inside the deadzone the view
	# holds still, and while the player is rising off the ground it holds
	# outright — a real jump peaks near 64px, far outside any useful deadzone,
	# so following the arc is what reads as a bouncing camera.
	# The aim point is the last GROUNDED height, not the player's current one.
	# Aiming at the live position makes the camera chase the jump arc back down
	# again, which reads as a bounce; aiming at the ground means a jump moves
	# the view by exactly nothing, and a ledge fall is caught up on landing.
	var dy: float = _ground_y - _cam_pos.y
	var rate: float = FOLLOW_Y if absf(dy) > Y_DEADZONE else FOLLOW_RECENTER
	# Fall faster -> catch up harder. Prevents the camera from ever falling
	# far behind a terminal-velocity drop.
	if velocity.y > 300.0:
		rate *= 1.0 + (velocity.y - 300.0) / 300.0
	_cam_pos.y = lerpf(_cam_pos.y, _ground_y, 1.0 - exp(-rate * delta))

		# Soft cap: when the camera trails further than MAX_LAG_Y, pull harder
	# (rate 12) instead of snapping. The render band now follows the camera
	# (see cull_top_for), so a wide trail is safe — this just keeps the player
	# visible during a long fall.
	if absf(_cam_pos.y - target.y) > MAX_LAG_Y:
		_cam_pos.y = lerpf(_cam_pos.y, target.y, 1.0 - exp(-25.0 * delta))
	camera.global_position = _cam_pos


# Where the view wants to sit: the player, led in the direction of travel and
# biased to keep sky in frame near the surface.
func _follow_target(delta: float) -> Vector2:
	var target: Vector2 = global_position + Vector2(_lookahead(), _sky_bias())
	# Only the grounded height is a valid aim point: while airborne the aim
	# holds, so a jump does not move the view. The exception is a fall that has
	# travelled further than the view is allowed to trail — there the old aim is
	# stale and the renderer, which draws around the player, would fall out of
	# step, so the aim is re-acquired.
	var falling_fast: bool = (not _on_floor) and velocity.y > FALL_TRACK_SPEED
	var air_track: bool = mount != null and mount.camera_tracks_air()
	var in_flight: bool = flight != null
	if _on_floor or air_track or in_flight or falling_fast or absf(target.y - _ground_y) > MAX_LAG_Y:
		_ground_y = target.y
	return target


# How far ahead of the player the view sits. Proportional to velocity so it
# vanishes the moment they stop, and hard-capped so a sprint or a knockback
# cannot fling the camera across the screen.
func _lookahead() -> float:
	return clampf(velocity.x * LOOKAHEAD_FACTOR, -LOOKAHEAD_MAX, LOOKAHEAD_MAX)


# How far below the player's feet the camera looks while at the surface.
const SKY_BIAS := 48.0
# Depth over which that bias fades back to a centred camera.
const RAMP_TILES := 6.0
# Per-axis smoothing rates. Higher is snappier. Vertical is the heavier of the
# two so vertical movement glides.
const FOLLOW_X := 8.0
const FOLLOW_Y := 4.0
# Look-ahead as seconds of horizontal velocity, plus a hard cap. Deliberately
# small: the player wants to stay near screen centre, so this only nudges the
# view far enough to hint at what is ahead rather than leading the player into
# it. At full walk speed this is 150 * 0.05 = 7.5px.
const LOOKAHEAD_FACTOR := 0.05
const LOOKAHEAD_MAX := 24.0
# Camera holds still within this many pixels vertically, so a jump does not
# bounce the view. Stepping up a single tile (16px) stays inside it.
const Y_DEADZONE := 24.0
# Very weak pull back to centre while inside the deadzone.
const FOLLOW_RECENTER := 1.5
# Furthest the view may trail the player vertically before it snaps.
const MAX_LAG_Y := 600.0
const FALL_TRACK_SPEED: float = 350.0  # px/s; below this, camera deadzone applies

var _cam_pos: Vector2 = Vector2.ZERO
var _cam_ready: bool = false
# Last grounded aim height. The vertical follow chases this, not the player's
# live position, so a jump arc never moves the view.
var _ground_y: float = 0.0


# Bias that keeps the framing sane: underground the player is centred, but near
# the surface the view is pulled down so sky stays visible above the grass
# instead of the camera climbing into empty air. Positive offset moves the view
# up in world space, so the bias is applied as a negative.
func _sky_bias() -> float:
	if world == null:
		return 0.0
	var surface: int = world.get_surface_z(int(floor(tile_pos.x)), 0)
	# Metres below the local surface. The bias fades out over RAMP tiles, so the
	# camera is only nudged while the player is near the surface; once they are
	# properly underground it centres on them exactly.
	var below: float = float(surface - current_z)
	var t: float = clampf(below / RAMP_TILES, 0.0, 1.0)
	return -SKY_BIAS * (1.0 - t)


# Holding + / - sweeps the zoom at a fixed rate, so one press is one continuous
# motion that stops on release. Reading the action per frame (rather than the
# key event) means no repeat-timer tuning, and both directions held at once
# cancel out instead of fighting over the same value.
func _apply_held_zoom(delta: float) -> void:
	var dir: float = 0.0
	if Input.is_action_pressed("zoom_in"):
		dir += 1.0
	if Input.is_action_pressed("zoom_out"):
		dir -= 1.0
	if is_zero_approx(dir):
		return
	var next: float = clampf(zoom_target + dir * ZOOM_HOLD_RATE * delta, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(next, zoom_target):
		return
	zoom_target = next
	# Deferred, exactly as the wheel does: a hold writes once when it ends
	# rather than sixty times a second.
	InputBindings.set_setting_deferred("zoom", zoom_target)
	zoom_changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# Escape is deliberately NOT handled here: the sheet owns it so it can keep
	# reacting while the tree is paused behind it. The E binding is left free for
	# a new role.
	if event.is_action_pressed("crafting"):
		crafting_toggle_requested.emit()
		return
	# Mounts pack: one key toggles the active mount (default R, rebindable).
	if event.is_action_pressed("mount"):
		if mount != null:
			mount.toggle()
		return
	# Rails pack: board the track at your feet, or get out.
	if event.is_action_pressed("minecart") and minecart != null:
		minecart.toggle()
		return
	if event.is_action_pressed("drop"):
		var dropped: Variant = inventory.drop_from_hotbar()
		if dropped != null:
			drop_requested.emit(str((dropped as Dictionary)["item_id"]))
		return
	# Interact with nearby NPCs (F key).
	if event.is_action_pressed("interact"):
		_interact_with_npc()
		return
	# The wheel is not handled here: it belongs to the hotbar (see
	# Hotbar._handle_wheel). It used to step the zoom from here too, so one
	# notch changed the slot AND the camera. Zoom is held-key only now, and
	# _apply_held_zoom() keeps the continuous sweep.


# Find the nearest TownNPC within interact range and call its interact().
func _interact_with_npc() -> void:
	var p: Node2D = null
	if Bosses != null:
		p = Bosses.player()
	if p == null:
		return
	var npcs: Array = get_tree().get_nodes_in_group("town_npcs")
	var nearest: Node2D = null
	var nearest_dist: float = 200.0
	for n in npcs:
		if n is TownNPC:
			var d: float = n.global_position.distance_to(p.global_position)
			if d < nearest_dist:
				nearest_dist = d
				nearest = n
	if nearest != null:
		(nearest as TownNPC).interact()


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(HALF_W * 2.0, BODY_H)
	col.shape = shape
	# The box is authored around the feet, so shift it up by half its height.
	col.position = Vector2(0.0, -BODY_H * 0.5)
	add_child(col)

	shadow = Sprite2D.new()
	shadow.texture = _make_shadow_texture(20, 8)
	_shadow_base_y = -2.0
	shadow.position = Vector2(0, _shadow_base_y)
	shadow.z_index = -1
	add_child(shadow)

	sprite = Sprite2D.new()
	anim = PlayerAnimation.new()
	anim.on_footstep = _on_footstep.bind()
	anim.update(0.0, facing, false)
	sprite.texture = anim.texture()
	_sprite_base_y = -float(SPRITE_SCRIPT.H) * 0.5
	sprite.position = Vector2(0.0, _sprite_base_y)
	add_child(sprite)

	_held_pivot = Node2D.new()
	_held_pivot.name = "HeldItem"
	_held_pivot.position = HAND
	add_child(_held_pivot)
	_held_sprite = Sprite2D.new()
	_held_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held_sprite.offset = GRIP_OFFSET
	_held_sprite.visible = false
	_held_pivot.add_child(_held_sprite)

	# Task 15c: the layered HD body (hides `sprite` when character art is installed).
	body = PlayerBody.new()
	add_child(body)

	# Task 15f: race traits in gameplay + the cosmetic race moments.
	add_child(PlayerStatsRuntime.new())
	add_child(RaceEffects.new())
	# Task 15g: race + gender voice.
	voice = PlayerVoice.new()
	add_child(voice)
	# Task 15h: speech (after Voice: it plays on the Voice bus).
	speech = PlayerSpeech.new()
	add_child(speech)

	# Task 37: armor equipment (slots, defense, set bonuses, save/load).
	equipment = PlayerEquipment.new()
	# Named explicitly: main.gd, SaveManager and InventoryUI look it up as
	# "PlayerEquipment", and a script node added without a name gets an
	# auto-generated one ("@Node@123"), so those lookups all came back null.
	equipment.name = "PlayerEquipment"
	equipment.set_inventory(inventory)
	add_child(equipment)

	# Accessories pack: accessory / wing / vanity / dye slots (PlayerAccessories),
	# movement abilities (PlayerFlight), worn wing sprite (WingVisual), status
	# overlay (PlayerStatusOverlay), ore glint (OreSense), and the UIRouter that
	# owns Escape / inventory / pause.
	accessories = PlayerAccessories.new()
	accessories.name = "PlayerAccessories"
	add_child(accessories)
	flight = PlayerFlight.new()
	flight.name = "PlayerFlight"
	add_child(flight)
	var wing_v: WingVisual = WingVisual.new()
	wing_v.name = "WingVisual"
	add_child(wing_v)
	var status: PlayerStatusOverlay = PlayerStatusOverlay.new()
	add_child(status)
	var ore: OreSense = OreSense.new()
	ore.top_level = true
	add_child(ore)

	# Mounts pack: the mount state machine. It adds MountVisual/MountFx itself.
	mount = MountController.new()
	mount.name = MountController.NODE_NAME
	add_child(mount)

	# Rails pack: the minecart (hidden until boarded).
	minecart = MinecartRider.new()
	add_child(minecart)
	minecart.set_world(world)

	camera = Camera2D.new()
	# Built-in position_smoothing is deliberately OFF. It is a single scalar
	# shared by both axes, so it cannot give light horizontal lag and heavy
	# vertical smoothing at the same time, and it has no look-ahead. The
	# per-axis follow lives in _update_camera_offset() instead.
	camera.position_smoothing_enabled = false
	# Detach from the player's transform so the view can lag behind and glide
	# vertically instead of being welded to the player's exact position.
	camera.top_level = true
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	add_child(camera)
	camera.make_current()
	# Hard world boundaries for the camera
	var cl: float = float(world.min_x) * float(Constants.TILE_W) if world != null else 0.0
	var cr: float = float(world.max_x) * float(Constants.TILE_W) if world != null else 9000.0 * 16.0
	var ct: float = -(float(world.depth) * float(Constants.TILE_H)) if world != null else -4000.0 * 16.0
	camera.limit_left = cl
	camera.limit_right = cr
	camera.limit_top = ct
	camera.limit_bottom = 0.0


func _make_shadow_texture(w: int, h: int) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = float(w) * 0.5
	var cy: float = float(h) * 0.5
	var rx: float = float(w) * 0.5
	var ry: float = float(h) * 0.5
	for y in h:
		for x in w:
			var dx: float = (float(x) - cx) / rx
			var dy: float = (float(y) - cy) / ry
			var d: float = sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var a: float = (1.0 - d) * SHADOW_COLOR.a
			img.set_pixel(x, y, Color(0, 0, 0, a))
	return ImageTexture.create_from_image(img)

var inventory: PlayerInventory = PlayerInventory.new()
