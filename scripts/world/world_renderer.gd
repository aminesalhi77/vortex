class_name WorldRenderer
extends Node2D

# ============================================================
#	World renderer — isometric with height, side walls, sunlight
# ============================================================
#	Draws each column as a top diamond + side walls going down.
#	Only redraws when queue_redraw() is explicitly called, so
#	the terrain doesn't re-render every frame.
# ============================================================

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H
const ELEV := Constants.TILE_ELEV

var heightmap: Heightmap
var draw_order: Array = []


func setup(hm: Heightmap) -> void:
	heightmap = hm
	_build_draw_order()
	queue_redraw()


func _build_draw_order() -> void:
	draw_order.clear()
	for y in heightmap.height:
		for x in heightmap.width:
			draw_order.append(Vector2i(x, y))
	draw_order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var sa := a.x + a.y
		var sb := b.x + b.y
		if sa != sb:
			return sa < sb
		var ha := heightmap.get_height(a.x, a.y)
		var hb := heightmap.get_height(b.x, b.y)
		return ha < hb
	)


func redraw_all() -> void:
	_build_draw_order()
	queue_redraw()


func _draw() -> void:
	if heightmap == null:
		return
	for cell in draw_order:
		_draw_column(cell.x, cell.y)


func _draw_column(x: int, y: int) -> void:
	var tile := heightmap.get_tile(x, y)
	if tile == Constants.T_AIR:
		return

	var h := heightmap.get_height(x, y)
	var top_color := Constants.top_color(tile)

	var h_up_left := heightmap.get_height(x - 1, y - 1)
	var h_down_left := heightmap.get_height(x - 1, y)
	var h_down_right := heightmap.get_height(x, y + 1)

	var center := Constants.iso_to_screen(x, y, h)

	var top_pt := center + Vector2(0, -TILE_H * 0.5)
	var right_pt := center + Vector2(TILE_W * 0.5, 0)
	var bottom_pt := center + Vector2(0, TILE_H * 0.5)
	var left_pt := center + Vector2(-TILE_W * 0.5, 0)

	var lower_left_h := minf(float(h_down_left), float(h))
	var lower_right_h := minf(float(h_down_right), float(h))

	var drop_left_px := (float(h) - lower_left_h) * ELEV
	var drop_right_px := (float(h) - lower_right_h) * ELEV

	var side_color_base := Constants.side_color(tile)

	if drop_left_px > 0.5:
		var c := Constants.apply_side_sun(side_color_base, h)
		c = Color(c.r * 0.85, c.g * 0.85, c.b * 0.9, c.a)
		var quad := PackedVector2Array([
			left_pt,
			bottom_pt,
			bottom_pt + Vector2(0, drop_left_px),
			left_pt + Vector2(0, drop_left_px),
		])
		draw_colored_polygon(quad, c)

	if drop_right_px > 0.5:
		var c := Constants.apply_side_sun(side_color_base, h)
		var quad := PackedVector2Array([
			bottom_pt,
			right_pt,
			right_pt + Vector2(0, drop_right_px),
			bottom_pt + Vector2(0, drop_right_px),
		])
		draw_colored_polygon(quad, c)

	var shaded_top := Constants.apply_top_sun(top_color, h, h_up_left)
	var top_quad := PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt])
	draw_colored_polygon(top_quad, shaded_top)

	var edge := Color(0, 0, 0, 0.06)
	draw_polyline(PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt, top_pt]), edge, 1.0, false)


func pick_cell(screen_pos: Vector2) -> Vector2i:
	for i in range(draw_order.size() - 1, -1, -1):
		var cell: Vector2i = draw_order[i]
		if _hit_test(cell.x, cell.y, screen_pos):
			return cell
	return Vector2i(-1, -1)


func _hit_test(x: int, y: int, p: Vector2) -> bool:
	var h := heightmap.get_height(x, y)
	var center := Constants.iso_to_screen(x, y, h)
	var dx := absf(p.x - center.x)
	var dy := absf(p.y - center.y)
	var nx := dx / (TILE_W * 0.5)
	var ny := dy / (TILE_H * 0.5)
	return nx + ny <= 1.0