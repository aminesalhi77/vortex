class_name Hotbar
extends Control

# Top-left HUD hotbar, Terraria style: ten slots with the selected item's name
# above them. The 1-0 keys are hardcoded (not rebindable, by design);
# everything else follows player.inventory.
#
# InventoryUI draws its own, clickable hotbar row at exactly ORIGIN when the
# sheet is open, and main.gd hides this one meanwhile, so opening the
# inventory looks like the grid unfolding under the bar.

const SLOT_SIZE := 44.0
const GAP := 4.0
# Top-left corner of slot 1. Leaves room above for the item name / title.
const ORIGIN := Vector2(20.0, 30.0)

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
	if AudioManager != null:
		AudioManager.play_sfx_2d("ui_tab")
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
	var prev_selected: int = player.inventory.selected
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
	if player.inventory.selected != prev_selected and AudioManager != null:
		AudioManager.play_sfx_2d("ui_tab")


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	# Name of the selected item, centred over the bar like Terraria's.
	_held_name = UITheme.make_label("", 16, UITheme.GOLD_LIGHT)
	_held_name.position = Vector2(ORIGIN.x, ORIGIN.y - 24.0)
	_held_name.size = Vector2(bar_width(), 20.0)
	_held_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_held_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_held_name)

	for i in range(PlayerInventory.HOTBAR_SIZE):
		var cell := InvCell.new(SLOT_SIZE, UITheme.SLOT_TINT_STORAGE, false)
		cell.kind = InvCell.KIND_HUD
		cell.index = i
		cell.position = ORIGIN + Vector2(float(i) * (SLOT_SIZE + GAP), 0.0)
		cell.set_key(str((i + 1) % 10))
		add_child(cell)
		_slots.append(cell)


# Width of the ten-slot row. InventoryUI lines its own hotbar row up with this.
static func bar_width() -> float:
	return float(PlayerInventory.HOTBAR_SIZE) * (SLOT_SIZE + GAP) - GAP


func _set_slot(index: int, data: Variant) -> void:
	var cell: InvCell = _slots[index]
	cell.set_stack(data)


func _refresh_borders() -> void:
	for i in range(_slots.size()):
		var cell: InvCell = _slots[i]
		cell.set_selected(i == player.inventory.selected)
	var held: Variant = player.inventory.get_hotbar_selected()
	var def: ItemDef = null
	if held != null:
		def = ItemRegistry.get_item(str((held as Dictionary).get("item_id", "")))
	_held_name.text = def.item_name if def != null else ""
	_held_name.add_theme_color_override("font_color", UITheme.tier_color(def.tier) if def != null and def.tier > 0 else UITheme.GOLD_LIGHT)
