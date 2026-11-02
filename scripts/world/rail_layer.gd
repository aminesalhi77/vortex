class_name RailLayer
extends Node2D

# ============================================================
#	RailLayer (rails pack) — draws every visible rail in HD.
# ============================================================
#	The terrain mesh never draws a rail (WorldRenderer aliases rail ids to air
#	in its tile buffers), so rails are drawn here, one draw_texture_rect_region
#	per visible rail cell, from one HD sheet (3 texels per world pixel).
#	It is NOT one node per tile: a single CanvasItem whose draw list is rebuilt
#	only when the visible tile rect moves or a rail is edited.
#
#	Lighting: this node shares WorldRenderer's ShaderMaterial (same transform,
#	so VERTEX is world space for both), so a rail is lit, darkened and band-
#	culled exactly like the tile it sits in. No new shader.
#
#	Rails are found through an index (16x16 blocks -> candidate cells), built
#	once from WorldGrid.rail_cells (what world generation stamped) plus the
#	edit overlay, and kept current by notify_tile_edited().
# ============================================================

const SHEET_PATH := "res://assets/sprites/rails/rails_hd.png"
const HD := 3.0
const CELL_W := 16
const CELL_H := 24			# the sheet cell is taller than a tile: ramps poke up
const TOP_PAD := 8			# rows of sheet cell above the tile square
const BLOCK := 16
const MARGIN := 2			# tiles drawn past the screen edge

# Sheet layout: row per kind, column per shape (see make_rail_art.py).
const ROW_TRACK := 0
const ROW_RUSTED := 1
const ROW_BOOST_E := 2
const ROW_BOOST_W := 3
const ROW_BRAKE := 4
const ROW_BUMPER := 5
const COL_CAP_W := 3
const COL_CAP_E := 4

var world: WorldData = null
var _sheet: Texture2D = null
var _index: Dictionary = {}		# Vector2i block -> PackedInt32Array [x, z, ...]
# Vector2i block -> Array of [dest Rect2, src Rect2, modulate Color] draw
# commands, built the first time a block is drawn and dropped when an edit
# touches it or a neighbour (end caps and bumpers read the next column).
var _cmds: Dictionary = {}
var _drawn_rect: Rect2i = Rect2i()
var _dirty: bool = true
var _edits_seen: int = 0
var _get: Callable
var drawn_cells: int = 0		# stats for the debug overlay and the probe


func setup(world_ref: WorldData, renderer: CanvasItem) -> void:
	world = world_ref
	_get = func(x: int, z: int) -> int: return world.get_tile(x, 0, z)
	if renderer != null and renderer.material != null:
		material = renderer.material
	_sheet = _load_sheet()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rebuild_index()


# HD art is minified on screen at every zoom the game allows (3 texels per
# world px, zoom 0.7-2.5), so it needs mipmaps; building them here keeps the
# import settings untouched.
static func _load_sheet() -> Texture2D:
	if not ResourceLoader.exists(SHEET_PATH):
		return null
	var tex: Texture2D = load(SHEET_PATH) as Texture2D
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null:
		return tex
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func rebuild_index() -> void:
	_index.clear()
	_cmds.clear()
	if world == null:
		return
	var cells: PackedInt32Array = world.grid.rail_cells
	for i in range(0, cells.size(), 2):
		_add(cells[i], cells[i + 1])
	for key: Variant in world.edits.keys():
		var c: Vector3i = key
		if Constants.is_rail(int(world.edits[key])):
			_add(c.x, c.z)
	_edits_seen = world.edits.size()
	_dirty = true


func _add(x: int, z: int) -> void:
	var key := Vector2i(floori(float(x) / BLOCK), floori(float(z) / BLOCK))
	var held: Variant = _index.get(key)
	var arr: PackedInt32Array = held if held != null else PackedInt32Array()
	for i in range(0, arr.size(), 2):
		if arr[i] == x and arr[i + 1] == z:
			return
	arr.append(x)
	arr.append(z)
	_index[key] = arr


# main.gd calls this beside WorldRenderer.notify_tile_edited().
func notify_tile_edited(cell: Vector3i) -> void:
	if world != null and Constants.is_rail(world.get_tile(cell.x, 0, cell.z)):
		_add(cell.x, cell.z)
	_invalidate(cell.x, cell.z)
	_dirty = true


func _invalidate(x: int, z: int) -> void:
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			_cmds.erase(Vector2i(floori(float(x + dx) / BLOCK), floori(float(z + dz) / BLOCK)))


func _process(_delta: float) -> void:
	if world == null:
		return
	# Edits made by something other than main.gd (a load, a probe) still show.
	if world.edits.size() != _edits_seen:
		if world.edits.size() < _edits_seen:
			rebuild_index()
		else:
			var keys: Array = world.edits.keys()
			for i in range(_edits_seen, keys.size()):
				var c: Vector3i = keys[i]
				if Constants.is_rail(int(world.edits[c])):
					_add(c.x, c.z)
				_invalidate(c.x, c.z)
			_edits_seen = world.edits.size()
			_dirty = true
	var rect: Rect2i = _visible_tiles()
	if _dirty or rect != _drawn_rect:
		_drawn_rect = rect
		_dirty = false
		queue_redraw()


func _visible_tiles() -> Rect2i:
	var vp := get_viewport()
	var cam: Camera2D = vp.get_camera_2d() if vp != null else null
	if cam == null:
		return Rect2i(-32, 0, 64, 64)
	var half: Vector2 = vp.get_visible_rect().size * 0.5 / cam.zoom
	var center: Vector2 = cam.get_screen_center_position()
	var a: Vector2i = Constants.screen_to_tile(center - half)
	var b: Vector2i = Constants.screen_to_tile(center + half)
	var x0: int = mini(a.x, b.x) - MARGIN
	var x1: int = maxi(a.x, b.x) + MARGIN
	var z0: int = mini(a.y, b.y) - MARGIN
	var z1: int = maxi(a.y, b.y) + MARGIN
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)


func _draw() -> void:
	drawn_cells = 0
	if world == null:
		return
	var r: Rect2i = _drawn_rect
	var bx0: int = floori(float(r.position.x) / BLOCK)
	var bx1: int = floori(float(r.end.x) / BLOCK)
	var bz0: int = floori(float(r.position.y) / BLOCK)
	var bz1: int = floori(float(r.end.y) / BLOCK)
	for bz in range(bz0, bz1 + 1):
		for bx in range(bx0, bx1 + 1):
			var key := Vector2i(bx, bz)
			if not _index.has(key):
				continue
			var held: Variant = _cmds.get(key)
			if held == null:
				held = _build_cmds(key)
				_cmds[key] = held
			var cmds: Array = held
			for cmd: Array in cmds:
				if _sheet != null:
					draw_texture_rect_region(_sheet, cmd[0], cmd[1], cmd[2])
				else:
					_draw_fallback(cmd[3], cmd[4], cmd[5])
				drawn_cells += 1


# Every rail of one block as ready-to-issue draw commands.
func _build_cmds(key: Vector2i) -> Array:
	var out: Array = []
	var arr: PackedInt32Array = _index[key]
	for i in range(0, arr.size(), 2):
		var x: int = arr[i]
		var z: int = arr[i + 1]
		var t: int = world.get_tile(x, 0, z)
		if Constants.is_rail(t):
			_cell_cmds(x, z, t, out)
	return out


func _cell_cmds(x: int, z: int, t: int, out: Array) -> void:
	var dest := Rect2(Vector2(float(x * CELL_W), float(-z * Constants.TILE_H - TOP_PAD)), Vector2(CELL_W, CELL_H))
	# With the world shader shared, light comes from the shader; without it
	# (headless) the depth shade is baked into the modulate, like the mesh does.
	var shade: Color = Color.WHITE if material != null else Constants.tile_shade(z)
	var row: int = ROW_TRACK
	var col: int = RailShapes.shape(t)
	match RailShapes.special(t):
		"boost_e":
			row = ROW_BOOST_E
		"boost_w":
			row = ROW_BOOST_W
		"brake":
			row = ROW_BRAKE
		"bumper":
			row = ROW_BUMPER
			var west: bool = RailShapes.connected(_get, x, z, t, false)
			var east: bool = RailShapes.connected(_get, x, z, t, true)
			col = 1 if (east and not west) else 0
		_:
			if RailShapes.group(t) == RailShapes.Group.RUSTED:
				row = ROW_RUSTED
	out.append([dest, _src(row, col), shade, x, z, t])
	if RailShapes.special(t) == "bumper":
		return
	# End chocks where a rail has nothing to join.
	var cap_row: int = ROW_RUSTED if row == ROW_RUSTED else ROW_TRACK
	if not RailShapes.connected(_get, x, z, t, false):
		var lift: float = RailShapes.left_edge(t) - RailShapes.RAIL_TOP
		out.append([Rect2(dest.position - Vector2(0.0, lift), dest.size), _src(cap_row, COL_CAP_W), shade, x, z, t])
	if not RailShapes.connected(_get, x, z, t, true):
		var lift_e: float = RailShapes.right_edge(t) - RailShapes.RAIL_TOP
		out.append([Rect2(dest.position - Vector2(0.0, lift_e), dest.size), _src(cap_row, COL_CAP_E), shade, x, z, t])


func _src(row: int, col: int) -> Rect2:
	return Rect2(float(col) * CELL_W * HD, float(row) * CELL_H * HD, CELL_W * HD, CELL_H * HD)


# No art installed: a plain rail line, so track is never invisible.
func _draw_fallback(x: int, z: int, t: int) -> void:
	var bottom: float = -float(z - 1) * Constants.TILE_H
	var a := Vector2(float(x * CELL_W), bottom - RailShapes.left_edge(t))
	var b := Vector2(float((x + 1) * CELL_W), bottom - RailShapes.right_edge(t))
	draw_line(a + Vector2(0, 2), b + Vector2(0, 2), Color(0.30, 0.20, 0.12), 2.0)
	draw_line(a, b, Constants.top_color(t), 1.5)
