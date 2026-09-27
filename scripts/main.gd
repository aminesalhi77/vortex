extends Node2D

const WORLD_SEED := 20260227

var heightmap: Heightmap
var world_renderer: WorldRenderer
var tree_layer: TreeLayer
var entities_root: Node2D
var player: VortexPlayer
var hover_overlay: HoverOverlay
var hud_label: Label
var selector_label: Label
var coord_label: Label

var selected_tile: int = Constants.T_GRASS
var hover_cell: Vector2i = Vector2i(-9999, -9999)

const TILE_PALETTE := [
	Constants.T_GRASS, Constants.T_DIRT, Constants.T_STONE,
	Constants.T_SAND, Constants.T_WOOD, Constants.T_COPPER,
	Constants.T_IRON, Constants.T_ROCK, Constants.T_SNOW, Constants.T_ROAD,
]


func _ready() -> void:
	RenderingServer.set_default_clear_color(Constants.SKY_COLOR)
	_generate_world()
	_build_renderer()
	_build_entities()
	_build_player()
	_build_hover_overlay()
	_build_hud()
	print("[Vortex] world ready — %dx%d" % [Constants.MAP_W, Constants.MAP_H])


func _process(_delta: float) -> void:
	_update_hover()


func _generate_world() -> void:
	heightmap = Heightmap.new(Constants.MAP_W, Constants.MAP_H, WORLD_SEED)


func _build_renderer() -> void:
	world_renderer = WorldRenderer.new()
	world_renderer.name = "WorldRenderer"
	world_renderer.z_index = -10
	add_child(world_renderer)
	world_renderer.setup(heightmap)


func _build_entities() -> void:
	entities_root = Node2D.new()
	entities_root.name = "Entities"
	entities_root.y_sort_enabled = true
	add_child(entities_root)

	tree_layer = TreeLayer.new()
	tree_layer.name = "TreeLayer"
	tree_layer.setup(heightmap, WORLD_SEED)
	add_child(tree_layer)

	for t in tree_layer.trees:
		if is_instance_valid(t):
			t.reparent(entities_root)
	tree_layer.trees.clear()


func _build_player() -> void:
	var spawn_cell := heightmap.find_spawn()
	var sh := heightmap.get_height(spawn_cell.x, spawn_cell.y)
	var spawn_pos := Constants.iso_to_screen(spawn_cell.x, spawn_cell.y, sh)

	player = VortexPlayer.new()
	player.name = "Player"
	player.position = spawn_pos
	entities_root.add_child(player)


func _build_hover_overlay() -> void:
	hover_overlay = HoverOverlay.new()
	hover_overlay.name = "HoverOverlay"
	hover_overlay.z_index = 100
	add_child(hover_overlay)
	hover_overlay.setup(heightmap)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	hud_label = _make_hud_label(Vector2(16, 12), 14)
	canvas.add_child(hud_label)
	selector_label = _make_hud_label(Vector2(16, 36), 14)
	canvas.add_child(selector_label)
	coord_label = _make_hud_label(Vector2(16, 60), 13)
	canvas.add_child(coord_label)

	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(_update_hud)
	add_child(timer)


func _make_hud_label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	return l


func _update_hud() -> void:
	if player == null:
		return
	hud_label.text = "Vortex  |	 FPS: %d" % Engine.get_frames_per_second()
	var tile_name := "?"
	if Constants.has_palette(selected_tile):
		tile_name = _tile_display_name(selected_tile)
	selector_label.text = "Selected: %s	 |	[1-9,0] switch	[Q/E] cycle	 [LMB] dig	[RMB] place" % tile_name
	if hover_cell.x > -1000:
		var t := heightmap.get_tile(hover_cell.x, hover_cell.y)
		var h := heightmap.get_height(hover_cell.x, hover_cell.y)
		coord_label.text = "Cell: (%d, %d)	height: %d	tile: %s" % [hover_cell.x, hover_cell.y, h, _tile_display_name(t)]
	else:
		coord_label.text = ""


func _tile_display_name(t: int) -> String:
	match t:
		Constants.T_AIR: return "Air"
		Constants.T_GRASS: return "Grass"
		Constants.T_DIRT: return "Dirt"
		Constants.T_STONE: return "Stone"
		Constants.T_SAND: return "Sand"
		Constants.T_WOOD: return "Wood"
		Constants.T_LEAVES: return "Leaves"
		Constants.T_WATER: return "Water"
		Constants.T_COPPER: return "Copper"
		Constants.T_IRON: return "Iron"
		Constants.T_ROCK: return "Rock"
		Constants.T_SNOW: return "Snow"
		Constants.T_ROAD: return "Road"
	return "Unknown"


func _update_hover() -> void:
	if world_renderer == null:
		return
	var world_mouse := get_global_mouse_position()
	hover_cell = world_renderer.pick_cell(world_mouse)
	if hover_overlay != null:
		hover_overlay.set_cell(hover_cell, selected_tile)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dig_at(hover_cell)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_place_at(hover_cell)
		return

	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_1: _select_by_index(0)
			KEY_2: _select_by_index(1)
			KEY_3: _select_by_index(2)
			KEY_4: _select_by_index(3)
			KEY_5: _select_by_index(4)
			KEY_6: _select_by_index(5)
			KEY_7: _select_by_index(6)
			KEY_8: _select_by_index(7)
			KEY_9: _select_by_index(8)
			KEY_0: _select_by_index(9)
			KEY_Q: _cycle(-1)
			KEY_E: _cycle(1)


func _select_by_index(i: int) -> void:
	if i < 0 or i >= TILE_PALETTE.size():
		return
	selected_tile = TILE_PALETTE[i]


func _cycle(dir: int) -> void:
	var idx := TILE_PALETTE.find(selected_tile)
	if idx < 0:
		idx = 0
	idx = (idx + dir + TILE_PALETTE.size()) % TILE_PALETTE.size()
	selected_tile = TILE_PALETTE[idx]


func _dig_at(cell: Vector2i) -> void:
	if cell.x < -1000: return
	if not heightmap.in_bounds(cell.x, cell.y): return
	var t := heightmap.get_tile(cell.x, cell.y)
	if t == Constants.T_AIR: return
	if not Constants.is_breakable(t): return
	heightmap.set_tile(cell.x, cell.y, Constants.T_AIR)
	var h := heightmap.get_height(cell.x, cell.y)
	heightmap.set_height(cell.x, cell.y, maxi(Constants.MIN_HEIGHT, h - 1))
	world_renderer.redraw_all()


func _place_at(cell: Vector2i) -> void:
	if cell.x < -1000: return
	if not heightmap.in_bounds(cell.x, cell.y): return
	var t := heightmap.get_tile(cell.x, cell.y)
	if t != Constants.T_AIR: return
	heightmap.set_tile(cell.x, cell.y, selected_tile)
	var avg_h := 0
	var count := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0: continue
			if not heightmap.in_bounds(cell.x + dx, cell.y + dy): continue
			avg_h += heightmap.get_height(cell.x + dx, cell.y + dy)
			count += 1
	if count > 0:
		avg_h = int(float(avg_h) / float(count))
	heightmap.set_height(cell.x, cell.y, avg_h)
	world_renderer.redraw_all()