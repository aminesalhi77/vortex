class_name HoverOverlay
extends Node2D

# ============================================================
#	Hover overlay — draws highlight at the correct Z depth
# ============================================================
#	Small fast node that only redraws when the hovered cell or
#	selected tile changes. Draws the outline at the tile's Z level
#	so it sits correctly on top of terrain with height.
# ============================================================

var world: WorldData
var hover_cell: Vector3i = Vector3i(-9999, -9999, -9999)
var selected_tile: int = Constants.T_GRASS


func setup(world_ref: WorldData) -> void:
	world = world_ref


func set_cell(cell: Vector3i, tile: int) -> void:
	if cell != hover_cell or tile != selected_tile:
		hover_cell = cell
		selected_tile = tile
		queue_redraw()


func _draw() -> void:
	if world == null:
		return
	if hover_cell.x < -1000:
		return
	if not world.in_xy(hover_cell.x, hover_cell.y):
		return

	# Is there a solid tile at this exact (x, y, z)?
	var t := world.get_tile(hover_cell.x, hover_cell.y, hover_cell.z)
	var is_air := t == Constants.T_AIR

	# Choose color
	var color: Color
	if is_air:
		# Placing mode — outline in the selected tile's top color
		color = Constants.top_color(selected_tile)
		color.a = 0.85
	else:
		# Digging mode — outline in white
		color = Color(1, 1, 1, 0.85)

	# Center of the top face at this Z
	var center := Constants.iso_to_screen(
		hover_cell.x, hover_cell.y, hover_cell.z
	)

	var top_pt := center + Vector2(0, -Constants.TILE_H * 0.5)
	var right_pt := center + Vector2(Constants.TILE_W * 0.5, 0)
	var bottom_pt := center + Vector2(0, Constants.TILE_H * 0.5)
	var left_pt := center + Vector2(-Constants.TILE_W * 0.5, 0)

	# Fill tint
	var fill := color
	fill.a = 0.12
	draw_colored_polygon(
		PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt]),
		fill,
	)

	# Outline
	var outline := PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt, top_pt])
	draw_polyline(outline, color, 2.0, true)

	# If digging, draw a small "depth" bar going down so the player
	# can see how deep the hole goes
	if not is_air:
		# How many tiles below this one are also non-air?
		var depth := 0
		for z in range(hover_cell.z - 1, hover_cell.z - 40, -1):
			if z < 0:
				break
			if world.get_tile(hover_cell.x, hover_cell.y, z) == Constants.T_AIR:
				break
			depth += 1
		if depth > 0:
			var depth_px := float(depth) * Constants.TILE_ELEV
			var bottom_line := PackedVector2Array([
				left_pt + Vector2(0, depth_px),
				bottom_pt + Vector2(0, depth_px),
				right_pt + Vector2(0, depth_px),
			])
			var depth_color := Color(0.4, 0.7, 1.0, 0.4)
			draw_polyline(bottom_line, depth_color, 1.5, false)