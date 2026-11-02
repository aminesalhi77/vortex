extends Node
# ============================================================
#	InputBindings — custom keybinds + sole owner of user://settings.json
#	No class_name: it is registered as an autoload singleton.
# ============================================================

const SETTINGS_PATH := "user://settings.json"

# Keycodes are LOGICAL (label-based), so the key LABELLED "Q" moves left on any
# layout: Q on QWERTY, A on AZERTY, and so on. They must be assigned to
# InputEventKey.keycode, never to physical_keycode — a physical code names a
# fixed US-layout position, so putting KEY_Q there makes the binding fire on the
# key at the QWERTY-Q position (labelled A on AZERTY) and leaves the key
# actually labelled Q dead. That mismatch is why only rightward movement
# responded: move_left looked for a key the player was never pressing, while the
# key they were pressing matched "drop" instead.
const DEFAULT_BINDINGS := {
	"move_up": KEY_Z,
	"move_down": KEY_S,
	"move_left": KEY_Q,
	"move_right": KEY_D,
	"sprint": KEY_SHIFT,
	"jump": KEY_SPACE,
	"inventory": KEY_E,
	"crafting": KEY_C,
	"drop": KEY_A,
	"interact": KEY_F,
	"cycle_tile": KEY_R,
	"pause": KEY_ESCAPE,
	"zoom_in": KEY_EQUAL,
	"zoom_out": KEY_MINUS,
	"renown": KEY_N,
	"dodge": KEY_CTRL,           # task 15e (doc §7.3)
	"speech": KEY_V,             # task 15h: the radial speech menu
	"minecart": KEY_B,           # rails pack: board / leave a minecart
	"mount": KEY_R,              # mounts pack
}

var bindings: Dictionary = {}

var _settings: Dictionary = {}


# Default settings values
const DEFAULT_SETTINGS := {
	"pause_on_inventory": true,
	"player_sounds_mode": "hurt_only",  # "none" | "hurt_only" | "all"
}

func _ready() -> void:
	_settings = _read_file()
	# Apply defaults for missing settings
	for key: String in DEFAULT_SETTINGS:
		if not _settings.has(key):
			_settings[key] = DEFAULT_SETTINGS[key]
	_load_bindings()
	_apply_all()


# ============================================================
#	Bindings
# ============================================================

func get_binding(action: String) -> int:
	return bindings.get(action, 0)


func set_binding(action: String, keycode: int) -> void:
	bindings[action] = keycode
	_settings["keybinds"] = bindings
	_flush()
	_apply_action(action)


func reset_defaults() -> void:
	bindings = DEFAULT_BINDINGS.duplicate()
	_settings["keybinds"] = bindings
	_flush()
	_apply_all()


func is_action_pressed(action: String) -> bool:
	return Input.is_action_pressed(action)


func is_action_just_pressed(action: String) -> bool:
	return Input.is_action_just_pressed(action)


# ============================================================
#	Generic settings (zoom uses this)
# ============================================================

func get_setting(key: String, default_value: Variant) -> Variant:
	return _settings.get(key, default_value)


func set_setting(key: String, value: Variant) -> void:
	_settings[key] = value
	_flush()


# Stores the value now and writes the file once no change has arrived for
# SAVE_DELAY seconds. For values that change many times a second (zoom).
const SAVE_DELAY := 0.5
var _save_timer: Timer = null

func set_setting_deferred(key: String, value: Variant) -> void:
	_settings[key] = value
	if _save_timer == null:
		_save_timer = Timer.new()
		_save_timer.one_shot = true
		_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
		_save_timer.timeout.connect(_flush)
		add_child(_save_timer)
	_save_timer.start(SAVE_DELAY)


# ============================================================
#	Internals
# ============================================================

func _load_bindings() -> void:
	bindings = DEFAULT_BINDINGS.duplicate()
	var saved: Variant = _settings.get("keybinds", null)
	if not (saved is Dictionary):
		return
	var saved_d: Dictionary = saved
	for action: String in DEFAULT_BINDINGS.keys():
		var code: Variant = saved_d.get(action, null)
		# JSON numbers come back as float, so accept both.
		if typeof(code) == TYPE_INT or typeof(code) == TYPE_FLOAT:
			bindings[action] = int(code)


func _apply_all() -> void:
	for action: String in DEFAULT_BINDINGS.keys():
		_apply_action(action)


func _apply_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	# Logical keycode, matching the label-based table above, so the binding
	# follows the key the player actually reads on their layout.
	var ev := InputEventKey.new()
	ev.keycode = get_binding(action)
	InputMap.action_add_event(action, ev)
	# The default map only carries the letter keys. Arrows are bound here too so
	# they work without a settings entry, since several of them are also
	# unreachable through the single-key bindings.
	for keycode: int in ARROW_KEYS.get(action, []):
		var arrow := InputEventKey.new()
		arrow.keycode = keycode
		InputMap.action_add_event(action, arrow)


# Arrow keys bound as a second input for the movement actions. A separate table
# keeps the saved-settings format to one key per action.
const ARROW_KEYS := {
	"move_left": [KEY_LEFT],
	"move_right": [KEY_RIGHT],
	"move_up": [KEY_UP],
	"move_down": [KEY_DOWN],
}


func _read_file() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var text: String = FileAccess.get_file_as_string(SETTINGS_PATH)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var data: Dictionary = parsed
		return data
	return {}


func _flush() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_settings, "\t"))
	f.close()
