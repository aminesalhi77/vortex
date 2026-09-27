class_name VortexPlayer
extends CharacterBody2D

# ============================================================
#	Vortex player — top-down isometric
# ============================================================
#	Movement is SCREEN-relative (WASD moves in screen directions).
#	Facing is tracked from the last movement vector and shown via
#	a small direction marker on the sprite.
#	Sprite has a soft shadow underneath that matches the trees.
# ============================================================

const WALK_SPEED := 110.0
const SPRINT_MULT := 1.75
const ACCEL := 900.0
const FRICTION := 1500.0

const SPRITE_RADIUS := 9.0
const FACING_MARKER_OFFSET := 6.0
const BOB_AMPLITUDE := 0.8
const BOB_SPEED := 9.0

# Palette
const BODY_COLOR := Color(0.36, 0.58, 0.90)
const BODY_DARK := Color(0.16, 0.28, 0.50)
const BODY_LIGHT := Color(0.66, 0.82, 1.00)
const OUTLINE := Color(0.05, 0.08, 0.14)
const MARKER_COLOR := Color(1.00, 0.94, 0.72)
const SHADOW_COLOR := Color(0, 0, 0, 0.32)

var sprite: Sprite2D
var marker: Sprite2D
var shadow: Sprite2D
var camera: Camera2D

var facing: Vector2 = Vector2.DOWN
var bob_phase := 0.0


func _ready() -> void:
	z_as_relative = false
	_build()


func _build() -> void:
	# Collision
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = SPRITE_RADIUS * 0.55
	col.shape = shape
	add_child(col)

	# Shadow (drawn under everything else on this node)
	shadow = Sprite2D.new()
	shadow.texture = _make_shadow_texture(int(SPRITE_RADIUS * 2.6), int(SPRITE_RADIUS * 1.2))
	shadow.position = Vector2(0, 2)
	shadow.z_index = -1
	add_child(shadow)

	# Body sprite
	sprite = Sprite2D.new()
	sprite.texture = _make_body_texture()
	sprite.position = Vector2(0, -SPRITE_RADIUS * 0.6)
	add_child(sprite)

	# Facing marker (arrow on the front of the body)
	marker = Sprite2D.new()
	marker.texture = _make_marker_texture()
	marker.position = sprite.position + facing * FACING_MARKER_OFFSET
	marker.rotation = facing.angle() + PI * 0.5
	marker.z_index = 1
	add_child(marker)

	# Camera
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.zoom = Vector2(1.3, 1.3)
	add_child(camera)
	camera.make_current()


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

	# Bob animation — subtle up/down when moving
	var moving := velocity.length_squared() > 100.0
	if moving:
		bob_phase += delta * BOB_SPEED
	else:
		bob_phase = lerpf(bob_phase, 0.0, delta * 6.0)

	var bob := sin(bob_phase) * BOB_AMPLITUDE if moving else 0.0

	# Update sprite + marker position with bob applied to sprite only
	sprite.position = Vector2(0, -SPRITE_RADIUS * 0.6 + bob)
	marker.position = sprite.position + facing * FACING_MARKER_OFFSET

	# Shadow stays under, slightly shrinks when moving (illusion of lift)
	shadow.scale = Vector2(1.0 - absf(bob) * 0.02, 1.0) if moving else Vector2.ONE


# ============================================================
#	Texture generation
# ============================================================

func _make_body_texture() -> Texture2D:
	var size := int(SPRITE_RADIUS * 2.0) + 4
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var cx: float = float(size) * 0.5
	var cy: float = float(size) * 0.5
	var r: float = SPRITE_RADIUS

	for y in size:
		for x in size:
			var dx: float = float(x) - cx + 0.5
			var dy: float = float(y) - cy + 0.5
			var dist: float = sqrt(dx * dx + dy * dy)

			if dist > r + 0.8:
				continue

			if dist > r - 1.0:
				img.set_pixel(x, y, OUTLINE)
				continue

			# Simulated shading — light comes from top-left
			var shade: float = clampf(0.5 - (dx + dy) / (r * 2.4), 0.0, 1.0)
			var c: Color = BODY_DARK.lerp(BODY_LIGHT, shade)
			c = c.lerp(BODY_COLOR, 0.5)
			img.set_pixel(x, y, c)

	return ImageTexture.create_from_image(img)


func _make_marker_texture() -> Texture2D:
	# Small triangular arrow, pointing UP (rotated via marker.rotation)
	var w := 6
	var h := 4
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	for y in h:
		for x in w:
			# Triangle: wider at bottom, point at top
			var half := float(y) * 0.5 + 0.5
			var cx := float(w) * 0.5
			var dx: float = absf(float(x) - cx + 0.5)
			if dx <= half:
				# Outline top edge for readability
				if y == 0:
					continue
				img.set_pixel(x, y, MARKER_COLOR)

	return ImageTexture.create_from_image(img)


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