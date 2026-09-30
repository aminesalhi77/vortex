extends Node2D

# ============================================================
#	Vortex — main scene (infinite world)
# ============================================================

const WORLD_SEED := 20260227
const DROPPED_ITEM_SCENE := preload("res://scenes/entities/dropped_item.tscn")
const CHEST_SCENE := preload("res://scenes/entities/treasure_chest.tscn")
const CHEST_SCAN_INTERVAL := 30
const CHEST_SCAN_RADIUS := 20
const CHEST_DESPAWN_RADIUS := 40
const INVENTORY_UI_SCENE := "res://scenes/ui/inventory_ui.tscn"
const CRAFTING_UI_SCENE := "res://scenes/ui/crafting_ui.tscn"
const ZOOM_REDRAW_DELAY := 0.2

var world: WorldData
var chunk_manager: ChunkManager
var world_renderer: WorldRenderer
var tree_layer: TreeLayer
var entities_root: Node2D
var player: VortexPlayer
var hover_overlay: HoverOverlay
var inventory_ui: Control
var crafting_ui: Control
var hud_label: Label
var selector_label: Label
var coord_label: Label

var selected_tile: int = Constants.T_GRASS
var hover_cell: Vector3i = Vector3i(-9999, -9999, -9999)

var _zoom_timer: Timer
var _chest_tick: int = 0
var _chests: Dictionary = {}	# Vector3i cell → TreasureChest node

const TILE_PALETTE := [
	Constants.T_GRASS, Constants.T_DIRT, Constants.T_STONE,
	Constants.T_SAND, Constants.T_WOOD, Constants.T_COPPER,
	Constants.T_IRON, Constants.T_ROCK, Constants.T_SNOW,
	Constants.T_ROAD, Constants.T_GRAVEL, Constants.T_GOLD,
	Constants.T_CRYSTAL, Constants.T_OBSIDIAN,
	# Cave blocks. T_LAVA and T_BEDROCK stay out: both are unbreakable.
	Constants.T_MOSS_STONE, Constants.T_DARK_STONE, Constants.T_DEEP_STONE,
	Constants.T_CAVE_GRAVEL, Constants.T_GLOW_MUSHROOM, Constants.T_CRYSTAL_FORMATION,
]


func _ready() -> void:
	RenderingServer.set_default_clear_color(Constants.SKY_COLOR)

	print("[Vortex] initializing infinite world...")
	var t0 := Time.get_ticks_msec()
	world = WorldData.new(WORLD_SEED)
	var t1 := Time.get_ticks_msec()
	print("[Vortex] world ready in %d ms" % (t1 - t0))

	chunk_manager = ChunkManager.new(world)

	_build_renderer()
	_build_entities()
	_build_player()
	_build_hover_overlay()
	_build_hud()

	_update_chunks()
	_sync_view_z()

	print("[Vortex] boot complete")


func _process(_delta: float) -> void:
	_update_chunks()
	_sync_view_z()
	_update_hover()
	if tree_layer != null:
		tree_layer.update()
	_chest_tick += 1
	if _chest_tick % CHEST_SCAN_INTERVAL == 0:
		_spawn_treasure_chests_near_player()


# ============================================================
#	Build
# ============================================================

func _build_renderer() -> void:
	world_renderer = WorldRenderer.new()
	world_renderer.name = "WorldRenderer"
	world_renderer.z_index = -10
	add_child(world_renderer)
	world_renderer.setup(world, chunk_manager)


func _build_entities() -> void:
	entities_root = Node2D.new()
	entities_root.name = "Entities"
	entities_root.y_sort_enabled = true
	add_child(entities_root)

	tree_layer = TreeLayer.new()
	tree_layer.name = "TreeLayer"
	tree_layer.setup(world, chunk_manager, entities_root, WORLD_SEED)
	add_child(tree_layer)


func _build_player() -> void:
	var spawn: Vector3i = world.find_spawn()
	var spawn_screen := Constants.iso_to_screen(spawn.x, spawn.y, spawn.z)
	print("[Vortex] spawn at (%d, %d, %d)" % [spawn.x, spawn.y, spawn.z])

	player = VortexPlayer.new()
	player.name = "Player"
	player.world = world
	player.set_tile_pos(Vector2(float(spawn.x), float(spawn.y)))
	player.current_z = spawn.z
	player.inventory_toggle_requested.connect(_on_inventory_toggle_requested)
	player.crafting_toggle_requested.connect(_on_crafting_toggle_requested)
	player.drop_requested.connect(_on_drop_requested)
	player.zoom_changed.connect(_on_zoom_changed)
	entities_root.add_child(player)


func _build_hover_overlay() -> void:
	hover_overlay = HoverOverlay.new()
	hover_overlay.name = "HoverOverlay"
	hover_overlay.z_index = 100
	add_child(hover_overlay)
	hover_overlay.setup(world)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	hud_label = _make_label(Vector2(16, 12), 14)
	canvas.add_child(hud_label)
	selector_label = _make_label(Vector2(16, 36), 14)
	canvas.add_child(selector_label)
	coord_label = _make_label(Vector2(16, 60), 13)
	canvas.add_child(coord_label)

	inventory_ui = load(INVENTORY_UI_SCENE).instantiate()
	inventory_ui.visible = false
	canvas.add_child(inventory_ui)
	inventory_ui.call("setup", player)

	crafting_ui = load(CRAFTING_UI_SCENE).instantiate()
	crafting_ui.visible = false
	canvas.add_child(crafting_ui)
	crafting_ui.call("setup", player)

	var hotbar := Hotbar.new()
	hotbar.name = "Hotbar"
	canvas.add_child(hotbar)
	hotbar.setup(player)

	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(_update_hud)
	add_child(timer)


func _make_label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	return l


# ============================================================
#	Per-frame updates
# ============================================================

func _update_chunks() -> void:
	if player == null:
		return
	var p := player.get_tile_pos()
	chunk_manager.update(int(floor(p.x)), int(floor(p.y)), player.current_z)


func _sync_view_z() -> void:
	if world_renderer == null or player == null:
		return
	world_renderer.set_view_z(player.current_z, player.is_underground())


func _update_hover() -> void:
	if world_renderer == null:
		return
	var world_mouse := get_global_mouse_position()
	hover_cell = world_renderer.pick_cell(world_mouse)
	if hover_overlay != null:
		hover_overlay.set_cell(hover_cell, selected_tile)


# ============================================================
#	HUD
# ============================================================

func _update_hud() -> void:
	if player == null:
		return
	var fps := Engine.get_frames_per_second()
	var p := player.get_tile_pos()
	hud_label.text = "Vortex | FPS: %d | Pos: (%.1f, %.1f) Z %d | %s" % [
		fps, p.x, p.y, player.current_z, chunk_manager.get_stats()
	]

	var tile_name := _tile_display_name(selected_tile)
	selector_label.text = "Selected: %s | [R] cycle | [E] inventory | [C] craft | [A] drop | [1-0] hotbar | [wheel] zoom | [LMB] dig | [RMB] place" % tile_name

	if hover_cell.x > -1000:
		var t := world.get_tile(hover_cell.x, hover_cell.y, hover_cell.z)
		coord_label.text = "Hover: (%d, %d) Z %d | %s" % [
			hover_cell.x, hover_cell.y, hover_cell.z, _tile_display_name(t)
		]
	else:
		coord_label.text = ""


func _tile_display_name(t: int) -> String:
	return Constants.tile_name(t)


# ============================================================
#	Input
# ============================================================

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_tile"):
		_cycle(1)
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dig_at(hover_cell)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_place_at(hover_cell)


func _cycle(dir: int) -> void:
	var idx := TILE_PALETTE.find(selected_tile)
	if idx < 0:
		idx = 0
	idx = (idx + dir + TILE_PALETTE.size()) % TILE_PALETTE.size()
	selected_tile = TILE_PALETTE[idx]


func _dig_at(cell: Vector3i) -> void:
	if cell.x < -1000:
		return
	var tile: int = world.get_tile(cell.x, cell.y, cell.z)
	if world.dig(cell.x, cell.y, cell.z):
		world_renderer.request_redraw()
		var item_id: String = ItemRegistry.item_for_tile(tile)
		if not item_id.is_empty():
			_spawn_drop(item_id, cell)


func _place_at(cell: Vector3i) -> void:
	if cell.x < -1000:
		return
	if world.place(cell.x, cell.y, cell.z, selected_tile):
		world_renderer.request_redraw()


func _spawn_drop(item_id: String, cell: Vector3i) -> void:
	var item: Node2D = DROPPED_ITEM_SCENE.instantiate()
	entities_root.add_child(item)
	item.call("setup", item_id, 1, cell, world, player)


func _on_inventory_toggle_requested() -> void:
	if inventory_ui == null:
		return
	inventory_ui.visible = not inventory_ui.visible
	if inventory_ui.visible:
		if crafting_ui != null:
			crafting_ui.visible = false
		inventory_ui.call("refresh")


func _on_crafting_toggle_requested() -> void:
	if crafting_ui == null:
		return
	crafting_ui.visible = not crafting_ui.visible
	if crafting_ui.visible:
		if inventory_ui != null:
			inventory_ui.visible = false
		crafting_ui.call("open")


func _on_drop_requested(item_id: String) -> void:
	var tp: Vector2 = player.get_tile_pos()
	var cell := Vector3i(int(floor(tp.x)), int(floor(tp.y)), player.current_z)
	_spawn_drop(item_id, cell)


func _on_zoom_changed() -> void:
	# Zooming out widens the visible rect past the built mesh; the renderer only
	# rebuilds on camera movement, so nudge it once the zoom gesture settles.
	if _zoom_timer == null:
		_zoom_timer = Timer.new()
		_zoom_timer.one_shot = true
		_zoom_timer.wait_time = ZOOM_REDRAW_DELAY
		_zoom_timer.timeout.connect(_on_zoom_redraw_timer)
		add_child(_zoom_timer)
	_zoom_timer.start(ZOOM_REDRAW_DELAY)


func _on_zoom_redraw_timer() -> void:
	if world_renderer != null:
		world_renderer.request_redraw()


# Chests come from the world, not from a hand-placed list: the world answers with
# the chamber chest cells around the player and this keeps one node alive per
# cell. The scan runs on a frame counter because the player has to walk 30 tiles
# to reach a new chamber, and chests further than CHEST_DESPAWN_RADIUS view tiles
# are released again — their opened flag lives in the world, so a return trip
# respawns them in the state they were left in.
func _spawn_treasure_chests_near_player() -> void:
	if world == null or player == null or entities_root == null:
		return

	var tp: Vector2 = player.get_tile_pos()
	var px := int(floor(tp.x))
	var py := int(floor(tp.y))

	var found: Array[Vector3i] = world.treasure_chests_in_region(
		px - CHEST_SCAN_RADIUS, py - CHEST_SCAN_RADIUS,
		px + CHEST_SCAN_RADIUS, py + CHEST_SCAN_RADIUS
	)
	for cell: Vector3i in found:
		if _chests.has(cell):
			continue
		var chest: Node2D = CHEST_SCENE.instantiate()
		chest.call("setup", cell, world, player)
		entities_root.add_child(chest)
		_chests[cell] = chest

	for cell_key: Variant in _chests.keys():
		var cell: Vector3i = cell_key
		var node: Variant = _chests[cell]
		if not is_instance_valid(node):
			_chests.erase(cell)
			continue
		if absi(cell.x - px) > CHEST_DESPAWN_RADIUS or absi(cell.y - py) > CHEST_DESPAWN_RADIUS:
			var live: Node = node
			live.queue_free()
			_chests.erase(cell)