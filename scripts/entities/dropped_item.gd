class_name DroppedItem
extends Node2D

# A dug tile (or a hotbar drop) lying in the world. Falls to the surface,
# is picked up when the player walks within one tile, despawns after 5 min.

const SPRITE_SIZE := 14
const OUTLINE := Color(0.10, 0.10, 0.18)
const FALL_SPEED := 12.0
const LIFETIME := 300.0
const PICKUP_RANGE := 1.0

var item_id: String = ""
var count: int = 1
var tile_x: int = 0
var tile_z: float = 0.0
var world: WorldData = null
var player: VortexPlayer = null

var _life: float = LIFETIME


func setup(id: String, amount: int, cell: Vector3i, world_ref: WorldData, player_ref: VortexPlayer) -> void:
	item_id = id
	count = amount
	tile_x = cell.x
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
	_fall(delta)
	if _try_pickup():
		queue_free()


# ============================================================
#	Internals
# ============================================================

func _fall(delta: float) -> void:
	if world == null:
		return
	var target: float = float(world.get_top_solid_z(tile_x, 0))
	if is_equal_approx(tile_z, target):
		return
	tile_z = move_toward(tile_z, target, FALL_SPEED * delta)
	_update_position()


func _update_position() -> void:
	var base: Vector2 = Constants.tile_to_screen(tile_x, int(ceilf(tile_z)))
	base.x += float(Constants.TILE_W) * 0.5
	position = base


func _try_pickup() -> bool:
	if player == null or player.inventory == null:
		return false
	var tp: Vector2 = player.get_tile_pos()
	if absf(tp.x - float(tile_x)) > PICKUP_RANGE:
		return false
	# Also require the drop to be within a tile of the player's own level, so
	# walking past a chest underground does not vacuum up the surface.
	if absf(tp.y - tile_z) > PICKUP_RANGE:
		return false
	var leftover: int = player.inventory.add_item(item_id, count)
	if leftover <= 0:
		return true
	count = leftover
	return false


func _build_sprite() -> void:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	var fill: Color = Color.WHITE if def == null else def.icon_color
	var img := Image.create(SPRITE_SIZE, SPRITE_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	var last: int = SPRITE_SIZE - 1
	for i in SPRITE_SIZE:
		img.set_pixel(i, 0, OUTLINE)
		img.set_pixel(i, last, OUTLINE)
		img.set_pixel(0, i, OUTLINE)
		img.set_pixel(last, i, OUTLINE)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.position = Vector2(0.0, -float(SPRITE_SIZE) * 0.5)
	add_child(sprite)

