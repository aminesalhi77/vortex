class_name HoverOverlay
extends Node2D

# ============================================================
#	Hover overlay — highlight the tile under the cursor
# ============================================================
# Small fast node that only redraws when the hovered cell or selected tile
# changes. Draws a flat square over the tile, so the outline lines up with the
# axis-aligned grid the renderer draws.

const OUTLINE_WIDTH := 2.0

var world: WorldData
var hover_cell: Vector3i = Vector3i(-9999, -9999, -9999)
var selected_tile: int = Constants.T_GRASS
# Whether the hovered tile is inside the player's mining reach. Drives the
# cursor colour: white when it can be mined, red when it is too far away.
var hover_in_reach: bool = true


func setup(world_ref: WorldData) -> void:
	world = world_ref


func set_cell(cell: Vector3i, tile: int) -> void:
	if cell != hover_cell or tile != selected_tile:
		hover_cell = cell
		selected_tile = tile
		queue_redraw()


# Reach can change every frame as the player walks, so it redraws separately
# from the cell change rather than piggy-backing on it.
func set_in_reach(reachable: bool) -> void:
	if reachable == hover_in_reach:
		return
	hover_in_reach = reachable
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	if hover_cell.x < -1000:
		return
	var t: int = world.get_tile(hover_cell.x, hover_cell.y, hover_cell.z)
	var is_air: bool = t == Constants.T_AIR

	# Placing an air tile previews the selected block; digging marks the target.
	# Anything out of reach turns red, so it is obvious that clicking it will do
	# nothing.
	var color: Color
	if not hover_in_reach:
		color = Color(0.90, 0.20, 0.20)
	elif is_air:
		color = Constants.top_color(selected_tile)
	else:
		color = Color(1, 1, 1)
	color.a = 0.85

	var rect: Rect2 = Constants.tile_rect(hover_cell.x, hover_cell.z)
	var tl: Vector2 = rect.position
	var tr: Vector2 = rect.position + Vector2(rect.size.x, 0.0)
	var br: Vector2 = rect.position + rect.size
	var bl: Vector2 = rect.position + Vector2(0.0, rect.size.y)

	var fill: Color = color
	fill.a = 0.12
	draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), fill)

	var outline := PackedVector2Array([tl, tr, br, bl, tl])
	draw_polyline(outline, color, OUTLINE_WIDTH, true)

	# Digging gets a marker on the tile below, which is the one the player is
	# about to fall into.
	if is_air:
		return
	if not world.get_tile(hover_cell.x, hover_cell.y, hover_cell.z - 1) == Constants.T_AIR:
		return
	var below: Rect2 = Constants.tile_rect(hover_cell.x, hover_cell.z - 1)
	var mark: Color = Color(0.4, 0.7, 1.0, 0.5)
	draw_rect(below.grow(-Constants.TILE_W * 0.35), mark, false, 1.5)
