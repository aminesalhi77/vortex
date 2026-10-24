class_name DebugMenu
extends CanvasLayer

# ============================================================
#	Debug menu — opened with * (ASCII 42), pauses the world
# ============================================================
# A CanvasLayer above the inventory (layer 10) running PROCESS_MODE_ALWAYS so
# it keeps working while the tree is paused behind it. No blur — just a dark
# veil. Options are plugged in from outside through add_option(), so adding a
# future debug action is one line in main.gd.

const GOD_MODE_META := "debug_god_mode"
# Ghost mode is noclip flight, stored beside god mode. Debug-only: it is never
# saved and never bound to a key, so it can only be reached from this menu.
const GHOST_MODE_META := "debug_ghost_mode"
const PANEL_SIZE := Vector2(500, 400)
const BG_COLOR := Color(0, 0, 0, 0.7)
const COMMON_IDS := ["wood", "stone", "planks", "torch", "copper_ore", "iron_ore"]

var player: VortexPlayer = null
var is_open: bool = false

var _root: Control
var _options: VBoxContainer
var _options_scroll: ScrollContainer
var _give_section: VBoxContainer
var _give_edit: LineEdit


func setup(player_ref: VortexPlayer) -> void:
	player = player_ref


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func add_option(label: String, callable: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(0, 34)
	button.pressed.connect(callable)
	_options.add_child(button)


func show_give_section() -> void:
	_give_section.visible = not _give_section.visible
	if _give_section.visible:
		_give_edit.grab_focus()


func open() -> void:
	if is_open:
		return
	is_open = true
	_root.visible = true
	get_tree().paused = true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	get_tree().paused = false


# The * key and Escape have to be caught HERE, in the _input phase: the tree is
# paused while the menu is open, so main.gd never sees them, and marking the
# event handled keeps InventoryUI (which also listens for Escape while paused)
# from reacting to the same key.
func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	# ASCII 42 = * on any layout (QWERTY Shift+8, AZERTY direct). Skipped while
	# the id field has focus so a stray * can be typed instead of closing.
	if key.unicode == 42:
		if _give_edit != null and _give_edit.has_focus():
			return
		close()
		get_viewport().set_input_as_handled()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UITheme.theme()
	_root.visible = false
	add_child(_root)

	var veil := ColorRect.new()
	veil.color = BG_COLOR
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(veil)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var title := UITheme.make_label("Debug Menu", 26, UITheme.GOLD_LIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(title)

	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 6)

	_options_scroll = ScrollContainer.new()
	_options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_scroll.custom_minimum_size = Vector2(0, 200)
	_options_scroll.add_child(_options)
	column.add_child(_options_scroll)

	_give_section = _build_give_section()
	column.add_child(_give_section)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(close)
	column.add_child(close_btn)


func _build_give_section() -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 6)
	section.visible = false

	var row := HBoxContainer.new()
	_give_edit = LineEdit.new()
	_give_edit.placeholder_text = "item id"
	_give_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_give_edit.text_submitted.connect(_on_give_submitted)
	row.add_child(_give_edit)

	var give_btn := Button.new()
	give_btn.text = "Give"
	give_btn.pressed.connect(_on_give_pressed)
	row.add_child(give_btn)
	section.add_child(row)

	section.add_child(UITheme.make_label("common ids:", 13, UITheme.TEXT_MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	for id: String in COMMON_IDS:
		var button := Button.new()
		button.text = id
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_give_item.bind(id))
		grid.add_child(button)
	section.add_child(grid)
	return section


func _on_give_pressed() -> void:
	_give_item(_give_edit.text)


func _on_give_submitted(text: String) -> void:
	_give_item(text)


func _give_item(id: String) -> void:
	var item_id: String = id.strip_edges()
	if item_id.is_empty() or player == null:
		return
	if ItemRegistry.get_item(item_id) == null:
		print("[Debug] unknown item id: %s" % item_id)
		return
	player.inventory.add_item(item_id, 1)
	print("[Debug] gave 1 %s" % item_id)
