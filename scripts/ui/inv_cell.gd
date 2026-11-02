class_name InvCell
extends Control

# ============================================================
#	InvCell — one Terraria-style slot
# ============================================================
# Used by the inventory sheet (storage, hotbar row, armor, trash, crafting) and
# by the HUD hotbar, so every slot in the game looks the same.
#
# Layers, back to front:
#   frame  — inv_slot.png, greyscale, tinted per slot type. Its alpha is the
#            "Slot opacity" setting, so only the frame fades, never the item.
#   ghost  — faded silhouette of what belongs in an empty slot (armor, trash).
#   icon   — the item, always fully opaque.
#   key    — hotbar number, top-left.
#   count  — stack size, bottom-left like Terraria.
#   ring   — hover (white) or selected (gold) rim, untinted.
#
# The cell holds no game data. It only shows what it is given and reports
# presses and hovers; InventoryUI decides what they mean.

signal pressed(cell: InvCell, button: int)
signal hover_changed(cell: InvCell, on: bool)
signal scrolled(cell: InvCell, step: int)

const KIND_INV := 0		# storage or hotbar slot: area + index
const KIND_EQUIP := 1		# armor slot: slot_name
const KIND_TRASH := 2
const KIND_RECIPE := 3		# crafting result: recipe
const KIND_INGREDIENT := 4	# crafting input: item_id
const KIND_HUD := 5		# HUD hotbar (display only)
const KIND_ACC := 6		# accessories pack: equipment grid slot: column + slot_name (row)

const GHOST_MODULATE := Color(0.80, 0.82, 1.0, 0.30)
const FONT_COUNT := 13
const FONT_KEY := 12

var kind: int = KIND_INV
var area: int = 0
var index: int = 0
var slot_name: String = ""
var column: String = ""		# KIND_ACC: "equip" | "vanity" | "dye"
var item_id: String = ""
var recipe: Recipe = null
var tint: Color = UITheme.SLOT_TINT_STORAGE
var selected: bool = false

var _cell_size: float = 44.0
var _hovered: bool = false
var _filled: bool = false
var _frame: Panel
var _ghost: TextureRect
var _icon: TextureRect
var _key: Label
var _count: Label
var _ring: Panel


func _init(cell_size: float = 44.0, tint_color: Color = UITheme.SLOT_TINT_STORAGE, interactive: bool = true) -> void:
	_cell_size = cell_size
	tint = tint_color
	custom_minimum_size = Vector2(cell_size, cell_size)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE

	_frame = Panel.new()
	_frame.name = "Frame"
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.INV_SLOT))
	add_child(_frame)

	var icon_px: float = _icon_size()
	var inset: Vector2 = Vector2((cell_size - icon_px) * 0.5, (cell_size - icon_px) * 0.5)

	_ghost = UITheme.make_icon("", icon_px)
	_ghost.name = "Ghost"
	_ghost.texture = null
	_ghost.position = inset
	_ghost.modulate = GHOST_MODULATE
	_ghost.visible = false
	add_child(_ghost)

	_icon = UITheme.make_icon("", icon_px)
	_icon.name = "Icon"
	_icon.texture = null
	_icon.position = inset
	_icon.visible = false
	add_child(_icon)

	_key = UITheme.make_label("", FONT_KEY, UITheme.TEXT)
	_key.name = "Key"
	_key.position = Vector2(5.0, 1.0)
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key.visible = false
	add_child(_key)

	_count = UITheme.make_label("", FONT_COUNT, UITheme.TEXT)
	_count.name = "Count"
	_count.size = Vector2(cell_size - 8.0, 16.0)
	_count.position = Vector2(5.0, cell_size - 19.0)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)

	_ring = Panel.new()
	_ring.name = "Ring"
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	add_child(_ring)

	if interactive:
		mouse_entered.connect(_on_mouse_entered)
		mouse_exited.connect(_on_mouse_exited)
	restyle()


# 32 px icons in a 44 px slot, scaled with the slot for other sizes.
func _icon_size() -> float:
	return roundf(_cell_size * 32.0 / 44.0)


# ============================================================
#	Content
# ============================================================

# Shows an item, or clears the cell when id is empty. count <= 1 hides the
# number, like Terraria.
func set_item(id: String, count: int = 1) -> void:
	item_id = id
	if id.is_empty():
		_icon.visible = false
		_icon.texture = null
		_count.text = ""
		_filled = false
	else:
		_icon.texture = ItemRegistry.icon(id)
		_icon.visible = ItemRegistry.get_item(id) != null
		_count.text = str(count) if count > 1 else ""
		_filled = true
	_ghost.visible = (not _filled) and _ghost.texture != null
	restyle()


# Shows a {"item_id", "count"} stack (or null for empty).
func set_stack(data: Variant) -> void:
	if data == null:
		set_item("")
		return
	var stack: Dictionary = data
	set_item(str(stack.get("item_id", "")), int(stack.get("count", 0)))


# Count text that is not a stack size (crafting inputs show "have/need").
func set_count_text(text: String, color: Color = UITheme.TEXT) -> void:
	_count.text = text
	_count.add_theme_color_override("font_color", color)


func set_ghost(texture: Texture2D) -> void:
	_ghost.texture = texture
	_ghost.visible = (not _filled) and texture != null


func set_key(text: String) -> void:
	_key.text = text
	_key.visible = not text.is_empty()


func set_selected(on: bool) -> void:
	selected = on
	restyle()


func set_tint(color: Color) -> void:
	tint = color
	restyle()


func is_filled() -> bool:
	return _filled


func frame() -> Panel:
	return _frame


func icon_rect() -> TextureRect:
	return _icon


# Re-reads the slot opacity, so calling this after a settings change is all a
# cell needs.
func restyle() -> void:
	_frame.self_modulate = UITheme.slot_color(tint)
	if selected:
		_ring.add_theme_stylebox_override("panel", UITheme.box(UITheme.INV_RING_SELECT))
		_ring.visible = true
	elif _hovered:
		_ring.add_theme_stylebox_override("panel", UITheme.box(UITheme.INV_RING_HOVER))
		_ring.visible = true
	else:
		_ring.visible = false
	_key.add_theme_color_override("font_color", UITheme.GOLD_LIGHT if selected else UITheme.TEXT)


# ============================================================
#	Input
# ============================================================

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
		pressed.emit(self, mb.button_index)
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		# Only the crafting column listens; elsewhere the wheel keeps walking
		# the hotbar (Hotbar._unhandled_input), so it is not accepted here.
		if scrolled.get_connections().size() > 0:
			scrolled.emit(self, -1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			accept_event()


func _on_mouse_entered() -> void:
	_hovered = true
	restyle()
	hover_changed.emit(self, true)


func _on_mouse_exited() -> void:
	_hovered = false
	restyle()
	hover_changed.emit(self, false)
