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
signal quit_to_menu_requested
signal quit_to_desktop_requested

const SLOT_SIZE := 44.0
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

const DEFAULT_BLUR := 4.0
const BLUR_SHADER := preload("res://assets/shaders/blur_bg.gdshader")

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
var _blur_rect: ColorRect = null
var _blur_copy: BackBufferCopy = null
var _blur_material: ShaderMaterial
var _settings_button: Button
var _pause_menu: PauseMenu


class Slot extends Control:
	var area: int = 0
	var index: int = 0
	var host: InventoryUI = null
	var tint: int = 0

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
		_icon.position = Vector2(9.0, 8.0)
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icon)

		_count = Label.new()
		_count.add_theme_font_size_override("font_size", FONT_COUNT)
		_count.add_theme_color_override("font_color", Color(1, 1, 1))
		_count.add_theme_color_override("font_outline_color", OUTLINE)
		_count.add_theme_constant_override("outline_size", 4)
		_count.position = Vector2(23.0, 26.0)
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
		var pair: Array = TIN_BG[tint]
		sb.bg_color = pair[1] if filled else pair[0]
		sb.border_color = TIN_BORDER[tint] if filled else Color(0.34, 0.36, 0.48)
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
	# ALWAYS so Escape still closes the sheet while the tree is paused behind it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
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
#	Open / close
# ============================================================

func open() -> void:
	_page = 0
	_create_blur()
	visible = true
	refresh()
	toggled.emit(true)


func close() -> void:
	if _pause_menu != null:
		_pause_menu.close()
	visible = false
	hide_tooltip()
	_destroy_blur()
	toggled.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _pause_menu != null and _pause_menu.visible:
		_pause_menu.close()
	elif visible:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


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

	_blur_rect = ColorRect.new()
	_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_rect.material = _blur_material
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blur_rect)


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
	if _page_label != null:
		_page_label.text = "Page %d / %d" % [_page + 1, _page_count()]


func _mark_selected(slot: Slot, selected: bool) -> void:
	var back := slot.get_child(0) as Panel
	if back == null:
		return
	var sb := StyleBoxFlat.new()
	var pair: Array = TIN_BG[TIN_BLUE]
	sb.bg_color = pair[1]
	sb.border_color = SELECTED if selected else TIN_BORDER[TIN_BLUE]
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(3)
	back.add_theme_stylebox_override("panel", sb)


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
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# ---- left: equipment column beside the portrait ----
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)

	var equip_col := VBoxContainer.new()
	equip_col.add_theme_constant_override("separation", 6)
	left.add_child(equip_col)
	for _i in range(4):
		equip_col.add_child(_make_deco_slot(TIN_EQUIP))

	left.add_child(_make_portrait(118.0, 148.0))

	# ---- middle: paged storage grid, then the two hotbar rows ----
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	root.add_child(mid)

	mid.add_child(_make_label("Inventory", FONT_TITLE, 0.0))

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
		var num := Label.new()
		num.text = "0" if i == 9 else str(i + 1)
		num.add_theme_font_size_override("font_size", FONT_NUM)
		num.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
		num.add_theme_color_override("font_outline_color", OUTLINE)
		num.add_theme_constant_override("outline_size", 3)
		num.position = Vector2(5.0, 1.0)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(num)
		num_row.add_child(slot)

	# ---- right: read-only 2x2 crafting block ----
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	root.add_child(right)

	right.add_child(_make_label("\u2692", 24, 0.0))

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
	result_row.add_child(_make_label("\u2192", 26, 0.0))
	result_row.add_child(_make_deco_slot(TIN_BLUE))

	_build_settings_button()
	_build_pause_menu()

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
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if min_width > 0.0:
		l.custom_minimum_size = Vector2(min_width, 0.0)
	return l


func _make_small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(32.0, 26.0)
	b.add_theme_font_size_override("font_size", FONT_NUM)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", OUTLINE)
	b.add_theme_constant_override("outline_size", 3)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.16, 0.30, 0.95)
	sb.border_color = TIN_BORDER[TIN_PLAIN]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("focus", sb)
	return b


# A slot with no inventory binding behind it: equipment, crafting preview, trash.
# Purely visual for now, so it takes no drag payload and shows no tooltip.
func _make_deco_slot(tint: int) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = TIN_BG[tint][0]
	sb.border_color = TIN_BORDER[tint]
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_portrait(w: float, h: float) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(w, h)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.12, 1.0)
	sb.border_color = ACCENT
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	frame.add_theme_stylebox_override("panel", sb)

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
	_settings_button.add_theme_font_size_override("font_size", 16)
	_settings_button.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_settings_button.add_theme_color_override("font_hover_color", ACCENT)
	_settings_button.add_theme_color_override("font_outline_color", OUTLINE)
	_settings_button.add_theme_constant_override("outline_size", 4)
	_settings_button.flat = true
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
	_pause_menu.quit_to_menu_pressed.connect(_on_pause_quit_menu)
	_pause_menu.quit_to_desktop_pressed.connect(_on_pause_quit_desktop)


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
