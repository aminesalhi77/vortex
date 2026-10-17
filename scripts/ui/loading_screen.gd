extends Control

# Loading screen. Progress is the real threaded load of the gameplay scene.
# The minimum display time only exists so the lore tip is readable when the
# scene loads in a single frame.

const FONT_BODY := 18
const FONT_SMALL := 16
const BAR_SIZE := Vector2(760.0, 26.0)
const BUTTON_SIZE := Vector2(200.0, 44.0)
const MIN_SHOW_SECONDS := 0.6
const TIP_INTERVAL := 4.0

const LORE_TIPS: Array[String] = [
	"Long ago the world above was called Vael — a green continent ruled by nine city-states, each built around a Well.",
	"The Wells were not water. They were holes in the world that went down, past stone, past fire, past everything.",
	"Each city sent expeditions down. None returned.",
	"Two hundred years ago the Wells sealed themselves. Overnight.",
	"The wells are open again — but they hum now. A low, endless resonance the surface people call the Vortex.",
	"You have nothing. You have a hand. And the overwhelming feeling that something is calling you down.",
	"Every layer of the world is a memory — a fossilized moment from the world before the Wells sealed.",
	"The ores are compressed grief. The crystals are frozen voices.",
]

var _progress_bar: ProgressBar
var _percent_label: Label
var _tip_label: Label
var _status_label: Label
var _actions: HBoxContainer
var _packed: PackedScene
var _elapsed: float = 0.0
var _tip_elapsed: float = 0.0
var _tip_index: int = 0
var _finished: bool = false
# World generation progress (0..1), separate from scene resource loading.
var _gen_progress: float = 0.0
var _gen_done: bool = false
# Scene load progress (0..1) from ResourceLoader.
var _scene_progress: float = 0.0
var _scene_loaded: bool = false


func _ready() -> void:
	_build()
	_start()


func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	_tip_elapsed += delta
	if _tip_elapsed >= TIP_INTERVAL:
		_tip_elapsed = 0.0
		_next_tip()
	_poll_load()


# ============================================================
#	Load
# ============================================================

func _start() -> void:
	if not GameSession.has_drafts():
		_fail("No world and character selected.")
		return
	var err: Error = ResourceLoader.load_threaded_request(GameSession.GAMEPLAY_SCENE, "PackedScene", true)
	if err != OK:
		_fail("Could not start loading the world (error %d)." % err)
		return
	# Start world generation in the background if it hasn't been pre-generated yet.
	var seed := GameSession.seed_value()
	var size := GameSession.world_size()
	if not GameSession.pregen.has_key(seed, size):
		GameSession.request_world_preview(seed, size)


func _poll_load() -> void:
	# Track scene resource load progress.
	if not _scene_loaded:
		var progress: Array = []
		var status: int = ResourceLoader.load_threaded_get_status(GameSession.GAMEPLAY_SCENE, progress)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not progress.is_empty():
					_scene_progress = float(progress[0])
			ResourceLoader.THREAD_LOAD_LOADED:
				_scene_progress = 1.0
				_scene_loaded = true
				_packed = ResourceLoader.load_threaded_get(GameSession.GAMEPLAY_SCENE) as PackedScene
				if _packed == null:
					_fail("The world scene could not be read.")
					return
			_:
				_fail("Loading failed.")
				return

	# Track world generation progress.
	if not _gen_done:
		_gen_progress = GameSession.pregen.progress()
		if not GameSession.pregen.is_busy() and GameSession.pregen.has_key(GameSession.seed_value(), GameSession.world_size()):
			_gen_done = true

	# Combined progress: scene load (40%) + world gen (60%).
	var combined := _scene_progress * 0.4 + _gen_progress * 0.6
	if _gen_done and _scene_loaded:
		combined = 1.0
	_set_progress(combined)

	# Status text: world gen pass name while generating, otherwise scene loading.
	if not _gen_done:
		var status := GameSession.pregen.current_status()
		if not status.is_empty():
			_status_label.text = status
			_status_label.visible = true
		else:
			_status_label.text = "Preparing world…"
			_status_label.visible = true
	elif not _scene_loaded:
		_status_label.text = "Loading game scene…"
		_status_label.visible = true

	if _gen_done and _scene_loaded and _elapsed >= MIN_SHOW_SECONDS:
		_finish()


func _finish() -> void:
	_finished = true
	GameSession.go_to_packed(_packed)


func _fail(reason: String) -> void:
	_finished = true
	print("[Vortex] loading failed: %s" % reason)
	_status_label.text = reason
	_status_label.visible = true
	_progress_bar.visible = false
	_percent_label.visible = false
	_actions.visible = true


func _set_progress(value: float) -> void:
	_progress_bar.value = value
	_percent_label.text = "%d%%" % int(value * 100.0)


func _next_tip() -> void:
	_tip_index = (_tip_index + 1) % LORE_TIPS.size()
	_tip_label.text = LORE_TIPS[_tip_index]


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	# .clinerules: every UI sets the kit on its root.
	theme = UITheme.theme()

	var bg := ColorRect.new()
	bg.name = "Background"
	# The same flat near-black as character creation and world creation, so the
	# three screens the player sees back to back do not shift colour.
	bg.color = Color("0b0b18")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	column.add_child(UITheme.make_title("Entering %s" % GameSession.world_name(), 24))
	if GameSession.has_drafts():
		column.add_child(_make_label("%s the %s  ·  %s  ·  seed %d" % [
			GameSession.character_name(), GameSession.character_class(),
			GameSession.difficulty(), GameSession.seed_value(),
		], FONT_SMALL, UITheme.TEXT_MUTED))
	column.add_child(_make_spacer(16))

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 1.0
	_progress_bar.step = 0.001
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = BAR_SIZE
	column.add_child(_progress_bar)

	_percent_label = _make_label("0%", FONT_SMALL, UITheme.TEXT_MUTED)
	column.add_child(_percent_label)
	column.add_child(_make_spacer(18))

	_tip_index = randi() % LORE_TIPS.size()
	_tip_label = _make_label(LORE_TIPS[_tip_index], FONT_BODY, UITheme.TEXT_MUTED)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.custom_minimum_size = Vector2(BAR_SIZE.x, 0.0)
	column.add_child(_tip_label)

	_status_label = _make_label("", FONT_BODY, UITheme.BAD)
	_status_label.visible = false
	column.add_child(_status_label)

	_actions = HBoxContainer.new()
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions.visible = false
	column.add_child(_actions)

	var back_button := _make_button("Back to Menu")
	back_button.custom_minimum_size = BUTTON_SIZE
	back_button.pressed.connect(_on_back_pressed)
	_actions.add_child(back_button)


# ============================================================
#	Build helpers
# ============================================================

func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	UITheme.style_button(b, FONT_BODY)
	b.add_theme_stylebox_override("focus", UITheme.box("button_hover"))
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

func _on_back_pressed() -> void:
	GameSession.go_to(GameSession.MAIN_MENU_SCENE)

