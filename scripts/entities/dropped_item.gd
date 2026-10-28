class_name DroppedItem
extends Node2D

# A dug tile (or a stack thrown out of the inventory) lying in the world.
#
# Falls DOWN under gravity and lands on the first solid tile below where it was
# dropped. It deliberately does not seek the surface: a block mined 200 tiles
# down has to drop where it was broken, or the player underground can never
# reach it. Within MAGNET_RANGE tiles the player drags it in.

const SPRITE_SIZE := 14
const ICON_SCALE := 1.0  # Increased from 0.75 for HD look
const OUTLINE := Color(0.10, 0.10, 0.18)
const LIFETIME := 300.0
const PICKUP_RANGE := 1.0
# Time before the item can be picked up (seconds), so it doesn't stick to the player.
const PICKUP_COOLDOWN := 1.5

# Fall physics, in tiles per second. Gravity accelerates it and FALL_MAX caps
# it so a drop down a deep shaft does not turn into a blur.
const GRAVITY := 26.0
const FALL_MAX := 18.0
# Sideways drag on a tossed stack (px/s^2), so the shove dies out quickly.
const TOSS_FRICTION := 320.0
# Pixels per second the magnet closes in from MAGNET_RANGE.
const MAGNET_SPEED := 260.0
const MAGNET_RANGE := 2.0

# Horizontal knock applied when the stack is thrown out of the inventory.
var toss_velocity: Vector2 = Vector2.ZERO

var item_id: String = ""
var count: int = 1
# Tile-space position. x is a float so a tossed stack can slide between columns
# instead of snapping back to one.
var tile_x: float = 0.0
var tile_z: float = 0.0
var world: WorldData = null
var player: VortexPlayer = null

var _fall_speed: float = 0.0
var _life: float = LIFETIME
var _pickup_cooldown: float = PICKUP_COOLDOWN


func setup(id: String, amount: int, cell: Vector3i, world_ref: WorldData, player_ref: VortexPlayer) -> void:
	item_id = id
	count = amount
	tile_x = float(cell.x)
	tile_z = float(cell.z)
	world = world_ref
	player = player_ref
	_build_sprite()
	_update_position()


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	
	# Decrement pickup cooldown
	if _pickup_cooldown > 0.0:
		_pickup_cooldown -= delta
	
	# Magnetised only while airborne and cooldown expired. Once the drop has landed,
	# _magnet() does not fight gravity any more, so a resting item can never be dragged up
	# through the floor it is sitting on.
	if _pickup_cooldown <= 0.0:
		if _fall_speed <= 0.0 and _is_resting():
			_magnet_resting(delta)
		else:
			_magnet_airborne(delta)
	
	# HD look: add slight rotation wobble while falling
	var sprite: Sprite2D = get_node_or_null("Icon")
	var shadow: Sprite2D = get_node_or_null("Shadow")
	if sprite != null and _fall_speed > 0.0:
		var base_rot: float = float(get("base_rotation") or 0.0)
		var wobble: float = sin(Time.get_ticks_msec() * 0.01) * 0.15  # ~0.15 rad wobble
		sprite.rotation = base_rot + wobble
		if shadow != null:
			shadow.rotation = base_rot + wobble
	elif sprite != null:
		# Settle to flat when resting
		sprite.rotation = lerpf(sprite.rotation, float(get("base_rotation") or 0.0), delta * 5.0)
		if shadow != null:
			shadow.rotation = lerpf(shadow.rotation, float(get("base_rotation") or 0.0), delta * 5.0)
	
	_fall(delta)
	if _pickup_cooldown <= 0.0 and _try_pickup():
		queue_free()


# ============================================================
#	Internals
# ============================================================

func _fall(delta: float) -> void:
	if world == null:
		return
	# Sideways first, so a tossed stack keeps drifting as it drops.
	if not is_zero_approx(toss_velocity.x):
		tile_x += toss_velocity.x * delta / float(Constants.TILE_W)
		toss_velocity.x = move_toward(toss_velocity.x, 0.0, TOSS_FRICTION * delta)

	# Land on the first solid tile AT OR BELOW the current level. Walking down to
	# it is what keeps a deep drop inside the hole it was mined from.
	var resting: float = float(_support_z())
	if tile_z >= resting:
		# At or below the floor. Never nudge it upward here: the resting level is
		# found by scanning DOWN from the drop's own tile, so a drop spawned
		# inside rock reports its own tile as the floor and any upward nudge
		# would ratchet it up through the world one fraction of a tile a frame.
		tile_z = resting
		_fall_speed = 0.0
		_update_position()
		return

	_fall_speed = minf(_fall_speed + GRAVITY * delta, FALL_MAX)
	tile_z = minf(tile_z + _fall_speed * delta, resting)
	_update_position()


# The first solid tile at or below the drop's own tile. Scanning UP to the
# column surface is what made deep drops rise through the rock to daylight.
func _support_z() -> int:
	var x: int = int(floorf(tile_x))
	var z: int = maxi(int(floorf(tile_z)), 0)
	while z < world.depth:
		if Constants.is_solid(world.get_tile(x, 0, z)):
			return z
		z += 1
	# Open column all the way down: keep falling rather than sticking in mid-air.
	return int(floorf(tile_z))


# True when the drop has reached the floor _fall() is aiming at, rather than
# still being in the air above it.
func _is_resting() -> bool:
	return tile_z >= float(_support_z()) - 0.001


# Drags a LANDED drop toward the player, but only sideways. Letting a resting
# item move vertically is what used to drag it up through the floor and, from
# there, all the way to the surface. A landed item the player is level with is
# picked up by _try_pickup() as soon as it is close enough, so closing the
# horizontal gap is all the magnet has to do here.
func _magnet_resting(delta: float) -> void:
	if player == null:
		return
	var tp: Vector2 = player.get_tile_pos()
	var dx: float = tp.x - tile_x
	var dist: float = absf(dx)
	var dy: float = absf(tp.y - tile_z)
	if dist > MAGNET_RANGE or dy > MAGNET_RANGE:
		return
	var step: float = MAGNET_SPEED * delta / float(Constants.TILE_W)
	# Never overshoot the player's column, or the drop oscillates around it.
	if dist > 0.0001:
		tile_x += signf(dx) * minf(step, dist)
	_update_position()


# Full 2D magnet for a drop that is still falling: it is already in open air, so
# pulling it toward the player in both axes cannot push it into rock.
func _magnet_airborne(delta: float) -> void:
	if player == null:
		return
	var tp: Vector2 = player.get_tile_pos()
	var to_player := Vector2(tp.x - tile_x, tp.y - tile_z)
	var dist: float = to_player.length()
	if dist > MAGNET_RANGE or dist <= 0.0001:
		return
	var step: float = MAGNET_SPEED * delta / float(Constants.TILE_W)
	# Never overshoot, or the drop jitters around the player's feet.
	tile_x += to_player.x / dist * step
	tile_z += to_player.y / dist * step
	_update_position()


func _update_position() -> void:
	position = Vector2(
		tile_x * float(Constants.TILE_W) + float(Constants.TILE_W) * 0.5,
		-tile_z * float(Constants.TILE_H)
	)


func _try_pickup() -> bool:
	if player == null or player.inventory == null:
		return false
	var tp: Vector2 = player.get_tile_pos()
	if absf(tp.x - tile_x) > PICKUP_RANGE:
		return false
	# Also require the drop to be within a tile of the player's own level, so
	# walking past a chest underground does not vacuum up the surface.
	if absf(tp.y - tile_z) > PICKUP_RANGE:
		return false
	var leftover: int = player.inventory.add_item(item_id, count)
	if leftover <= 0:
		if AudioManager != null:
			AudioManager.play_sfx_2d("item_pickup")
		return true
	count = leftover
	return false


func _build_sprite() -> void:
	# The item's own 32x32 icon, shown at ICON_SCALE so a dropped block is
	# about a tile and a half wide. Nearest filtering keeps the pixel art crisp.
	var sprite := Sprite2D.new()
	sprite.name = "Icon"
	sprite.texture = ItemRegistry.icon(item_id)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(ICON_SCALE, ICON_SCALE)
	sprite.position = Vector2(0.0, -float(ItemRegistry.ICON_SIZE) * ICON_SCALE * 0.5)
	add_child(sprite)
	
	# HD look: add a subtle drop shadow under the item
	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = sprite.texture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.scale = Vector2(ICON_SCALE * 0.9, ICON_SCALE * 0.3)  # Flattened oval
	shadow.modulate = Color(0.0, 0.0, 0.0, 0.4)
	shadow.position = Vector2(2.0 * ICON_SCALE, -float(ItemRegistry.ICON_SIZE) * ICON_SCALE * 0.1)
	shadow.z_index = -1
	add_child(shadow)
	
	# Store initial rotation for wobble effect
	set("base_rotation", 0.0)
