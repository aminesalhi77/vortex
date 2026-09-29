class_name VortexPlayer
extends CharacterBody2D

# ============================================================
#	Vortex player — 8-direction isometric, infinite world
# ============================================================

const WALK_SPEED := 110.0
const SPRINT_MULT := 1.75
const ACCEL := 900.0
const FRICTION := 1500.0

const SPRITE_RADIUS := 9.0

# Exponential smoothing rate for the rendered Z (1/e in ~100ms).
const SMOOTH_SPEED := 10.0

const ZOOM_MIN := 0.7
const ZOOM_MAX := 2.5
const ZOOM_STEP := 0.1
const ZOOM_DEFAULT := 1.3
const ZOOM_SMOOTH := 20.0

# Underground camera. Gravity is expressed in tile-levels per second: the world
# has no vertical axis in screen space, depth only shifts Y by TILE_ELEV.
const GRAVITY_TILES_S2 := 40.0
const MAX_FALL_TILES_S := 18.0
const CAVE_ZOOM := 1.5
const CAVE_DEPTH := 5

const SHADOW_COLOR := Color(0, 0, 0, 0.32)
const SPRITE_SCRIPT := preload("res://scripts/entities/player_sprite.gd")

signal zoom_changed
signal inventory_toggle_requested
signal crafting_toggle_requested
signal drop_requested(item_id: String)

var sprite: Sprite2D
var shadow: Sprite2D
var camera: Camera2D

var facing: Vector2 = Vector2.DOWN

var anim: PlayerAnimation

var world: WorldData = null

var tile_pos: Vector2 = Vector2.ZERO
var current_z: int = 0

# Smoothed render Z — current_z is logical (chunks, Z-window); visual_z drives
# the sprite and camera Y so terrain steps glide instead of snapping 14px.
var visual_z: float = 0.0

var zoom_target: float = ZOOM_DEFAULT

# Vertical motion state. fall_speed is in tile-levels per second and only ever
# grows while the player is descending; z_float is the fractional level used
# during a fall so current_z steps one tile at a time instead of teleporting.
var fall_speed: float = 0.0
var z_float: float = 0.0
var _cave_zoom_active: bool = false

var inventory: PlayerInventory = PlayerInventory.new()


func _ready() -> void:
	z_as_relative = false
	_build()
	visual_z = float(current_z)
	_refresh_screen_position()
	# Restored zoom applies instantly — no glide on load.
	zoom_target = clampf(float(InputBindings.get_setting("zoom", ZOOM_DEFAULT)), ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2.ONE * zoom_target


func _process(delta: float) -> void:
	visual_z = lerpf(visual_z, float(current_z), 1.0 - exp(-SMOOTH_SPEED * delta))
	_refresh_screen_position()
	_update_zoom(delta)


# ============================================================
#	Underground camera
# ============================================================

func _is_underground() -> bool:
	if world == null:
		return false
	var cx := int(floor(tile_pos.x))
	var cy := int(floor(tile_pos.y))
	return current_z <= world.get_surface_z(cx, cy) - CAVE_DEPTH


func _update_zoom(delta: float) -> void:
	var underground := _is_underground()
	# maxf so a player who already zoomed in past CAVE_ZOOM is never pulled back
	# out underground, and their setting is restored untouched on the surface.
	var desired: float = maxf(zoom_target, CAVE_ZOOM) if underground else zoom_target
	camera.zoom = camera.zoom.lerp(Vector2.ONE * desired, 1.0 - exp(-ZOOM_SMOOTH * delta))
	if underground != _cave_zoom_active:
		_cave_zoom_active = underground
		# Zooming out widens the visible rect past the built mesh, so the renderer
		# has to be nudged once the transition settles.
		zoom_changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		inventory_toggle_requested.emit()
		return
	if event.is_action_pressed("crafting"):
		crafting_toggle_requested.emit()
		return
	if event.is_action_pressed("drop"):
		var dropped: Variant = inventory.drop_from_hotbar()
		if dropped != null:
			drop_requested.emit(str((dropped as Dictionary)["item_id"]))
		return
	if event.is_action_pressed("zoom_in"):
		_step_zoom(1.0)
		return
	if event.is_action_pressed("zoom_out"):
		_step_zoom(-1.0)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_step_zoom(1.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_step_zoom(-1.0)


func _step_zoom(dir: float) -> void:
	var next: float = clampf(zoom_target + dir * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(next, zoom_target):
		return
	zoom_target = next
	InputBindings.set_setting("zoom", zoom_target)
	zoom_changed.emit()


func _build() -> void:
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = SPRITE_RADIUS * 0.55
	col.shape = shape
	add_child(col)

	shadow = Sprite2D.new()
	shadow.texture = _make_shadow_texture(int(SPRITE_RADIUS * 2.6), int(SPRITE_RADIUS * 1.2))
	shadow.position = Vector2(0, 2)
	shadow.z_index = -1
	add_child(shadow)

	sprite = Sprite2D.new()
	anim = PlayerAnimation.new()
	anim.update(0.0, facing, false)
	sprite.texture = anim.texture()
	sprite.position = Vector2(0.0, -float(SPRITE_SCRIPT.H) * 0.5)
	add_child(sprite)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	add_child(camera)
	camera.make_current()


# ============================================================
#	Public API
# ============================================================

func get_tile_pos() -> Vector2:
	return tile_pos


func set_tile_pos(p: Vector2) -> void:
	tile_pos = p
	if world != null:
		var cx := int(floor(tile_pos.x))
		var cy := int(floor(tile_pos.y))
		current_z = _resolve_stand_z(cx, cy)
		fall_speed = 0.0
		z_float = float(current_z)
	_snap_visual_z()
	_refresh_screen_position()


# ============================================================
#	Vertical resolution
# ============================================================

# get_top_solid_z() only looks for edits ABOVE the procedural surface, so it
# happily reports a surface tile the player has already dug out. Resolving the
# stand level means scanning down through the air the player carved out. The
# fast path is a single tile read, which is what runs on solid ground.
func _resolve_stand_z(cx: int, cy: int) -> int:
	var top: int = world.get_top_solid_z(cx, cy)
	if world.get_tile(cx, cy, top) != Constants.T_AIR:
		return top + 1
	var z: int = top - 1
	while z >= 0:
		if world.get_tile(cx, cy, z) != Constants.T_AIR:
			return z + 1
		z -= 1
	return 0


func _snap_visual_z() -> void:
	visual_z = float(current_z)


func get_surface_z() -> int:
	return current_z


# ============================================================
#	Per-frame
# ============================================================

func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := WALK_SPEED
	if Input.is_action_pressed("sprint"):
		speed *= SPRINT_MULT

	if input.length_squared() > 0.01:
		velocity.x = move_toward(velocity.x, input.x * speed, ACCEL * delta)
		velocity.y = move_toward(velocity.y, input.y * speed, ACCEL * delta)
		facing = input.normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		velocity.y = move_toward(velocity.y, 0.0, FRICTION * delta)

	move_and_slide()

	# Convert screen movement to tile movement.
	# Screen X maps to (tile_x - tile_y) / 2
	# Screen Y maps to (tile_x + tile_y) / 2
	var screen_vel := velocity * delta
	var tile_dx := screen_vel.x / float(Constants.TILE_W) + screen_vel.y / float(Constants.TILE_H)
	var tile_dy := -screen_vel.x / float(Constants.TILE_W) + screen_vel.y / float(Constants.TILE_H)
	tile_pos.x += tile_dx
	tile_pos.y += tile_dy

	# Resolve stand Z at new position — no bounds, world is infinite
	if world != null:
		var cx := int(floor(tile_pos.x))
		var cy := int(floor(tile_pos.y))
		_update_vertical(delta, _resolve_stand_z(cx, cy))

	_refresh_screen_position()

	var moving := velocity.length_squared() > 100.0
	anim.update(delta, facing, moving)
	sprite.texture = anim.texture()


func _update_vertical(delta: float, stand_z: int) -> void:
	# Rising stays instant so walking up slopes behaves exactly as before.
	if stand_z >= current_z:
		current_z = stand_z
		fall_speed = 0.0
		z_float = float(current_z)
		return
	if z_float > float(current_z):
		z_float = float(current_z)
	fall_speed = minf(fall_speed + GRAVITY_TILES_S2 * delta, MAX_FALL_TILES_S)
	z_float = maxf(float(stand_z), z_float - fall_speed * delta)
	current_z = int(ceilf(z_float))
	if current_z <= stand_z:
		current_z = stand_z
		fall_speed = 0.0
		z_float = float(stand_z)


func _refresh_screen_position() -> void:
	var cx := int(floor(tile_pos.x))
	var cy := int(floor(tile_pos.y))
	var frac_x := tile_pos.x - float(cx)
	var frac_y := tile_pos.y - float(cy)

	var base_pos := Constants.iso_to_screen(cx, cy, 0)
	# current_z is top_solid_z + 1; the -1.0 keeps the exact rest pose of the
	# previous top_solid_z-based formula while letting Z drift smoothly.
	var render_z: float = visual_z - 1.0
	if world == null:
		render_z = 0.0
	base_pos.y -= render_z * float(Constants.TILE_ELEV)

	var dx_screen := frac_x * float(Constants.TILE_W) * 0.5 + frac_y * -float(Constants.TILE_W) * 0.5
	var dy_screen := frac_x * float(Constants.TILE_H) * 0.5 + frac_y * float(Constants.TILE_H) * 0.5

	position = base_pos + Vector2(dx_screen, dy_screen)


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