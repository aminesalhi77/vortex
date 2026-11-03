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
var _browser_category: VBoxContainer
var _browser_list: VBoxContainer
var _browser_list_scroll: ScrollContainer
var _browser_list_title: Label
var _current_category: String = ""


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

	_build_item_browser(column)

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


func _build_item_browser(column: VBoxContainer) -> void:
	_browser_category = VBoxContainer.new()
	_browser_category.add_theme_constant_override("separation", 6)
	_browser_category.visible = false
	
	var cat_label := UITheme.make_label("Select Category", 16, UITheme.GOLD_LIGHT)
	_browser_category.add_child(cat_label)
	
	var categories := ["All", "weapon", "armor", "tool", "block", "material", "mount", "consumable", "food", "potion", "accessory", "wing", "dye"]
	for cat in categories:
		var btn := Button.new()
		btn.text = cat.capitalize()
		btn.custom_minimum_size = Vector2(0, 30)
		btn.pressed.connect(_show_category_items.bind(cat))
		_browser_category.add_child(btn)
	
	column.add_child(_browser_category)
	
	_browser_list = VBoxContainer.new()
	_browser_list.add_theme_constant_override("separation", 6)
	_browser_list.visible = false
	
	var list_header := HBoxContainer.new()
	var back_btn := Button.new()
	back_btn.text = "< Back"
	back_btn.pressed.connect(func(): _browser_list.visible = false; _browser_category.visible = true)
	list_header.add_child(back_btn)
	_browser_list_title = UITheme.make_label("", 16, UITheme.GOLD_LIGHT)
	_browser_list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_browser_list_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_header.add_child(_browser_list_title)
	_browser_list.add_child(list_header)
	
	_browser_list_scroll = ScrollContainer.new()
	_browser_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_browser_list_scroll.custom_minimum_size = Vector2(0, 250)
	_browser_list.add_child(_browser_list_scroll)
	
	var items_vbox := VBoxContainer.new()
	items_vbox.name = "ItemsVBox"
	items_vbox.add_theme_constant_override("separation", 2)
	_browser_list_scroll.add_child(items_vbox)
	
	column.add_child(_browser_list)


func show_browse_items() -> void:
	_give_section.visible = false
	_browser_list.visible = false
	_browser_category.visible = not _browser_category.visible


func _show_category_items(category: String) -> void:
	_current_category = category
	_browser_category.visible = false
	_browser_list.visible = true
	_browser_list_title.text = category.capitalize() + " Items"
	
	var items_vbox: VBoxContainer = _browser_list_scroll.get_node("ItemsVBox")
	# Clear existing
	for child in items_vbox.get_children():
		child.queue_free()
	
	ItemRegistry._ensure_loaded()
	AccessoryCatalog.ensure_loaded()
	
	# Gather ids from every item registry so accessories, wings and dyes show too.
	var ids: Array[String] = []
	for id in ItemRegistry.all_ids():
		if id is String and not ids.has(id):
			ids.append(id)
	for id in AccessoryCatalog.accessory_ids():
		if id is String and not ids.has(id):
			ids.append(id)
	for id in AccessoryCatalog.wing_ids():
		if id is String and not ids.has(id):
			ids.append(id)
	for id in AccessoryCatalog.dye_ids():
		if id is String and not ids.has(id):
			ids.append(id)
	ids.sort_custom(func(a, b): return a < b)
	
	for id in ids:
		var def = ItemRegistry.get_item(id)
		if def == null:
			continue
		var cat = str(def.category) if "category" in def else ""
		if category != "All" and cat != category:
			continue
		if str(def.id).is_empty():
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 40)
		var hbox := HBoxContainer.new()
		btn.add_child(hbox)
		
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(32, 32)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_tex = ItemRegistry.icon(def.id)
		if icon_tex != null:
			icon_rect.texture = icon_tex
		hbox.add_child(icon_rect)
		
		var label := Label.new()
		label.text = "  %s (%s)" % [def.item_name, def.id]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(label)
		
		btn.pressed.connect(_give_item_debug.bind(def.id))
		items_vbox.add_child(btn)


func _give_item_debug(id: String) -> void:
	var item_id: String = id.strip_edges()
	if item_id.is_empty() or player == null:
		return
	var def = ItemRegistry.get_item(item_id)
	if def == null:
		print("[Debug] unknown item id: %s" % item_id)
		return
	var count: int = 99
	if def.category != "block":
		count = 1
	player.inventory.add_item(item_id, count)
	print("[Debug] gave %d %s" % [count, item_id])
