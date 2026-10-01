class_name WorldRenderer
extends Node2D

# ============================================================
#	World renderer — flat 2D side-view, block meshes
# ============================================================
# The world is drawn as a grid of BLOCK x BLOCK tile blocks. Each block is one
# ArrayMesh that is built once and kept until a tile inside it changes.
#
# Walking never rebuilds anything:
#   - the light around the player is applied in a shader (uniforms), not baked
#     into vertex colours;
#   - the vertical view band (surface culled when underground) is also a shader
#     uniform: tiles outside it are discarded per pixel;
#   - only blocks that scroll into view are built, a few per frame.
# A tile edit (WorldData.tile_changed) rebuilds just the block(s) it touches.

const TILE_W := Constants.TILE_W
const TILE_H := Constants.TILE_H

# Atlas layout: 29 tile types x 16 merge masks x 3 jitters, one 16x16 cell each.
# 1392 cells laid out 32 wide keeps the atlas at 512x704.
const ATLAS_COLS := 32
const VARIANT_COUNT := 3
const MASK_COUNT := TileGenerator.MASK_COUNT
const CELLS_PER_TILE := MASK_COUNT * VARIANT_COUNT
const TILE_COUNT := 29

# --- Block meshes ---
const BLOCK := 16
# Blocks around the screen that are pre-built so scrolling never shows a gap.
const PREBUILD_MARGIN := 1
# Time per frame spent preparing off-screen blocks. Generating a block's tiles
# for the first time costs ~12 ms (noise), so it is spread over frames one row
# at a time; building a block whose tiles are cached costs ~2 ms.
const PREBUILD_BUDGET_MS := 3.0
# Blocks further than this (in blocks) outside the screen are freed.
const EVICT_MARGIN := 4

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

# --- Light around the player (applied in the shader) ---
const LIGHT_RADIUS := 24.0	# tiles
# Floor for tiles outside the radius. 0.50 keeps the far field readable as dim
# terrain against the #050508 void, and a torch (radius 8) still stands out.
const LIGHT_MIN := 0.50
# The light sits at the player's chest, not their feet.
const LIGHT_HEIGHT_PX := 12.0

const TILE_SHADER_CODE := """
shader_type canvas_item;

uniform vec2 light_pos;
uniform float light_radius;
uniform float light_min;
uniform float band_top;
uniform float band_bottom;

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

void fragment() {
	if (world_pos.y < band_top || world_pos.y > band_bottom) {
		discard;
	}
	// In Godot 4, COLOR already holds texture x vertex colour (depth shade).
	vec4 c = COLOR;
	float t = clamp(1.0 - distance(world_pos, light_pos) / light_radius, 0.0, 1.0);
	float mul = light_min + (1.0 - light_min) * t * t;
	COLOR = vec4(c.rgb * mul, c.a);
}
"""

# The column the cull is measured against, set from the player's position.
var player_x: int = 0
var _surface_z: int = 0

var world: WorldData
var chunk_manager: ChunkManager

var view_x_min: int = 0
var view_x_max: int = 64
var view_z_min: int = 0
var view_z_max: int = 64

# Position of the light source in tile space (x = column, y = Z).
var light_tile: Vector2 = Vector2.ZERO

var _atlas: ImageTexture
var _cell_uv: Dictionary = {}
var _atlas_size: Vector2i = Vector2i.ZERO

# Autotile cache stats, filled in by _build_atlas and read by the debug overlay.
var autotile_build_ms: float = 0.0
var autotile_atlas_mb: float = 0.0
var autotile_cells: int = 0

var _material: ShaderMaterial
var _background: Node2D
# Vector2i(block_x, block_z) -> ArrayMesh, or null for a block with no tiles.
var _blocks: Dictionary = {}
# Off-screen blocks being prepared: Vector2i -> next row (0..BLOCK+1) to warm.
var _warming: Dictionary = {}
# Rebuild stats for the debug HUD.
var blocks_built_total: int = 0
var last_build_ms: float = 0.0


func setup(world_ref: WorldData, manager_ref: ChunkManager) -> void:
	world = world_ref
	chunk_manager = manager_ref
	TileGenerator.build()
	_build_atlas()
	if not world.tile_changed.is_connected(_on_tile_changed):
		world.tile_changed.connect(_on_tile_changed)

	var shader := Shader.new()
	shader.code = TILE_SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	material = _material
	_update_uniforms()

	# The cave void is drawn by a child BEHIND this node, without the tile
	# shader, so the band discard never lets the sky colour show underground.
	if _background == null:
		_background = Node2D.new()
		_background.name = "CaveBackground"
		_background.show_behind_parent = true
		_background.draw.connect(_draw_background)
		add_child(_background)


# Kept for callers from before block meshes: there is no full rebuild to
# request any more, so this only repaints.
func request_redraw() -> void:
	queue_redraw()


# Throws every block away. Only needed if tile art or the atlas changes.
func redraw_all() -> void:
	_blocks.clear()
	queue_redraw()


func set_view_z(player_z: int, _underground: bool = false) -> void:
	# The band is a property of the player's own depth, not of the world: the
	# camera lags, and a band derived from it would leave the screen empty.
	# Changing it is free: it only moves two shader uniforms.
	_surface_z = world.get_surface_z(player_x, 0)
	var new_max: int = cull_top_for(_surface_z, player_z)
	var new_min: int = cull_bottom_for(player_z)
	new_max = mini(new_max, world.depth - 1)
	new_min = maxi(new_min, 0)
	if new_min > new_max:
		new_min = new_max
	view_z_min = new_min
	view_z_max = new_max


# Topmost level drawn for a player standing at player_z.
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
	if world == null or _atlas == null:
		return
	_update_uniforms()
	_stream_blocks()
	# Repainting is cheap (one draw call per block), so it happens every frame;
	# that keeps the background in step with the camera.
	queue_redraw()
	if _background != null:
		_background.queue_redraw()


func _update_uniforms() -> void:
	if _material == null:
		return
	var light_px := Vector2(
		light_tile.x * float(TILE_W),
		-light_tile.y * float(TILE_H) - LIGHT_HEIGHT_PX,
	)
	_material.set_shader_parameter("light_pos", light_px)
	_material.set_shader_parameter("light_radius", LIGHT_RADIUS * float(TILE_W))
	_material.set_shader_parameter("light_min", LIGHT_MIN)
	# Tile z covers screen y from -z*TILE_H down to -(z-1)*TILE_H.
	_material.set_shader_parameter("band_top", -float(view_z_max) * float(TILE_H))
	_material.set_shader_parameter("band_bottom", -float(view_z_min - 1) * float(TILE_H))


# ============================================================
#	Atlas
# ============================================================

func _build_atlas() -> void:
	if _atlas != null:
		return
	var started: int = Time.get_ticks_usec()
	var cell := TILE_W
	var total: int = TILE_COUNT * CELLS_PER_TILE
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
				if not TileGenerator.is_image_tile(tile):
					TileGenerator.merge_edges(variant_img, mask)
				img.blit_rect(variant_img, Rect2i(0, 0, cell, cell), _cell_origin(tile, mask, v))
	for t2 in TileGenerator.TYPES:
		var tile2: int = t2
		for v2 in VARIANT_COUNT:
			for m2 in MASK_COUNT:
				_cell_uv[_cell_key(tile2, m2, v2)] = _uv_of(tile2, m2, v2)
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


# Fits a source tile to a full cell, then closes its transparent margin.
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
	var ti: int = TileGenerator.TYPES.find(tile)
	if ti < 0:
		return -1
	return ti * CELLS_PER_TILE + mask * VARIANT_COUNT + variant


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
#	Block streaming
# ============================================================

func _camera() -> Camera2D:
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_2d()


# Tile-space rectangle on screen, intersected with the view band. x/y of the
# Rect2i are column/Z; size is inclusive-exclusive like any Rect2i.
func _screen_tiles() -> Rect2i:
	var x0: int = -32
	var x1: int = 32
	var cam := _camera()
	if cam != null:
		var half: Vector2 = get_viewport_rect().size * 0.5 / cam.zoom
		var center: Vector2 = cam.get_screen_center_position()
		var a: Vector2i = Constants.screen_to_tile(center - half)
		var b: Vector2i = Constants.screen_to_tile(center + half)
		x0 = mini(a.x, b.x)
		x1 = maxi(a.x, b.x)
	view_x_min = x0
	view_x_max = x1
	# The vertical range is the band from set_view_z(), not the camera: the
	# camera is smoothed and can lag behind mid-fall.
	return Rect2i(x0, view_z_min, x1 - x0 + 1, view_z_max - view_z_min + 1)


func _block_of(x: int, z: int) -> Vector2i:
	return Vector2i(floori(float(x) / float(BLOCK)), floori(float(z) / float(BLOCK)))


# Inclusive block-index range covering a tile rect, grown by `margin` blocks.
func _block_range(tiles: Rect2i, margin: int) -> Rect2i:
	var lo: Vector2i = _block_of(tiles.position.x, tiles.position.y)
	var hi: Vector2i = _block_of(tiles.end.x - 1, tiles.end.y - 1)
	lo -= Vector2i(margin, margin)
	hi += Vector2i(margin, margin)
	var max_bz: int = floori(float(world.depth - 1) / float(BLOCK))
	lo.y = maxi(lo.y, 0)
	hi.y = mini(hi.y, max_bz)
	return Rect2i(lo, hi - lo)


func _stream_blocks() -> void:
	var t0: int = Time.get_ticks_usec()
	var built: int = 0
	var screen: Rect2i = _block_range(_screen_tiles(), 0)
	# On screen: build now, whatever it costs, so the player never sees a hole.
	for bz in range(screen.position.y, screen.end.y + 1):
		for bx in range(screen.position.x, screen.end.x + 1):
			var key := Vector2i(bx, bz)
			if not _blocks.has(key):
				_blocks[key] = _build_block(key)
				built += 1
	# Just off screen: generate tiles a row at a time within a time budget,
	# then build, so they are ready before they scroll in.
	var deadline: int = t0 + int(PREBUILD_BUDGET_MS * 1000.0)
	var around: Rect2i = screen.grow(PREBUILD_MARGIN)
	for bz in range(around.position.y, around.end.y + 1):
		for bx in range(around.position.x, around.end.x + 1):
			if Time.get_ticks_usec() >= deadline:
				break
			var key := Vector2i(bx, bz)
			if _blocks.has(key):
				continue
			if _warm_block(key, deadline):
				_blocks[key] = _build_block(key)
				_warming.erase(key)
				built += 1
	if built > 0:
		blocks_built_total += built
		last_build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		_evict_far_blocks(screen)


# Generates (and so caches) the tiles a block will read, including the one-tile
# ring its autotile masks look at. Returns true once every row is done.
func _warm_block(key: Vector2i, deadline: int) -> bool:
	var row: int = int(_warming.get(key, 0))
	var x0: int = key.x * BLOCK - 1
	var z0: int = key.y * BLOCK - 1
	while row < BLOCK + 2:
		if Time.get_ticks_usec() >= deadline:
			_warming[key] = row
			return false
		var z: int = z0 + row
		for x in range(x0, x0 + BLOCK + 2):
			world.get_tile(x, 0, z)
		row += 1
	return true


func _evict_far_blocks(screen: Rect2i) -> void:
	var keep: Rect2i = screen.grow(EVICT_MARGIN)
	for key_v: Variant in _blocks.keys():
		var key: Vector2i = key_v
		if key.x < keep.position.x or key.x > keep.end.x \
				or key.y < keep.position.y or key.y > keep.end.y:
			_blocks.erase(key)
	for key_v: Variant in _warming.keys():
		var key: Vector2i = key_v
		if not keep.has_point(key):
			_warming.erase(key)


# A tile changed: drop the block holding it, plus any neighbour block whose
# edge tiles autotile against it. They rebuild on the next frame.
func _on_tile_changed(x: int, y: int, z: int) -> void:
	if y != 0:
		return
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			_blocks.erase(_block_of(x + dx, z + dz))
	queue_redraw()


# Public hook kept for main.gd: edits already arrive through tile_changed.
func notify_tile_changed(x: int, z: int) -> void:
	_on_tile_changed(x, 0, z)


# ============================================================
#	Mesh
# ============================================================

func _build_block(key: Vector2i) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var x0: int = key.x * BLOCK
	var z0: int = key.y * BLOCK
	for z in range(z0, z0 + BLOCK):
		if z < 0 or z >= world.depth:
			continue
		var shade: Color = Constants.tile_shade(z)
		shade.a = 1.0
		for x in range(x0, x0 + BLOCK):
			_push_tile(x, z, shade, verts, uvs, colors, indices)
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
	x: int, z: int, shade: Color,
	verts: PackedVector2Array, uvs: PackedVector2Array,
	colors: PackedColorArray, indices: PackedInt32Array
) -> void:
	# Only the y = 0 slice is drawn: the 2D side-view reads one vertical sheet.
	var tile: int = world.get_tile(x, 0, z)
	if tile == Constants.T_AIR:
		return
	var variant: int = TileGenerator.variant_for(x, z)
	var uv: Variant = _cell_uv.get(_cell_key(tile, _mask_for(x, z, tile), variant))
	if uv == null:
		return
	var uv_rect: Rect2 = uv
	_push_quad(Constants.tile_rect(x, z), uv_rect, shade, verts, uvs, colors, indices)


# The 4-bit cardinal merge mask for a tile, read from its four neighbours.
# Z increases upward, so z+1 is north and z-1 is south.
func _mask_for(x: int, z: int, tile: int) -> int:
	var m: int = 0
	if TileGenerator.connects(tile, world.get_tile(x, 0, z + 1)):
		m |= TileGenerator.MASK_N
	if TileGenerator.connects(tile, world.get_tile(x + 1, 0, z)):
		m |= TileGenerator.MASK_E
	if TileGenerator.connects(tile, world.get_tile(x, 0, z - 1)):
		m |= TileGenerator.MASK_S
	if TileGenerator.connects(tile, world.get_tile(x - 1, 0, z)):
		m |= TileGenerator.MASK_W
	return m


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
	if _atlas == null:
		return
	var screen: Rect2i = _block_range(_screen_tiles(), 0)
	for bz in range(screen.position.y, screen.end.y + 1):
		for bx in range(screen.position.x, screen.end.x + 1):
			var mesh: Variant = _blocks.get(Vector2i(bx, bz))
			if mesh != null:
				draw_mesh(mesh as ArrayMesh, _atlas)


# Drawn on the _background child (behind the tiles, no tile shader). The clear
# colour is sky-blue, so open cave would otherwise show daylight. Everything
# above the LOCAL surface is left unpainted so SkyLayer shows through, and
# everything below is void.
func _draw_background() -> void:
	if _background == null or world == null:
		return
	var bounds: Rect2 = _canvas_bounds()
	var surface_y: float = Constants.tile_to_screen(0, _surface_z).y
	var bottom: float = bounds.position.y + bounds.size.y
	if bounds.position.y >= surface_y:
		_background.draw_rect(bounds, Constants.CAVE_BG_DEEP, true)
		return
	# Fade the void in over a couple of tiles so the horizon is not a hard line.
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
		_background.draw_rect(Rect2(bounds.position.x, y0, bounds.size.x, y1 - y0), c, true)
	_background.draw_rect(Rect2(bounds.position.x, surface_y + fade, bounds.size.x, bottom - surface_y - fade), Constants.CAVE_BG_DEEP, true)


# World-space rectangle covering the visible canvas.
func _canvas_bounds() -> Rect2:
	var vp_rect: Rect2 = get_viewport_rect()
	var inv: Transform2D = get_canvas_transform().affine_inverse()
	var bounds := Rect2(inv * Vector2.ZERO, Vector2.ZERO)
	bounds = bounds.expand(inv * Vector2(vp_rect.size.x, 0.0))
	bounds = bounds.expand(inv * Vector2(0.0, vp_rect.size.y))
	bounds = bounds.expand(inv * vp_rect.size)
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
