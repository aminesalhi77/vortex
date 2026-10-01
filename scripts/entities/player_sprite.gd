class_name PlayerSprite
extends RefCounted

# ============================================================
#	Player sprite — 1-directional side view
# ============================================================
# The character is drawn once, facing right, and mirrored with Sprite2D.flip_h
# to face left. Frames 0-1 are the idle pair, 2-7 the walk cycle. Every part is
# a flat rect in the same palette language as the tiles, with a 1px dark indigo
# outline traced around the silhouette.

const W := 28
const H := 44
const IDLE_FRAMES := 2
const WALK_FRAMES := 6
const TOTAL_FRAMES := 8

const OUTLINE := Color(0.102, 0.102, 0.180, 1.0)

const SKIN := Color(0.91, 0.75, 0.60)
const SKIN_LIGHT := Color(0.98, 0.85, 0.73)
const SKIN_DARK := Color(0.78, 0.60, 0.44)
const HAIR := Color(0.32, 0.20, 0.12)
const HAIR_LIGHT := Color(0.45, 0.30, 0.18)
const EYE := Color(0.10, 0.12, 0.20)
const TUNIC := Color(0.74, 0.24, 0.22)
const TUNIC_LIGHT := Color(0.87, 0.36, 0.30)
const TUNIC_DARK := Color(0.55, 0.15, 0.16)
const BELT := Color(0.30, 0.20, 0.12)
const GOLD := Color(0.92, 0.76, 0.32)
const TROUSERS := Color(0.33, 0.35, 0.43)
const TROUSERS_LIGHT := Color(0.43, 0.45, 0.55)
const TROUSERS_DARK := Color(0.24, 0.26, 0.33)
const BOOTS := Color(0.42, 0.28, 0.17)
const BOOTS_LIGHT := Color(0.55, 0.38, 0.23)
const BOOTS_DARK := Color(0.26, 0.17, 0.10)

static var _cache: Dictionary = {}
static var _built: bool = false


static func build() -> void:
	if _built:
		return
	var started: int = Time.get_ticks_msec()
	for index in TOTAL_FRAMES:
		_cache[index] = ImageTexture.create_from_image(_build_frame(index))
	_built = true
	print("[Vortex] player: 1 facing x %d frames = %d textures in %d ms" % [
		TOTAL_FRAMES, _cache.size(), Time.get_ticks_msec() - started,
	])


static func frame(_dir: int, index: int) -> Texture2D:
	# _dir is ignored: there is one set of frames and the node flips them. The
	# parameter stays so PlayerAnimation keeps its 8-direction-shaped call.
	if not _built:
		build()
	var tex: Texture2D = _cache.get(clampi(index, 0, TOTAL_FRAMES - 1), null)
	return tex


# Facing reduced to its horizontal component, which is all a side view can show.
static func dir_from_facing(v: Vector2) -> int:
	return 0 if v.x >= 0.0 else 1


# True when the sprite should be mirrored to match this facing.
static func is_flipped(v: Vector2) -> bool:
	return v.x < 0.0


# ============================================================
#	Frame construction
# ============================================================

static func _build_frame(index: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pose: Dictionary = _pose_for(index)
	_draw_back_arm(img, pose)
	_draw_legs(img, pose)
	_draw_torso(img, pose)
	_draw_head(img, pose)
	_draw_front_arm(img, pose)
	_outline_pass(img)
	return img


# Per-frame limb offsets. "lift" raises a limb, "swing" pushes it forward along
# the facing direction, which is screen +x.
static func _pose_for(index: int) -> Dictionary:
	if index < IDLE_FRAMES:
		# Idle: a one-pixel breath on the second frame.
		var breath: int = 0 if index == 0 else -1
		return {"body": breath, "leg_f": 0, "leg_b": 0, "arm_f": 0, "arm_b": 0}
	var walk: int = (index - IDLE_FRAMES) % WALK_FRAMES
	match walk:
		0:
			return {"body": 0, "leg_f": 2, "leg_b": -2, "arm_f": 2, "arm_b": -2}
		1:
			return {"body": -1, "leg_f": 1, "leg_b": -1, "arm_f": 1, "arm_b": -1}
		2:
			return {"body": 0, "leg_f": -2, "leg_b": 2, "arm_f": -2, "arm_b": 2}
		3:
			return {"body": -1, "leg_f": -1, "leg_b": 1, "arm_f": -1, "arm_b": 1}
		_:
			return {"body": 0, "leg_f": 0, "leg_b": 0, "arm_f": 0, "arm_b": 0}


static func _draw_back_arm(img: Image, pose: Dictionary) -> void:
	var swing: int = int(pose["arm_b"])
	var r := Rect2i(8, 20 + swing, 4, 12)
	_fill(img, r, TROUSERS_DARK)


static func _draw_legs(img: Image, pose: Dictionary) -> void:
	var f: int = int(pose["leg_f"])
	var b: int = int(pose["leg_b"])
	# Back leg first so the front one overlaps it at the hip.
	_fill(img, Rect2i(10, 32 - b, 5, 12), TROUSERS_DARK)
	_fill(img, Rect2i(9, 42 - b, 7, 3), BOOTS_DARK)
	_fill(img, Rect2i(14, 32 - f, 5, 12), TROUSERS)
	_fill(img, Rect2i(14, 32 - f, 5, 3), TROUSERS_LIGHT)
	_fill(img, Rect2i(13, 42 - f, 7, 3), BOOTS)
	_px(img, 19, 42 - f, BOOTS_LIGHT)


static func _draw_torso(img: Image, pose: Dictionary) -> void:
	var d: int = int(pose["body"])
	_fill(img, Rect2i(9, 19 + d, 12, 13), TUNIC)
	# Lit edge on the chest side, shaded edge on the back side.
	_fill(img, Rect2i(17, 19 + d, 4, 13), TUNIC_LIGHT)
	_fill(img, Rect2i(9, 19 + d, 2, 13), TUNIC_DARK)
	_fill(img, Rect2i(9, 30 + d, 12, 2), BELT)
	_px(img, 15, 30 + d, GOLD)
	_px(img, 16, 30 + d, GOLD)


static func _draw_head(img: Image, pose: Dictionary) -> void:
	var d: int = int(pose["body"])
	# Neck, then the head block, then hair over the top half.
	_fill(img, Rect2i(13, 17 + d, 5, 3), SKIN_DARK)
	_fill(img, Rect2i(11, 6 + d, 10, 12), SKIN)
	_fill(img, Rect2i(11, 6 + d, 3, 12), SKIN_LIGHT)
	_fill(img, Rect2i(19, 8 + d, 2, 8), SKIN_DARK)
	# Profile: the face reads to the right, so the eye sits forward of centre.
	_fill(img, Rect2i(17, 11 + d, 2, 2), EYE)
	_fill(img, Rect2i(10, 3 + d, 12, 5), HAIR)
	_fill(img, Rect2i(10, 3 + d, 12, 2), HAIR_LIGHT)
	# A fringe hanging over the brow.
	_fill(img, Rect2i(10, 7 + d, 12, 2), HAIR)
	_fill(img, Rect2i(9, 5 + d, 2, 5), HAIR)


static func _draw_front_arm(img: Image, pose: Dictionary) -> void:
	var swing: int = int(pose["arm_f"])
	_fill(img, Rect2i(19, 20 + swing, 4, 12), TUNIC_LIGHT)
	_fill(img, Rect2i(19, 29 + swing, 4, 3), SKIN)
	_px(img, 22, 31 + swing, SKIN_LIGHT)


static func _fill(img: Image, r: Rect2i, c: Color) -> void:
	for y in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			_px(img, x, y, c)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= W or y >= H:
		return
	img.set_pixel(x, y, c)


# Traces the outline around the silhouette only, so the outline never lands
# between two body parts that already touch.
static func _outline_pass(img: Image) -> void:
	var edges: Array[Vector2i] = []
	for y in H:
		for x in W:
			if img.get_pixel(x, y).a <= 0.0:
				continue
			if _is_edge(img, x, y):
				edges.append(Vector2i(x, y))
	for p: Vector2i in edges:
		img.set_pixel(p.x, p.y, OUTLINE)


static func _is_edge(img: Image, x: int, y: int) -> bool:
	if x == 0 or y == 0 or x == W - 1 or y == H - 1:
		return true
	if img.get_pixel(x - 1, y).a <= 0.0:
		return true
	if img.get_pixel(x + 1, y).a <= 0.0:
		return true
	if img.get_pixel(x, y - 1).a <= 0.0:
		return true
	if img.get_pixel(x, y + 1).a <= 0.0:
		return true
	return false

