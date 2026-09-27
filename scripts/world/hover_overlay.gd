class_name HoverOverlay
extends Node2D

# ============================================================
#	Hover overlay — small fast node that draws the highlight
#	under the cursor. Runs on its own redraw, so the world
#	renderer doesn't have to re-render every frame.
# ============================================================

var heightmap: Heightmap
var hover_cell: Vector2i = Vector2i(-9999, -9999)
var selected_tile: int = Constants.T_GRASS


func setup(hm: Heightmap) -> void:
	heightmap = hm


func set_cell(cell: Vector2i, tile: int) -> void:
	if cell != hover_cell or tile != selected_tile:
		hover_cell = cell
		selected_tile = tile
		queue_redraw()


func _draw() -> void:
	if heightmap == null:
		return
	if hover_cell.x < -1000:
		return
	if not heightmap.in_bounds(hover_cell.x, hover_cell.y):
		return

	var t := heightmap.get_tile(hover_cell.x, hover_cell.y)
	var h := heightmap.get_height(hover_cell.x, hover_cell.y)
	var center := Constants.iso_to_screen(hover_cell.x, hover_cell.y, h)

	var top_pt := center + Vector2(0, -Constants.TILE_H * 0.5)
	var right_pt := center + Vector2(Constants.TILE_W * 0.5, 0)
	var bottom_pt := center + Vector2(0, Constants.TILE_H * 0.5)
	var left_pt := center + Vector2(-Constants.TILE_W * 0.5, 0)

	var color: Color
	if t == Constants.T_AIR:
		color = Constants.top_color(selected_tile)
		color.a = 0.7
	else:
		color = Color(1, 1, 1, 0.7)

	var outline := PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt, top_pt])
	draw_polyline(outline, color, 2.0, true)
	draw_colored_polygon(PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt]),
		Color(color.r, color.g, color.b, 0.12))