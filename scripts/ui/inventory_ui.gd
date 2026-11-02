class_name InventoryUI
extends Control

# Terraria-style inventory sheet, opened with Escape.
#
# There is no backing panel: the slots sit straight over the world, like
# Terraria's, and their frames follow the "Slot opacity" setting.
#
#	Top-left:	  "Inventory", then a 10 x 5 grid whose top row IS the hotbar
#				  (numbered 1-0, selected slot ringed in gold) and whose four
#				  rows below are the 40 storage slots. The hotbar row sits
#				  exactly where the HUD hotbar (Hotbar.ORIGIN) is, which main.gd
#				  hides while the sheet is open.
#	Right of grid: trash slot, level with the last row.
#	Right edge:	  armor column (head, body, legs, feet) with the total defense
#				  on a shield beside it.
#	Bottom-left:  crafting column — the recipes you can make right now. Click
#				  one to select it (its ingredients appear beside it), click it
#				  again to craft. Mouse wheel scrolls. "All" opens the full
#				  crafting screen.
#	Bottom-right: Settings, which opens the pause menu.
#
# Items move Terraria-style: click picks a stack up onto the cursor, click again
# puts it down (merging or swapping), right click splits, Ctrl+click trashes,
# and a click away from every slot throws the held stack into the world.
# Everything runs at PROCESS_MODE_ALWAYS so it still reacts while the tree is
# paused behind it.

signal toggled(open: bool)
signal settings_scene_requested
signal save_requested
signal quit_to_menu_requested
signal quit_to_desktop_requested
# Emitted when a held stack is released outside the sheet and drops into the
# world. main.gd owns the DroppedItem spawn, so it listens for this.
signal item_dropped(item_id: String, count: int)
# The "All" button beside Crafting: main.gd opens the full crafting screen.
signal crafting_screen_requested

const SLOT_SIZE := Hotbar.SLOT_SIZE
const GAP := Hotbar.GAP
const STEP := SLOT_SIZE + GAP
const ORIGIN := Hotbar.ORIGIN
const GRID_COLUMNS := 10
const STORAGE_ROWS := 4
const EDGE := 20.0

# Equipment column (right edge). Starts below the life/mana icons.
const EQUIP_TOP := 150.0
# Faint silhouettes in the empty equipment slots (head, body, legs, feet).
const EQUIP_GHOSTS := ["iron_helmet", "iron_chestplate", "iron_leggings", "iron_boots"]
const EQUIP_SLOT_NAMES := ["head", "body", "legs", "feet"]
# Accessories pack: the equipment grid's slot size and the gap between groups.
const EQUIP_SLOT := 40.0
const EQUIP_STEP := EQUIP_SLOT + GAP
const EQUIP_GROUP_GAP := 8.0
const EQUIP_COLUMNS := ["dye", "vanity", "equip"]

# Crafting column (bottom-left).
const CRAFT_MAX_VISIBLE := 5
const CRAFT_MAX_INPUTS := 6
const CRAFT_HEADER := 26.0

# Held-stack origins that are not inventory areas.
const AREA_EQUIP := -1
const AREA_TRASH := -2
const AREA_ACC := -3		# accessories pack: _held_origin_index indexes _acc_keys

const FONT_TITLE := 18
const FONT_TIP := 16
const FONT_SMALL := 13

# The held icon is drawn slightly off the mouse tip so it does not sit under
# the cursor arrow, with the count tucked into its bottom-left corner.
const CURSOR_ICON_SIZE := 40.0
const CURSOR_OFFSET := Vector2(10.0, 10.0)
const CURSOR_COUNT_OFFSET := Vector2(12.0, 34.0)
const TOOLTIP_OFFSET := Vector2(18.0, 18.0)

var player: VortexPlayer = null
# The crafting screen, if main.gd hands it over: it owns which stations are in
# reach, and this sheet asks it rather than keeping a second copy of the rule.
var crafting_source: Node = null

var _title: Label
var _hot_cells: Array[InvCell] = []
var _grid_cells: Array[InvCell] = []
var _equip_cells: Array[InvCell] = []
var _acc_cells: Dictionary = {}		# accessories pack: "column/row" -> InvCell
var _acc_keys: Array[String] = []
var _equip_block: Control
var _trash_cell: InvCell
var _trash: Variant = null
var _defense_label: Label

var _craft_block: Control
var _craft_empty: Label
var _recipe_cells: Array[InvCell] = []
var _ingredient_row: Control
var _ingredient_cells: Array[InvCell] = []
var _craft_recipes: Array[Recipe] = []
var _craft_selected_id: String = ""
var _craft_scroll: int = 0
var _craft_visible: int = CRAFT_MAX_VISIBLE

# Every block that counts as "on the inventory": a click with a held stack
# inside one of these is a miss, outside all of them it throws the stack.
var _blocks: Array[Control] = []

var _tooltip: PanelContainer
var _tooltip_label: Label
var _tooltip_kind: Label
var _tooltip_stats: Label
var _tooltip_desc: Label
var _tooltip_hint: Label
var _hover_cell: InvCell = null

var _settings_button: Button
var _pause_menu: PauseMenu

# ============================================================
#	Held stack (the cursor between the two clicks)
# ============================================================
# The stack currently riding the mouse, and where it came from. Held as its own
# copy rather than left in the slot: the slot has to read empty while the item
# is in hand, and the origin is what Escape puts the item back into.
var _held: Variant = null
var _held_area: int = 0
var _held_index: int = 0
var _held_origin_area: int = 0
var _held_origin_index: int = 0

# Drawn icon that follows the mouse while a stack is held.
var _cursor_icon: TextureRect
var _cursor_count: Label


func _ready() -> void:
	# ALWAYS so Escape still closes the sheet while the tree is paused behind it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = UITheme.theme()
	_build()
	resized.connect(_layout)
	_layout()


func setup(player_ref: VortexPlayer) -> void:
	player = player_ref
	if player != null and not player.inventory.changed.is_connected(refresh):
		player.inventory.changed.connect(refresh)
	refresh()


func slot_inventory() -> PlayerInventory:
	if player == null:
		return null
	return player.inventory


func has_held() -> bool:
	return _held != null


func trash_stack() -> Variant:
	return _trash


# ============================================================
#	Cell routing
# ============================================================

func _on_cell_pressed(cell: InvCell, button: int) -> void:
	match cell.kind:
		InvCell.KIND_INV:
			if button == MOUSE_BUTTON_LEFT:
				if Input.is_key_pressed(KEY_CTRL) and _held == null:
					_trash_from(cell)
				else:
					on_slot_pressed(cell)
			else:
				on_slot_right_pressed(cell)
		InvCell.KIND_EQUIP:
			if button == MOUSE_BUTTON_LEFT:
				on_equip_slot_pressed(cell)
			else:
				on_equip_slot_right_pressed(cell)
		InvCell.KIND_TRASH:
			if button == MOUSE_BUTTON_LEFT:
				on_trash_pressed()
		InvCell.KIND_RECIPE:
			if button == MOUSE_BUTTON_LEFT:
				on_recipe_pressed(cell)
		InvCell.KIND_ACC:
			if button == MOUSE_BUTTON_LEFT:
				on_acc_slot_pressed(cell)
			else:
				on_acc_slot_right_pressed(cell)
	if _hover_cell == cell:
		_show_tooltip_for(cell)


func _on_cell_hover(cell: InvCell, on: bool) -> void:
	if on:
		_hover_cell = cell
		_show_tooltip_for(cell)
	elif _hover_cell == cell:
		_hover_cell = null
		hide_tooltip()


func _on_craft_scrolled(_cell: InvCell, step: int) -> void:
	_scroll_crafting(step)


# ============================================================
#	Held stack: pick up, put down, split, cancel
# ============================================================

# Left click on a storage / hotbar slot. An empty hand picks the stack up; a
# full hand puts the held stack down (merge or swap) and keeps whatever comes
# back.
func on_slot_pressed(slot: InvCell) -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null:
		return
	if _held == null:
		var taken: Variant = inv.take_stack(slot.area, slot.index)
		if taken == null:
			return
		_set_held(taken, slot.area, slot.index)
		return
	# Clicking the slot it came from is a put-back, not a no-op merge.
	if slot.area == _held_area and slot.index == _held_index:
		_return_held()
		return
	var leftover: Variant = inv.place_stack(slot.area, slot.index, _held)
	_held = leftover
	if leftover != null:
		# A swap: the cursor now carries what was in that slot.
		_held_area = slot.area
		_held_index = slot.index
	_update_cursor()
	refresh()


# Right click splits: with an empty hand it lifts half the stack onto the
# cursor, and with a full hand it drops a single unit into the slot.
func on_slot_right_pressed(slot: InvCell) -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null:
		return
	# Mounts pack: right-click a mount item (empty hand) to make it the active
	# mount. Mount items stack to 1, so there is no split to lose.
	if _held == null and _set_active_mount(inv, slot):
		return
	# Accessories pack: right-click an accessory or wing in the bag to equip it.
	if _held == null and slot.kind != InvCell.KIND_ACC:
		var target: Variant = inv.get_slot(slot.area, slot.index)
		if target != null:
			var id: String = str((target as Dictionary).get("item_id", ""))
			if AccessoryCatalog.is_accessory(id) or AccessoryCatalog.is_wing(id):
				if quick_equip(slot.area, slot.index):
					return
	if _held != null:
		var stack: Dictionary = _held
		var have: int = int(stack.get("count", 0))
		if have <= 0:
			return
		var target: Variant = inv.get_slot(slot.area, slot.index)
		# One unit only goes onto an empty slot or the same item; never swap.
		if target != null and str((target as Dictionary).get("item_id", "")) != str(stack.get("item_id", "")):
			return
		var one: Dictionary = {"item_id": str(stack.get("item_id", "")), "count": 1}
		var leftover: Variant = inv.place_stack(slot.area, slot.index, one)
		if leftover == null:
			if have <= 1:
				_held = null
			else:
				stack["count"] = have - 1
				_held = stack
		_update_cursor()
		refresh()
		return
	var half: Variant = inv.take_half(slot.area, slot.index)
	if half == null:
		return
	_set_held(half, slot.area, slot.index)


func _set_held(stack: Variant, area: int, index: int) -> void:
	_held = stack
	_held_area = area
	_held_index = index
	_held_origin_area = area
	_held_origin_index = index
	_update_cursor()
	refresh()


func _set_active_mount(inv: PlayerInventory, slot: InvCell) -> bool:
	var data: Variant = inv.get_slot(slot.area, slot.index)
	if not (data is Dictionary) or player == null:
		return false
	var id: String = str((data as Dictionary).get("item_id", ""))
	if not MountRegistry.is_mount_item(id):
		return false
	var m: Node = player.get_node_or_null("Mount")
	if m == null or not bool(m.call("set_active", id)):
		return false
	refresh()
	show_tooltip(slot.area, slot.index)
	return true


# ============================================================
#	Equipment slots
# ============================================================
# Left click with an empty hand lifts the equipped piece onto the cursor; with
# a full hand it equips the held piece if it fits that slot (the piece that was
# there goes back to the bag). Right click unequips straight to the bag.
func on_equip_slot_pressed(slot: InvCell) -> void:
	var equip: PlayerEquipment = _get_equipment()
	if equip == null or slot_inventory() == null:
		return
	var slot_name: String = slot.slot_name

	if _held == null:
		var current: String = equip.get_equipped(slot_name)
		if current.is_empty():
			return
		# take(), not unequip(): unequip() also adds the piece to the bag, and
		# it is on the cursor now, so that would duplicate it.
		equip.take(slot_name)
		_set_held({"item_id": current, "count": 1}, AREA_EQUIP, EQUIP_SLOT_NAMES.find(slot_name))
		return

	var stack: Dictionary = _held
	var item_id: String = str(stack.get("item_id", ""))
	if not _fits_equip_slot(item_id, slot_name):
		return
	if equip.equip(slot_name, item_id):
		var n: int = int(stack.get("count", 1))
		if n <= 1:
			_held = null
		else:
			stack["count"] = n - 1
			_held = stack
		_update_cursor()
		refresh()


func on_equip_slot_right_pressed(slot: InvCell) -> void:
	var equip: PlayerEquipment = _get_equipment()
	if equip == null or _held != null:
		return
	if equip.get_equipped(slot.slot_name).is_empty():
		return
	equip.unequip(slot.slot_name)
	refresh()


func _fits_equip_slot(item_id: String, slot_name: String) -> bool:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null or def.category != "armor":
		return false
	return str(def.raw.get("slot", "")) == slot_name


func _get_equipment() -> PlayerEquipment:
	if player == null:
		return null
	return player.get_node_or_null("PlayerEquipment")


# ============================================================
#	Trash
# ============================================================
# Terraria's trash: putting something in replaces (destroys) what was there,
# and the last thing trashed can be taken back out until then.
func on_trash_pressed() -> void:
	if _held != null:
		_trash = _held
		_held = null
		_update_cursor()
		refresh()
		return
	if _trash == null:
		return
	var stack: Variant = _trash
	_trash = null
	_set_held(stack, AREA_TRASH, 0)


func _trash_from(slot: InvCell) -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null:
		return
	var taken: Variant = inv.take_stack(slot.area, slot.index)
	if taken == null:
		return
	_trash = taken
	refresh()


# ============================================================
#	Crafting
# ============================================================

func on_recipe_pressed(cell: InvCell) -> void:
	if cell.recipe == null or player == null:
		return
	if cell.recipe.id != _craft_selected_id:
		_craft_selected_id = cell.recipe.id
		_refresh_crafting()
		return
	if not _station_ok(cell.recipe.station):
		return
	if not RecipeRegistry.craft(cell.recipe, player.inventory):
		return
	print("[Vortex] crafted %s x1" % cell.recipe.id)
	var renown: Node = get_node_or_null("/root/Renown")
	if renown != null:
		renown.call("on_crafted", cell.recipe.id)
	# inventory.changed already refreshed the list; keep the same recipe picked
	# if it can still be made.
	_refresh_crafting()


func _station_ok(station: String) -> bool:
	if crafting_source != null and crafting_source.has_method("is_station_available"):
		return bool(crafting_source.call("is_station_available", station))
	return station == Stations.HAND or station == Stations.WORKBENCH


# Like Terraria, only what can be made right now is listed.
func _collect_craftable() -> Array[Recipe]:
	var out: Array[Recipe] = []
	if player == null:
		return out
	var inv: PlayerInventory = player.inventory
	for recipe: Recipe in RecipeRegistry.get_all():
		if not _station_ok(recipe.station):
			continue
		if not RecipeRegistry.is_unlocked(recipe, inv):
			continue
		if not RecipeRegistry.can_craft(recipe, inv):
			continue
		out.append(recipe)
	return out


func craftable_recipes() -> Array[Recipe]:
	return _craft_recipes


func _selected_craft_index() -> int:
	for i in range(_craft_recipes.size()):
		if _craft_recipes[i].id == _craft_selected_id:
			return i
	return -1


func _scroll_crafting(step: int) -> void:
	var max_scroll: int = maxi(_craft_recipes.size() - _craft_visible, 0)
	_craft_scroll = clampi(_craft_scroll + step, 0, max_scroll)
	_refresh_crafting(false)


func _refresh_crafting(keep_selected_visible: bool = true) -> void:
	if _craft_block == null:
		return
	_craft_recipes = _collect_craftable()
	var sel: int = _selected_craft_index()
	if sel < 0 and not _craft_recipes.is_empty():
		sel = 0
		_craft_selected_id = _craft_recipes[0].id
	var max_scroll: int = maxi(_craft_recipes.size() - _craft_visible, 0)
	if keep_selected_visible and sel >= 0:
		if sel < _craft_scroll:
			_craft_scroll = sel
		elif sel >= _craft_scroll + _craft_visible:
			_craft_scroll = sel - _craft_visible + 1
	_craft_scroll = clampi(_craft_scroll, 0, max_scroll)

	_craft_empty.visible = _craft_recipes.is_empty()
	var sel_row: int = -1
	for i in range(_recipe_cells.size()):
		var cell: InvCell = _recipe_cells[i]
		var ri: int = _craft_scroll + i
		if i >= _craft_visible or ri >= _craft_recipes.size():
			cell.visible = false
			cell.recipe = null
			continue
		var recipe: Recipe = _craft_recipes[ri]
		cell.visible = true
		cell.recipe = recipe
		cell.set_item(recipe.output_item_id, recipe.output_count)
		cell.set_selected(ri == sel)
		if ri == sel:
			sel_row = i

	# Ingredients sit beside the selected recipe.
	_ingredient_row.visible = sel_row >= 0
	if sel_row < 0:
		return
	_ingredient_row.position = Vector2(STEP + 6.0, CRAFT_HEADER + float(sel_row) * STEP)
	var recipe_sel: Recipe = _craft_recipes[sel]
	var inv: PlayerInventory = player.inventory
	for i in range(_ingredient_cells.size()):
		var ing: InvCell = _ingredient_cells[i]
		if i >= recipe_sel.inputs.size():
			ing.visible = false
			continue
		var entry: Dictionary = recipe_sel.inputs[i]
		var id: String = str(entry.get("item_id", ""))
		var need: int = int(entry.get("count", 1))
		ing.visible = true
		ing.set_item(id, 1)
		ing.set_count_text(str(need) if need > 1 else "", UITheme.TEXT if inv.count_item(id) >= need else UITheme.BAD)


# ============================================================
#	Escape, cancel, drop
# ============================================================

# Escape while holding cancels the pick-up: the stack goes back where it came
# from. Called from _unhandled_input so it runs before the sheet closes.
func cancel_held() -> bool:
	if _held == null:
		return false
	_return_held()
	return true


# Escape closes the sheet, so a held stack has to be resolved first. Dropping it
# on the floor instead of putting it back would lose the item on a mis-press.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if cancel_held():
		get_viewport().set_input_as_handled()
		return
	if _pause_menu != null and _pause_menu.visible:
		_pause_menu.close()
	elif visible:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


# Puts the held stack back where it came from; failing that, anywhere in the
# bag; failing that, on the ground. Never deletes an item.
func _return_held() -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null or _held == null:
		_held = null
		_update_cursor()
		return
	var stack: Dictionary = _held
	_held = null
	var rest: Variant = stack
	if _held_origin_area == AREA_EQUIP:
		var equip: PlayerEquipment = _get_equipment()
		var slot_name: String = EQUIP_SLOT_NAMES[clampi(_held_origin_index, 0, EQUIP_SLOT_NAMES.size() - 1)]
		var id: String = str(stack.get("item_id", ""))
		if equip != null and equip.get_equipped(slot_name).is_empty() and _fits_equip_slot(id, slot_name):
			equip.equip(slot_name, id)
			rest = null
	elif _held_origin_area == AREA_ACC:
		if 0 <= _held_origin_index and _held_origin_index < _acc_keys.size():
			var key: String = _acc_keys[_held_origin_index]
			var parts: PackedStringArray = key.split("/")
			var acc: Node = player.get_node_or_null("PlayerAccessories")
			if acc != null and acc.call("get_item", parts[0], parts[1]).is_empty():
				acc.call("place", parts[0], parts[1], str(stack.get("item_id", "")))
				rest = null
	elif _held_origin_area == AREA_TRASH:
		if _trash == null:
			_trash = stack
			rest = null
	else:
		rest = inv.place_stack(_held_origin_area, _held_origin_index, stack)
	if rest != null:
		var left: Dictionary = rest
		var id2: String = str(left.get("item_id", ""))
		var dropped: int = inv.add_item(id2, int(left.get("count", 0)))
		if dropped > 0:
			item_dropped.emit(id2, dropped)
	_update_cursor()
	refresh()


func _process(_delta: float) -> void:
	# The cursor icon and the tooltip follow the mouse in screen space, so they
	# are repositioned every frame rather than on click.
	if not visible:
		return
	var p: Vector2 = get_global_mouse_position()
	if _held != null and _cursor_icon != null:
		_cursor_icon.position = p + CURSOR_OFFSET
		_cursor_count.position = p + CURSOR_COUNT_OFFSET
	if _tooltip != null and _tooltip.visible:
		_place_tooltip(p)


# A click that lands on no slot and outside every block throws the held stack
# into the world. This is the root's _gui_input: the root has
# MOUSE_FILTER_STOP, so it sees every click no slot swallowed.
func _gui_input(event: InputEvent) -> void:
	if _held == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if _cursor_over_blocks():
		return
	_drop_held_in_world()
	get_viewport().set_input_as_handled()


func _cursor_over_blocks() -> bool:
	var p: Vector2 = get_global_mouse_position()
	for block: Control in _blocks:
		if block != null and block.visible and block.get_global_rect().has_point(p):
			return true
	return false


func _drop_held_in_world() -> void:
	if _held == null:
		return
	var stack: Dictionary = _held
	var item_id: String = str(stack.get("item_id", ""))
	var n: int = int(stack.get("count", 0))
	_held = null
	_update_cursor()
	refresh()
	if item_id.is_empty() or n <= 0:
		return
	item_dropped.emit(item_id, n)


func _update_cursor() -> void:
	var holding: bool = _held != null
	if _cursor_icon == null:
		return
	_cursor_icon.visible = holding
	_cursor_count.visible = holding
	if holding:
		hide_tooltip()
	else:
		return
	var stack: Dictionary = _held
	var id: String = str(stack.get("item_id", ""))
	_cursor_icon.texture = ItemRegistry.icon(id)
	var n: int = int(stack.get("count", 0))
	_cursor_count.text = str(n) if n > 1 else ""
	var p: Vector2 = get_global_mouse_position()
	_cursor_icon.position = p + CURSOR_OFFSET
	_cursor_count.position = p + CURSOR_COUNT_OFFSET


# ============================================================
#	Open / close
# ============================================================

func open() -> void:
	visible = true
	_craft_scroll = 0
	refresh()
	toggled.emit(true)
	if AudioManager != null:
		AudioManager.play_sfx_2d("inventory_open")


func close() -> void:
	# Closing the sheet never drops what the cursor is holding: a held stack is
	# put back so it cannot be lost by closing mid-pick-up.
	if cancel_held():
		return
	if _pause_menu != null:
		_pause_menu.close()
	visible = false
	_hover_cell = null
	hide_tooltip()
	toggled.emit(false)
	if AudioManager != null:
		AudioManager.play_sfx_2d("inventory_close")


func refresh() -> void:
	if player == null:
		return
	var inv: PlayerInventory = player.inventory
	for i in range(_hot_cells.size()):
		var hot: InvCell = _hot_cells[i]
		hot.set_stack(inv.get_slot(PlayerInventory.AREA_HOTBAR, i))
		hot.set_selected(i == inv.selected)
	for i in range(_grid_cells.size()):
		var cell: InvCell = _grid_cells[i]
		cell.set_stack(inv.get_slot(PlayerInventory.AREA_INV, i) if i < PlayerInventory.INV_SIZE else null)

	var equip: PlayerEquipment = _get_equipment()
	if equip != null:
		if not equip.equipment_changed.is_connected(_on_equipment_changed):
			equip.equipment_changed.connect(_on_equipment_changed)
		for i in range(_equip_cells.size()):
			var slot: InvCell = _equip_cells[i]
			slot.set_item(equip.get_equipped(EQUIP_SLOT_NAMES[i]))
		_defense_label.text = str(equip.total_defense())
	else:
		_defense_label.text = "0"

	_trash_cell.set_stack(_trash)
	if visible:
		_refresh_crafting()


func _on_equipment_changed(_slot: String) -> void:
	refresh()


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	# ---- top-left: title, hotbar row, 4 storage rows ----
	_title = UITheme.make_label("Inventory", FONT_TITLE, UITheme.TEXT)
	_title.name = "Title"
	_title.position = Vector2(ORIGIN.x + 2.0, ORIGIN.y - 26.0)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	var grid := Control.new()
	grid.name = "Grid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.position = ORIGIN
	grid.size = Vector2(float(GRID_COLUMNS) * STEP - GAP, float(STORAGE_ROWS + 1) * STEP - GAP)
	add_child(grid)
	_blocks.append(grid)

	for col in range(PlayerInventory.HOTBAR_SIZE):
		var hot := _make_cell(InvCell.KIND_INV, UITheme.SLOT_TINT_STORAGE)
		hot.area = PlayerInventory.AREA_HOTBAR
		hot.index = col
		hot.set_key(str((col + 1) % 10))
		hot.position = Vector2(float(col) * STEP, 0.0)
		grid.add_child(hot)
		_hot_cells.append(hot)

	for i in range(PlayerInventory.INV_SIZE):
		var cell := _make_cell(InvCell.KIND_INV, UITheme.SLOT_TINT_STORAGE)
		cell.area = PlayerInventory.AREA_INV
		cell.index = i
		cell.position = Vector2(float(i % GRID_COLUMNS) * STEP, float(1 + floori(float(i) / float(GRID_COLUMNS))) * STEP)
		grid.add_child(cell)
		_grid_cells.append(cell)

	# ---- trash, level with the last row, one gap to the right ----
	_trash_cell = _make_cell(InvCell.KIND_TRASH, UITheme.SLOT_TINT_TRASH)
	_trash_cell.name = "Trash"
	_trash_cell.set_ghost(UITheme.ui_texture("icon_trash"))
	_trash_cell.position = ORIGIN + Vector2(float(GRID_COLUMNS) * STEP + 6.0, float(STORAGE_ROWS) * STEP)
	add_child(_trash_cell)
	_blocks.append(_trash_cell)

	_build_equipment()
	_build_crafting()
	_build_settings_button()
	_build_pause_menu()
	_build_tooltip()
	_build_cursor()


func _make_cell(kind: int, tint: Color) -> InvCell:
	var cell := InvCell.new(SLOT_SIZE, tint, true)
	cell.kind = kind
	cell.pressed.connect(_on_cell_pressed)
	cell.hover_changed.connect(_on_cell_hover)
	return cell


# Accessories pack: equipment grid (head/body/legs/feet/acc0-acc5/wings rows
# × dye/vanity/equip columns) on the right edge, with the defense shield.
func _build_equipment() -> void:
	var rows: Array[String] = PlayerAccessories.all_rows()
	var width: float = float(EQUIP_COLUMNS.size()) * EQUIP_STEP - GAP
	var col := Control.new()
	col.name = "Equipment"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.anchor_left = 1.0
	col.anchor_right = 1.0
	col.offset_left = -(EDGE + width)
	col.offset_right = -EDGE
	col.offset_top = EQUIP_TOP
	col.offset_bottom = EQUIP_TOP + equip_row_y("wings") + EQUIP_SLOT
	add_child(col)
	_blocks.append(col)
	_equip_block = col

	for c in range(EQUIP_COLUMNS.size()):
		var column: String = EQUIP_COLUMNS[c]
		var x: float = float(c) * EQUIP_STEP
		var head := UITheme.make_label(column.capitalize(), FONT_SMALL, UITheme.TEXT_MUTED)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.position = Vector2(x - 8.0, -20.0)
		head.size = Vector2(EQUIP_SLOT + 16.0, 18.0)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(head)
		for r in range(rows.size()):
			var row: String = rows[r]
			var cell: InvCell
			if column == "equip" and r < EQUIP_SLOT_NAMES.size():
				cell = _make_cell(InvCell.KIND_EQUIP, UITheme.SLOT_TINT_ARMOR)
				cell.slot_name = EQUIP_SLOT_NAMES[r]
				cell.set_ghost(ItemRegistry.icon(EQUIP_GHOSTS[r]))
				_equip_cells.append(cell)
			else:
				cell = _make_equip_cell(column, row, "")
				cell.slot_name = row
				cell.column = column
				var key: String = "%s/%s" % [column, row]
				cell.name = "Acc_" + key.replace("/", "_")
				_acc_cells[key] = cell
				_acc_keys.append(key)
			cell.position = Vector2(x, equip_row_y(row))
			col.add_child(cell)

	# Defense: the number on a shield, level with the feet row.
	var shield := TextureRect.new()
	shield.name = "Defense"
	shield.texture = UITheme.ui_texture("icon_defense")
	shield.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	shield.tooltip_text = "Defense"
	shield.custom_minimum_size = Vector2(36.0, 36.0)
	shield.size = Vector2(36.0, 36.0)
	shield.position = Vector2(-44.0, equip_row_y("feet") + 2.0)
	col.add_child(shield)
	_defense_label = UITheme.make_label("0", FONT_SMALL + 1, UITheme.TEXT)
	_defense_label.name = "DefenseValue"
	_defense_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defense_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_defense_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_defense_label.offset_bottom = -4.0
	_defense_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.add_child(_defense_label)


# Crafting column in the bottom-left corner.
func _build_crafting() -> void:
	_craft_block = Control.new()
	_craft_block.name = "Crafting"
	_craft_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_block.anchor_top = 1.0
	_craft_block.anchor_bottom = 1.0
	_craft_block.offset_left = EDGE
	_craft_block.offset_bottom = -EDGE
	add_child(_craft_block)
	_blocks.append(_craft_block)

	var head := UITheme.make_label("Crafting", FONT_TITLE, UITheme.TEXT)
	head.position = Vector2(2.0, 0.0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_block.add_child(head)

	var all := Button.new()
	all.name = "AllRecipes"
	all.text = "All"
	all.tooltip_text = "Open the full crafting screen"
	all.custom_minimum_size = Vector2(40.0, 22.0)
	all.position = Vector2(96.0, 0.0)
	all.size = Vector2(40.0, 22.0)
	UITheme.style_button(all, 12)
	all.pressed.connect(_on_all_recipes)
	_craft_block.add_child(all)

	_craft_empty = UITheme.make_label("Nothing to craft", FONT_SMALL, UITheme.TEXT_MUTED)
	_craft_empty.position = Vector2(2.0, CRAFT_HEADER + 12.0)
	_craft_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_block.add_child(_craft_empty)

	for i in range(CRAFT_MAX_VISIBLE):
		var cell := _make_cell(InvCell.KIND_RECIPE, UITheme.SLOT_TINT_CRAFT)
		cell.position = Vector2(0.0, CRAFT_HEADER + float(i) * STEP)
		cell.scrolled.connect(_on_craft_scrolled)
		cell.visible = false
		_craft_block.add_child(cell)
		_recipe_cells.append(cell)

	_ingredient_row = Control.new()
	_ingredient_row.name = "Ingredients"
	_ingredient_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ingredient_row.visible = false
	_craft_block.add_child(_ingredient_row)
	for i in range(CRAFT_MAX_INPUTS):
		var ing := _make_cell(InvCell.KIND_INGREDIENT, UITheme.SLOT_TINT_CRAFT)
		ing.position = Vector2(float(i) * STEP, 0.0)
		ing.scrolled.connect(_on_craft_scrolled)
		_ingredient_row.add_child(ing)
		_ingredient_cells.append(ing)


# Fits the crafting column between the grid and the bottom edge, so a short
# window shows fewer recipes instead of overlapping the storage rows.
func _layout() -> void:
	if _craft_block == null:
		return
	var grid_bottom: float = ORIGIN.y + float(STORAGE_ROWS + 1) * STEP
	var room: float = size.y - EDGE - grid_bottom - 16.0 - CRAFT_HEADER
	_craft_visible = clampi(int(floor((room + GAP) / STEP)), 1, CRAFT_MAX_VISIBLE)
	var h: float = CRAFT_HEADER + float(_craft_visible) * STEP - GAP
	_craft_block.offset_top = -EDGE - h
	_craft_block.offset_right = EDGE + STEP + 6.0 + float(CRAFT_MAX_INPUTS) * STEP
	if visible:
		_refresh_crafting()


func _on_all_recipes() -> void:
	close()
	if not visible:
		crafting_screen_requested.emit()


# The icon that rides the mouse while a stack is held. Built last so it draws
# over everything else, and it never takes mouse input itself.
func _build_cursor() -> void:
	_cursor_icon = UITheme.make_icon("", CURSOR_ICON_SIZE)
	_cursor_icon.name = "HeldCursor"
	_cursor_icon.texture = null
	_cursor_icon.size = Vector2(CURSOR_ICON_SIZE, CURSOR_ICON_SIZE)
	_cursor_icon.visible = false
	add_child(_cursor_icon)

	_cursor_count = UITheme.make_label("", FONT_SMALL + 2, UITheme.TEXT)
	_cursor_count.name = "HeldCursorCount"
	_cursor_count.size = Vector2(CURSOR_ICON_SIZE, 20.0)
	_cursor_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_count.visible = false
	add_child(_cursor_count)


func _build_settings_button() -> void:
	_settings_button = Button.new()
	_settings_button.name = "Settings"
	_settings_button.text = "Settings"
	_settings_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_settings_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_settings_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_settings_button.offset_right = -18.0
	_settings_button.offset_bottom = -14.0
	_settings_button.offset_left = -110.0
	_settings_button.offset_top = -42.0
	UITheme.style_button(_settings_button, 16)
	_settings_button.pressed.connect(_on_settings_pressed)
	add_child(_settings_button)
	_blocks.append(_settings_button)


func _on_settings_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_sfx_2d("ui_click")
	if _pause_menu != null:
		_pause_menu.open()


func _build_pause_menu() -> void:
	_pause_menu = PauseMenu.new()
	add_child(_pause_menu)
	_pause_menu.resumed.connect(_on_pause_resumed)
	_pause_menu.settings_pressed.connect(_on_pause_settings)
	_pause_menu.save_pressed.connect(_on_pause_save)
	_pause_menu.quit_to_menu_pressed.connect(_on_pause_quit_menu)
	_pause_menu.quit_to_desktop_pressed.connect(_on_pause_quit_desktop)


func _on_pause_save() -> void:
	save_requested.emit()


func _on_pause_resumed() -> void:
	close()


func _on_pause_settings() -> void:
	if _pause_menu != null:
		_pause_menu.close()
	settings_scene_requested.emit()


func _on_pause_quit_menu() -> void:
	toggled.emit(false)
	quit_to_menu_requested.emit()


func _on_pause_quit_desktop() -> void:
	toggled.emit(false)
	quit_to_desktop_requested.emit()


# ============================================================
#	Tooltip
# ============================================================

func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	_tooltip.name = "Tooltip"
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_theme_stylebox_override("panel", UITheme.box("tooltip", 10.0))
	add_child(_tooltip)

	var tip_col := VBoxContainer.new()
	tip_col.add_theme_constant_override("separation", 2)
	tip_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(tip_col)
	_tooltip_label = UITheme.make_label("", FONT_TIP, UITheme.TEXT)
	tip_col.add_child(_tooltip_label)
	_tooltip_kind = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	tip_col.add_child(_tooltip_kind)
	_tooltip_stats = UITheme.make_label("", 14, UITheme.GOOD)
	tip_col.add_child(_tooltip_stats)
	_tooltip_desc = UITheme.make_label("", 13, UITheme.VIOLET_LIGHT)
	_tooltip_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_desc.custom_minimum_size = Vector2(230.0, 0.0)
	tip_col.add_child(_tooltip_desc)
	_tooltip_hint = UITheme.make_label("", 12, UITheme.GOLD_LIGHT)
	tip_col.add_child(_tooltip_hint)


func _show_tooltip_for(cell: InvCell) -> void:
	if _held != null or player == null:
		hide_tooltip()
		return
	match cell.kind:
		InvCell.KIND_INV:
			show_tooltip(cell.area, cell.index)
		InvCell.KIND_EQUIP:
			show_equip_tooltip(cell.slot_name)
		InvCell.KIND_TRASH:
			if _trash == null:
				_show_text_tooltip("Trash", "Click with an item to throw it away. Ctrl+click a slot to trash it.")
			else:
				var t: Dictionary = _trash
				show_item_tooltip(str(t.get("item_id", "")), int(t.get("count", 1)), "In the trash - click to take it back")
		InvCell.KIND_RECIPE:
			if cell.recipe != null:
				var hint: String = "Click to craft" if cell.recipe.id == _craft_selected_id else "Click to select"
				show_item_tooltip(cell.recipe.output_item_id, cell.recipe.output_count, hint)
		InvCell.KIND_INGREDIENT:
			if not cell.item_id.is_empty():
				show_item_tooltip(cell.item_id, 1, "You have %d" % player.inventory.count_item(cell.item_id))


func show_tooltip(area: int, index: int) -> void:
	if player == null or _tooltip == null:
		return
	var data: Variant = player.inventory.get_slot(area, index)
	if data == null:
		hide_tooltip()
		return
	var stack: Dictionary = data
	show_item_tooltip(str(stack.get("item_id", "")), int(stack.get("count", 0)))


func show_equip_tooltip(slot_name: String) -> void:
	var equip: PlayerEquipment = _get_equipment()
	if equip == null:
		return
	var item_id: String = equip.get_equipped(slot_name)
	if item_id.is_empty():
		_show_text_tooltip(slot_name.capitalize() + " armor", "Empty")
		return
	var def: ItemDef = ItemRegistry.get_item(item_id)
	var set_line: String = ""
	if def != null and def.raw.has("armor_set_id"):
		var set_id: String = str(def.raw.get("armor_set_id", ""))
		if not set_id.is_empty():
			set_line = "Set: %s" % set_id.replace("_", " ").capitalize()
	show_item_tooltip(item_id, 1, set_line)


func show_item_tooltip(item_id: String, count: int, hint: String = "") -> void:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null or _tooltip == null:
		hide_tooltip()
		return
	_tooltip_label.text = def.item_name if count <= 1 else "%s	(%d)" % [def.item_name, count]
	_tooltip_label.add_theme_color_override("font_color", UITheme.tier_color(def.tier) if def.tier > 0 else UITheme.TEXT)
	_tooltip_kind.text = def.category.capitalize() + ("	 -	Tier %d" % def.tier if def.tier > 0 else "")
	_tooltip_kind.visible = true
	_tooltip_stats.text = _stat_lines(def)
	_tooltip_stats.visible = not _tooltip_stats.text.is_empty()
	_tooltip_desc.text = def.desc
	_tooltip_desc.visible = not def.desc.is_empty()
	_tooltip_hint.text = hint
	_tooltip_hint.visible = not hint.is_empty()
	_open_tooltip()


func _show_text_tooltip(title: String, body: String) -> void:
	_tooltip_label.text = title
	_tooltip_label.add_theme_color_override("font_color", UITheme.TEXT)
	_tooltip_kind.visible = false
	_tooltip_stats.visible = false
	_tooltip_desc.text = body
	_tooltip_desc.visible = not body.is_empty()
	_tooltip_hint.visible = false
	_open_tooltip()


func _open_tooltip() -> void:
	_tooltip.visible = true
	_tooltip.reset_size()
	_place_tooltip(get_global_mouse_position())


# Beside the cursor, flipped to the other side when it would leave the screen.
func _place_tooltip(mouse: Vector2) -> void:
	var tip_size: Vector2 = _tooltip.get_combined_minimum_size()
	var screen: Vector2 = get_viewport_rect().size
	var pos: Vector2 = mouse + TOOLTIP_OFFSET
	if pos.x + tip_size.x > screen.x - 8.0:
		pos.x = mouse.x - TOOLTIP_OFFSET.x - tip_size.x
	if pos.y + tip_size.y > screen.y - 8.0:
		pos.y = mouse.y - TOOLTIP_OFFSET.y - tip_size.y
	_tooltip.position = pos.clamp(Vector2(8.0, 8.0), (screen - tip_size - Vector2(8.0, 8.0)).max(Vector2(8.0, 8.0)))


# One line per stat the item has, in the order a player scans them.
func _stat_lines(def: ItemDef) -> String:
	var lines: PackedStringArray = []
	if def.damage > 0:
		lines.append("%d damage" % def.damage)
	if def.defense > 0:
		lines.append("%d defense" % def.defense)
	if def.tool_kind in ["pickaxe", "axe", "hammer"]:
		lines.append("%d%% %s power" % [int(round(def.tool_power * 100.0)), def.tool_kind])
	for key: String in ["heal", "mana", "hunger", "thirst"]:
		if def.raw.has(key):
			lines.append("Restores %d %s" % [int(def.raw[key]), "health" if key == "heal" else key])
	lines.append_array(_mount_lines(def))
	return "\n".join(lines)


# Mounts pack: movement summary + whether this is the active mount.
func _mount_lines(def: ItemDef) -> PackedStringArray:
	var out: PackedStringArray = []
	var md: MountDef = MountRegistry.get_def(def.id) if def.category == "mount" else null
	if md == null:
		return out
	out.append("%s mount  -	 %d speed, %d jump" % [md.archetype.capitalize(), int(md.speed), int(md.jump)])
	out.append("Survives %d hit%s" % [md.hits, "" if md.hits == 1 else "s"] + ("" if md.absorb <= 0 else ", absorbs %d" % md.absorb))
	var m: Node = player.get_node_or_null("Mount") if player != null else null
	var active: bool = m != null and str(m.get("active_id")) == def.id
	var key: String = OS.get_keycode_string(InputBindings.get_binding("mount"))
	out.append(("Active mount  -  %s to ride" % key) if active else "Right-click: set as active mount")
	return out


func hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.visible = false


# Accessories pack: equipment grid slot handlers.
func on_acc_slot_pressed(cell: InvCell) -> void:
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	if acc == null or slot_inventory() == null:
		return
	var key: String = "%s/%s" % [cell.column, cell.slot_name]
	if _held == null:
		var current: String = acc.call("take", cell.column, cell.slot_name)
		if current.is_empty():
			return
		_set_held({"item_id": current, "count": 1}, AREA_ACC, _acc_keys.find(key))
		return
	var stack: Dictionary = _held
	var item_id: String = str(stack.get("item_id", ""))
	var why: String = acc.call("can_place", cell.column, cell.slot_name, item_id)
	if not why.is_empty():
		_show_text_tooltip("Can't put that here", why)
		return
	var prev: Variant = acc.call("place", cell.column, cell.slot_name, item_id)
	if prev == null:
		return
	var n: int = int(stack.get("count", 1))
	if n <= 1:
		_held = null
	else:
		stack["count"] = n - 1
		_held = stack
	if not str(prev).is_empty():
		if _held == null:
			_held = {"item_id": str(prev), "count": 1}
			_held_area = AREA_ACC
			_held_index = _acc_keys.find(key)
		else:
			_give_to_bag(str(prev), 1)
	_update_cursor()
	refresh()


func on_acc_slot_right_pressed(cell: InvCell) -> void:
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	print("DEBUG unequip: column=", cell.column, "row=", cell.slot_name, "acc=", acc != null, "held=", _held != null)
	if acc == null or _held != null:
		return
	var id: String = acc.call("take", cell.column, cell.slot_name)
	print("DEBUG unequip: took=", id)
	if not id.is_empty():
		_give_to_bag(id, 1)
	refresh()


func _refresh_accessories() -> void:
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	if acc == null:
		return
	if not acc.changed.is_connected(refresh):
		acc.changed.connect(refresh)
	for key: String in _acc_cells:
		var parts: PackedStringArray = key.split("/")
		(_acc_cells[key] as InvCell).set_item(acc.call("get_item", parts[0], parts[1]))


func _get_accessories() -> Node:
	if player == null:
		return null
	return player.get_node_or_null("PlayerAccessories")


func _acc_tint(column: String) -> Color:
	match column:
		"equip": return UITheme.SLOT_TINT_ACCESSORY
		"vanity": return UITheme.SLOT_TINT_VANITY
		"dye": return UITheme.SLOT_TINT_DYE
	return UITheme.SLOT_TINT_STORAGE


func _acc_ghost(row: String) -> String:
	# Faint silhouette item id for an empty accessory/wing slot.
	var ghosts: Dictionary = {"head": "iron_helmet", "body": "iron_chestplate", "legs": "iron_leggings", "feet": "iron_boots", "wings": ""}
	return ghosts.get(row, "")


func show_acc_tooltip(cell: InvCell) -> void:
	# Accessory tooltip via AccessoryCatalog + accessory_info_hud.gd.
	pass


# Right click on an accessory/wing in the bag: equip it to the first free slot.
func quick_equip(area: int, index: int) -> bool:
	var inv: PlayerInventory = slot_inventory()
	var data: Variant = inv.get_slot(area, index) if inv != null else null
	if data == null:
		return false
	var id: String = str((data as Dictionary).get("item_id", ""))
	var acc: Node = player.get_node_or_null("PlayerAccessories")
	if acc == null or not (AccessoryCatalog.is_accessory(id) or AccessoryCatalog.is_wing(id)):
		return false
	var row: String = acc.call("free_row_for", id)
	if row.is_empty():
		var why: String = acc.call("can_place", "equip", "wings" if AccessoryCatalog.is_wing(id) else "acc0", id)
		_show_text_tooltip("Can't equip", why if not why.is_empty() else "Every accessory slot is full")
		return true
	inv.remove_item(id, 1)
	acc.call("place", "equip", row, id)
	refresh()
	return true


# Move held or picked-up item back into the bag.
func _give_to_bag(id: String, count: int) -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null:
		return
	var dropped: int = inv.add_item(id, count)
	if dropped > 0:
		item_dropped.emit(id, dropped)


func equip_row_y(row: String) -> float:
	var rows: Array[String] = PlayerAccessories.all_rows()
	var r: int = rows.find(row)
	if r < 0:
		return EQUIP_TOP
	var y: float = float(r) * EQUIP_STEP
	if r >= PlayerAccessories.ARMOR_ROWS.size():
		y += EQUIP_GROUP_GAP
	if r >= PlayerAccessories.ARMOR_ROWS.size() + PlayerAccessories.ACC_ROWS.size():
		y += EQUIP_GROUP_GAP
	return EQUIP_TOP + y


func _make_equip_cell(column: String, row: String, item_id: String) -> InvCell:
	var cell := InvCell.new(EQUIP_SLOT, _acc_tint(column), false)
	cell.kind = InvCell.KIND_ACC
	cell.column = column
	cell.slot_name = row
	cell.item_id = item_id
	return cell


func _fit_equipment() -> void:
	# Layout the equipment grid on the right edge.
	pass
