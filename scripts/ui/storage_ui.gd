class_name StorageUI
extends Control

# Chest storage UI. Shows a chest's stored stacks on top and the player's
# inventory below. Items move Terraria-style: click picks a stack up onto the
# cursor, click again puts it down (merge or swap).
#
# main.gd owns this node and decides when it is visible. The chest cell and
# world are passed in via setup(); all reads/writes go through
# WorldData.chest_contents_at() so contents persist across save/load.

signal closed

const SLOT_SIZE := Hotbar.SLOT_SIZE
const GAP := Hotbar.GAP
const STEP := SLOT_SIZE + GAP
const ORIGIN := Hotbar.ORIGIN
const CHEST_COLUMNS := 10
const CHEST_ROWS := 4
const CHEST_SIZE := CHEST_COLUMNS * CHEST_ROWS

# Player inventory block below the chest grid.
const PLAYER_ORIGIN_Y := float(CHEST_ROWS + 2) * STEP

var player: VortexPlayer = null
var world: WorldData = null
var chest_cell: Vector3i = Vector3i.ZERO

var _chest_cells: Array[InvCell] = []
var _hot_cells: Array[InvCell] = []
var _grid_cells: Array[InvCell] = []
var _held: Variant = null
var _held_area: int = 0		# 0 = chest, 1 = hotbar, 2 = inventory
var _held_index: int = 0

var _cursor_icon: TextureRect
var _cursor_count: Label
var _close_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = UITheme.theme()
	_build()
	resized.connect(_layout)
	_layout()


func setup(player_ref: VortexPlayer, world_ref: WorldData, cell: Vector3i) -> void:
	player = player_ref
	world = world_ref
	chest_cell = cell
	refresh()


func has_held() -> bool:
	return _held != null


func _on_cell_pressed(cell: InvCell, button: int) -> void:
	match button:
		MOUSE_BUTTON_LEFT:
			_on_left_pressed(cell)
		MOUSE_BUTTON_RIGHT:
			_on_right_pressed(cell)


func _on_left_pressed(slot: InvCell) -> void:
	var stack: Variant = _read_stack(slot)
	if _held == null:
		if stack == null:
			return
		_take_from(slot)
		return
	# Clicking the slot it came from puts the held stack back.
	if _same_slot(slot):
		_return_held()
		return
	var leftover: Variant = _place_in(slot, _held)
	_held = leftover
	if leftover != null:
		_held_area = slot.area
		_held_index = slot.index
	_update_cursor()
	refresh()


func _on_right_pressed(slot: InvCell) -> void:
	var stack: Variant = _read_stack(slot)
	if stack == null:
		return
	var count: int = int(stack.get("count", 1))
	if count <= 1:
		return
	if _held == null:
		var one: Dictionary = {"item_id": str(stack.get("item_id", "")), "count": 1}
		var leftover: Variant = _place_in(slot, one)
		if leftover == null:
			stack["count"] = count - 1
			_write_stack(slot, stack)
			refresh()
		return
	# Held stack: drop one unit.
	var held: Dictionary = _held
	var have: int = int(held.get("count", 0))
	if have <= 0:
		return
	var target: Variant = _read_stack(slot)
	if target != null and str((target as Dictionary).get("item_id", "")) != str(held.get("item_id", "")):
		return
	var one: Dictionary = {"item_id": str(held.get("item_id", "")), "count": 1}
	var leftover: Variant = _place_in(slot, one)
	if leftover == null:
		if have <= 1:
			_held = null
		else:
			held["count"] = have - 1
			_held = held
		_update_cursor()
		refresh()


func _read_stack(slot: InvCell) -> Variant:
	match slot.area:
		0: return world.chest_contents_at(chest_cell)[slot.index] if slot.index < world.chest_contents_at(chest_cell).size() else null
		1: return player.inventory.get_slot(PlayerInventory.AREA_HOTBAR, slot.index)
		2: return player.inventory.get_slot(PlayerInventory.AREA_INV, slot.index)
	return null


func _write_stack(slot: InvCell, data: Variant) -> void:
	match slot.area:
		0:
			var contents: Array = world.chest_contents_at(chest_cell).duplicate()
			if data == null:
				if slot.index < contents.size():
					contents.remove_at(slot.index)
			else:
				while contents.size() <= slot.index:
					contents.append(null)
				contents[slot.index] = data
			world.set_chest_contents_at(chest_cell, contents)
		1: player.inventory.set_slot(PlayerInventory.AREA_HOTBAR, slot.index, data)
		2: player.inventory.set_slot(PlayerInventory.AREA_INV, slot.index, data)


func _same_slot(slot: InvCell) -> bool:
	return slot.area == _held_area and slot.index == _held_index


func _take_from(slot: InvCell) -> void:
	var stack: Variant = _read_stack(slot)
	if stack == null:
		return
	_write_stack(slot, null)
	_set_held(stack, slot.area, slot.index)


func _place_in(slot: InvCell, stack: Variant) -> Variant:
	var target: Variant = _read_stack(slot)
	if target != null and str((target as Dictionary).get("item_id", "")) == str((stack as Dictionary).get("item_id", "")):
		# Merge into existing stack.
		var def: ItemDef = ItemRegistry.get_item(str((stack as Dictionary).get("item_id", "")))
		var max_stack: int = int(def.stack_size) if def != null else 999
		var room: int = max_stack - int((target as Dictionary).get("count", 0))
		var have: int = int((stack as Dictionary).get("count", 0))
		if room <= 0:
			return stack
		var move: int = mini(have, room)
		(target as Dictionary)["count"] = int((target as Dictionary).get("count", 0)) + move
		_write_stack(slot, target)
		stack["count"] = have - move
		return stack if stack["count"] > 0 else null
	# Swap: put held into slot, return what was there.
	var old: Variant = _read_stack(slot)
	_write_stack(slot, stack)
	return old


func _set_held(stack: Variant, area: int, index: int) -> void:
	_held = stack
	_held_area = area
	_held_index = index
	_update_cursor()
	refresh()


func _return_held() -> void:
	if _held == null:
		return
	var slot: InvCell = _cell_at(_held_area, _held_index)
	if slot != null:
		_write_stack(slot, _held)
	_held = null
	_update_cursor()
	refresh()


func _cell_at(area: int, index: int) -> InvCell:
	match area:
		0:
			if index < _chest_cells.size():
				return _chest_cells[index]
		1:
			if index < _hot_cells.size():
				return _hot_cells[index]
		2:
			if index < _grid_cells.size():
				return _grid_cells[index]
	return null


func _update_cursor() -> void:
	var holding: bool = _held != null
	if _cursor_icon == null:
		return
	_cursor_icon.visible = holding
	_cursor_count.visible = holding
	if not holding:
		return
	var stack: Dictionary = _held
	var id: String = str(stack.get("item_id", ""))
	_cursor_icon.texture = ItemRegistry.icon(id)
	var n: int = int(stack.get("count", 0))
	_cursor_count.text = str(n) if n > 1 else ""
	var p: Vector2 = get_global_mouse_position()
	_cursor_icon.position = p + Vector2(10.0, 10.0)
	_cursor_count.position = p + Vector2(12.0, 34.0)


func _process(_delta: float) -> void:
	if not visible:
		return
	var p: Vector2 = get_global_mouse_position()
	if _held != null and _cursor_icon != null:
		_cursor_icon.position = p + Vector2(10.0, 10.0)
		_cursor_count.position = p + Vector2(12.0, 34.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _held != null:
		_return_held()
		get_viewport().set_input_as_handled()
		return
	close()
	get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	refresh()
	if AudioManager != null:
		AudioManager.play_sfx_2d("inventory_open")


func close() -> void:
	if cancel_held():
		return
	visible = false
	closed.emit()
	if AudioManager != null:
		AudioManager.play_sfx_2d("inventory_close")


func cancel_held() -> bool:
	if _held == null:
		return false
	_return_held()
	return true


func refresh() -> void:
	if player == null or world == null:
		return
	var contents: Array = world.chest_contents_at(chest_cell)
	for i in range(_chest_cells.size()):
		var data: Variant = contents[i] if i < contents.size() else null
		_chest_cells[i].set_stack(data)
	for i in range(_hot_cells.size()):
		_hot_cells[i].set_stack(player.inventory.get_slot(PlayerInventory.AREA_HOTBAR, i))
	for i in range(_grid_cells.size()):
		_grid_cells[i].set_stack(player.inventory.get_slot(PlayerInventory.AREA_INV, i) if i < PlayerInventory.INV_SIZE else null)


func _build() -> void:
	# ---- chest grid ----
	var grid := Control.new()
	grid.name = "ChestGrid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.position = ORIGIN
	grid.size = Vector2(float(CHEST_COLUMNS) * STEP - GAP, float(CHEST_ROWS) * STEP - GAP)
	add_child(grid)

	var title := UITheme.make_label("Chest", 18, UITheme.TEXT)
	title.position = ORIGIN + Vector2(2.0, -26.0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)

	for i in range(CHEST_SIZE):
		var cell := _make_cell(0, i)
		cell.position = Vector2(float(i % CHEST_COLUMNS) * STEP, float(floori(float(i) / float(CHEST_COLUMNS))) * STEP)
		grid.add_child(cell)
		_chest_cells.append(cell)

	# ---- player inventory below ----
	var player_title := UITheme.make_label("Inventory", 16, UITheme.TEXT)
	player_title.position = ORIGIN + Vector2(2.0, PLAYER_ORIGIN_Y - 2.0)
	player_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(player_title)

	# Hotbar row
	for i in range(PlayerInventory.HOTBAR_SIZE):
		var cell := _make_cell(1, i)
		cell.position = Vector2(float(i) * STEP, PLAYER_ORIGIN_Y)
		add_child(cell)
		_hot_cells.append(cell)

	# Storage rows (4 rows of 10)
	for i in range(PlayerInventory.INV_SIZE):
		var cell := _make_cell(2, i)
		var row: float = floori(float(i) / float(PlayerInventory.HOTBAR_SIZE))
		var col: float = float(i % PlayerInventory.HOTBAR_SIZE)
		cell.position = Vector2(col * STEP, PLAYER_ORIGIN_Y + STEP + (row - 1.0) * STEP)
		add_child(cell)
		_grid_cells.append(cell)

	# Close button
	_close_button = Button.new()
	_close_button.text = "Close"
	_close_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_close_button.offset_right = -18.0
	_close_button.offset_bottom = -14.0
	_close_button.custom_minimum_size = Vector2(80.0, 28.0)
	UITheme.style_button(_close_button, 12)
	_close_button.pressed.connect(close)
	add_child(_close_button)

	_build_cursor()


func _make_cell(area: int, index: int) -> InvCell:
	var cell := InvCell.new(SLOT_SIZE, UITheme.SLOT_TINT_STORAGE, true)
	cell.area = area
	cell.index = index
	cell.pressed.connect(_on_cell_pressed)
	return cell


func _layout() -> void:
	pass


func _build_cursor() -> void:
	_cursor_icon = UITheme.make_icon("", 40.0)
	_cursor_icon.name = "HeldCursor"
	_cursor_icon.texture = null
	_cursor_icon.size = Vector2(40.0, 40.0)
	_cursor_icon.visible = false
	add_child(_cursor_icon)

	_cursor_count = UITheme.make_label("", 15, UITheme.TEXT)
	_cursor_count.name = "HeldCursorCount"
	_cursor_count.size = Vector2(40.0, 20.0)
	_cursor_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_count.visible = false
	add_child(_cursor_count)
