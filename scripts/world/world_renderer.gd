class_name WorldRenderer
extends Node2D

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H
const ELEV := Constants.TILE_ELEV

const VIEW_DEPTH_BELOW := 40
const VIEW_DEPTH_ABOVE := 25

# The diamond center inside the generated top texture.
const TOP_ANCHOR := Vector2(32.0, 16.0)

# ============================================================

var world: WorldData
var chunk_manager: ChunkManager

var view_z_min: int = 0
var view_z_max: int = 1024

var draw_list: Array = []
var last_drawn_version: int = -1
var needs_redraw: bool = false

func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	TileGenerator.build()
	request_redraw()

func request_redraw() -> void: needs_redraw = true
func redraw_all() -> void: needs_redraw = true

func set_view_z(player_z: int) -> void:
	var new_min := clampi(player_z - VIEW_DEPTH_BELOW, 0, world.depth - 1)
	var new_max := clampi(player_z + VIEW_DEPTH_ABOVE, 0, world.depth - 1)
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		needs_redraw = true

func _process(_delta: float) -> void:
	if chunk_manager == null or world == null: return
	if chunk_manager.get_version() != last_drawn_version:
		needs_redraw = true
	if needs_redraw:
		_build_draw_list()
		last_drawn_version = chunk_manager.get_version()
		needs_redraw = false
		queue_redraw()

func _build_draw_list() -> void:
	draw_list.clear()
	var z_by_column: Dictionary = {}
	var chunk_coords: Array = chunk_manager.get_loaded_chunks()
	for coord in chunk_coords:
		var c: Vector2i = coord
		var x0: int = c.x * Constants.CHUNK_X
		var y0: int = c.y * Constants.CHUNK_Y
		for ly in Constants.CHUNK_Y:
			for lx in Constants.CHUNK_X:
				var wx := x0 + lx
				var wy := y0 + ly
				var top_z := -1
				var top_tile := Constants.T_AIR
				for z in range(view_z_max, view_z_min - 1, -1):
					var t := world.get_tile(wx, wy, z)
					if t == Constants.T_AIR: continue
					top_z = z
					top_tile = t
					break
				if top_z < 0: continue
				draw_list.append({"x": wx, "y": wy, "z": top_z, "tile": top_tile, "wall": 0})
				z_by_column[Vector2i(wx, wy)] = top_z
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["x"]) + int(a["y"])
		var sb: int = int(b["x"]) + int(b["y"])
		if sa != sb: return sa < sb
		return int(a["z"]) < int(b["z"]))
	for entry in draw_list:
		var e: Dictionary = entry
		var z: int = int(e["z"])
		var front_a: int = int(z_by_column.get(Vector2i(int(e["x"]) + 1, int(e["y"])), z))
		var front_b: int = int(z_by_column.get(Vector2i(int(e["x"]), int(e["y"]) + 1), z))
		e["wall"] = TileGenerator.wall_px_for(maxi(z - mini(front_a, front_b), 0))

func _draw() -> void:
	if world == null: return
	for entry in draw_list:
		var e: Dictionary = entry
		_draw_column(int(e["x"]), int(e["y"]), int(e["z"]), int(e["tile"]), int(e["wall"]))


func _draw_column(x: int, y: int, z: int, tile: int, wall: int) -> void:
	var variant := TileGenerator.variant_for(x, y)
	var center := Constants.iso_to_screen(x, y, z)
	var half_w := float(TILE_W) * 0.5
	if wall > 0:
		var side_tex := TileGenerator.side_texture(tile, variant)
		if side_tex != null:
			var side_h := float(TILE_H) * 0.5 + float(wall)
			draw_texture_rect_region(
				side_tex,
				Rect2(center + Vector2(-half_w, 0.0), Vector2(float(TILE_W), side_h)),
				Rect2(0.0, 0.0, float(TILE_W), side_h),
				_side_modulate(z)
			)
		draw_polyline(PackedVector2Array([
			center + Vector2(-half_w, float(wall)),
			center + Vector2(0.0, float(TILE_H) * 0.5 + float(wall)),
			center + Vector2(half_w, float(wall)),
		]), TileGenerator.OUTLINE, 1.0, true)
	var top_tex := TileGenerator.top_texture(tile, variant)
	if top_tex == null: return
	draw_texture_rect(
		top_tex,
		Rect2(center - TOP_ANCHOR, Vector2(float(TILE_W), float(TILE_H))),
		false,
		_top_modulate(z)
	)


# ============================================================
#	Shading
# ============================================================

func _top_modulate(z: int) -> Color:
	return Constants.apply_top_sun(Color(1, 1, 1), z, z)


func _side_modulate(z: int) -> Color:
	var tint := Color(1, 1, 1).lerp(Constants.AMBIENT_TINT, 0.30)
	var depth := Constants.depth_darken(z)
	return Color(tint.r * depth, tint.g * depth, tint.b * depth)

func pick_cell(screen_pos: Vector2) -> Vector3i:
	if chunk_manager == null or world == null: return Vector3i(-1, -1, -1)
	var mid_z := (view_z_min + view_z_max) / 2
	var iso := Constants.screen_to_iso(screen_pos + Vector2(0, float(mid_z) * ELEV))
	var base_x := int(floor(iso.x))
	var base_y := int(floor(iso.y))
	var best := Vector3i(-1, -1, -1)
	var best_dist := 999999.0
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var tx := base_x + dx
			var ty := base_y + dy
			var tz := -1
			for z in range(view_z_max, view_z_min - 1, -1):
				if world.get_tile(tx, ty, z) != Constants.T_AIR:
					tz = z
					break
			if tz < 0: continue
			var c := Constants.iso_to_screen(tx, ty, tz)
			var ddx := absf(c.x - screen_pos.x)
			var ddy := absf(c.y - screen_pos.y)
			var nx := ddx / (float(TILE_W) * 0.5)
			var ny := ddy / (float(TILE_H) * 0.5)
			if nx + ny <= 1.0:
				var dist := ddx + ddy
				if dist < best_dist:
					best_dist = dist
					best = Vector3i(tx, ty, tz)
	return best
