extends Control

# ============================================================
#	World Map (task 51)
# ============================================================
# Press [M] to open. The map is a downsampled Image of the world: 1 pixel per
# tile, coloured by solid / air / surface. Right-click a spot and "Teleport
# here" warps the player to that world coordinate.
#
# The map is built on demand from WorldData, so it always reflects the world
# the player is standing in — dug caves, placed blocks and all.

signal closed

const SAMPLE_STEP := 4        # sample every Nth tile to keep the image small

var _world: WorldData = null
var _player: Node = null

var _texture_rect: TextureRect
var _image: Image
var _texture: ImageTexture
var _popup: PopupMenu
var _teleport_tile: Vector2i = Vector2i.ZERO
var _rebuild_iw: int = 0
var _rebuild_ih: int = 0
var _rebuild_i: int = 0
var _rebuild_j: int = 0
var _rebuilding: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	_texture_rect = TextureRect.new()
	_texture_rect.set_anchors_preset(Control.PRESET_CENTER)
	_texture_rect.position = Vector2(-256, -192)
	_texture_rect.size = Vector2(512, 384)
	_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_texture_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_texture_rect.gui_input.connect(_on_rect_gui_input)
	add_child(_texture_rect)

	_popup = PopupMenu.new()
	_popup.add_item("Teleport here", 0)
	_popup.connect("id_pressed", _on_popup_id_pressed)
	add_child(_popup)


func setup(w: WorldData, p: Node) -> void:
	_world = w
	_player = p
	_rebuild_image()


func open() -> void:
	if _world == null:
		return
	print("[MAP] before generation")
	_rebuild_image()
	print("[MAP] after generation")
	visible = true
	get_tree().paused = true
	print("[MAP] visible/paused")


func close() -> void:
	visible = false
	if _popup != null and _popup.visible:
		_popup.hide()
	get_tree().paused = false
	closed.emit()


func _rebuild_image() -> void:
	if _world == null:
		return
	var w: int = _world.width
	var d: int = _world.depth
	# Downsample so the image fits the TextureRect.
	var iw: int = maxi(1, w / SAMPLE_STEP)
	var ih: int = maxi(1, d / SAMPLE_STEP)
	_image = Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	_rebuild_iw = iw
	_rebuild_ih = ih
	_rebuild_i = 0
	_rebuild_j = 0
	_rebuilding = true
	print("[MAP] generation started chunked %dx%d" % [iw, ih])


func _tile_color(tile: int, x: int, z: int) -> Color:
	if tile == Constants.T_AIR:
		# Air is dark; the surface band reads as the sky above the ground.
		return Color(0.05, 0.06, 0.10, 1.0)
	if tile == Constants.T_BEDROCK:
		return Color(0.18, 0.10, 0.08, 1.0)
	if Constants.is_solid(tile):
		# Surface tiles get a warmer tint so the top of the world reads as land.
		var surf: int = _world.get_surface_z(x, 0)
		if z >= surf:
			return Color(0.35, 0.30, 0.18, 1.0)
		return Color(0.22, 0.22, 0.25, 1.0)
	# Non-solid decorative tiles (torch, mushroom, etc.) render as a faint glow.
	return Color(0.5, 0.45, 0.2, 0.5)


func _process(_delta: float) -> void:
	if not _rebuilding or _world == null or _image == null:
		return
	var rows: int = 0
	while _rebuilding and rows < 32 and _rebuild_i < _rebuild_iw:
		var x: int = _world.min_x + _rebuild_i * SAMPLE_STEP
		var j: int = _rebuild_j
		while j < _rebuild_ih:
			var z: int = j * SAMPLE_STEP
			var tile: int = _world.get_tile(x, 0, z)
			_image.set_pixel(_rebuild_i, j, _tile_color(tile, x, z))
			j += 1
			rows += 1
			if rows >= 32:
				break
		if j >= _rebuild_ih:
			_rebuild_i += 1
			_rebuild_j = 0
		else:
			_rebuild_j = j
	if _rebuild_i >= _rebuild_iw and _rebuilding:
		_rebuilding = false
		_texture = ImageTexture.create_from_image(_image)
		_texture_rect.texture = _texture
		print("[MAP] generation complete")
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			# The texture rect is centred; map the click back to world coords.
			var local: Vector2 = mb.position - _texture_rect.position
			var iw: int = _image.get_width() if _image != null else 1
			var ih: int = _image.get_height() if _image != null else 1
			var i: int = int(floor(local.x / maxf(_texture_rect.size.x, 1.0) * iw))
			var j: int = int(floor(local.y / maxf(_texture_rect.size.y, 1.0) * ih))
			i = clampi(i, 0, maxi(0, iw - 1))
			j = clampi(j, 0, maxi(0, ih - 1))
			var wx: int = _world.min_x + i * SAMPLE_STEP
			var wz: int = j * SAMPLE_STEP
			_teleport_tile = Vector2i(wx, wz)
			_popup.set_position(mb.global_position)
			_popup.show()
			get_viewport().set_input_as_handled()


func _on_popup_id_pressed(id: int) -> void:
	if id != 0:
		return
	if _player == null or _world == null:
		return
	# The player's origin is at its feet, so the stand level is one above the
	# top solid tile — the same resolution _build_player() uses.
	var ground: int = _world.get_top_solid_z(_teleport_tile.x, 0)
	var body_z: int = ground
	while body_z + 1 < _world.depth and not _spawn_column_clear(_teleport_tile.x, body_z):
		body_z += 1
	# set_tile_pos is the player's own API for exactly this.
	if _player.has_method("set_tile_pos"):
		_player.set_tile_pos(Vector2(float(_teleport_tile.x), float(body_z)))
	close()


func _spawn_column_clear(x: int, body_z: int) -> bool:
	if _world == null:
		return true
	if Constants.is_solid(_world.get_tile(x, 0, body_z)):
		return false
	for k in 3:
		if Constants.is_solid(_world.get_tile(x, 0, body_z + k)):
			return false
	return true
