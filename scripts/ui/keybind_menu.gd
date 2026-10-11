extends Control

# Keybind menu. Click a binding, then press any key. Writes through
# InputBindings, which owns user://settings.json.

const FONT_ROW := 18
const FONT_BUTTON := 18
const FONT_SMALL := 14
const KEY_WIDTH := 220.0

var _buttons: Dictionary = {}
var _capturing: String = ""


func _ready() -> void:
	_build()
	_refresh_labels()


func _build() -> void:
	# .clinerules: every UI sets the kit on its root.
	theme = UITheme.theme()

	var bg := ColorRect.new()
	bg.name = "Background"
	# The same flat near-black as the main menu and character creation, so the
	# colour does not shift between screens the player hops between.
	bg.color = Color("0b0b18")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box("panel"))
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

	column.add_child(UITheme.make_title("Controls", 24))
	column.add_child(_make_label("Click a binding, then press any key", FONT_SMALL, UITheme.TEXT_MUTED, false))
	column.add_child(_make_spacer(10))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520.0, 420.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)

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

	var name_label := _make_label(_display_name(action), FONT_ROW, UITheme.TEXT, false)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)

	var key_button := _make_button("", _on_key_pressed.bind(action))
	# The rebind slot is a toggle-like control: it must look pressed while it
	# waits for a key, exactly as character_select styles its pickers.
	key_button.toggle_mode = true
	UITheme.style_tab(key_button, 14)
	key_button.add_theme_stylebox_override("focus", UITheme.box("tab"))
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
			button.button_pressed = true
		else:
			button.text = OS.get_keycode_string(InputBindings.get_binding(action))
			button.button_pressed = false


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
	UITheme.style_button(b, FONT_BUTTON)
	b.add_theme_stylebox_override("focus", UITheme.box("button_hover"))
	b.pressed.connect(handler)
	return b


func _make_label(text: String, size: int, color: Color = UITheme.TEXT, centered: bool = true) -> Label:
	var l := UITheme.make_label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


func _make_spacer(height: int) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0.0, float(height))
	return c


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
	# Back closes the settings and returns to whatever opened it. The main menu
	# does not set a target, so it falls back to itself.
	var dest: String = GameSession.keybind_return_scene
	if dest == "":
		dest = GameSession.MAIN_MENU_SCENE
	# Consume it, so a later visit that forgets to set one cannot inherit a
	# stale destination from this one.
	GameSession.keybind_return_scene = ""
	GameSession.go_to(dest)
