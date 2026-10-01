class_name WorldRenderer
extends Node2D

# ============================================================
#	World renderer — flat 2D side-view
# ============================================================
# Every tile is one flat TILE_W x TILE_H square drawn straight into a single
# ArrayMesh. There is no diamond, no elevation offset and no side wall: the mesh
# is a grid of axis-aligned quads whose colour comes from the depth shade.

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H

# Extra tiles built past the screen edge, so walking does not reveal blank space
# before the rebuild lands.
const CULL_MARGIN := 3

# Atlas layout: 29 tile types x 16 merge masks x 3 jitters, one 16x16 cell each.
# 1392 cells laid out 32 wide keeps the atlas at 512x704.
const ATLAS_COLS := 32
const VARIANT_COUNT := 3
const MASK_COUNT := TileGenerator.MASK_COUNT
const CELLS_PER_TILE := MASK_COUNT * VARIANT_COUNT
const TILE_COUNT := 29

# --- Underground visibility cull ---
# How much of the column is drawn around the player. Near the surface the whole
# column is visible so the sky reads; a few tiles down the surface is culled
# away; deep down only a tight ceiling is kept overhead.
const CULL_NEAR_DEPTH := 6
const CULL_DEEP_DEPTH := 20
const CULL_SURFACE_HEADROOM := 8
const CULL_MID_HEADROOM := 8
const CULL_DEEP_HEADROOM := 5
const CULL_BELOW := 30

# The column the cull is measured against, set from the player's position.
var player_x: int = 0
var _surface_z: int = 0

var world: WorldData
var chunk_manager: ChunkManager

var view_x_min: int = 0
var view_x_max: int = 64
var view_z_min: int = 0
var view_z_max: int = 64

var last_drawn_version: int = -1
var needs_redraw: bool = false

var _atlas: ImageTexture
var _cell_uv: Dictionary = {}
var _atlas_size: Vector2i = Vector2i.ZERO

# Autotile cache stats, filled in by _build_atlas and read by the debug overlay.
var autotile_build_ms: float = 0.0
var autotile_atlas_mb: float = 0.0
var autotile_cells: int = 0

# ============================================================
#	Light map
# ============================================================
# One RGB value per tile of the visible region, reused between rebuilds: the
# buffer is allocated once and refilled in place, never reallocated, because a
# fresh array every rebuild is exactly the per-frame allocation the skill doc
# warns about. Three floats per tile, row-major over the region.
var _light_buf: PackedFloat32Array = PackedFloat32Array()
var _light_region: Rect2i = Rect2i()
var _light_valid: bool = false
var light_rebuild_ms: float = 0.0
var light_sources: int = 0

# The region's tile ids, read once per rebuild and reused by both the light map
# and the quad emit. get_tile() is the most expensive call in this file, so it
# is made exactly once per tile: a second pass to hunt for light sources, and a
# third inside the mask lookup, together cost more than everything else in the
# rebuild put together.
var _region_tiles: PackedInt32Array = PackedInt32Array()
var _region_pos: Vector2i = Vector2i.ZERO
var _region_size: Vector2i = Vector2i.ZERO
# Light sources as flat x, tile, z triples. A packed int array rather than an
# Array of Vector3i because every element of the latter is a boxed Variant, and
# this is read once per source on every rebuild.
var _sources: PackedInt32Array = PackedInt32Array()

# Extra atlas cells beyond TYPES: props drawn on their own, not terrain. The
# torch is here because cave_probe asserts TYPES.size() == 29.
const EXTRA_TILES: Array = [Constants.T_TORCH]

var _mesh: ArrayMesh
var _built_region: Rect2i = Rect2i()
var _region_valid: bool = false
var _last_camera_center: Vector2 = Vector2.ZERO
var _built_light: Vector2 = Vector2.ZERO
var _have_camera: bool = false

# Position of the light source in tile space; tiles far from it are dimmed on
# top of the depth shade.
var light_tile: Vector2 = Vector2.ZERO
const LIGHT_RADIUS := 24.0
# Floor for tiles outside the radius. At 0.34 the far field flattened to ~0.18
# luminance against a #050508 void and read as "the world ends" rather than as
# dim terrain. 0.50 keeps it clearly visible while staying far darker than the
# lit tiles, and a torch (radius 8) still stands out against it.
const LIGHT_MIN := 0.50


func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	TileGenerator.build()
	_build_atlas()
	request_redraw()


func request_redraw() -> void:
	needs_redraw = true


func redraw_all() -> void:
	needs_redraw = true


func set_view_z(player_z: int, _underground: bool = false) -> void:
	# The band is a property of the player's own depth, not of the world: the
	# camera lags, and a band derived from it would leave the screen empty. The
	# top of the band is culled against the local surface so the sky and the
	# landscape above stop being drawn once the player is properly underground.
	_surface_z = world.get_surface_z(player_x, 0)
	var new_max: int = cull_top_for(_surface_z, player_z)
	var new_min: int = cull_bottom_for(player_z)
	new_max = mini(new_max, world.depth - 1)
	new_min = maxi(new_min, 0)
	if new_min > new_max:
		new_min = new_max
	if new_min != view_z_min or new_max != view_z_max:
		view_z_min = new_min
		view_z_max = new_max
		needs_redraw = true


# Topmost level drawn for a player standing at player_z.
#
# Near the surface the whole column is visible, sky included. Once the player is
# a few tiles down the surface is no longer drawn at all, and past the deep
# threshold only a tight ceiling remains — so digging down does not leave a
# window of daylight hanging overhead.
func cull_top_for(surface_z: int, player_z: int) -> int:
	var depth: int = surface_z - player_z
	if depth < CULL_NEAR_DEPTH:
		return surface_z + CULL_SURFACE_HEADROOM
	var headroom: int = CULL_MID_HEADROOM if depth < CULL_DEEP_DEPTH else CULL_DEEP_HEADROOM
	return player_z + headroom


# Bottommost level drawn.
func cull_bottom_for(player_z: int) -> int:
	return player_z - CULL_BELOW


func _process(_delta: float) -> void:
	if chunk_manager == null or world == null:
		return
	if chunk_manager.get_version() != last_drawn_version:
		needs_redraw = true
	# Tile colours bake the light falloff in, so a light that has walked away
	# from the last build has to force a new one.
	if light_tile.distance_squared_to(_built_light) > 1.0:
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
	var started: int = Time.get_ticks_usec()
	var cell := TILE_W
	var slots: int = TILE_COUNT + EXTRA_TILES.size()
	var total: int = slots * CELLS_PER_TILE
	var rows: int = int(ceil(float(total) / float(ATLAS_COLS)))
	var img := Image.create(cell * ATLAS_COLS, cell * rows, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_atlas_size = img.get_size()
	for t in TileGenerator.TYPES:
		var tile: int = t
		for v in VARIANT_COUNT:
			# Fit the source art to a full cell once, then derive all 16 merge
			# variants from that one fitted image. Fitting first matters: the
			# merge copies interior pixels out to the border, so running it on
			# the raw file would extrude transparent margin instead of material.
			var fitted: Image = _fit_to_cell(TileGenerator.base_image(tile, v))
			for m in MASK_COUNT:
				var mask: int = m
				var variant_img: Image = fitted.duplicate() as Image
				TileGenerator.merge_edges(variant_img, mask)
				img.blit_rect(variant_img, Rect2i(0, 0, cell, cell), _cell_origin(tile, mask, v))
	# Props: already full-cell and transparent where empty, so they are blitted
	# as drawn rather than cropped, scaled and border-bled like terrain.
	for e in EXTRA_TILES:
		var prop: int = e
		var art: Image = TileGenerator.torch_image()
		img.blit_rect(art, Rect2i(0, 0, cell, cell), _cell_origin(prop, 0, 0))
	for t2 in TileGenerator.TYPES:
		var tile2: int = t2
		for v2 in VARIANT_COUNT:
			for m2 in MASK_COUNT:
				_cell_uv[_cell_key(tile2, m2, v2)] = _uv_of(tile2, m2, v2)
	for e2 in EXTRA_TILES:
		var prop2: int = e2
		_cell_uv[_cell_key(prop2, 0, 0)] = _uv_of(prop2, 0, 0)
	_atlas = ImageTexture.create_from_image(img)
	var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
	# The atlas is the whole autotile cache, so its byte size is the number worth
	# reporting: width * height * 4 for RGBA8.
	var mb: float = float(_atlas_size.x * _atlas_size.y * 4) / (1024.0 * 1024.0)
	autotile_build_ms = ms
	autotile_atlas_mb = mb
	autotile_cells = total
	print("[Vortex] autotile atlas: %d cells (%dx%d) %.1f MB in %.1f ms" % [
		total, _atlas_size.x, _atlas_size.y, mb, ms,
	])


# Pads a source tile out to a full TILE_W x TILE_H cell.
#
# The hand-made PNGs are 16x16 canvases whose art does not always reach the
# edges: dirt draws a 10x10 square inside its 16x16 file, so 157 of the 256
# pixels are transparent. Blitting that canvas verbatim drops the art into the
# cell at 1:1 and leaves the padding showing as a gap, which reads as a tile
# floating in the middle of its own square. Cropping to the used rect and
# blitting that into a fresh cell scales the art up to fill the tile instead.
#
# Nearest sampling keeps the pixel art crisp — bilinear would soften it, which
# defeats the point of drawing at 16px. A source that already fills its canvas
# is returned untouched, so an unpadded tile costs nothing.
func _fit_to_cell(src: Image) -> Image:
	var cell: Image = _crop_and_scale(src)
	return _bleed_border_alpha(cell)


# Trims a source tile to the art it actually contains and scales that art to
# fill a full TILE_W x TILE_H cell.
#
# The hand-made PNGs are 16x16 canvases whose art does not always reach the
# edges: dirt draws a 10x10 square inside its 16x16 file, so 157 of the 256
# pixels are transparent. Blitting that canvas verbatim drops the art into the
# cell at 1:1 and leaves the padding showing as a gap, which reads as a tile
# floating in the middle of its own square. Cropping to the used rect and
# blitting that into a fresh cell scales the art up to fill the tile instead.
#
# Nearest sampling keeps the pixel art crisp — bilinear would soften it, which
# defeats the point of drawing at 16px. A source that already fills its canvas
# is returned untouched, so an unpadded tile costs nothing.
func _crop_and_scale(src: Image) -> Image:
	if src.get_width() != TILE_W or src.get_height() != TILE_H:
		var scaled := Image.create(TILE_W, TILE_H, false, Image.FORMAT_RGBA8)
		scaled.fill(Color(0, 0, 0, 0))
		var fit := Rect2i(0, 0, mini(src.get_width(), TILE_W), mini(src.get_height(), TILE_H))
		scaled.blit_rect(src, fit, Vector2i.ZERO)
		return scaled
	var used: Rect2i = src.get_used_rect()
	if used.size.x >= TILE_W and used.size.y >= TILE_H:
		return src
	var crop := src.get_region(used)
	if crop.get_width() == TILE_W and crop.get_height() == TILE_H:
		return crop
	crop.resize(TILE_W, TILE_H, Image.INTERPOLATE_NEAREST)
	return crop


# Closes the transparent margin left around a tile's art so neighbours butt
# together instead of showing the background through the gap.
#
# The hand-made tiles are rounded blobs on a clear canvas, and cropping scales
# the rounding along with the art — dirt's corners come back still rounded and
# still transparent. Those clear corners read on screen as a dark seam around
# every tile, which is the grid VISION.md section 1 rules out.
#
# The fill starts from clear pixels touching the border and spreads only
# through connected clear regions, so it squares off the outer margin and stops
# there. Anything clear but enclosed by art stays clear: the gaps between the
# blades of a grass tile are interior, not margin, and filling them would turn
# the blades into a solid block.
func _bleed_border_alpha(img: Image) -> Image:
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return img
	var out := img.duplicate() as Image
	if out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	# visited marks a pixel already queued or filled, so the spread cannot loop.
	var visited := PackedByteArray()
	visited.resize(w * h)
	visited.fill(0)
	var queue: Array[Vector2i] = []
	for x in w:
		_seed_border(out, visited, queue, x, 0)
		_seed_border(out, visited, queue, x, h - 1)
	for y in h:
		_seed_border(out, visited, queue, 0, y)
		_seed_border(out, visited, queue, w - 1, y)
	# Neighbour order is fixed so a fill is deterministic across sessions.
	const STEPS: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		var donor: Color = _nearest_opaque(out, at)
		out.set_pixel(at.x, at.y, Color(donor.r, donor.g, donor.b, 1.0))
		for step in STEPS:
			var nx: int = at.x + step.x
			var ny: int = at.y + step.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var idx: int = ny * w + nx
			if visited[idx] == 1:
				continue
			if out.get_pixel(nx, ny).a >= 1.0:
				continue
			visited[idx] = 1
			queue.append(Vector2i(nx, ny))
	return out


# Queues a clear border pixel for filling, unless something already claimed it.
func _seed_border(img: Image, visited: PackedByteArray, queue: Array[Vector2i], x: int, y: int) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var idx: int = y * img.get_width() + x
	if visited[idx] == 1:
		return
	if img.get_pixel(x, y).a >= 1.0:
		return
	visited[idx] = 1
	queue.append(Vector2i(x, y))


# Closest fully opaque pixel to a position, found by expanding rings. Used as
# the colour donor for a filled pixel so the margin keeps the tile's own hue
# rather than turning into a neutral smear.
func _nearest_opaque(img: Image, at: Vector2i) -> Color:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for r in range(1, maxi(w, h) + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				# Only the ring at this radius, not the filled square.
				if absi(dx) != r and absi(dy) != r:
					continue
				var nx: int = at.x + dx
				var ny: int = at.y + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var c: Color = img.get_pixel(nx, ny)
				if c.a >= 1.0:
					return c
	return img.get_pixel(at.x, at.y)




func _cell_key(tile: int, mask: int, variant: int) -> Vector2i:
	# Mask and variant share one int: 16 masks x 3 jitters fits in 6 bits, and
	# packing them keeps the per-tile lookup a single dict hit in the draw loop.
	return Vector2i(tile, mask * VARIANT_COUNT + variant)


func _cell_index(tile: int, mask: int, variant: int) -> int:
	var ti: int = _atlas_tile_index(tile)
	if ti < 0:
		return -1
	return ti * CELLS_PER_TILE + mask * VARIANT_COUNT + variant


# Position of a tile id in the atlas, counting TYPES first then the extras.
func _atlas_tile_index(tile: int) -> int:
	var ti: int = TileGenerator.TYPES.find(tile)
	if ti >= 0:
		return ti
	var ei: int = EXTRA_TILES.find(tile)
	if ei >= 0:
		return TILE_COUNT + ei
	return -1


func _cell_origin(tile: int, mask: int, variant: int) -> Vector2i:
	var idx: int = _cell_index(tile, mask, variant)
	if idx < 0:
		return Vector2i.ZERO
	return Vector2i((idx % ATLAS_COLS) * TILE_W, (idx / ATLAS_COLS) * TILE_H)


func _uv_of(tile: int, mask: int, variant: int) -> Rect2:
	var origin: Vector2i = _cell_origin(tile, mask, variant)
	return Rect2(
		float(origin.x) / float(_atlas_size.x),
		float(origin.y) / float(_atlas_size.y),
		float(TILE_W) / float(_atlas_size.x),
		float(TILE_H) / float(_atlas_size.y),
	)


# ============================================================
#	Culling and rebuild
# ============================================================

func _camera() -> Camera2D:
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_2d()


func _maybe_rebuild_for_camera() -> void:
	var cam := _camera()
	if cam == null:
		return
	var center: Vector2 = cam.get_screen_center_position()
	if _have_camera and center.distance_squared_to(_last_camera_center) < 4.0:
		return
	_last_camera_center = center
	_have_camera = true
	if _region_valid and _region_contains_screen(center):
		return
	_rebuild()
	# The rebuild swapped in a new mesh, so the canvas has to be asked to paint
	# it again. Without this the new geometry sits in _mesh unshown until
	# something else invalidates the frame — which is why terrain only appeared
	# while the player was jumping: jumping changes current_z, set_view_z sets
	# needs_redraw, and that branch does redraw.
	queue_redraw()


# Tile-space bounds of the current view, padded past the screen edge.
func _visible_region() -> Rect2i:
	var cam := _camera()
	if cam == null:
		return Rect2i(-32, view_z_min, 64, view_z_max - view_z_min)
	var half: Vector2 = get_viewport_rect().size * 0.5 / cam.zoom
	var center: Vector2 = cam.get_screen_center_position()
	var a: Vector2i = Constants.screen_to_tile(center - half)
	var b: Vector2i = Constants.screen_to_tile(center + half)
	var x0: int = mini(a.x, b.x) - CULL_MARGIN
	var x1: int = maxi(a.x, b.x) + CULL_MARGIN
	# The vertical band comes from the player (set_view_z), not from the camera.
	# The camera is smoothed and can lag far behind mid-fall, so intersecting
	# the two would collapse the region to a single row and leave the screen
	# empty. Clamp only at the world floor and ceiling.
	var z0: int = maxi(view_z_min, 0)
	var z1: int = mini(view_z_max, world.depth - 1)
	if z1 < z0:
		z1 = z0
	return Rect2i(x0, z0, maxi(x1 - x0, 1), maxi(z1 - z0 + 1, 1))


func _region_contains_screen(center: Vector2) -> bool:
	if not _region_valid:
		return false
	var cam := _camera()
	var half: Vector2 = get_viewport_rect().size * 0.5
	if cam != null:
		half /= cam.zoom
	var r: Rect2i = _built_region
	for corner in [center - half, center + half]:
		var t: Vector2i = Constants.screen_to_tile(corner as Vector2)
		if t.x < r.position.x or t.x >= r.position.x + r.size.x:
			return false
		if t.y < r.position.y or t.y >= r.position.y + r.size.y:
			return false
	return true


func _rebuild() -> void:
	if world == null:
		return
	var region: Rect2i = _visible_region()
	# Only the horizontal cull bounds are recorded here. view_z_min/view_z_max
	# are owned by set_view_z(): writing them back from the culled region would
	# clamp the next _visible_region() against its own output and collapse the
	# Z window to nothing.
	view_x_min = region.position.x
	view_x_max = region.position.x + region.size.x
	_built_region = region
	_region_valid = true
	_built_light = light_tile
	# One pass over the region covers the tile reads, the light map and the quad
	# emit, so a camera move or a tile edit pays for get_tile exactly once.
	rebuild_light(region)
	_mesh = _build_mesh(region)



# ============================================================
#	Mesh
# ============================================================

func _build_mesh(region: Rect2i) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for z in range(region.position.y, region.position.y + region.size.y):
		for x in range(region.position.x, region.position.x + region.size.x):
			_push_tile(x, z, verts, uvs, colors, indices)
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _push_tile(
	x: int, z: int,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	# Only the y = 0 slice is drawn: the 2D side-view has no second grid axis,
	# so the world is read as a single vertical sheet. The tile id comes from the
	# scan buffer, so this pass costs no world queries.
	var tile: int = _tile_cached(x, z)
	if tile == Constants.T_AIR:
		return
	var variant: int = TileGenerator.variant_for(x, z)
	var uv: Variant = _cell_uv.get(_cell_key(tile, _mask_for(x, z, tile), variant))
	if uv == null:
		return
	var uv_rect: Rect2 = uv
	_push_quad(Constants.tile_rect(x, z), uv_rect, _shade_for(x, z), verts, uvs, colors, indices)


# The 4-bit cardinal merge mask for a tile, read straight from its four
# neighbours. Z increases upward here, so z+1 is north and z-1 is south, which
# matches the edges the generator fills for those two bits.
#
# Recomputed for every tile on every mesh rebuild rather than cached per tile:
# the renderer already rebuilds the whole visible region whenever a tile
# changes, so this is always current, and it keeps the invalidation rule out of
# WorldData, which is not this system's to change.
func _mask_for(x: int, z: int, tile: int) -> int:
	# A torch is a prop: it must never fuse with the wall it stands against, or
	# with another torch, so it always draws its bare art.
	if tile == Constants.T_TORCH:
		return 0
	var m: int = 0
	if TileGenerator.connects(tile, _tile_cached(x, z + 1)):
		m |= TileGenerator.MASK_N
	if TileGenerator.connects(tile, _tile_cached(x + 1, z)):
		m |= TileGenerator.MASK_E
	if TileGenerator.connects(tile, _tile_cached(x, z - 1)):
		m |= TileGenerator.MASK_S
	if TileGenerator.connects(tile, _tile_cached(x - 1, z)):
		m |= TileGenerator.MASK_W
	return m

# Depth shade, then a falloff around the light source so a lit pocket reads
# against the dark around it without a second pass, then any torch or emissive
# tile from the light map, taken as a max so a torch in a dark cave lifts the
# whole pocket toward full brightness instead of only tinting it.
func _shade_for(x: int, z: int) -> Color:
	var base: Color = Constants.tile_shade(z)
	var d: float = Vector2(float(x), float(z)).distance_to(light_tile)
	if d >= LIGHT_RADIUS:
		var far := Color(base.r * LIGHT_MIN, base.g * LIGHT_MIN, base.b * LIGHT_MIN, 1.0)
		return _max_with_light(far, x, z)
	var t: float = 1.0 - d / LIGHT_RADIUS
	var mul: float = LIGHT_MIN + (1.0 - LIGHT_MIN) * t * t
	return _max_with_light(Color(base.r * mul, base.g * mul, base.b * mul, 1.0), x, z)


func _max_with_light(shaded: Color, x: int, z: int) -> Color:
	var l: Color = light_at(x, z)
	if l.r == 0.0 and l.g == 0.0 and l.b == 0.0:
		return shaded
	return Color(maxf(shaded.r, l.r), maxf(shaded.g, l.g), maxf(shaded.b, l.b), 1.0)


# Light contribution for one tile, or black outside the computed region.
func light_at(x: int, z: int) -> Color:
	if not _light_valid:
		return Color(0, 0, 0, 1)
	var lx: int = x - _light_region.position.x
	var lz: int = z - _light_region.position.y
	if lx < 0 or lz < 0 or lx >= _light_region.size.x or lz >= _light_region.size.y:
		return Color(0, 0, 0, 1)
	var i: int = (lz * _light_region.size.x + lx) * 3
	return Color(_light_buf[i], _light_buf[i + 1], _light_buf[i + 2], 1.0)


# Reads every tile in the region once into a reusable buffer and notes which of
# them are light sources. This is the only place the rebuild touches the world.
func _scan_region(region: Rect2i) -> void:
	var w: int = maxi(region.size.x, 1)
	var h: int = maxi(region.size.y, 1)
	if _region_tiles.size() != w * h:
		_region_tiles.resize(w * h)
	_region_pos = region.position
	_region_size = Vector2i(w, h)
	_sources.clear()
	for z in h:
		var wz: int = region.position.y + z
		var row: int = z * w
		for x in w:
			var t: int = world.get_tile(region.position.x + x, 0, wz)
			_region_tiles[row + x] = t
			if TileGenerator.emits(t):
				_sources.append(region.position.x + x)
				_sources.append(t)
				_sources.append(wz)


# A tile's id, from the scan buffer when it is inside the region and from the
# world only for the one-tile ring outside it.
func _tile_cached(x: int, z: int) -> int:
	var lx: int = x - _region_pos.x
	var lz: int = z - _region_pos.y
	if lx < 0 or lz < 0 or lx >= _region_size.x or lz >= _region_size.y:
		return world.get_tile(x, 0, z)
	return _region_tiles[lz * _region_size.x + lx]


# Refills the light map for a region. Called from _rebuild() whenever the region
# moves or a tile changes, never per frame: the player light is a separate
# per-tile term and needs no map at all.
func rebuild_light(region: Rect2i) -> void:
	var started: int = Time.get_ticks_usec()
	_scan_region(region)
	var w: int = _region_size.x
	var h: int = _region_size.y
	var need: int = w * h * 3
	if _light_buf.size() != need:
		_light_buf.resize(need)
	_light_region = region
	_light_buf.fill(0.0)
	var i: int = 0
	while i < _sources.size():
		_splat(_sources[i], _sources[i + 2], _sources[i + 1])
		i += 3
	_light_valid = true
	light_sources = _sources.size() / 3
	light_rebuild_ms = float(Time.get_ticks_usec() - started) / 1000.0


# One source's contribution, linear falloff to its radius, clamped to the map.
func _splat(sx: int, sz: int, tile: int) -> void:
	var color: Color = TileGenerator.emission_color(tile)
	var radius: float = TileGenerator.emission_radius(tile)
	var strength: float = TileGenerator.emission_strength(tile)
	if radius <= 0.0:
		return
	var lo: int = maxi(sx - int(radius), _light_region.position.x)
	var hi: int = mini(sx + int(radius), _light_region.position.x + _light_region.size.x - 1)
	var lo_z: int = maxi(sz - int(radius), _light_region.position.y)
	var hi_z: int = mini(sz + int(radius), _light_region.position.y + _light_region.size.y - 1)
	var r2: float = radius * radius
	for z in range(lo_z, hi_z + 1):
		for x in range(lo, hi + 1):
			var dx: float = float(x - sx)
			var dz: float = float(z - sz)
			var d2: float = dx * dx + dz * dz
			if d2 > r2:
				continue
			var fall: float = (1.0 - sqrt(d2) / radius) * strength
			var lx: int = x - _light_region.position.x
			var lz: int = z - _light_region.position.y
			var i: int = (lz * _light_region.size.x + lx) * 3
			_light_buf[i] = maxf(_light_buf[i], color.r * fall)
			_light_buf[i + 1] = maxf(_light_buf[i + 1], color.g * fall)
			_light_buf[i + 2] = maxf(_light_buf[i + 2], color.b * fall)


func _push_quad(
	rect: Rect2, uv_rect: Rect2, color: Color,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	var base: int = verts.size()
	verts.append(rect.position)
	verts.append(rect.position + Vector2(rect.size.x, 0.0))
	verts.append(rect.position + rect.size)
	verts.append(rect.position + Vector2(0.0, rect.size.y))
	uvs.append(uv_rect.position)
	uvs.append(uv_rect.position + Vector2(uv_rect.size.x, 0.0))
	uvs.append(uv_rect.position + uv_rect.size)
	uvs.append(uv_rect.position + Vector2(0.0, uv_rect.size.y))
	for i in 4:
		colors.append(color)
	indices.append(base)
	indices.append(base + 2)
	indices.append(base + 1)
	indices.append(base)
	indices.append(base + 3)
	indices.append(base + 2)



# ============================================================
#	Draw
# ============================================================

func _draw() -> void:
	_draw_background()
	if _mesh == null or _atlas == null:
		return
	draw_mesh(_mesh, _atlas)


# The clear color is sky-blue, so open cave would otherwise show daylight. Fill
# the visible canvas with a void colour chosen from the view Z before the mesh
# goes down; tiles are opaque and simply cover it.
#
# The fade is keyed to the LOCAL surface rather than an absolute Z. The surface
# height ranges 890..940, so a fixed cutoff either leaves cave air near a high
# surface showing sky-blue, or turns the sky black over a low one. Everything
# above the local surface is left unpainted so SkyLayer and the clear colour
# show through, and everything below is void — which is what a cave should look
# like from the inside.
func _draw_background() -> void:
	var bounds: Rect2 = _canvas_bounds()
	var surface_y: float = Constants.tile_to_screen(0, _surface_z).y
	var bottom: float = bounds.position.y + bounds.size.y
	# Whole canvas is underground: one flat fill is enough.
	if bounds.position.y >= surface_y:
		draw_rect(bounds, Constants.CAVE_BG_DEEP, true)
		return
	# Fade the void in over a couple of tiles so the horizon is not a hard line
	# where the terrain happens to be thin, then hold solid to the bottom.
	var fade: float = float(TILE_H) * 2.0
	var steps: int = 8
	for i in steps:
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var y0: float = surface_y + fade * t0
		var y1: float = surface_y + fade * t1
		if y1 <= bounds.position.y or y0 >= bottom:
			continue
		var c: Color = Constants.CAVE_BG_DEEP
		c.a = t1
		draw_rect(Rect2(bounds.position.x, y0, bounds.size.x, y1 - y0), c, true)
	draw_rect(Rect2(bounds.position.x, surface_y + fade, bounds.size.x, bottom - surface_y - fade), Constants.CAVE_BG_DEEP, true)


# World-space rectangle covering the visible canvas, so the fill still lines up
# once the camera scrolls.
func _canvas_bounds() -> Rect2:
	var vp_rect: Rect2 = get_viewport_rect()
	var xform: Transform2D = get_canvas_transform()
	var corners: Array = [
		xform.affine_inverse() * Vector2(0.0, 0.0),
		xform.affine_inverse() * Vector2(vp_rect.size.x, 0.0),
		xform.affine_inverse() * Vector2(0.0, vp_rect.size.y),
		xform.affine_inverse() * Vector2(vp_rect.size.x, vp_rect.size.y),
	]
	var bounds := Rect2(corners[0] as Vector2, Vector2.ZERO)
	for i in range(1, 4):
		bounds = bounds.expand(corners[i] as Vector2)
	return bounds.grow(4.0)


# ============================================================
#	Picking
# ============================================================

# Tile under a screen point. The 2D grid maps straight through, so this is a
# single cell lookup with no search over neighbours.
func pick_cell(screen_pos: Vector2) -> Vector3i:
	if world == null:
		return Vector3i(-1, 0, -1)
	var t: Vector2i = Constants.screen_to_tile(screen_pos)
	if t.y < 0 or t.y >= world.depth:
		return Vector3i(-1, 0, -1)
	return Vector3i(t.x, 0, t.y)
