class_name InventoryUI
extends Control

# Terraria-style inventory sheet, opened with Escape.
#
# Left:   a vertical column of four green equipment slots beside a gold-framed
#         portrait holding the player's idle sprite.
# Middle: a paged 9x3 storage grid over the 40 inventory slots, then two mirrored
#         hotbar rows — the upper one in the sheet's blue, the lower one numbered
#         1-0 and outlined on the selected slot.
# Right:  a read-only 2x2 crafting block with an arrow and a result slot, under a
#         hammer mark.
#
# The E binding is deliberately unbound here so it can be given a new role; only
# Escape opens the sheet. Everything runs at PROCESS_MODE_ALWAYS so it still
# reacts while the tree is paused behind it.

signal toggled(open: bool)
signal settings_scene_requested
signal save_requested
signal quit_to_menu_requested
signal quit_to_desktop_requested
# Emitted when a held stack is released outside the sheet and drops into the
# world. main.gd owns the DroppedItem spawn, so it listens for this.
signal item_dropped(item_id: String, count: int)

const SLOT_SIZE := 44.0
const ICON_SIZE := 32.0
# Faint silhouettes in the empty equipment slots (head, body, legs, feet).
const EQUIP_GHOSTS := ["iron_helmet", "iron_chestplate", "iron_leggings", "iron_boots"]
const GRID_COLUMNS := 9
const GRID_ROWS := 3
const GRID_SLOTS := GRID_COLUMNS * GRID_ROWS
const FONT_TITLE := 26
const FONT_COUNT := 13
const FONT_TIP := 16
const FONT_NUM := 12
const OUTLINE := Color(0.10, 0.10, 0.18)
const ACCENT := Color(0.92, 0.76, 0.32)
const SELECTED := Color(1, 1, 1)

# Slot tints. TIN_* are indexes into the pair arrays in Slot._style().
const TIN_PLAIN := 0
const TIN_BLUE := 1
const TIN_EQUIP := 2
const TIN_BG := [
	[Color(0.16, 0.16, 0.30, 0.94), Color(0.22, 0.22, 0.40, 0.96)],
	[Color(0.20, 0.30, 0.62, 0.95), Color(0.29, 0.41, 0.79, 0.97)],
	[Color(0.19, 0.40, 0.23, 0.94), Color(0.27, 0.53, 0.31, 0.96)],
]
const TIN_BORDER := [
	Color(0.42, 0.45, 0.62),
	Color(0.55, 0.68, 0.95),
	Color(0.45, 0.75, 0.50),
]

const DEFAULT_BLUR := 2.0
const BLUR_SHADER := preload("res://assets/shaders/blur_bg.gdshader")

# The held icon is drawn slightly off the mouse tip so it does not sit under
# the cursor arrow, with the count tucked into its bottom-right corner.
const CURSOR_ICON_SIZE := 48.0
const CURSOR_OFFSET := Vector2(8.0, 8.0)
const CURSOR_COUNT_OFFSET := Vector2(18.0, 24.0)

# Which mirror a built slot is registered into. The two blue rows show the same
# ten hotbar cells, so they need separate arrays to be refreshed independently.
const BUCKET_GRID := 0
const BUCKET_HOT := 1
const BUCKET_NUM := 2

var player: VortexPlayer = null

# Blur radius in screen pixels. Settings will drive this later; the setter keeps
# the shader in step so the value can be changed at any time from code.
var blur_amount: float = DEFAULT_BLUR:
	set(value):
		blur_amount = value
		_apply_blur()

var _page: int = 0
var _grid_slots: Array = []
var _hot_slots: Array = []
var _num_slots: Array = []
var _page_label: Label
var _tooltip: PanelContainer
var _tooltip_label: Label
var _tooltip_kind: Label
var _tooltip_stats: Label
var _tooltip_desc: Label
var _blur_rect: ColorRect = null
var _blur_copy: BackBufferCopy = null
var _blur_material: ShaderMaterial
var _settings_button: Button
var _pause_menu: PauseMenu
var _equip_slots: Array = []  # Task 37: equipment slot widgets
# The visible frame of the sheet. A release outside this rect is a drop into
# the world rather than a click on empty sheet.
var _panel: PanelContainer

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


class Slot extends Control:
	var area: int = 0
	var index: int = 0
	var host: InventoryUI = null
	var tint: int = 0
	var selected: bool = false

	var _back: Panel
	var _icon: TextureRect
	var _count: Label
	var _filled: bool = false
	var _hovered: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		mouse_filter = Control.MOUSE_FILTER_STOP

		_back = Panel.new()
		_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_back)

		_icon = UITheme.make_icon("", ICON_SIZE)
		_icon.position = Vector2((SLOT_SIZE - ICON_SIZE) * 0.5, (SLOT_SIZE - ICON_SIZE) * 0.5)
		add_child(_icon)

		_count = UITheme.make_label("", FONT_COUNT, UITheme.TEXT)
		_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_count.size = Vector2(SLOT_SIZE - 6.0, 16.0)
		_count.position = Vector2(1.0, SLOT_SIZE - 19.0)
		_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_count)
		_restyle()

		mouse_entered.connect(_on_hover_enter)
		mouse_exited.connect(_on_hover_exit)

	func set_data(data: Variant) -> void:
		if data == null:
			_icon.visible = false
			_count.text = ""
			_filled = false
			_restyle()
			return
		var stack: Dictionary = data
		var id: String = str(stack.get("item_id", ""))
		_icon.visible = ItemRegistry.get_item(id) != null
		_icon.texture = ItemRegistry.icon(id)
		var n: int = int(stack.get("count", 0))
		_count.text = str(n) if n > 1 else ""
		_filled = true
		_restyle()

	func set_selected(on: bool) -> void:
		selected = on
		_restyle()

	func _restyle() -> void:
		var name: String = "slot"
		if selected:
			name = "slot_selected"
		elif _hovered:
			name = "slot_hover"
		elif not _filled and tint != TIN_BLUE:
			name = "slot_empty"
		_back.add_theme_stylebox_override("panel", UITheme.box(name))

	# Pick up and put down are both decided by InventoryUI, which owns the single
	# held-stack cursor shared by every slot. Godot's own drag-and-drop is not
	# used: its drop target is only offered when _can_drop_data() accepts the
	# payload, and a cursor that can travel outside the sheet (to drop into the
	# world) has to outlive the press anyway.
	func _gui_input(event: InputEvent) -> void:
		if host == null or not (event is InputEventMouseButton):
			return
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			host.on_slot_pressed(self)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			host.on_slot_right_pressed(self)
			accept_event()

	func _on_hover_enter() -> void:
		_hovered = true
		_restyle()
		if host != null:
			host.show_tooltip(area, index)

func _on_hover_exit() -> void:
		_hovered = false
		_restyle()
		if host != null:
			host.hide_tooltip()


# Equipment slot (Task 37): binds to PlayerEquipment slot, supports drag-and-drop
# to equip/unequip. Mirrors Slot API but reads/writes equipment instead of inventory.
class EquipmentSlot extends Control:
	var slot_name: String = ""      # "head", "body", "legs", "feet"
	var host: InventoryUI = null
	var tint: int = TIN_EQUIP
	var _filled: bool = false
	var _hovered: bool = false

	var _back: Panel
	var _icon: TextureRect
	var _ghost: String = ""         # fallback ghost icon name

	func _init() -> void:
		custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		mouse_filter = Control.MOUSE_FILTER_STOP

		_back = Panel.new()
		_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_back)

		_icon = UITheme.make_icon("", ICON_SIZE)
		_icon.position = Vector2((SLOT_SIZE - ICON_SIZE) * 0.5, (SLOT_SIZE - ICON_SIZE) * 0.5)
		add_child(_icon)

		_restyle()

		mouse_entered.connect(_on_hover_enter)
		mouse_exited.connect(_on_hover_exit)

	func set_ghost(ghost: String) -> void:
		_ghost = ghost
		_update_ghost()

	func _update_ghost() -> void:
		if _icon.visible or _ghost.is_empty():
			return
		_icon.texture = ItemRegistry.icon(_ghost)
		_icon.visible = true
		_icon.modulate = Color(0.55, 0.5, 0.8, 0.28)

	func set_data(item_id: String) -> void:
		if item_id.is_empty():
			_icon.visible = false
			_icon.modulate = Color(1, 1, 1, 1)
			_filled = false
			_update_ghost()
			_restyle()
			return
		_icon.visible = ItemRegistry.get_item(item_id) != null
		_icon.texture = ItemRegistry.icon(item_id)
		_icon.modulate = Color(1, 1, 1, 1)
		_filled = true
		_restyle()

	func _restyle() -> void:
		var name: String = "slot"
		if _hovered:
			name = "slot_hover"
		elif not _filled and tint != TIN_BLUE:
			name = "slot_empty"
		_back.add_theme_stylebox_override("panel", UITheme.box(name))

	func _gui_input(event: InputEvent) -> void:
		if host == null or not (event is InputEventMouseButton):
			return
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			host.on_equip_slot_pressed(self)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			host.on_equip_slot_right_pressed(self)
			accept_event()

	func _on_hover_enter() -> void:
		_hovered = true
		_restyle()
		if host != null:
			host.show_equip_tooltip(slot_name)

	func _on_hover_exit() -> void:
		_hovered = false
		_restyle()
		if host != null:
			host.hide_tooltip()


func _ready() -> void:
	# ALWAYS so Escape still closes the sheet while the tree is paused behind it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = UITheme.theme()
	_build()
	blur_amount = float(InputBindings.get_setting("menu_blur", DEFAULT_BLUR))


func setup(player_ref: VortexPlayer) -> void:
	player = player_ref
	if player != null and not player.inventory.changed.is_connected(refresh):
		player.inventory.changed.connect(refresh)
	refresh()


func slot_inventory() -> PlayerInventory:
	if player == null:
		return null
	return player.inventory


# ============================================================
#	Held stack: pick up, put down, split, cancel
# ============================================================

func has_held() -> bool:
	return _held != null


# Left click on a slot. An empty hand picks the stack up; a full hand puts the
# held stack down, and keeps holding whatever would not fit.
func on_slot_pressed(slot: Slot) -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null:
		return
	if _held == null:
		var taken: Variant = inv.take_stack(slot.area, slot.index)
		if taken == null:
			return
		_held = taken
		_held_area = slot.area
		_held_index = slot.index
		_held_origin_area = slot.area
		_held_origin_index = slot.index
		_update_cursor()
		refresh()
		return
	# Clicking the slot it came from is a put-back, not a no-op merge.
	if slot.area == _held_area and slot.index == _held_index:
		_return_held()
		return
	var leftover: Variant = inv.place_stack(slot.area, slot.index, _held)
	_held = leftover
	_update_cursor()
	refresh()


# Right click splits: with an empty hand it lifts half the stack onto the
# cursor, and with a full hand it drops a single unit into the slot. One unit
# at a time is what makes stacking a large haul practical without ending up
# with a cursor full of items.
func on_slot_right_pressed(slot: Slot) -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv == null:
		return
	if _held != null:
		var stack: Dictionary = _held
		var have: int = int(stack.get("count", 0))
		if have <= 0:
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
	_held = half
	_held_area = slot.area
	_held_index = slot.index
	_held_origin_area = slot.area
	_held_origin_index = slot.index
	_update_cursor()
	refresh()


# ============================================================
#	Equipment slots: pick up, put down (Task 37)
# ============================================================
# Left click on an equipment slot. An empty hand picks up the equipped item
# (unequips it to inventory); a full hand tries to equip the held item if it
# matches the slot. Right click unequips to inventory.
func on_equip_slot_pressed(slot: EquipmentSlot) -> void:
	var equip: PlayerEquipment = _get_equipment()
	var inv: PlayerInventory = slot_inventory()
	if equip == null or inv == null:
		return
	var slot_name: String = slot.slot_name
	
	if _held == null:
		# Pick up: unequip current item to cursor
		var current: String = equip.get_equipped(slot_name)
		if current.is_empty():
			return
		_held = {"item_id": current, "count": 1}
		_held_area = -1  # special area for equipment
		_held_index = EQUIP_SLOT_NAMES.find(slot_name)
		_held_origin_area = -1
		_held_origin_index = _held_index
		equip.unequip(slot_name)
		_update_cursor()
		refresh()
		return
	
	# Put down: try to equip held item
	var stack: Dictionary = _held
	var item_id: String = str(stack.get("item_id", ""))
	if item_id.is_empty():
		return
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null or def.category != "armor":
		return
	var item_slot: String = str(def.raw.get("slot", ""))
	if item_slot != slot_name:
		return
	
	# Equip it (current item goes back to inventory automatically)
	if equip.equip(slot_name, item_id):
		if stack.get("count", 1) <= 1:
			_held = null
		else:
			stack["count"] = int(stack.get("count", 1)) - 1
			_held = stack
		_update_cursor()
		refresh()


func on_equip_slot_right_pressed(slot: EquipmentSlot) -> void:
	var equip: PlayerEquipment = _get_equipment()
	if equip == null:
		return
	var slot_name: String = slot.slot_name
	
	# If holding something, don't do anything (let inventory handle it)
	if _held != null:
		return
	
	# Right-click to unequip to inventory
	var current: String = equip.get_equipped(slot_name)
	if current.is_empty():
		return
	equip.unequip(slot_name)
	refresh()


func _get_equipment() -> PlayerEquipment:
	if player == null:
		return null
	return player.get_node_or_null("PlayerEquipment")


# Equipment tooltip (Task 37): show item details for equipment slot.
func show_equip_tooltip(slot_name: String) -> void:
	var equip: PlayerEquipment = _get_equipment()
	if equip == null:
		return
	var item_id: String = equip.get_equipped(slot_name)
	if item_id.is_empty():
		return
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def == null:
		return
	_tooltip_label.text = def.name
	_tooltip_kind.text = "Armor (%s)" % slot_name
	_tooltip_stats.text = "Defense: %d" % def.defense
	if def.raw.has("armor_set_id"):
		var set_id: String = str(def.raw.get("armor_set_id", ""))
		if not set_id.is_empty():
			_tooltip_desc.text = "Set: %s" % set_id.replace("_", " ").capitalize()
		else:
			_tooltip_desc.text = ""
	else:
		_tooltip_desc.text = ""
	_tooltip.visible = true
	_tooltip.position = get_global_mouse_position() + Vector2(24, 24)
	# Clamp to screen
	var vp: Viewport = get_viewport()
	var size: Vector2 = _tooltip.get_combined_minimum_size()
	var max_pos: Vector2 = vp.get_visible_rect().size - size - Vector2(8, 8)
	_tooltip.position = _tooltip.position.clamp(Vector2(8, 8), max_pos)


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


func _return_held() -> void:
	var inv: PlayerInventory = slot_inventory()
	if inv != null:
		var leftover: Variant = inv.place_stack(_held_origin_area, _held_origin_index, _held)
		# The origin cannot have filled up underneath the cursor, so anything
		# left over goes back to wherever it does fit rather than vanishing.
		if leftover != null:
			var dropped: int = inv.add_item(str((leftover as Dictionary)["item_id"]), int((leftover as Dictionary)["count"]))
			if dropped > 0:
				push_warning("[Vortex] held stack could not be returned: %d item(s)" % dropped)
	_held = null
	_update_cursor()
	refresh()


func _process(_delta: float) -> void:
	# The cursor icon is a child of the sheet and follows the mouse in screen
	# space, so it has to be repositioned every frame rather than on click.
	if _held != null and _cursor_icon != null:
		var p: Vector2 = get_global_mouse_position()
		_cursor_icon.position = p + CURSOR_OFFSET
		_cursor_count.position = p + CURSOR_COUNT_OFFSET


# A release that lands on empty sheet, or off the sheet entirely, throws the
# held stack into the world. This is the root's _gui_input rather than
# _unhandled_input: the root has MOUSE_FILTER_STOP, so it is the control that
# sees the release when no slot swallowed it, and the click that picked the item
# up never had to be held down.
func _gui_input(event: InputEvent) -> void:
	if _held == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	# A slot consumed this one if it was a slot press.
	if _cursor_over_panel():
		return
	_drop_held_in_world()
	get_viewport().set_input_as_handled()


func _cursor_over_panel() -> bool:
	if _panel == null:
		return true
	return _panel.get_global_rect().has_point(get_global_mouse_position())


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
	if not holding:
		return
	var stack: Dictionary = _held
	var id: String = str(stack.get("item_id", ""))
	_cursor_icon.texture = ItemRegistry.icon(id)
	var n: int = int(stack.get("count", 0))
	_cursor_count.text = str(n) if n > 1 else ""


# ============================================================
#	Open / close
# ============================================================

func open() -> void:
	_page = 0
	_create_blur()
	visible = true
	refresh()
	toggled.emit(true)


func close() -> void:
	# Closing the sheet never drops what the cursor is holding: a held stack is
	# put back so it cannot be lost by closing mid-pick-up.
	if cancel_held():
		return
	if _pause_menu != null:
		_pause_menu.close()
	visible = false
	hide_tooltip()
	_destroy_blur()
	toggled.emit(false)


func _apply_blur() -> void:
	if _blur_material == null:
		return
	_blur_material.set_shader_parameter("blur_amount", blur_amount)


# The backdrop nodes exist only while the sheet is open. A BackBufferCopy that
# is merely hidden still forces a full-screen copy every frame, and the ColorRect
# still runs the blur shader across every one of those pixels, so a copy left
# parented behind a closed sheet costs real frame time and paints a dark wash
# over gameplay. Freeing them is the only way to get the pass back.
func _create_blur() -> void:
	if _blur_copy != null:
		return
	# BackBufferCopy must sit below the blur rect: the screen texture is only
	# valid for the frame the copy captured. It is a Node2D, so it takes no
	# anchors or mouse filter — COPY_MODE_VIEWPORT covers the whole screen.
	_blur_copy = BackBufferCopy.new()
	_blur_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_blur_copy)
	move_child(_blur_copy, 0)

	_blur_rect = ColorRect.new()
	_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_rect.material = _blur_material
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blur_rect)
	# Behind the sheet, not over it: added last, the blur covered the panel too.
	move_child(_blur_rect, 1)


func _destroy_blur() -> void:
	if _blur_rect != null:
		remove_child(_blur_rect)
		_blur_rect.queue_free()
		_blur_rect = null
	if _blur_copy != null:
		remove_child(_blur_copy)
		_blur_copy.queue_free()
		_blur_copy = null


func _page_count() -> int:
	return maxi(int(ceil(float(PlayerInventory.INV_SIZE) / float(GRID_SLOTS))), 1)


func _set_page(page: int) -> void:
	var pages: int = _page_count()
	_page = ((page % pages) + pages) % pages
	refresh()


func refresh() -> void:
	if player == null:
		return
	var inv: PlayerInventory = player.inventory
	var base: int = _page * GRID_SLOTS
	for i in range(_grid_slots.size()):
		var slot: Slot = _grid_slots[i]
		var index: int = base + i
		slot.index = index
		slot.set_data(inv.get_slot(PlayerInventory.AREA_INV, index) if index < PlayerInventory.INV_SIZE else null)
	for i in range(_hot_slots.size()):
		var hot: Slot = _hot_slots[i]
		hot.set_data(inv.get_slot(PlayerInventory.AREA_HOTBAR, i))
	for i in range(_num_slots.size()):
		var numbered: Slot = _num_slots[i]
		numbered.set_data(inv.get_slot(PlayerInventory.AREA_HOTBAR, i))
		_mark_selected(numbered, i == inv.selected)
	
	# Task 37: refresh equipment slots
	var equip: PlayerEquipment = _get_equipment()
	if equip != null:
		for i in range(_equip_slots.size()):
			var slot: EquipmentSlot = _equip_slots[i]
			var slot_name: String = EQUIP_SLOT_NAMES[i]
			var item_id: String = equip.get_equipped(slot_name)
			slot.set_data(item_id)
	
	if _page_label != null:
		_page_label.text = "Page %d / %d" % [_page + 1, _page_count()]


func _mark_selected(slot: Slot, selected: bool) -> void:
	slot.set_selected(selected)


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	# The material is stateless and costs nothing per frame, so it is built once
	# here. The nodes that actually touch the framebuffer are not: see
	# _create_blur() / _destroy_blur().
	_blur_material = ShaderMaterial.new()
	_blur_material.shader = BLUR_SHADER
	_blur_material.set_shader_parameter("blur_amount", blur_amount)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box("panel", 10.0))
	center.add_child(panel)
	_panel = panel

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# Equipment slot names matching EQUIP_GHOSTS order (head, body, legs, feet)
const EQUIP_SLOT_NAMES := ["head", "body", "legs", "feet"]

# ...existing code...

	# ---- left: equipment column beside the portrait ----
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)

	var equip_col := VBoxContainer.new()
	equip_col.add_theme_constant_override("separation", 6)
	left.add_child(equip_col)

	# Real equipment slots with drag-and-drop (Task 37)
	_equip_slots = []
	for i in range(EQUIP_GHOSTS.size()):
		var slot_name: String = EQUIP_SLOT_NAMES[i]
		var ghost: String = EQUIP_GHOSTS[i]
		var slot: EquipmentSlot = _make_equip_slot(slot_name, ghost)
		_equip_slots.append(slot)
		equip_col.add_child(slot)

	left.add_child(_make_portrait(118.0, 148.0))

	# ---- middle: paged storage grid, then the two hotbar rows ----
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	root.add_child(mid)

	mid.add_child(UITheme.make_title("Inventory", 22))

	var grid := GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(grid)
	for i in range(GRID_SLOTS):
		grid.add_child(_make_slot(PlayerInventory.AREA_INV, i, TIN_PLAIN, BUCKET_GRID))

	var page_row := HBoxContainer.new()
	page_row.add_theme_constant_override("separation", 8)
	page_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(page_row)
	var prev := _make_small_button("<")
	prev.pressed.connect(func() -> void: _set_page(_page - 1))
	page_row.add_child(prev)
	_page_label = _make_label("", FONT_NUM, 74.0)
	page_row.add_child(_page_label)
	var next := _make_small_button(">")
	next.pressed.connect(func() -> void: _set_page(_page + 1))
	page_row.add_child(next)

	var hot_row := HBoxContainer.new()
	hot_row.add_theme_constant_override("separation", 4)
	hot_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(hot_row)
	for i in range(PlayerInventory.HOTBAR_SIZE):
		hot_row.add_child(_make_slot(PlayerInventory.AREA_HOTBAR, i, TIN_BLUE, BUCKET_HOT))

	# Bottom row mirrors the hotbar again and carries the 1-0 key labels.
	var num_row := HBoxContainer.new()
	num_row.add_theme_constant_override("separation", 4)
	num_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(num_row)
	for i in range(PlayerInventory.HOTBAR_SIZE):
		var slot := _make_slot(PlayerInventory.AREA_HOTBAR, i, TIN_BLUE, BUCKET_NUM)
		var num := UITheme.make_label("0" if i == 9 else str(i + 1), FONT_NUM, UITheme.TEXT_MUTED)
		num.position = Vector2(6.0, 2.0)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(num)
		num_row.add_child(slot)

	# ---- right: read-only 2x2 crafting block ----
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	root.add_child(right)

	right.add_child(UITheme.make_label("Craft", 16, UITheme.GOLD_LIGHT))

	var craft_grid := GridContainer.new()
	craft_grid.columns = 2
	craft_grid.add_theme_constant_override("h_separation", 4)
	craft_grid.add_theme_constant_override("v_separation", 4)
	craft_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(craft_grid)
	for i in range(4):
		craft_grid.add_child(_make_deco_slot(TIN_PLAIN))

	var result_row := HBoxContainer.new()
	result_row.add_theme_constant_override("separation", 6)
	result_row.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_child(result_row)
	result_row.add_child(UITheme.make_label(">", 22, UITheme.GOLD))
	result_row.add_child(_make_deco_slot(TIN_BLUE))

	_build_settings_button()
	_build_pause_menu()

	_tooltip = PanelContainer.new()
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

	_build_cursor()


# The icon that rides the mouse while a stack is held. Built last so it draws
# over the sheet and the tooltip, and it never takes mouse input itself.
func _build_cursor() -> void:
	_cursor_icon = UITheme.make_icon("", CURSOR_ICON_SIZE)
	_cursor_icon.name = "HeldCursor"
	_cursor_icon.size = Vector2(CURSOR_ICON_SIZE, CURSOR_ICON_SIZE)
	_cursor_icon.visible = false
	add_child(_cursor_icon)

	_cursor_count = UITheme.make_label("", FONT_COUNT + 2, UITheme.TEXT)
	_cursor_count.name = "HeldCursorCount"
	_cursor_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cursor_count.size = Vector2(CURSOR_ICON_SIZE - 8.0, 20.0)
	_cursor_count.add_theme_color_override("font_outline_color", UITheme.OUTLINE)
	_cursor_count.add_theme_constant_override("outline_size", 4)
	_cursor_count.visible = false
	add_child(_cursor_count)


func _make_slot(area: int, index: int, tint: int, bucket: int) -> Slot:
	var slot := Slot.new()
	slot.area = area
	slot.index = index
	slot.host = self
	slot.tint = tint
	if bucket == BUCKET_GRID:
		_grid_slots.append(slot)
	elif bucket == BUCKET_HOT:
		_hot_slots.append(slot)
	else:
		_num_slots.append(slot)
	return slot


# ============================================================
#	Chrome
# ============================================================

func _make_label(text: String, font_size: int, min_width: float) -> Label:
	var l := UITheme.make_label(text, font_size, UITheme.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if min_width > 0.0:
		l.custom_minimum_size = Vector2(min_width, 0.0)
	return l


func _make_small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(34.0, 28.0)
	UITheme.style_button(b, FONT_NUM + 2)
	return b


# A slot with no inventory binding behind it: equipment, crafting preview, trash.
# Purely visual for now, so it takes no drag payload and shows no tooltip. An
# equipment slot shows a faint silhouette of what belongs in it.
func _make_deco_slot(_tint: int, ghost: String = "") -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_theme_stylebox_override("panel", UITheme.box("slot_empty"))
	if not ghost.is_empty():
		var icon := UITheme.make_icon(ghost, ICON_SIZE)
		icon.position = Vector2((SLOT_SIZE - ICON_SIZE) * 0.5, (SLOT_SIZE - ICON_SIZE) * 0.5)
		icon.modulate = Color(0.55, 0.5, 0.8, 0.28)
		p.add_child(icon)
	return p


# Equipment slot factory (Task 37): creates a real EquipmentSlot bound to a slot name.
func _make_equip_slot(slot_name: String, ghost: String = "") -> EquipmentSlot:
	var slot := EquipmentSlot.new()
	slot.slot_name = slot_name
	slot.host = self
	slot.set_ghost(ghost)
	return slot


func _make_portrait(w: float, h: float) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(w, h)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	frame.add_theme_stylebox_override("panel", UITheme.box("inset"))

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(center)

	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(w - 16.0, h - 16.0)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = _portrait_texture()
	center.add_child(art)

	return frame


# The player's own idle frame, pulled from the same generator the world sprite
# uses, so the portrait always matches what is walking around out there.
func _portrait_texture() -> Texture2D:
	var anim := PlayerAnimation.new()
	anim.update(0.0, Vector2.RIGHT, false)
	return anim.texture()


func _build_settings_button() -> void:
	_settings_button = Button.new()
	_settings_button.text = "settings"
	_settings_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_settings_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_settings_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_settings_button.offset_right = -18.0
	_settings_button.offset_bottom = -14.0
	_settings_button.offset_left = -110.0
	_settings_button.offset_top = -42.0
	_settings_button.text = "Settings"
	UITheme.style_button(_settings_button, 16)
	_settings_button.pressed.connect(_on_settings_pressed)
	add_child(_settings_button)


func _on_settings_pressed() -> void:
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


func show_tooltip(area: int, index: int) -> void:
	if player == null or _tooltip == null:
		return
	var data: Variant = player.inventory.get_slot(area, index)
	if data == null:
		hide_tooltip()
		return
	var stack: Dictionary = data
	var def: ItemDef = ItemRegistry.get_item(str(stack.get("item_id", "")))
	if def == null:
		hide_tooltip()
		return
	var n: int = int(stack.get("count", 0))
	_tooltip_label.text = def.item_name if n <= 1 else "%s  (%d)" % [def.item_name, n]
	_tooltip_label.add_theme_color_override("font_color", UITheme.tier_color(def.tier) if def.tier > 0 else UITheme.TEXT)
	_tooltip_kind.text = def.category.capitalize() + ("  -  Tier %d" % def.tier if def.tier > 0 else "")
	_tooltip_stats.text = _stat_lines(def)
	_tooltip_stats.visible = not _tooltip_stats.text.is_empty()
	_tooltip_desc.text = def.desc
	_tooltip_desc.visible = not def.desc.is_empty()
	_tooltip.visible = true
	_tooltip.reset_size()
	_tooltip.position = get_global_mouse_position() + Vector2(16.0, 16.0)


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
	return "\n".join(lines)


func hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.visible = false


func _panel_style() -> StyleBox:
	return UITheme.box("panel")
