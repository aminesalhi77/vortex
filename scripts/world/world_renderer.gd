class_name WorldRenderer
extends Node2D

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H
const ELEV := Constants.TILE_ELEV

const VIEW_DEPTH_BELOW := 40
const VIEW_DEPTH_ABOVE := 25
const VIEW_DEPTH_ABOVE_UNDERGROUND := 3

# The diamond center inside the generated top texture.
const TOP_ANCHOR := Vector2(32.0, 16.0)

# Atlas layout: white cell + (29 tile types x 3 variants) x (top+side).
const ATLAS_COLS := 6
const CELL_PAD := 2
const TILE_COUNT := 29
const VARIANT_COUNT := 3

# Perf probe (temporary instrumentation, removed after the before/after compare).
const PERF_PROBE_SECONDS := 10
const PERF_PROBE_AUTO_QUIT := false

var _last_rebuild_ms := 0.0
var _rebuilds_since_sample := 0
var _probe_clock := 0.0
var _probe_samples := 0

# ============================================================

var world: WorldData
var chunk_manager: ChunkManager

var view_z_min: int = 0
var view_z_max: int = 1024

var last_drawn_version: int = -1
var needs_redraw: bool = false

var _atlas: ImageTexture
var _atlas_size := Vector2i.ZERO
var _cell_uv: Dictionary = {}
var _cell_px: Dictionary = {}
var _white_uv := Rect2()

var _mesh: ArrayMesh
var _built_region := Rect2i()
var _region_valid := false
var _last_camera_center := Vector2.ZERO
var _have_camera := false

func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	TileGenerator.build()
	_build_atlas()
	request_redraw()

func request_redraw() -> void: needs_redraw = true
func redraw_all() -> void: needs_redraw = true

func set_view_z(player_z: int, underground: bool = false) -> void:
	var above := VIEW_DEPTH_ABOVE_UNDERGROUND if underground else VIEW_DEPTH_ABOVE
	var new_min := clampi(player_z - VIEW_DEPTH_BELOW, 0, world.depth - 1)
	var new_max := clampi(player_z + above, 0, world.depth - 1)
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		needs_redraw = true

func _process(delta: float) -> void:
	if world != null:
		_probe_tick(delta)
	if chunk_manager == null or world == null: return
	if chunk_manager.get_version() != last_drawn_version:
		needs_redraw = true
	if needs_redraw:
		_rebuild()
		last_drawn_version = chunk_manager.get_version()
		needs_redraw = false
		queue_redraw()
		return
	_maybe_rebuild_for_camera()

# ============================================================
#	Atlas
# ============================================================

func _build_atlas() -> void:
	if _atlas != null:
		return
	var cell_w := int(TILE_W) + CELL_PAD * 2
	var cell_h := int(TileGenerator.SIDE_H) + CELL_PAD * 2
	var cell_count := 1 + TILE_COUNT * VARIANT_COUNT * 2
	var rows := int(ceil(float(cell_count) / float(ATLAS_COLS)))
	var img := Image.create(cell_w * ATLAS_COLS, cell_h * rows, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_atlas_size = img.get_size()
	var white_rect := Rect2i(CELL_PAD, CELL_PAD, int(TILE_W), int(TileGenerator.SIDE_H))
	img.fill_rect(white_rect, Color(1, 1, 1, 1))
	_cell_px[0] = white_rect
	for t in TileGenerator.TYPES:
		var tile: int = t
		var ti := _tile_index(tile)
		for v in VARIANT_COUNT:
			var top_tex := TileGenerator.top_texture(tile, v)
			if top_tex != null:
				_cell_px[_top_cell(tile, v)] = _blit_cell(img, top_tex.get_image(), _top_cell(tile, v))
			var side_tex := TileGenerator.side_texture(tile, v)
			if side_tex != null:
				_cell_px[_side_cell(tile, v)] = _blit_cell(img, side_tex.get_image(), _side_cell(tile, v))
	_cell_uv.clear()
	for key in _cell_px:
		var r: Rect2i = _cell_px[key]
		_cell_uv[key] = Rect2(
			float(r.position.x) / float(_atlas_size.x),
			float(r.position.y) / float(_atlas_size.y),
			float(r.size.x) / float(_atlas_size.x),
			float(r.size.y) / float(_atlas_size.y)
		)
	_white_uv = _cell_uv[0]
	_atlas = ImageTexture.create_from_image(img)


func _blit_cell(atlas: Image, src: Image, cell: int) -> Rect2i:
	var col := cell % ATLAS_COLS
	var row := cell / ATLAS_COLS
	var cell_w := int(TILE_W) + CELL_PAD * 2
	var cell_h := int(TileGenerator.SIDE_H) + CELL_PAD * 2
	var dst := Vector2i(col * cell_w + CELL_PAD, row * cell_h + CELL_PAD)
	var w := mini(src.get_width(), int(TILE_W))
	var h := mini(src.get_height(), int(TileGenerator.SIDE_H))
	atlas.blit_rect(src, Rect2i(0, 0, w, h), dst)
	return Rect2i(dst, Vector2i(w, h))


func _top_cell(tile: int, variant: int) -> int:
	var ti := _tile_index(tile)
	if ti < 0:
		return -1
	return 1 + ti * VARIANT_COUNT + variant


func _side_cell(tile: int, variant: int) -> int:
	var ti := _tile_index(tile)
	if ti < 0:
		return -1
	return 1 + TILE_COUNT * VARIANT_COUNT + ti * VARIANT_COUNT + variant


func _tile_index(tile: int) -> int:
	return TileGenerator.TYPES.find(tile)

# ============================================================
#	Culling and rebuild
# ============================================================

func _camera() -> Camera2D:
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_2d()


# screen_to_iso ignores Z, but world screen Y is offset by -z * TILE_ELEV,
# so the Z window has to be added back before mapping a screen point to a tile.
func _screen_to_iso(p: Vector2) -> Vector2:
	var mid_z := (view_z_min + view_z_max) / 2
	return Constants.screen_to_iso(p + Vector2(0.0, float(mid_z) * ELEV))


func _maybe_rebuild_for_camera() -> void:
	var cam := _camera()
	if cam == null:
		return
	var center := cam.get_screen_center_position()
	if _have_camera and center.distance_squared_to(_last_camera_center) < 4.0:
		return
	_last_camera_center = center
	_have_camera = true
	if _region_valid and _region_contains_screen(center):
		return
	_rebuild()


# Tile-space bounds of the current view, already padded past the screen edge.
func _visible_region() -> Rect2i:
	var cam := _camera()
	if cam == null:
		return Rect2i(-48, -48, 96, 96)
	var half := get_viewport_rect().size * 0.5 / cam.zoom
	var center := cam.get_screen_center_position()
	var a := _screen_to_iso(center - half)
	var b := _screen_to_iso(center + half)
	var x0 := int(floor(minf(a.x, b.x))) - 4
	var x1 := int(ceil(maxf(a.x, b.x))) + 4
	var y0 := int(floor(minf(a.y, b.y))) - 4
	var y1 := int(ceil(maxf(a.y, b.y))) + 4
	return Rect2i(x0, y0, x1 - x0, y1 - y0)


func _region_contains_screen(center: Vector2) -> bool:
	if not _region_valid:
		return false
	var cam := _camera()
	var half := get_viewport_rect().size * 0.5
	if cam != null:
		half /= cam.zoom
	var r := _built_region
	var end := r.position + r.size
	for corner in [center - half, center + half]:
		var iso := _screen_to_iso(corner as Vector2)
		var cx := int(floor(iso.x))
		var cy := int(floor(iso.y))
		if cx < r.position.x or cx >= end.x or cy < r.position.y or cy >= end.y:
			return false
	return true

func _rebuild() -> void:
	var t0 := Time.get_ticks_usec()
	var build_rect := _visible_region().grow(8)
	var x0 := build_rect.position.x
	var y0 := build_rect.position.y
	var x1 := x0 + build_rect.size.x
	var y1 := y0 + build_rect.size.y

	var z_by_column: Dictionary = {}
	var cells: Array = []
	for y in range(y0, y1):
		for x in range(x0, x1):
			var key := Vector2i(x, y)
			var z := world.get_top_solid_z(x, y)
			z_by_column[key] = z
			var tile := world.get_tile(x, y, z)
			if tile == Constants.T_AIR:
				continue
			cells.append(Vector3i(x, y, z))

	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		var sa: int = a.x + a.y
		var sb: int = b.x + b.y
		if sa != sb:
			return sa < sb
		return a.z < b.z)

	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for c in cells:
		_emit_column(c, z_by_column, verts, uvs, colors, indices)

	_mesh = _make_mesh(verts, uvs, colors, indices)
	_built_region = build_rect
	_region_valid = true
	_last_rebuild_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	_rebuilds_since_sample += 1
	queue_redraw()


func _emit_column(
	c: Vector3i, z_by_column: Dictionary,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var x := c.x
	var y := c.y
	var z := c.z
	var tile := world.get_tile(x, y, z)
	if tile == Constants.T_AIR:
		return
	var variant := TileGenerator.variant_for(x, y)
	var center := Constants.iso_to_screen(x, y, z)
	var half_w := float(TILE_W) * 0.5

	var front_a: int = z_by_column.get(Vector2i(x + 1, y), z)
	var front_b: int = z_by_column.get(Vector2i(x, y + 1), z)
	var wall := TileGenerator.wall_px_for(maxi(z - mini(front_a, front_b), 0))
	if wall > 0:
		var side_h := float(TILE_H) * 0.5 + float(wall)
		# Only the top slice of the side cell is used, so map UVs by fraction.
		var side_uv: Rect2 = _cell_uv.get(_side_cell(tile, variant), Rect2())
		if side_uv.size.x > 0.0:
			var cropped := Rect2(
				side_uv.position,
				Vector2(side_uv.size.x, side_uv.size.y * side_h / float(TileGenerator.SIDE_H))
			)
			_push_quad(
				Rect2(center - Vector2(half_w, 0.0), Vector2(float(TILE_W), side_h)),
				cropped, _side_modulate(z), verts, uvs, colors, indices
			)
		var a := center + Vector2(-half_w, float(wall))
		var b := center + Vector2(0.0, float(TILE_H) * 0.5 + float(wall))
		var d := center + Vector2(half_w, float(wall))
		_push_line(a, b, verts, uvs, colors, indices)
		_push_line(b, d, verts, uvs, colors, indices)

	var top_uv: Rect2 = _cell_uv.get(_top_cell(tile, variant), Rect2())
	if top_uv.size.x > 0.0:
		_push_quad(
			Rect2(center - TOP_ANCHOR, Vector2(float(TILE_W), float(TILE_H))),
			top_uv, _top_modulate(z), verts, uvs, colors, indices
		)


func _push_quad(
	rect: Rect2, uv_rect: Rect2, color: Color,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var base := verts.size()
	verts.append(rect.position)
	verts.append(rect.position + Vector2(rect.size.x, 0.0))
	verts.append(rect.position + rect.size)
	verts.append(rect.position + Vector2(0.0, rect.size.y))
	uvs.append(uv_rect.position)
	uvs.append(uv_rect.position + Vector2(uv_rect.size.x, 0.0))
	uvs.append(uv_rect.position + uv_rect.size)
	uvs.append(uv_rect.position + Vector2(0.0, uv_rect.size.y))
	colors.append(color)
	colors.append(color)
	colors.append(color)
	colors.append(color)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 1)
	indices.append(base)
	indices.append(base + 3)
	indices.append(base + 2)


func _push_line(
	a: Vector2, b: Vector2,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.01:
		return
	var normal := Vector2(-dir.y, dir.x) / length * 0.5
	var base := verts.size()
	verts.append(a + normal)
	verts.append(b + normal)
	verts.append(b - normal)
	verts.append(a - normal)
	var uv := _white_uv.get_center()
	uvs.append(uv)
	uvs.append(uv)
	uvs.append(uv)
	uvs.append(uv)
	for i in 4:
		colors.append(TileGenerator.OUTLINE)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 1)
	indices.append(base)
	indices.append(base + 3)
	indices.append(base + 2)


func _make_mesh(
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _draw() -> void:
	_draw_background()
	if _mesh == null or _atlas == null:
		return
	draw_mesh(_mesh, _atlas)


# The clear color is sky-blue, so open cave would otherwise show daylight. Fill
# the whole visible canvas with a void color chosen from the view Z before the
# mesh goes down; tiles are opaque and simply cover it.
func _draw_background() -> void:
	var vp_rect := get_viewport_rect()
	var xform := get_canvas_transform()
	# Corners of the viewport mapped into this node's local space.
	var corners := [
		xform.affine_inverse() * Vector2(0.0, 0.0),
		xform.affine_inverse() * Vector2(vp_rect.size.x, 0.0),
		xform.affine_inverse() * Vector2(0.0, vp_rect.size.y),
		xform.affine_inverse() * Vector2(vp_rect.size.x, vp_rect.size.y),
	]
	var bounds := Rect2(corners[0], Vector2.ZERO)
	for i in range(1, 4):
		bounds = bounds.expand(corners[i] as Vector2)
	bounds = bounds.grow(4.0)
	var view_z: int = (view_z_min + view_z_max) / 2
	draw_rect(bounds, Constants.background_color_for_z(view_z), true)

# ============================================================
#	Perf probe
# ============================================================

func _probe_tick(delta: float) -> void:
	_probe_clock += delta
	if _probe_clock < 1.0:
		return
	_probe_clock = 0.0
	if _probe_samples >= PERF_PROBE_SECONDS:
		if PERF_PROBE_AUTO_QUIT:
			get_tree().quit()
		return
	print("[Perf] fps=%.0f draw_total=%.0f rebuild_ms=%.1f rebuilds=%d" % [
		Performance.get_monitor(Performance.TIME_FPS),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		_last_rebuild_ms,
		_rebuilds_since_sample,
	])
	_rebuilds_since_sample = 0
	_probe_samples += 1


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
