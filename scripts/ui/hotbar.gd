class_name Hotbar
extends Control

# Bottom-centre HUD hotbar. The 1-0 keys are hardcoded (not rebindable, by
# design); everything else follows player.inventory.

const SLOT_SIZE := 48.0
const FONT_COUNT := 14
const OUTLINE := Color(0.10, 0.10, 0.18)
const ACCENT := Color(0.92, 0.76, 0.32)
const SELECTED := Color(1, 1, 1)

var player: VortexPlayer = null

var _slots: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	if player == null or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.keycode:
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

	var icon := ColorRect.new()
	icon.name = "Icon"
	icon.color = Color.WHITE
	icon.size = Vector2(30.0, 30.0)
	icon.position = Vector2(9.0, 6.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)

	var count := Label.new()
	count.name = "Count"
	count.add_theme_font_size_override("font_size", FONT_COUNT)
	count.add_theme_color_override("font_color", Color(1, 1, 1))
	count.add_theme_color_override("font_outline_color", OUTLINE)
	count.add_theme_constant_override("outline_size", 4)
	count.position = Vector2(26.0, 28.0)
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(count)

	_slots.append(slot)
	return slot


func _set_slot(index: int, data: Variant) -> void:
	var slot: Control = _slots[index]
	var icon := slot.get_node("Icon") as ColorRect
	var count := slot.get_node("Count") as Label
	if data == null:
		icon.visible = false
		count.text = ""
		return
	var stack: Dictionary = data
	var def: ItemDef = ItemRegistry.get_item(str(stack.get("item_id", "")))
	icon.visible = def != null
	if def != null:
		icon.color = def.icon_color
	count.text = str(int(stack.get("count", 0)))


func _refresh_borders() -> void:
	for i in range(_slots.size()):
		var slot: Control = _slots[i]
		var back := slot.get_child(0) as Panel
		back.add_theme_stylebox_override("panel", _style(i == player.inventory.selected))


func _style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.11, 0.17, 0.92)
	sb.border_color = SELECTED if selected else OUTLINE
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(4)
	return sb

