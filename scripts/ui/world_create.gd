extends Control

# World creation: name, seed, size, difficulty.
# Seeds are text here because gameplay seeds are ints — a whole number is used
# as-is, anything else goes through GenRng.seed_from_text(), a hash fixed in our
# own code, so the same text gives the same world on every PC and Godot version.
# A blank seed draws a random number and writes it into the seed text, so every
# world has a seed the player can see and share.

# Sizes match the other screens: a UITheme.make_title plate at 24 like
# character_creation's, body text at 16 (the theme's default_font_size), muted
# field labels at 14 like main_menu's FONT_SMALL, buttons at 18 like
# main_menu's load-panel buttons, toggle tabs at 14 like character_creation's.
const FONT_TITLE := 24
const FONT_LABEL := 14
const FONT_BODY := 16
const FONT_BUTTON := 18
const FONT_TAB := 14
const FIELD_SIZE := Vector2(440.0, 40.0)
const BUTTON_SIZE := Vector2(190.0, 44.0)
const PANEL_MARGIN := 18

const DIFFICULTIES: Array[String] = ["Peaceful", "Normal", "Hardcore"]

var _name_edit: LineEdit
var _seed_edit: LineEdit
var _seed_value_label: Label
var _difficulty: String = GameSession.DEFAULT_DIFFICULTY
var _difficulty_group: ButtonGroup = ButtonGroup.new()
var _size: String = WorldGenConfig.DEFAULT_SIZE
var _size_group: ButtonGroup = ButtonGroup.new()

# Map preview (task 14i). The world for the current seed + size is generated in
# the background by GameSession.pregen; Create reuses it, so starting is
# instant. A blank seed field previews (and later creates) _random_text.
const PREVIEW_SIZE := Vector2(560.0, 250.0)
const PREVIEW_WIDTH := 256
const PREVIEW_HEIGHT := 128
const PREVIEW_DELAY := 0.15		# seconds of no typing before a new preview starts
var _random_text: String = ""
var _preview_rect: TextureRect
var _preview_status: Label
var _preview_bar: ProgressBar
var _preview_timer: Timer


func _ready() -> void:
	_random_text = WorldSeed.random_text()
	_build()
	_refresh_seed_label(_seed_edit.text)
	_name_edit.grab_focus()
	_request_preview()
	GameSession.pregen.preview_ready.connect(_on_preview_ready)


func _exit_tree() -> void:
	# No background generation to disconnect: the preview is instant noise.
	pass


func _process(_delta: float) -> void:
	if _preview_bar == null:
		return
	_preview_bar.visible = false
	# Poll real pregen progress so the bar advances while the world generates.
	if GameSession.pregen.is_busy():
		_preview_bar.visible = true
		_preview_bar.value = GameSession.pregen.progress()
		var status := GameSession.pregen.current_status()
		if not status.is_empty():
			_preview_status.text = "Generating world: %s" % status


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _build() -> void:
	# .clinerules: every UI sets the kit on its root. This is what gives the
	# screen PixelifySans and the themed LineEdit, Button and PanelContainer.
	theme = UITheme.theme()

	var bg := ColorRect.new()
	bg.name = "Background"
	# The same flat near-black as character_creation, which is the screen this
	# one is entered from. SKY_COLOR is a mid blue-grey and read as a different
	# game next to it.
	bg.color = Color("0b0b18")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UITheme.box("panel"))
	center.add_child(panel)

	# Inner margin, as inventory, crafting and the keybind menu all do: the
	# 9-slice frame's own border is art, not padding.
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", PANEL_MARGIN)
	margin.add_theme_constant_override("margin_right", PANEL_MARGIN)
	margin.add_theme_constant_override("margin_top", PANEL_MARGIN)
	margin.add_theme_constant_override("margin_bottom", PANEL_MARGIN)
	panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)
	outer.add_child(UITheme.make_title("World Creation", FONT_TITLE))
	outer.add_child(HSeparator.new())
	outer.add_child(_make_spacer(6))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	outer.add_child(columns)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	columns.add_child(column)
	columns.add_child(_build_preview_column())

	column.add_child(_make_label("World name", FONT_LABEL, UITheme.TEXT_MUTED, false))
	_name_edit = _make_field(GameSession.world_name())
	column.add_child(_name_edit)
	column.add_child(_make_spacer(10))

	column.add_child(_make_label("Seed", FONT_LABEL, UITheme.TEXT_MUTED, false))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	column.add_child(seed_row)

	_seed_edit = _make_field(GameSession.seed_text())
	_seed_edit.placeholder_text = "Leave empty for a random seed"
	_seed_edit.text_changed.connect(_refresh_seed_label)
	seed_row.add_child(_seed_edit)

	var randomize_button := _make_button("Randomize")
	randomize_button.custom_minimum_size = Vector2(140.0, 40.0)
	randomize_button.pressed.connect(_on_randomize_pressed)
	seed_row.add_child(randomize_button)

	_seed_value_label = _make_label("", FONT_LABEL, UITheme.TEXT_MUTED, false)
	column.add_child(_seed_value_label)
	column.add_child(_make_spacer(10))

	column.add_child(_make_label("World size", FONT_LABEL, UITheme.TEXT_MUTED, false))
	var size_row := HBoxContainer.new()
	size_row.add_theme_constant_override("separation", 10)
	column.add_child(size_row)
	_size = GameSession.world_size()
	for value in WorldGenConfig.SIZE_ORDER:
		size_row.add_child(_make_size_button(value))
	column.add_child(_make_label("Every size is 4,000 tiles deep. Same seed + same size = same world.", FONT_LABEL, UITheme.TEXT_MUTED, false))
	column.add_child(_make_spacer(10))

	column.add_child(_make_label("Difficulty", FONT_LABEL, UITheme.TEXT_MUTED, false))
	var difficulty_row := HBoxContainer.new()
	difficulty_row.add_theme_constant_override("separation", 10)
	column.add_child(difficulty_row)
	for value in DIFFICULTIES:
		difficulty_row.add_child(_make_difficulty_button(value))

	column.add_child(_make_label("Difficulty tuning lands with the combat and survival systems.", FONT_LABEL, UITheme.TEXT_MUTED, false))
	column.add_child(_make_spacer(20))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)

	var back_button := _make_button("Back")
	back_button.custom_minimum_size = BUTTON_SIZE
	back_button.pressed.connect(_on_back_pressed)
	actions.add_child(back_button)

	var create_button := _make_button("Create World")
	create_button.custom_minimum_size = BUTTON_SIZE
	create_button.pressed.connect(_on_create_pressed)
	actions.add_child(create_button)


# ============================================================
#	Build helpers
# ============================================================

func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	UITheme.style_button(b, FONT_BUTTON)
	# Every other screen kills the focus ring in favour of the hover frame, so a
	# keyboard-focused button reads the same as a hovered one.
	b.add_theme_stylebox_override("focus", UITheme.box("button_hover"))
	return b


# A toggle in a ButtonGroup: tab.png normal and hovered, tab_active.png pressed,
# so the chosen size / difficulty reads as chosen. character_creation's race and
# class pickers use the same frames.
func _make_toggle(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	UITheme.style_tab(b, FONT_TAB)
	b.add_theme_stylebox_override("focus", UITheme.box("tab"))
	return b


func _make_difficulty_button(value: String) -> Button:
	var b := _make_toggle(value)
	b.button_group = _difficulty_group
	b.button_pressed = value == _difficulty
	b.custom_minimum_size = Vector2(160.0, 42.0)
	b.pressed.connect(_on_difficulty_pressed.bind(value))
	return b


func _make_size_button(value: String) -> Button:
	var b := _make_toggle("%s\n%s wide" % [value.capitalize(), _thousands(WorldGenConfig.width_for(value))])
	b.button_group = _size_group
	b.button_pressed = value == _size
	b.custom_minimum_size = Vector2(120.0, 58.0)
	b.pressed.connect(_on_size_pressed.bind(value))
	return b


static func _thousands(n: int) -> String:
	var s := str(n)
	if s.length() <= 3:
		return s
	return s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)


func _make_field(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size = FIELD_SIZE
	e.add_theme_font_size_override("font_size", FONT_BODY)
	return e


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
#	Seed
# ============================================================

# Seed rules live in WorldSeed (scripts/core/world_seed.gd) so the pause menu
# and the tests use exactly the same ones.
static func seed_to_int(text: String) -> int:
	return WorldSeed.to_int(text)


func _refresh_seed_label(text: String) -> void:
	_schedule_preview()
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		_seed_value_label.text = "No seed typed — using random seed %s (shown in the pause menu)." % _random_text
	elif trimmed.is_valid_int():
		_seed_value_label.text = "Seed value: %s" % trimmed
	else:
		_seed_value_label.text = "Seed value: %d (from the text \"%s\")" % [seed_to_int(trimmed), trimmed]


# ============================================================
#	Map preview
# ============================================================

func _build_preview_column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.add_child(_make_label("World map  (yellow mark = where you start)", FONT_LABEL, UITheme.TEXT_MUTED, false))

	# The inset frame the kit uses for a recessed field — the same one the theme
	# puts behind a LineEdit — instead of a hand-made flat box.
	var frame := PanelContainer.new()
	frame.name = "PreviewFrame"
	frame.add_theme_stylebox_override("panel", UITheme.box("inset", 4.0))
	col.add_child(frame)
	_preview_rect = TextureRect.new()
	_preview_rect.custom_minimum_size = PREVIEW_SIZE
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_preview_rect)

	_preview_bar = ProgressBar.new()
	_preview_bar.min_value = 0.0
	_preview_bar.max_value = 1.0
	_preview_bar.show_percentage = false
	_preview_bar.custom_minimum_size = Vector2(PREVIEW_SIZE.x, 8.0)
	col.add_child(_preview_bar)

	_preview_status = _make_label("", FONT_LABEL, UITheme.TEXT_MUTED, false)
	_preview_status.custom_minimum_size = Vector2(PREVIEW_SIZE.x, 0.0)
	_preview_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_preview_status)
	col.add_child(_make_label("The whole world, sky to bedrock. Create uses this exact world.", FONT_LABEL, UITheme.TEXT_MUTED, false))

	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = PREVIEW_DELAY
	_preview_timer.timeout.connect(_request_preview)
	add_child(_preview_timer)
	return col


# The seed text the world will actually use: what was typed, or the random
# seed drawn for a blank field.
func _effective_seed_text() -> String:
	var t := _seed_edit.text.strip_edges()
	return t if not t.is_empty() else _random_text


func _schedule_preview() -> void:
	if _preview_timer != null:
		_preview_timer.start()


func _request_preview() -> void:
	var seed_text := _effective_seed_text()
	var seed_value := seed_to_int(seed_text)
	_preview_status.text = "Previewing seed \"%s\"…" % seed_text
	var img := _make_preview_image(seed_value, _size)
	_preview_rect.texture = ImageTexture.create_from_image(img)
	_preview_bar.visible = true
	_preview_bar.value = 0.0
	_preview_status.text = "Seed \"%s\" · %s · instant preview" % [_effective_seed_text(), _size.capitalize()]
	# Request the real whole-world preview in the background.
	GameSession.pregen.request(seed_value, _size)


# Called on the main thread when the background pregen finishes a real whole-world preview.
func _on_preview_ready(image: Image, seed_value: int, size_name: String) -> void:
	# Only apply if this is still the seed/size the player sees.
	var current_seed_text := _effective_seed_text()
	var current_seed_value := seed_to_int(current_seed_text)
	if seed_value != current_seed_value or size_name != _size:
		return
	var tex := ImageTexture.create_from_image(image)
	tex.flags = Texture.FLAG_FILTER_NEAREST
	_preview_rect.texture = tex
	_preview_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_bar.visible = false
	_preview_status.text = "Seed \"%s\" · %s · whole-world preview" % [_effective_seed_text(), _size.capitalize()]


# Fast, lightweight map preview: a side-view cross-section of the whole world
# — sky at top, surface biome in the middle, underground layers down to bedrock
# at the bottom — drawn with FastNoiseLite. No WorldData, no WorldGrid, no
# background thread; updates the moment the seed stops changing.
func _make_preview_image(seed_value: int, size_name: String) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = GenRng.noise_seed(seed_value, 1)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018

	var biome := FastNoiseLite.new()
	biome.seed = GenRng.noise_seed(seed_value, 2)
	biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	biome.frequency = 0.006

	var img := Image.create(PREVIEW_WIDTH, PREVIEW_HEIGHT, false, Image.FORMAT_RGBA8)

	var sky := Color(0.30, 0.50, 0.80, 1.0)
	var grass := Constants.top_color(Constants.T_GRASS)
	var dirt := Constants.top_color(Constants.T_DIRT)
	var deep_stone := Constants.top_color(Constants.T_DARK_STONE)
	var bedrock := Constants.top_color(Constants.T_BEDROCK)

	# Surface height per column: rolling hills, flat spawn at center.
	var surface := PackedFloat32Array()
	surface.resize(PREVIEW_WIDTH)
	var center_x := PREVIEW_WIDTH / 2
	var surface_y := PREVIEW_HEIGHT * 0.35		# ~35% from top = sky band
	var bedrock_y := PREVIEW_HEIGHT * 0.92		# ~92% down = bedrock line
	for x in PREVIEW_WIDTH:
		var wx := float(x - center_x) * 0.03
		var h := noise.get_noise_1d(wx) * 14.0
		if abs(float(x - center_x)) / float(center_x) < 0.15:
			h = 0.0
		surface[x] = surface_y + h

	# Build pixel data as RGBA8 bytes.
	var data := PackedByteArray()
	data.resize(PREVIEW_WIDTH * PREVIEW_HEIGHT * 4)
	var idx := 0
	for y in PREVIEW_HEIGHT:
		for x in PREVIEW_WIDTH:
			var sx := int(surface[x])
			var bx := int(bedrock_y)
			var c: Color
			if y < sx:
				c = sky
			elif y < sx + 3:
				c = grass
			elif y < sx + 10:
				c = dirt
			elif y < bx:
				c = deep_stone
			else:
				c = bedrock

			# Horizontal biome tint from low-frequency 1D noise.
			var bn := biome.get_noise_1d(float(x) * 0.02)
			if bn > 0.3:
				c = c.lightened(0.12)
			elif bn < -0.3:
				c = c.darkened(0.12)

			# Spawn marker: yellow post at center surface.
			if abs(float(x - center_x)) < 2.0 and y >= sx - 5 and y < sx:
				c = Color(1.0, 0.85, 0.25, 1.0)

			data[idx] = c.r8
			data[idx + 1] = c.g8
			data[idx + 2] = c.b8
			data[idx + 3] = c.a8
			idx += 4

	return Image.create_from_data(PREVIEW_WIDTH, PREVIEW_HEIGHT, false, Image.FORMAT_RGBA8, data)


# ============================================================
#	Handlers
# ============================================================

func _on_randomize_pressed() -> void:
	_seed_edit.text = WorldSeed.random_text()
	_refresh_seed_label(_seed_edit.text)


func _on_size_pressed(value: String) -> void:
	_size = value
	_schedule_preview()


func _on_difficulty_pressed(value: String) -> void:
	_difficulty = value


func _on_back_pressed() -> void:
	# Task 15d: back to the character, every choice intact.
	GameSession.go_to(GameSession.CHARACTER_SELECT_SCENE)


func _on_create_pressed() -> void:
	var world_name := _name_edit.text.strip_edges()
	if world_name.is_empty():
		world_name = GameSession.DEFAULT_WORLD_NAME
	# A blank field creates the random seed the map is already showing.
	var seed_string := _effective_seed_text()
	GameSession.world_draft = {
		"name": world_name,
		"seed_text": seed_string,
		"seed_value": seed_to_int(seed_string),
		"size": _size,
		"difficulty": _difficulty,
	}
	# Task 15d: the character was made first; world creation is the last step.
	GameSession.go_to(GameSession.LOADING_SCENE)

