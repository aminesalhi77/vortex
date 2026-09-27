class_name WorldRenderer
extends Node2D

# ============================================================
#	World renderer — infinite isometric with Z window
# ============================================================
#	Only draws tiles within a Z window around the player. The
#	window is [player_z - VIEW_DEPTH_BELOW, player_z + VIEW_DEPTH_ABOVE].
#	Above that is sky (nothing), below that is hidden by the
#	deepest wall.
# ============================================================

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H
const ELEV := Constants.TILE_ELEV

# How many Z levels above/below the player we render
const VIEW_DEPTH_BELOW := 40
const VIEW_DEPTH_ABOVE := 25

var world: WorldData
var chunk_manager: ChunkManager

var view_z_min: int = 0
var view_z_max: int = 1024

var draw_list: Array = []
var last_drawn_version: int = -1
var last_view_z_min: int = -1
var last_view_z_max: int = -1
var needs_redraw: bool = false


func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	request_redraw()


func request_redraw() -> void:
	needs_redraw = true


func redraw_all() -> void:
	needs_redraw = true


# Called by main each frame with the player Z to shift the view window
func set_view_z(player_z: int) -> void:
	var new_min := clampi(player_z - VIEW_DEPTH_BELOW, 0, world.depth - 1)
	var new_max := clampi(player_z + VIEW_DEPTH_ABOVE, 0, world.depth - 1)
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		needs_redraw = true


func _process(_delta: float) -> void:
	if chunk_manager == null or world == null:
		return
	if chunk_manager.get_version() != last_drawn_version:
		needs_redraw = true

	if needs_redraw:
		_build_draw_list()
		last_drawn_version = chunk_manager.get_version()
		needs_redraw = false
		queue_redraw()


# ============================================================
#	Draw list
# ============================================================

func _build_draw_list() -> void:
	draw_list.clear()

	var chunk_coords: Array = chunk_manager.get_loaded_chunks()
	var chunk_x := Constants.CHUNK_X
	var chunk_y := Constants.CHUNK_Y

	var zmin := view_z_min
	var zmax := view_z_max

	for coord in chunk_coords:
		var c: Vector2i = coord
		var x0: int = c.x * chunk_x
		var y0: int = c.y * chunk_y

		for ly in chunk_y:
			for lx in chunk_x:
				var wx := x0 + lx
				var wy := y0 + ly

				# Find the top solid tile inside the current Z window.
				# Start at the window top and scan down.
				var top_z := -1
				var top_tile := Constants.T_AIR
				for z in range(zmax, zmin - 1, -1):
					var t := world.get_tile(wx, wy, z)
					if t == Constants.T_AIR:
						continue
					top_z = z
					top_tile = t
					break

				if top_z < 0:
					continue

				draw_list.append({
					"x": wx, "y": wy, "z": top_z, "tile": top_tile,
				})

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["x"]) + int(a["y"])
		var sb: int = int(b["x"]) + int(b["y"])
		if sa != sb:
			return sa < sb
		return int(a["z"]) < int(b["z"])
	)


# ============================================================
#	Drawing
# ============================================================

func _draw() -> void:
	if world == null:
		return
	for entry in draw_list:
		_draw_column(entry["x"], entry["y"], entry["z"], entry["tile"])


func _draw_column(x: int, y: int, z: int, tile: int) -> void:
	var top_color := Constants.top_color(tile)
	var side_color := Constants.side_color(tile)

	var nz_dl := _neighbor_top_z(x - 1, y)
	var nz_dr := _neighbor_top_z(x, y + 1)
	var nz_ul := _neighbor_top_z(x - 1, y - 1)

	var center := Constants.iso_to_screen(x, y, z)

	var top_pt := center + Vector2(0, -TILE_H * 0.5)
	var right_pt := center + Vector2(TILE_W * 0.5, 0)
	var bottom_pt := center + Vector2(0, TILE_H * 0.5)
	var left_pt := center + Vector2(-TILE_W * 0.5, 0)

	# Side wall depth — how far down to draw
	# Use the max of (neighbor top) and (view_z_min) so walls don't
	# run off the bottom of the visible window
	var wall_bottom_z := maxi(view_z_min, mini(nz_dl, z))
	var drop_left_px := float(z - wall_bottom_z) * ELEV

	var wall_bottom_z_r := maxi(view_z_min, mini(nz_dr, z))
	var drop_right_px := float(z - wall_bottom_z_r) * ELEV

	if drop_left_px > 0.5:
		var c := Constants.apply_side_sun(side_color, z)
		c = Color(c.r * 0.85, c.g * 0.85, c.b * 0.90, c.a)
		var quad := PackedVector2Array([
			left_pt,
			bottom_pt,
			bottom_pt + Vector2(0, drop_left_px),
			left_pt + Vector2(0, drop_left_px),
		])
		draw_colored_polygon(quad, c)

	if drop_right_px > 0.5:
		var c := Constants.apply_side_sun(side_color, z)
		var quad := PackedVector2Array([
			bottom_pt,
			right_pt,
			right_pt + Vector2(0, drop_right_px),
			bottom_pt + Vector2(0, drop_right_px),
		])
		draw_colored_polygon(quad, c)

	var shaded_top := Constants.apply_top_sun(top_color, z, nz_ul)
	var top_quad := PackedVector2Array([top_pt, right_pt, bottom_pt, left_pt])
	draw_colored_polygon(top_quad, shaded_top)


func _neighbor_top_z(nx: int, ny: int) -> int:
	# Clamp to view window so we don't draw walls taller than the view
	var t := world.get_top_solid_z(nx, ny)
	if t < view_z_min:
		return view_z_min
	if t > view_z_max:
		return view_z_max
	return t


# ============================================================
#	Fast picking
# ============================================================

func pick_cell(screen_pos: Vector2) -> Vector3i:
	if chunk_manager == null or world == null:
		return Vector3i(-1, -1, -1)

	# Compute approximate cell from the mouse position assuming
	# the mid-Z of the view window as anchor.
	var mid_z := (view_z_min + view_z_max) / 2
	var iso := Constants.screen_to_iso(screen_pos + Vector2(0, float(mid_z) * ELEV))
	var base_x := int(floor(iso.x))
	var base_y := int(floor(iso.y))

	var best := Vector3i(-1, -1, -1)
	var best_dist := 999999.0

	# Check a 7x7 neighborhood around the estimate
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var tx := base_x + dx
			var ty := base_y + dy

			# Find top within the Z window
			var tz := -1
			for z in range(view_z_max, view_z_min - 1, -1):
				if world.get_tile(tx, ty, z) != Constants.T_AIR:
					tz = z
					break
			if tz < 0:
				continue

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