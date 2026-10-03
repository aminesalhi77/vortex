class_name PauseMenu
extends Control

# Overlay shown above the inventory sheet when the "settings" word is pressed.
# Every button is its own node, so a future Settings screen can move them
# without any of the handlers knowing where they live.

signal resumed
signal settings_pressed
signal quit_to_menu_pressed
signal quit_to_desktop_pressed

const FONT_TITLE := 26
const FONT_BUTTON := 18
const OUTLINE := Color(0.10, 0.10, 0.18)
const ACCENT := Color(0.92, 0.76, 0.32)
const BUTTON_BG := Color(0.13, 0.15, 0.26, 0.96)
const BUTTON_BG_HOVER := Color(0.20, 0.23, 0.40, 0.98)
const BUTTON_BG_PRESSED := Color(0.28, 0.32, 0.55, 1.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func _build() -> void:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.0, 0.0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	theme = UITheme.theme()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box("panel", 10.0))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(UITheme.make_title("Paused", 22))

	# The seed is how a world is shared: same seed + same size = same world.
	var seed_text := GameSession.active_seed_text()
	if not seed_text.is_empty():
		var info := UITheme.make_label("Seed: %s  ·  %s world" % [seed_text, GameSession.active_size_label()], 14)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.name = "SeedLabel"
		column.add_child(info)

	column.add_child(_make_button("Resume Game", _on_resume))
	column.add_child(_make_button("Settings", _on_settings))

	var achievements := _make_button("Achievements", _on_achievements)
	achievements.disabled = true
	achievements.tooltip_text = "Coming soon"
	column.add_child(achievements)
	# After Resume, so keyboard focus still lands on Resume Game first.
	if not seed_text.is_empty():
		column.add_child(_make_button("Copy Seed", _on_copy_seed))

	column.add_child(HSeparator.new())
	column.add_child(_make_button("Quit to Main Menu", _on_quit_to_menu))
	column.add_child(_make_button("Quit to Desktop", _on_quit_to_desktop))


func _make_button(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260.0, 42.0)
	UITheme.style_button(b, FONT_BUTTON)
	b.pressed.connect(handler)
	return b


func _button_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb


func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.14, 0.98)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(7)
	return sb


func open() -> void:
	visible = true
	var panel: PanelContainer = _find_panel()
	if panel == null:
		return
	var first: Button = _first_button(panel)
	if first != null:
		first.grab_focus()


func close() -> void:
	visible = false


func _find_panel() -> PanelContainer:
	for child in get_children():
		if child is CenterContainer:
			var panel: Node = (child as CenterContainer).get_child(0)
			if panel is PanelContainer:
				return panel as PanelContainer
	return null


func _first_button(node: Node) -> Button:
	for child in node.get_children():
		if child is Button:
			return child as Button
		var found: Button = _first_button(child)
		if found != null:
			return found
	return null


func _on_copy_seed() -> void:
	DisplayServer.clipboard_set(GameSession.active_seed_text())


func _on_resume() -> void:
	resumed.emit()


func _on_settings() -> void:
	settings_pressed.emit()


func _on_achievements() -> void:
	pass


func _on_quit_to_menu() -> void:
	quit_to_menu_pressed.emit()


func _on_quit_to_desktop() -> void:
	quit_to_desktop_pressed.emit()

