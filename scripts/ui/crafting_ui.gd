class_name CraftingUI
extends Control

# ============================================================
#	Crafting overlay — station tabs, a searchable recipe list with
#	live have/need input counts, and a quantity selector. Toggled
#	from outside; the Craft button runs the registry transaction.
# ============================================================

const FONT_TITLE := 28
const FONT_BODY := 16
const FONT_SMALL := 13
const FONT_COUNT := 14
const OUTLINE := Color(0.10, 0.10, 0.18)
const ACCENT := Color(0.92, 0.76, 0.32)
const OK_COLOR := Color(0.48, 0.85, 0.56)
const BAD_COLOR := Color(0.89, 0.35, 0.35)
const MUTED := Color(0.60, 0.64, 0.74)
const WHITE := Color(1, 1, 1)
const PANEL_BG := Color(0.07, 0.08, 0.13, 0.96)
const ROW_READY := Color(0.13, 0.21, 0.17)
const ROW_BLOCKED := Color(0.19, 0.14, 0.15)
const ROW_SELECTED := Color(0.20, 0.25, 0.36)

# QTY_MAX is the "Max" button: craft as many times as the inputs allow.
const QTY_ONE := 1
const QTY_FIVE := 5
const QTY_TEN := 10
const QTY_MAX := 0

const LIST_WIDTH := 340.0
const DETAIL_WIDTH := 300.0
const LIST_HEIGHT := 340.0
const ICON_SIZE := 22.0


class RecipeRow extends PanelContainer:
	var recipe: Recipe = null
	var host: CraftingUI = null

	var _icon: ColorRect
	var _name: Label
	var _count: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(0.0, 30.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		add_child(row)

		_icon = ColorRect.new()
		_icon.custom_minimum_size = Vector2(22.0, 22.0)
		_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_icon)

		_name = Label.new()
		_name.add_theme_font_size_override("font_size", 16)
		_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_name)

		_count = Label.new()
		_count.add_theme_font_size_override("font_size", 14)
		_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_count)

		gui_input.connect(_on_gui_input)

	# ready: inputs held AND station usable. selected: row highlight.
	func apply_state(ready: bool, selected: bool) -> void:
		var bg: Color = Color(0.20, 0.25, 0.36) if selected else (Color(0.13, 0.21, 0.17) if ready else Color(0.19, 0.14, 0.15))
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = Color(0.92, 0.76, 0.32) if selected else Color(0.20, 0.22, 0.30)
		sb.set_border_width_all(2 if selected else 1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		add_theme_stylebox_override("panel", sb)
		modulate = Color.WHITE if ready else Color(0.78, 0.76, 0.78, 1.0)
		_icon.color = _recipe_color() if ready else _recipe_color().darkened(0.45)

	func _recipe_color() -> Color:
		if recipe == null:
			return Color.WHITE
		var def: ItemDef = recipe.output_def()
		if def == null:
			return Color.WHITE
		return def.icon_color

	func _on_gui_input(event: InputEvent) -> void:
		if host == null or recipe == null:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				host.select_recipe(recipe)



var player: VortexPlayer = null

# Stations the player can currently use. Phase 5 exposes hand + workbench;
# placed station blocks call set_station_available() once they exist.
var available_stations: Dictionary = {}

var _current_station: String = Stations.HAND
var _selected_recipe: Recipe = null
var _selected_qty: int = QTY_ONE

var _station_buttons: Dictionary = {}
var _qty_buttons: Array[Button] = []
var _search: LineEdit
var _can_craft_only: CheckButton
var _recipe_list: VBoxContainer
var _empty_label: Label
var _detail_title: Label
var _output_icon: ColorRect
var _output_name: Label
var _inputs_box: VBoxContainer
var _station_hint: Label
var _craft_button: Button


func _ready() -> void:
	available_stations[Stations.HAND] = true
	available_stations[Stations.WORKBENCH] = true
	_build()
	_apply_qty(QTY_ONE)
	_update_station_buttons()
	refresh()


# ============================================================
#	Public API
# ============================================================

func setup(player_ref: VortexPlayer) -> void:
	player = player_ref
	if player != null and not player.inventory.changed.is_connected(refresh):
		player.inventory.changed.connect(refresh)
	refresh()


# Called by the owner when the panel becomes visible: hand station, 1x, no filter.
func open() -> void:
	_current_station = Stations.HAND
	_selected_recipe = null
	if _search != null:
		_search.text = ""
	if _can_craft_only != null:
		_can_craft_only.button_pressed = false
	_apply_qty(QTY_ONE)
	_update_station_buttons()
	refresh()


func refresh() -> void:
	if player == null:
		return
	_rebuild_list()
	_refresh_detail()


func select_recipe(recipe: Recipe) -> void:
	_selected_recipe = recipe
	_rebuild_list()
	_refresh_detail()


func set_station_available(station: String, on: bool) -> void:
	if on:
		available_stations[station] = true
	else:
		available_stations.erase(station)
	_update_station_buttons()
	refresh()


func is_station_available(station: String) -> bool:
	return available_stations.get(station, false)



# ============================================================
#	List
# ============================================================

func _rebuild_list() -> void:
	for child: Node in _recipe_list.get_children():
		_recipe_list.remove_child(child)
		child.queue_free()

	var shown: int = 0
	for recipe: Recipe in RecipeRegistry.get_recipes_for_station(_current_station):
		if not _matches(recipe):
			continue
		var row := RecipeRow.new()
		row.host = self
		row.recipe = recipe
		_recipe_list.add_child(row)
		row._name.text = _display_name(recipe)
		row._count.text = "x%d" % recipe.output_count
		row.apply_state(_row_ready(recipe), recipe == _selected_recipe)
		shown += 1
	_empty_label.visible = shown == 0


func _row_ready(recipe: Recipe) -> bool:
	if not is_station_available(recipe.station):
		return false
	return RecipeRegistry.can_craft(recipe, player.inventory)


# Unlock -> station tab -> can-craft toggle -> search substring.
func _matches(recipe: Recipe) -> bool:
	if not RecipeRegistry.is_unlocked(recipe, player.inventory):
		return false
	if recipe.station != _current_station:
		return false
	if _can_craft_only.button_pressed and not RecipeRegistry.can_craft(recipe, player.inventory):
		return false
	var needle: String = _search.text.strip_edges().to_lower()
	if needle.is_empty():
		return true
	return _display_name(recipe).to_lower().contains(needle)


func _display_name(recipe: Recipe) -> String:
	if recipe == null:
		return ""
	var def: ItemDef = recipe.output_def()
	if def == null:
		return recipe.output_item_id
	return def.item_name


# ============================================================
#	Detail
# ============================================================

func _refresh_detail() -> void:
	if player == null:
		return
	for child: Node in _inputs_box.get_children():
		_inputs_box.remove_child(child)
		child.queue_free()

	if _selected_recipe == null:
		_detail_title.text = "Select a recipe"
		_output_icon.visible = false
		_output_name.text = ""
		_station_hint.text = ""
		_craft_button.disabled = true
		_craft_button.text = "Craft"
		return

	var recipe: Recipe = _selected_recipe
	var inv: PlayerInventory = player.inventory
	var out_def: ItemDef = recipe.output_def()

	_detail_title.text = "%s x%d" % [_display_name(recipe), recipe.output_count]
	_output_icon.visible = out_def != null
	_output_icon.color = out_def.icon_color if out_def != null else WHITE
	_output_name.text = "You will get %d x %s" % [recipe.output_count, _display_name(recipe)]

	for entry: Dictionary in recipe.inputs:
		_inputs_box.add_child(_make_input_row(str(entry["item_id"]), int(entry["count"]), inv))

	var station_ok: bool = is_station_available(recipe.station)
	_station_hint.text = "Station: %s" % Stations.display_name(recipe.station)
	if not station_ok:
		_station_hint.text += "  (unavailable - place one nearby)"
	_station_hint.add_theme_color_override("font_color", MUTED if station_ok else BAD_COLOR)

	var craftable: bool = RecipeRegistry.can_craft(recipe, inv)
	_craft_button.disabled = not (station_ok and craftable)
	_craft_button.text = "Craft x%d" % (_craft_total(recipe) * recipe.output_count)



func _make_input_row(item_id: String, need: int, inv: PlayerInventory) -> HBoxContainer:
	var have: int = inv.count_item(item_id)
	var def: ItemDef = ItemRegistry.get_item(item_id)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var icon := ColorRect.new()
	icon.custom_minimum_size = Vector2(16.0, 16.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.color = def.icon_color if def != null else WHITE
	row.add_child(icon)

	var name_label := Label.new()
	name_label.add_theme_font_size_override("font_size", FONT_SMALL)
	name_label.text = def.item_name if def != null else item_id
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)

	var count_label := Label.new()
	count_label.add_theme_font_size_override("font_size", FONT_SMALL)
	count_label.text = "%d/%d" % [have, need]
	count_label.add_theme_color_override("font_color", OK_COLOR if have >= need else BAD_COLOR)
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(count_label)
	return row


func _craft_total(recipe: Recipe) -> int:
	if _selected_qty == QTY_MAX:
		return RecipeRegistry.max_craftable(recipe, player.inventory)
	return _selected_qty


# ============================================================
#	Input
# ============================================================

func _on_craft_pressed() -> void:
	if player == null or _selected_recipe == null:
		return
	if not is_station_available(_selected_recipe.station):
		return
	var times: int = _craft_total(_selected_recipe)
	var made: int = 0
	for i in range(times):
		if not RecipeRegistry.craft(_selected_recipe, player.inventory):
			break
		made += 1
	if made > 0:
		print("[Vortex] crafted %s x%d" % [_selected_recipe.id, made])
	_rebuild_list()
	_refresh_detail()


func _on_station_pressed(station: String) -> void:
	_current_station = station
	_selected_recipe = null
	_update_station_buttons()
	_rebuild_list()
	_refresh_detail()


# text_changed carries the new text; the filter reads the field directly.
func _on_search_changed(_new_text: String) -> void:
	_rebuild_list()


# toggled carries the pressed state, which the filter does not need.
func _on_can_craft_toggled(_pressed: bool) -> void:
	_rebuild_list()


func _apply_qty(qty: int) -> void:
	_selected_qty = qty
	for button: Button in _qty_buttons:
		var value: int = int(button.get_meta("qty", QTY_ONE))
		button.button_pressed = value == qty


func _on_qty_pressed(button: Button) -> void:
	_apply_qty(int(button.get_meta("qty", QTY_ONE)))
	_refresh_detail()


func _update_station_buttons() -> void:
	for station: String in _station_buttons.keys():
		var button: Button = _station_buttons[station]
		button.button_pressed = station == _current_station
		button.add_theme_color_override("font_color", WHITE if is_station_available(station) else MUTED)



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
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var title := _label("Crafting", FONT_TITLE, WHITE)
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(title)

	column.add_child(_build_station_tabs())
	column.add_child(_build_toolbar())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)

	body.add_child(_build_list_column())
	body.add_child(VSeparator.new())
	body.add_child(_build_detail_column())

	var footer := _label("Press C to close", FONT_SMALL, MUTED)
	footer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(footer)


func _build_station_tabs() -> HBoxContainer:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	var group := ButtonGroup.new()
	for station: String in Stations.ALL:
		var button := Button.new()
		button.text = Stations.display_name(station)
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_font_size_override("font_size", FONT_SMALL)
		button.pressed.connect(_on_station_pressed.bind(station))
		tabs.add_child(button)
		_station_buttons[station] = button
	return tabs


func _build_toolbar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)

	_search = LineEdit.new()
	_search.placeholder_text = "Search recipes..."
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(_on_search_changed)
	bar.add_child(_search)

	_can_craft_only = CheckButton.new()
	_can_craft_only.text = "Can craft"
	_can_craft_only.toggled.connect(_on_can_craft_toggled)
	bar.add_child(_can_craft_only)
	return bar



func _build_list_column() -> VBoxContainer:
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(LIST_WIDTH, LIST_HEIGHT)
	left.add_theme_constant_override("separation", 6)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)

	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_recipe_list)

	_empty_label = _label("No recipes match", FONT_BODY, MUTED)
	_empty_label.visible = false
	left.add_child(_empty_label)
	return left


func _build_detail_column() -> VBoxContainer:
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(DETAIL_WIDTH, LIST_HEIGHT)
	right.add_theme_constant_override("separation", 8)

	_detail_title = _label("Select a recipe", FONT_BODY, WHITE)
	right.add_child(_detail_title)

	var output_row := HBoxContainer.new()
	output_row.add_theme_constant_override("separation", 8)
	_output_icon = ColorRect.new()
	_output_icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	_output_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_output_icon.visible = false
	output_row.add_child(_output_icon)
	_output_name = _label("", FONT_SMALL, MUTED)
	_output_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	output_row.add_child(_output_name)
	right.add_child(output_row)

	_inputs_box = VBoxContainer.new()
	_inputs_box.add_theme_constant_override("separation", 4)
	right.add_child(_inputs_box)

	_station_hint = _label("", FONT_SMALL, MUTED)
	right.add_child(_station_hint)

	var qty_row := HBoxContainer.new()
	qty_row.add_theme_constant_override("separation", 6)
	var qty_group := ButtonGroup.new()
	for entry: Array in [["1x", QTY_ONE], ["5x", QTY_FIVE], ["10x", QTY_TEN], ["Max", QTY_MAX]]:
		var button := Button.new()
		button.text = str(entry[0])
		button.toggle_mode = true
		button.button_group = qty_group
		button.add_theme_font_size_override("font_size", FONT_SMALL)
		button.set_meta("qty", int(entry[1]))
		button.pressed.connect(_on_qty_pressed.bind(button))
		qty_row.add_child(button)
		_qty_buttons.append(button)
	right.add_child(qty_row)

	_craft_button = Button.new()
	_craft_button.text = "Craft"
	_craft_button.disabled = true
	_craft_button.pressed.connect(_on_craft_pressed)
	right.add_child(_craft_button)
	return right


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", 4)
	return label


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	return sb

