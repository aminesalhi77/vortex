class_name Hotbar
extends Control

# Bottom-centre HUD hotbar. The 1-0 keys are hardcoded (not rebindable, by
# design); everything else follows player.inventory.

const SLOT_SIZE := 48.0
const ICON_SIZE := 32.0
const FONT_COUNT := 14
const OUTLINE := Color(0.10, 0.10, 0.18)
const ACCENT := Color(0.92, 0.76, 0.32)
const SELECTED := Color(1, 1, 1)

var player: VortexPlayer = null

var _slots: Array = []
var _held_name: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Opening the inventory pauses the tree, and a pausable node stops receiving
	# _unhandled_input entirely. Without this the 1-0 keys go dead the moment the
	# sheet opens, which is also where players most want to rearrange their
	# hotbar. PROCESS_MODE_ALWAYS costs nothing here: the handler only reads
	# input and writes the selection, and refresh() already runs off the signal.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func setup(player_ref: VortexPlayer) -> void:
	player = player_ref
	if player != null and not player.inventory.changed.is_connected(refresh):
		player.inventory.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if player == null:
		return
	for i in range(_slots.size()):
		_set_slot(i, player.inventory.get_slot(PlayerInventory.AREA_HOTBAR, i))
	_refresh_borders()


func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	# The wheel is checked before the keys so a notch is only ever one thing.
	if event is InputEventMouseButton:
		_handle_wheel(event as InputEventMouseButton)
		return
	if event is InputEventKey:
		_handle_key(event as InputEventKey)


# Scroll walks the hotbar and wraps both ways: up is the previous slot, down
# the next. It used to zoom the camera from here as well, so one notch moved
# the slot AND the zoom; + / - own the zoom now (VortexPlayer._apply_held_zoom),
# which keeps a continuous hold for zoom and leaves the wheel as slots only.
# PROCESS_MODE_ALWAYS means this still runs with the inventory sheet open and
# the tree paused.
func _handle_wheel(mb: InputEventMouseButton) -> void:
	if not mb.pressed:
		return
	var step: int = 0
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			step = -1
		MOUSE_BUTTON_WHEEL_DOWN:
			step = 1
		_:
			return
	var inv: PlayerInventory = player.inventory
	inv.select_hotbar(wrapi(inv.selected + step, 0, PlayerInventory.HOTBAR_SIZE))
	get_viewport().set_input_as_handled()


# physical_keycode, NOT keycode: the number row is matched by POSITION, so the
# top-left key of the row fires on every layout unshifted. A logical keycode
# needs Shift on AZERTY (where the row prints & é " ' ( è ! ç à), which is why
# only one of the ten keys ever responded there. KEY_0 sits left of KEY_1, so
# slot 10 is that key and not the one to its right.
#
# The wheel is not bound here: it walks the hotbar in _handle_wheel(), so a
# notch is slots only and never also a zoom step.
func _handle_key(k: InputEventKey) -> void:
	if not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_1: player.inventory.select_hotbar(0)
		KEY_2: player.inventory.select_hotbar(1)
		KEY_3: player.inventory.select_hotbar(2)
		KEY_4: player.inventory.select_hotbar(3)
		KEY_5: player.inventory.select_hotbar(4)
		KEY_6: player.inventory.select_hotbar(5)
		KEY_7: player.inventory.select_hotbar(6)
		KEY_8: player.inventory.select_hotbar(7)
		KEY_9: player.inventory.select_hotbar(8)
		KEY_0: player.inventory.select_hotbar(9)


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	var strip := Control.new()
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.offset_top = -(SLOT_SIZE + 20.0)
	strip.offset_bottom = -12.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)

	# Name of the selected item, floating above the bar like Terraria's.
	_held_name = UITheme.make_label("", 16, UITheme.GOLD_LIGHT)
	_held_name.anchor_left = 0.0
	_held_name.anchor_right = 1.0
	_held_name.offset_top = -26.0
	_held_name.offset_bottom = -4.0
	_held_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(_held_name)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(row)

	for i in range(PlayerInventory.HOTBAR_SIZE):
		row.add_child(_make_slot())


func _make_slot() -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var back := Panel.new()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", _style(false))
	slot.add_child(back)

	var icon := UITheme.make_icon("", ICON_SIZE)
	icon.name = "Icon"
	icon.position = Vector2((SLOT_SIZE - ICON_SIZE) * 0.5, (SLOT_SIZE - ICON_SIZE) * 0.5 - 1.0)
	slot.add_child(icon)

	var key := UITheme.make_label(str((_slots.size() + 1) % 10), 12, UITheme.TEXT_MUTED)
	key.position = Vector2(6.0, 2.0)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(key)

	var count := UITheme.make_label("", FONT_COUNT, UITheme.TEXT)
	count.name = "Count"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.size = Vector2(SLOT_SIZE - 8.0, 18.0)
	count.position = Vector2(2.0, SLOT_SIZE - 22.0)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(count)

	_slots.append(slot)
	return slot


func _set_slot(index: int, data: Variant) -> void:
	var slot: Control = _slots[index]
	var icon := slot.get_node("Icon") as TextureRect
	var count := slot.get_node("Count") as Label
	if data == null:
		icon.visible = false
		count.text = ""
		return
	var stack: Dictionary = data
	var id: String = str(stack.get("item_id", ""))
	icon.visible = ItemRegistry.get_item(id) != null
	icon.texture = ItemRegistry.icon(id)
	var n: int = int(stack.get("count", 0))
	count.text = str(n) if n > 1 else ""


func _refresh_borders() -> void:
	for i in range(_slots.size()):
		var slot: Control = _slots[i]
		var back := slot.get_child(0) as Panel
		back.add_theme_stylebox_override("panel", _style(i == player.inventory.selected))
	var held: Variant = player.inventory.get_hotbar_selected()
	var def: ItemDef = null
	if held != null:
		def = ItemRegistry.get_item(str((held as Dictionary).get("item_id", "")))
	_held_name.text = def.item_name if def != null else ""
	_held_name.add_theme_color_override("font_color", UITheme.tier_color(def.tier) if def != null and def.tier > 0 else UITheme.GOLD_LIGHT)


func _style(selected: bool) -> StyleBox:
	return UITheme.box("slot_selected" if selected else "slot")

