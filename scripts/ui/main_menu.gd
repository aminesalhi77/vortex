extends Control

# Main menu. Load stays disabled until save/load (roadmap phase 20);
# Settings opens the keybind menu.

const BUTTON_SIZE := Vector2(360.0, 46.0)
const FONT_TITLE := 76
const FONT_SUBTITLE := 20
const FONT_BUTTON := 22
const FONT_SMALL := 14

var _accent: Color = Constants.top_color(Constants.T_GOLD)
var _muted: Color = Constants.AMBIENT_TINT
var _outline: Color = Color(0.06, 0.06, 0.12)
var _credits_panel: PanelContainer
var _buttons: Array[Button] = []


func _ready() -> void:
	_build()
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Constants.SKY_COLOR
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)

	column.add_child(_make_label(Constants.NAME, FONT_TITLE, Color(1, 1, 1)))
	column.add_child(_make_label("Dig deep. Build shelter. Survive the descent.", FONT_SUBTITLE, _muted))
	column.add_child(_make_spacer(24))

	_add_button(column, "New World", _on_new_world_pressed)
	_add_button(column, "Load", Callable(), true)
	_add_button(column, "Settings", _on_settings_pressed)
	_add_button(column, "Credits", _on_credits_pressed)
	_add_button(column, "Quit", _on_quit_pressed)

	column.add_child(_make_spacer(18))
	column.add_child(_make_label(Constants.VERSION, FONT_SMALL, _muted))

	_credits_panel = _make_credits_panel()
	add_child(_credits_panel)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _credits_panel.visible:
		_credits_panel.visible = false
		get_viewport().set_input_as_handled()


# ============================================================
#	Build helpers
# ============================================================

func _add_button(parent: VBoxContainer, text: String, handler: Callable, disabled: bool = false) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.add_theme_font_size_override("font_size", FONT_BUTTON)
	b.add_theme_color_override("font_color", Color(0.97, 0.97, 1.0))
	b.add_theme_color_override("font_hover_color", Color(0.10, 0.10, 0.16))
	b.add_theme_color_override("font_pressed_color", Color(0.10, 0.10, 0.16))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.66))
	b.add_theme_stylebox_override("normal", _stylebox(Constants.SKY_COLOR.lightened(0.12), _accent))
	b.add_theme_stylebox_override("hover", _stylebox(_accent, _accent.lightened(0.30)))
	b.add_theme_stylebox_override("pressed", _stylebox(_accent.darkened(0.25), _accent.darkened(0.40)))
	b.add_theme_stylebox_override("focus", _stylebox(Constants.SKY_COLOR.lightened(0.18), _accent.lightened(0.35)))
	b.add_theme_stylebox_override("disabled", _stylebox(Constants.SKY_COLOR.darkened(0.18), Constants.SKY_COLOR.darkened(0.02)))
	if disabled:
		b.disabled = true
		b.tooltip_text = "%s is not available yet." % text
	elif handler.is_valid():
		b.pressed.connect(handler)
	parent.add_child(b)
	_buttons.append(b)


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


func _make_credits_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _stylebox(Constants.SKY_COLOR.darkened(0.30), _accent))

	var center := CenterContainer.new()
	panel.add_child(center)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	center.add_child(body)

	body.add_child(_make_label("%s %s" % [Constants.NAME, Constants.VERSION], 34, Color(1, 1, 1)))
	body.add_child(_make_label("Dig deep. Build shelter. Survive the descent.", 18, _muted, false))
	body.add_child(_make_label("A 2D isometric survival-crafting game.", 18, _muted, false))
	body.add_child(_make_label("Built with Godot 4.7.", 18, _muted, false))
	body.add_child(_make_spacer(10))

	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(160.0, 40.0)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.add_theme_font_size_override("font_size", 18)
	close.add_theme_stylebox_override("normal", _stylebox(Constants.SKY_COLOR.lightened(0.12), _accent))
	close.add_theme_stylebox_override("hover", _stylebox(_accent, _accent.lightened(0.30)))
	close.pressed.connect(_on_credits_closed)
	body.add_child(close)

	return panel


# ============================================================
#	Handlers
# ============================================================

func _on_new_world_pressed() -> void:
	GameSession.go_to(GameSession.WORLD_CREATE_SCENE)


func _on_settings_pressed() -> void:
	GameSession.go_to(GameSession.KEYBIND_MENU_SCENE)


func _on_credits_pressed() -> void:
	_credits_panel.visible = true


func _on_credits_closed() -> void:
	_credits_panel.visible = false


func _on_quit_pressed() -> void:
	get_tree().quit()
