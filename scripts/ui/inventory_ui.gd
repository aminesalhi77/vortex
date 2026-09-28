class_name InventoryUI
extends Control

# 40-slot grid (4 x 10) + a synced hotbar strip. Left-drag moves stacks,
# right-click splits, hovering shows a tooltip. E toggles it.

const SLOT_SIZE := 44.0
const GRID_COLUMNS := 10
const FONT_TITLE := 28
const FONT_COUNT := 13
const FONT_TIP := 16
const OUTLINE := Color(0.10, 0.10, 0.18)
const ACCENT := Color(0.92, 0.76, 0.32)

var player: VortexPlayer = null

var _inv_slots: Array = []
var _hot_slots: Array = []
var _tooltip: PanelContainer
var _tooltip_label: Label


class Slot extends Control:
	var area: int = 0
	var index: int = 0
	var host: InventoryUI = null

	var _back: Panel
	var _icon: ColorRect
	var _count: Label

	func _init() -> void:
		custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		mouse_filter = Control.MOUSE_FILTER_STOP

		_back = Panel.new()
		_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back.add_theme_stylebox_override("panel", _style(false))
		add_child(_back)

		_icon = ColorRect.new()
		_icon.color = Color.WHITE
		_icon.size = Vector2(26.0, 26.0)
		_icon.position = Vector2(9.0, 6.0)
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icon)

		_count = Label.new()
		_count.add_theme_font_size_override("font_size", FONT_COUNT)
		_count.add_theme_color_override("font_color", Color(1, 1, 1))
		_count.add_theme_color_override("font_outline_color", OUTLINE)
		_count.add_theme_constant_override("outline_size", 4)
		_count.position = Vector2(24.0, 24.0)
		_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_count)

		mouse_entered.connect(_on_hover_enter)
		mouse_exited.connect(_on_hover_exit)

	func set_data(data: Variant) -> void:
		if data == null:
			_icon.visible = false
			_count.text = ""
			_back.add_theme_stylebox_override("panel", _style(false))
			return
		var stack: Dictionary = data
		var def: ItemDef = ItemRegistry.get_item(str(stack.get("item_id", "")))
		_icon.visible = def != null
		if def != null:
			_icon.color = def.icon_color
		_count.text = str(int(stack.get("count", 0)))
		_back.add_theme_stylebox_override("panel", _style(true))

	func _style(filled: bool) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.15, 0.22) if filled else Color(0.09, 0.10, 0.15)
		sb.border_color = ACCENT if filled else Color(0.20, 0.22, 0.30)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		return sb

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if host == null:
			return null
		var inv: PlayerInventory = host.slot_inventory()
		if inv == null:
			return null
		var data: Variant = inv.get_slot(area, index)
		if data == null:
			return null
		var stack: Dictionary = data
		var def: ItemDef = ItemRegistry.get_item(str(stack.get("item_id", "")))
		var preview := Panel.new()
		preview.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		var mark := ColorRect.new()
		mark.color = def.icon_color if def != null else Color.WHITE
		mark.size = Vector2(26.0, 26.0)
		mark.position = Vector2(9.0, 9.0)
		preview.add_child(mark)
		set_drag_preview(preview)
		return {"area": area, "index": index}

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if host == null or not (data is Dictionary):
			return
		var inv: PlayerInventory = host.slot_inventory()
		if inv == null:
			return
		var payload: Dictionary = data
		if not payload.has("area"):
			return
		inv.move_or_stack(int(payload["area"]), int(payload["index"]), area, index)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and host != null:
				var inv: PlayerInventory = host.slot_inventory()
				if inv != null:
					inv.split_stack(area, index)

	func _on_hover_enter() -> void:
		if host != null:
			host.show_tooltip(area, index)

	func _on_hover_exit() -> void:
		if host != null:
			host.hide_tooltip()




func _ready() -> void:
	_build()


func setup(player_ref: VortexPlayer) -> void:
	player = player_ref
	if player != null and not player.inventory.changed.is_connected(refresh):
		player.inventory.changed.connect(refresh)
	refresh()


func slot_inventory() -> PlayerInventory:
	if player == null:
		return null
	return player.inventory


func refresh() -> void:
	if player == null:
		return
	for i in range(_inv_slots.size()):
		var slot: Slot = _inv_slots[i]
		slot.set_data(player.inventory.get_slot(PlayerInventory.AREA_INV, i))
	for i in range(_hot_slots.size()):
		var hot_slot: Slot = _hot_slots[i]
		hot_slot.set_data(player.inventory.get_slot(PlayerInventory.AREA_HOTBAR, i))


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var title := Label.new()
	title.text = "Inventory"
	title.add_theme_font_size_override("font_size", FONT_TITLE)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", OUTLINE)
	title.add_theme_constant_override("outline_size", 4)
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(title)

	var grid := GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	for i in range(PlayerInventory.INV_SIZE):
		grid.add_child(_make_slot(PlayerInventory.AREA_INV, i))

	column.add_child(HSeparator.new())

	var hot_row := HBoxContainer.new()
	hot_row.add_theme_constant_override("separation", 4)
	hot_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(hot_row)
	for i in range(PlayerInventory.HOTBAR_SIZE):
		hot_row.add_child(_make_slot(PlayerInventory.AREA_HOTBAR, i))

	_tooltip = PanelContainer.new()
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_theme_stylebox_override("panel", _panel_style())
	add_child(_tooltip)

	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override("font_size", FONT_TIP)
	_tooltip_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_tooltip_label.add_theme_color_override("font_outline_color", OUTLINE)
	_tooltip_label.add_theme_constant_override("outline_size", 4)
	_tooltip.add_child(_tooltip_label)


func _make_slot(area: int, index: int) -> Slot:
	var slot := Slot.new()
	slot.area = area
	slot.index = index
	slot.host = self
	if area == PlayerInventory.AREA_INV:
		_inv_slots.append(slot)
	else:
		_hot_slots.append(slot)
	return slot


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
	_tooltip_label.text = "%s x%d" % [def.item_name, int(stack.get("count", 0))]
	_tooltip.visible = true
	_tooltip.reset_size()
	_tooltip.position = get_global_mouse_position() + Vector2(16.0, 16.0)


func hide_tooltip() -> void:
	if _tooltip != null:
		_tooltip.visible = false


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.13, 0.96)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	return sb
