extends Control

# Main menu. Load stays disabled until save/load (roadmap phase 20);
# Settings opens the keybind menu.

const BUTTON_SIZE := Vector2(360.0, 46.0)
const FONT_TITLE := 76
const FONT_SUBTITLE := 20
const FONT_BUTTON := 22
const FONT_SMALL := 14

signal save_play_requested(folder: String)
signal save_delete_requested(folder: String)

var _accent: Color = Constants.top_color(Constants.T_GOLD)
var _muted: Color = Constants.AMBIENT_TINT
var _outline: Color = Color(0.06, 0.06, 0.12)
var _credits_panel: PanelContainer
var _load_panel: PanelContainer
var _load_list: VBoxContainer
var _load_empty: Label
var _buttons: Array[Button] = []
var _confirm_folder: String = ""

# Items shown along the bottom of the menu, a taste of the catalog.
const SHOWCASE := ["copper_pickaxe", "iron_sword", "healing_potion", "crystal_staff", "gold_bar",
	"ruby", "emberite_axe", "torch", "chest", "vortexium_sword", "apple", "well_key"]


# Animated backdrop: depth gradient, drifting motes and a slow violet vortex
# turning behind the title. Pure _draw, no assets.
class MenuBackdrop extends Control:
	var t: float = 0.0
	var motes: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		for i in 90:
			motes.append(Vector3(rng.randf(), rng.randf(), rng.randf()))

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		var bands: int = 24
		for i in bands:
			var k: float = float(i) / float(bands - 1)
			var col: Color = Color("1b1838").lerp(Color("06060c"), k)
			draw_rect(Rect2(0.0, sz.y * float(i) / float(bands), sz.x, sz.y / float(bands) + 1.0), col)
		var c: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.19)
		for arm in 3:
			for j in 60:
				var r: float = 10.0 + float(j) * 6.4
				var a: float = t * 0.25 + float(arm) * TAU / 3.0 + float(j) * 0.11
				var p: Vector2 = c + Vector2(cos(a), sin(a) * 0.42) * r
				var fade: float = 1.0 - float(j) / 60.0
				var dot: float = 2.0 + fade * 2.0
				draw_rect(Rect2(p.floor(), Vector2(dot, dot)), Color(0.55, 0.36, 0.96, 0.16 + 0.5 * fade))
		for m: Vector3 in motes:
			var y: float = fposmod(m.y - t * (0.01 + m.z * 0.02), 1.0)
			var x: float = m.x + sin(t * 0.5 + m.z * 9.0) * 0.004
			var tw: float = 0.35 + 0.65 * absf(sin(t * (0.6 + m.z) + m.x * 20.0))
			var col2: Color = Color(0.84, 0.76, 1.0, 0.55 * tw) if m.z > 0.4 else Color(0.96, 0.86, 0.6, 0.45 * tw)
			draw_rect(Rect2(Vector2(x * sz.x, y * sz.y).floor(), Vector2(2, 2)), col2)


func _ready() -> void:
	_build()
	save_play_requested.connect(_on_save_play)
	save_delete_requested.connect(_on_save_delete)
	if not _buttons.is_empty():
		_buttons[0].grab_focus()
	if MusicManager != null:
		MusicManager.play_stinger("menu_theme")


func _build() -> void:
	theme = UITheme.theme()
	var bg := MenuBackdrop.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)

	var title := _make_label(Constants.NAME.to_upper(), FONT_TITLE, UITheme.GOLD_LIGHT)
	title.add_theme_color_override("font_outline_color", Color("2a1450"))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0.55, 0.36, 0.96, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 6)
	column.add_child(title)
	column.add_child(_make_label("Dig deep. Build shelter. Survive the descent.", FONT_SUBTITLE, UITheme.VIOLET_LIGHT))
	column.add_child(_make_spacer(24))

	_add_button(column, "New World", _on_new_world_pressed)
	_add_button(column, "Load", _on_load_pressed)
	_add_button(column, "Settings", _on_settings_pressed)
	_add_button(column, "Credits", _on_credits_pressed)
	_add_button(column, "Quit", _on_quit_pressed)

	column.add_child(_make_spacer(18))
	var showcase := HBoxContainer.new()
	showcase.alignment = BoxContainer.ALIGNMENT_CENTER
	showcase.add_theme_constant_override("separation", 6)
	showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in SHOWCASE:
		showcase.add_child(UITheme.make_icon(id, 32.0))
	column.add_child(showcase)
	column.add_child(_make_spacer(6))
	column.add_child(_make_label(Constants.VERSION, FONT_SMALL, UITheme.TEXT_MUTED))

	_credits_panel = _make_credits_panel()
	add_child(_credits_panel)

	_load_panel = _make_load_panel()
	add_child(_load_panel)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _confirm_folder.is_empty() and _load_panel != null and _load_panel.visible:
		_close_load_panel()
	elif _credits_panel.visible:
		_credits_panel.visible = false
	get_viewport().set_input_as_handled()


# ============================================================
#	Load a save
# ============================================================

func _make_load_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UITheme.box("panel"))

	var center := CenterContainer.new()
	panel.add_child(center)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	center.add_child(body)

	body.add_child(_make_label("Load a world", 34, Color(1, 1, 1)))

	_load_list = VBoxContainer.new()
	_load_list.add_theme_constant_override("separation", 8)
	_load_list.custom_minimum_size = Vector2(560.0, 0.0)
	body.add_child(_load_list)

	_load_empty = _make_label("No saved worlds yet.", 18, _muted, false)
	body.add_child(_load_empty)

	var close := Button.new()
	close.text = "Back"
	close.custom_minimum_size = Vector2(160.0, 40.0)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(close, 18)
	close.pressed.connect(_close_load_panel)
	body.add_child(close)

	return panel


func _open_load_panel() -> void:
	_confirm_folder = ""
	_refresh_load_list()
	_load_panel.visible = true


func _close_load_panel() -> void:
	_confirm_folder = ""
	_load_panel.visible = false


# One row per save: the world name, when it was last played, Play and Delete.
# Delete asks once, in place, because a mis-click must not lose a world.
func _refresh_load_list() -> void:
	for child in _load_list.get_children():
		child.queue_free()

	var saves := SaveManager.list_saves()
	_load_empty.visible = saves.is_empty()
	for entry: Dictionary in saves:
		_load_list.add_child(_make_save_row(entry))


func _make_save_row(entry: Dictionary) -> Control:
	var folder := str(entry.get("folder", ""))
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)

	var title := UITheme.make_label(str(entry.get("name", folder)), 20, UITheme.TEXT)
	title.custom_minimum_size = Vector2(300.0, 0.0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(title)

	var when := UITheme.make_label("%s  ·  seed %s" % [
		_last_played_text(str(entry.get("last_played", ""))), str(entry.get("seed_text", entry.get("seed", 0))),
	], 15, _muted)
	when.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(when)

	var play := Button.new()
	play.text = "Play"
	play.custom_minimum_size = Vector2(110.0, 38.0)
	UITheme.style_button(play, 18)
	play.pressed.connect(func() -> void: save_play_requested.emit(folder))
	line.add_child(play)

	var remove := Button.new()
	remove.text = "Delete"
	remove.custom_minimum_size = Vector2(110.0, 38.0)
	UITheme.style_button(remove, 18)
	remove.pressed.connect(_on_delete_pressed.bind(folder))
	line.add_child(remove)

	var confirm := HBoxContainer.new()
	confirm.add_theme_constant_override("separation", 8)
	confirm.visible = false
	row.add_child(confirm)

	var question := UITheme.make_label("Delete this world for good?", 16, UITheme.BAD)
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.add_child(question)

	var yes := Button.new()
	yes.text = "Yes, delete"
	yes.custom_minimum_size = Vector2(140.0, 34.0)
	UITheme.style_button(yes, 16)
	yes.pressed.connect(_on_delete_confirmed.bind(folder))
	confirm.add_child(yes)

	var no := Button.new()
	no.text = "Keep"
	no.custom_minimum_size = Vector2(100.0, 34.0)
	UITheme.style_button(no, 16)
	no.pressed.connect(_on_delete_cancelled)
	confirm.add_child(no)

	# The confirm row hangs off this row, so the delete handlers can find both.
	row.set_meta("folder", folder)
	row.set_meta("confirm_row", confirm)
	row.set_meta("open", false)
	return row


func _on_delete_pressed(folder: String) -> void:
	# One confirm step, in place: the pressed row opens its own question and every
	# other row closes, so a mis-click can never reach Delete.
	for child in _load_list.get_children():
		if not (child is Control):
			continue
		var row := child as Control
		(row.get_meta("confirm_row") as Control).visible = false
		row.set_meta("open", false)
	for child2 in _load_list.get_children():
		if not (child2 is Control):
			continue
		var target := child2 as Control
		if str(target.get_meta("folder", "")) != folder:
			continue
		(target.get_meta("confirm_row") as Control).visible = true
		target.set_meta("open", true)
	_confirm_folder = folder


func _on_delete_confirmed(folder: String) -> void:
	SaveManager.delete(folder)
	_confirm_folder = ""
	_refresh_load_list()


func _on_delete_cancelled() -> void:
	_confirm_folder = ""
	_refresh_load_list()


# The save stores an ISO timestamp; show only the part a player reads.
func _last_played_text(stamp: String) -> String:
	if stamp.length() < 10:
		return "never played"
	return stamp.replace("T", "  ").substr(0, 16)


# ============================================================
#	Build helpers
# ============================================================

func _add_button(parent: VBoxContainer, text: String, handler: Callable, disabled: bool = false) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	UITheme.style_button(b, FONT_BUTTON)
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


func _make_credits_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", UITheme.box("panel"))

	var center := CenterContainer.new()
	panel.add_child(center)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	center.add_child(body)

	body.add_child(_make_label("%s %s" % [Constants.NAME, Constants.VERSION], 34, Color(1, 1, 1)))
	body.add_child(_make_label("Dig deep. Build shelter. Survive the descent.", 18, _muted, false))
	body.add_child(_make_label("A 2D side-view survival-crafting game.", 18, _muted, false))
	body.add_child(_make_label("Font: Pixelify Sans (SIL Open Font License).", 16, _muted, false))
	body.add_child(_make_label("Built with Godot 4.7.", 18, _muted, false))
	body.add_child(_make_spacer(10))

	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(160.0, 40.0)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_button(close, 18)
	close.pressed.connect(_on_credits_closed)
	body.add_child(close)

	return panel


# ============================================================
#	Handlers
# ============================================================

func _on_new_world_pressed() -> void:
	# Task 15d: New -> Character -> World -> Loading (doc §0 contradictions table).
	GameSession.go_to(GameSession.CHARACTER_SELECT_SCENE)


func _on_load_pressed() -> void:
	_open_load_panel()


# Play: point the session at the save and take the same path a new world does.
# begin_load() reads the seed, size and character out of world.json, so the
# loading screen sees a world that is ready to generate.
func _on_save_play(folder: String) -> void:
	if not GameSession.begin_load(folder):
		push_error("[Vortex] '%s' could not be opened" % folder)
		_refresh_load_list()
		return
	GameSession.go_to(GameSession.LOADING_SCENE)


func _on_save_delete(folder: String) -> void:
	SaveManager.delete(folder)
	_refresh_load_list()


func _on_settings_pressed() -> void:
	GameSession.go_to(GameSession.KEYBIND_MENU_SCENE)


func _on_credits_pressed() -> void:
	_credits_panel.visible = true


func _on_credits_closed() -> void:
	_credits_panel.visible = false


func _on_quit_pressed() -> void:
	get_tree().quit()
