extends Control

# Character select: class, name, appearance.
# The four classes are the ones from the brief: Warrior, Mage, Ranger, Summoner.
# Appearance is swatch-only until player sprites exist.

const FONT_TITLE := 44
const FONT_LABEL := 18
const FONT_BODY := 20
const FIELD_SIZE := Vector2(440.0, 40.0)
const BUTTON_SIZE := Vector2(190.0, 44.0)
const CLASS_BUTTON_SIZE := Vector2(210.0, 44.0)
const SWATCH_SIZE := Vector2(38.0, 38.0)

const CLASSES: Array[Dictionary] = [
	{
		"name": "Warrior",
		"style": "melee, rage resource",
		"weapon": "Sword + shield",
		"bonuses": "+50% melee damage, +25% max HP",
	},
	{
		"name": "Mage",
		"style": "ranged magic, mana resource",
		"weapon": "Staff",
		"bonuses": "+75% spell damage, +50% max mana",
	},
	{
		"name": "Ranger",
		"style": "bows & thrown, focus resource",
		"weapon": "Bow",
		"bonuses": "+50% ranged damage, +30% movement speed",
	},
	{
		"name": "Summoner",
		"style": "minions, soul slots resource",
		"weapon": "Wand",
		"bonuses": "+1 minion slot, minions scale with player level",
	},
]

const SKIN_TONES: Array[Color] = [
	Color(0.98, 0.85, 0.73), Color(0.91, 0.75, 0.60), Color(0.80, 0.62, 0.45),
	Color(0.62, 0.45, 0.31), Color(0.44, 0.30, 0.20), Color(0.29, 0.19, 0.13),
]

const HAIR_COLORS: Array[Color] = [
	Color(0.13, 0.11, 0.12), Color(0.32, 0.20, 0.12), Color(0.62, 0.42, 0.18),
	Color(0.85, 0.78, 0.55), Color(0.72, 0.24, 0.20), Color(0.30, 0.34, 0.66),
]

var _accent: Color = Constants.top_color(Constants.T_GOLD)
var _muted: Color = Constants.AMBIENT_TINT
var _outline: Color = Color(0.06, 0.06, 0.12)
var _name_edit: LineEdit
var _details_label: Label
var _class_index: int = 0
var _skin_index: int = 0
var _hair_index: int = 0
var _class_buttons: Array[Button] = []
var _skin_buttons: Array[Button] = []
var _hair_buttons: Array[Button] = []


func _ready() -> void:
	_build()
	_refresh_details()
	_refresh_swatches()
	_class_buttons[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Constants.SKY_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _stylebox(Constants.SKY_COLOR.darkened(0.30), _accent))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	column.add_child(_make_label("Character", FONT_TITLE, Color(1, 1, 1)))
	column.add_child(_make_spacer(14))

	column.add_child(_make_label("Class", FONT_LABEL, _muted, false))
	var class_row := HBoxContainer.new()
	class_row.add_theme_constant_override("separation", 10)
	column.add_child(class_row)
	var class_group := ButtonGroup.new()
	for i in CLASSES.size():
		class_row.add_child(_make_class_button(i, class_group))

	_details_label = _make_label("", FONT_BODY, Color(0.97, 0.97, 1.0), false)
	_details_label.custom_minimum_size = Vector2(890.0, 0.0)
	_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_details_label)
	column.add_child(_make_spacer(12))

	column.add_child(_make_label("Name", FONT_LABEL, _muted, false))
	_name_edit = LineEdit.new()
	_name_edit.text = GameSession.character_name()
	_name_edit.custom_minimum_size = FIELD_SIZE
	_name_edit.add_theme_font_size_override("font_size", FONT_BODY)
	column.add_child(_name_edit)
	column.add_child(_make_spacer(12))

	column.add_child(_make_label("Appearance", FONT_LABEL, _muted, false))
	_add_swatch_row(column, "Skin", SKIN_TONES, true)
	_add_swatch_row(column, "Hair", HAIR_COLORS, false)
	column.add_child(_make_label("Appearance is applied once player sprite art exists.", FONT_LABEL, _muted, false))
	column.add_child(_make_spacer(20))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)

	var back_button := _make_button("Back")
	back_button.custom_minimum_size = BUTTON_SIZE
	back_button.pressed.connect(_on_back_pressed)
	actions.add_child(back_button)

	var begin_button := _make_button("Begin")
	begin_button.custom_minimum_size = BUTTON_SIZE
	begin_button.pressed.connect(_on_begin_pressed)
	actions.add_child(begin_button)


# ============================================================
#	Build helpers
# ============================================================

func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FONT_BODY)
	b.add_theme_color_override("font_color", Color(0.97, 0.97, 1.0))
	b.add_theme_color_override("font_hover_color", Color(0.10, 0.10, 0.16))
	b.add_theme_color_override("font_pressed_color", Color(0.10, 0.10, 0.16))
	b.add_theme_stylebox_override("normal", _stylebox(Constants.SKY_COLOR.lightened(0.12), _accent))
	b.add_theme_stylebox_override("hover", _stylebox(_accent, _accent.lightened(0.30)))
	b.add_theme_stylebox_override("pressed", _stylebox(_accent.darkened(0.25), _accent.darkened(0.40)))
	b.add_theme_stylebox_override("focus", _stylebox(Constants.SKY_COLOR.lightened(0.18), _accent.lightened(0.35)))
	return b


func _make_class_button(index: int, group: ButtonGroup) -> Button:
	var entry: Dictionary = CLASSES[index]
	var b := _make_button(str(entry["name"]))
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = index == _class_index
	b.custom_minimum_size = CLASS_BUTTON_SIZE
	b.pressed.connect(_on_class_pressed.bind(index))
	_class_buttons.append(b)
	return b


func _add_swatch_row(parent: VBoxContainer, label_text: String, colors: Array[Color], is_skin: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var caption := _make_label(label_text, FONT_LABEL, _muted, false)
	caption.custom_minimum_size = Vector2(84.0, 0.0)
	row.add_child(caption)

	var selected: int = _skin_index if is_skin else _hair_index
	var buttons: Array[Button] = _skin_buttons if is_skin else _hair_buttons
	var group := ButtonGroup.new()
	for i in colors.size():
		var b := Button.new()
		b.custom_minimum_size = SWATCH_SIZE
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = i == selected
		b.pressed.connect(_on_swatch_pressed.bind(is_skin, i))
		row.add_child(b)
		buttons.append(b)

	parent.add_child(row)


func _stylebox(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _swatch_stylebox(color: Color, selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = Color(1.0, 1.0, 1.0) if selected else _outline
	sb.set_border_width_all(4 if selected else 2)
	sb.set_corner_radius_all(4)
	return sb


func _make_label(text: String, size: int, color: Color, centered: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", _outline)
	l.add_theme_constant_override("outline_size", 4)
	if centered:
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


func _make_spacer(height: int) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0.0, float(height))
	return c


# ============================================================
#	Selection
# ============================================================

func _refresh_details() -> void:
	var entry: Dictionary = CLASSES[_class_index]
	_details_label.text = "%s — %s. %s. %s." % [
		str(entry["name"]), str(entry["style"]), str(entry["weapon"]), str(entry["bonuses"]),
	]


func _refresh_swatches() -> void:
	for i in _skin_buttons.size():
		_style_swatch(_skin_buttons[i], SKIN_TONES[i], i == _skin_index)
	for i in _hair_buttons.size():
		_style_swatch(_hair_buttons[i], HAIR_COLORS[i], i == _hair_index)


func _style_swatch(button: Button, color: Color, selected: bool) -> void:
	var sb := _swatch_stylebox(color, selected)
	button.add_theme_stylebox_override("normal", sb)
	button.add_theme_stylebox_override("hover", sb)
	button.add_theme_stylebox_override("pressed", sb)
	button.add_theme_stylebox_override("focus", sb)


# ============================================================
#	Handlers
# ============================================================

func _on_class_pressed(index: int) -> void:
	_class_index = index
	_refresh_details()


func _on_swatch_pressed(is_skin: bool, index: int) -> void:
	if is_skin:
		_skin_index = index
	else:
		_hair_index = index
	_refresh_swatches()


func _on_back_pressed() -> void:
	GameSession.go_to(GameSession.WORLD_CREATE_SCENE)


func _on_begin_pressed() -> void:
	var entry: Dictionary = CLASSES[_class_index]
	var chosen_name := _name_edit.text.strip_edges()
	if chosen_name.is_empty():
		chosen_name = GameSession.DEFAULT_CHARACTER_NAME
	GameSession.character_draft = {
		"name": chosen_name,
		"class": str(entry["name"]),
		"skin": _skin_index,
		"hair": _hair_index,
	}
	GameSession.go_to(GameSession.LOADING_SCENE)

