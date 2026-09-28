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

const SHADOW_COLOR := Color(0, 0, 0, 0.32)
const SPRITE_SCRIPT := preload("res://scripts/entities/player_sprite.gd")

var sprite: Sprite2D
var shadow: Sprite2D
var camera: Camera2D

var facing: Vector2 = Vector2.DOWN

var anim: PlayerAnimation

var world: WorldData = null

var tile_pos: Vector2 = Vector2.ZERO
var current_z: int = 0


func _ready() -> void:
	z_as_relative = false
	_build()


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
	camera.zoom = Vector2(1.3, 1.3)
	add_child(camera)
	camera.make_current()


# ============================================================
#	Public API
# ============================================================

func get_tile_pos() -> Vector2:
	return tile_pos


func set_tile_pos(p: Vector2) -> void:
	tile_pos = p
	_refresh_screen_position()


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

	# Resolve surface Z at new position — no bounds, world is infinite
	if world != null:
		var cx := int(floor(tile_pos.x))
		var cy := int(floor(tile_pos.y))
		current_z = world.get_top_solid_z(cx, cy) + 1

	_refresh_screen_position()

	var moving := velocity.length_squared() > 100.0
	anim.update(delta, facing, moving)
	sprite.texture = anim.texture()


func _refresh_screen_position() -> void:
	var cx := int(floor(tile_pos.x))
	var cy := int(floor(tile_pos.y))
	var frac_x := tile_pos.x - float(cx)
	var frac_y := tile_pos.y - float(cy)

	var z_here := 0
	if world != null:
		z_here = world.get_top_solid_z(cx, cy)
	var base_pos := Constants.iso_to_screen(cx, cy, z_here)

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