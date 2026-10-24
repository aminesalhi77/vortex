extends Control

# Keybind menu. Click a binding, then press any key. Writes through
# InputBindings, which owns user://settings.json.

# Emitted when the Back button is pressed. The parent (main.gd) owns the
# pause state and decides what to show next — this node never changes the
# scene itself, so closing it cannot regenerate the world.
signal back_pressed

const FONT_TITLE := 34
const FONT_ROW := 18
const FONT_BUTTON := 18
const FONT_SMALL := 14
const KEY_WIDTH := 220.0

var _accent: Color = Constants.top_color(Constants.T_GOLD)
var _muted: Color = Constants.AMBIENT_TINT
var _outline: Color = Color(0.06, 0.06, 0.12)

var _buttons: Dictionary = {}
var _capturing: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	print("[SETTINGS] ready start")
	_build()
	_refresh_labels()
	print("[SETTINGS] ready end")


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Constants.SKY_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _stylebox(Constants.SKY_COLOR.darkened(0.30), _accent))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	column.add_child(_make_label("Controls", FONT_TITLE, Color(1, 1, 1)))
	column.add_child(_make_label("Click a binding, then press any key", FONT_SMALL, _muted, false))
	column.add_child(_make_spacer(10))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520.0, 420.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)

	# Interface: inventory slot opacity, first in the list.
	rows.add_child(InterfaceSettings.new())

	# Task 15g: voice pitch + voice volume sliders, above the key rows.
	rows.add_child(VoiceSettings.new())

	for action: String in InputBindings.DEFAULT_BINDINGS.keys():
		rows.add_child(_make_row(action))

	column.add_child(_make_spacer(14))

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	footer.add_child(_make_button("Reset to Defaults", _on_reset_pressed))
	footer.add_child(_make_button("Back", _on_back_pressed))


func _make_row(action: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)

	var name_label := _make_label(_display_name(action), FONT_ROW, Color(0.97, 0.97, 1.0), false)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)

	var key_button := _make_button("", _on_key_pressed.bind(action))
	key_button.custom_minimum_size = Vector2(KEY_WIDTH, 36.0)
	row.add_child(key_button)
	_buttons[action] = key_button

	return row


func _display_name(action: String) -> String:
	return action.replace("_", " ").capitalize()


func _refresh_labels() -> void:
	for action: String in _buttons.keys():
		var button: Button = _buttons[action]
		if action == _capturing:
			button.text = "Press any key..."
		else:
			button.text = OS.get_keycode_string(InputBindings.get_binding(action))


func _unhandled_input(event: InputEvent) -> void:
	if _capturing.is_empty():
		return
	if event is InputEventKey:
		var ev := event as InputEventKey
		if ev.echo:
			return
		InputBindings.set_binding(_capturing, ev.keycode)
		_capturing = ""
		_refresh_labels()
		get_viewport().set_input_as_handled()


# ============================================================
#	Build helpers
# ============================================================

func _make_button(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FONT_BUTTON)
	b.add_theme_color_override("font_color", Color(0.97, 0.97, 1.0))
	b.add_theme_color_override("font_hover_color", Color(0.10, 0.10, 0.16))
	b.add_theme_color_override("font_pressed_color", Color(0.10, 0.10, 0.16))
	b.add_theme_stylebox_override("normal", _stylebox(Constants.SKY_COLOR.lightened(0.12), _accent))
	b.add_theme_stylebox_override("hover", _stylebox(_accent, _accent.lightened(0.30)))
	b.add_theme_stylebox_override("pressed", _stylebox(_accent.darkened(0.25), _accent.darkened(0.40)))
	b.add_theme_stylebox_override("focus", _stylebox(Constants.SKY_COLOR.lightened(0.18), _accent.lightened(0.35)))
	b.pressed.connect(handler)
	return b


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


func _stylebox(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


# ============================================================
#	Handlers
# ============================================================

func _on_key_pressed(action: String) -> void:
	_capturing = action
	_refresh_labels()


func _on_reset_pressed() -> void:
	InputBindings.reset_defaults()
	_capturing = ""
	_refresh_labels()


func _on_back_pressed() -> void:
	# When main.gd hosts this as an in-game overlay it has connected back_pressed,
	# so just report and let it unpause / hide. When this node is the whole
	# scene (the main menu opened Settings), nothing is connected and the old
	# scene-change path runs instead.
	if get_signal_connection_list("back_pressed").is_empty():
		var dest: String = GameSession.keybind_return_scene
		if dest == "":
			dest = GameSession.MAIN_MENU_SCENE
		GameSession.keybind_return_scene = ""
		GameSession.go_to(dest)
	else:
		back_pressed.emit()
