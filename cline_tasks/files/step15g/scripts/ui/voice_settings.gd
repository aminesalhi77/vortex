class_name VoiceSettings
extends VBoxContainer

# ============================================================
#	VoiceSettings — voice pitch + voice volume sliders (task 15g)
# ============================================================
# Task-15 brief §9: "Options slider: voice pitch (0.8x to 1.2x), separate from
# master SFX" and "voice volume slider (separate from SFX)". A self-contained
# block the settings screen (keybind_menu.gd) adds above its key rows. Values go
# through InputBindings (the owner of user://settings.json): voice_pitch and
# voice_volume. PlayerVoice reads them on every sound; the volume drives the
# "Voice" audio bus, so SFX and music are untouched.
# All styling comes from UITheme (no StyleBoxFlat).

const ROW_FONT := 20
const SLIDER_W := 220.0

var pitch_slider: HSlider = null
var volume_slider: HSlider = null
var _pitch_value: Label = null
var _volume_value: Label = null


func _init() -> void:
	name = "VoiceSettings"
	add_theme_constant_override("separation", 4)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	PlayerVoice.ensure_loaded()
	var st: Dictionary = PlayerVoice.data().get("settings", {})
	var head := UITheme.make_label("Voice", ROW_FONT, UITheme.GOLD_LIGHT)
	add_child(head)
	pitch_slider = _row("Voice pitch", float(st.get("pitch_min", 0.8)), float(st.get("pitch_max", 1.2)), 0.05,
		PlayerVoice.setting_pitch(), _on_pitch)
	_pitch_value = pitch_slider.get_parent().get_child(2) as Label
	volume_slider = _row("Voice volume", 0.0, 100.0, 5.0, round(PlayerVoice.setting_volume() * 100.0), _on_volume)
	_volume_value = volume_slider.get_parent().get_child(2) as Label
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 16)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	test_row.add_child(spacer)
	var test := Button.new()
	test.name = "TestVoice"
	test.text = "Test voice"
	UITheme.style_button(test, 16)
	test.custom_minimum_size = Vector2(SLIDER_W, 32.0)
	test.pressed.connect(_on_test)
	test_row.add_child(test)
	add_child(test_row)
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.box("scroll_track", 0.0))
	add_child(sep)
	_refresh_values()


func _row(label: String, lo: float, hi: float, step_v: float, value: float, handler: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := UITheme.make_label(label, ROW_FONT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step_v
	s.value = value
	s.custom_minimum_size = Vector2(SLIDER_W - 76.0, 28.0)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_stylebox_override("slider", UITheme.box("inset", 2.0))
	s.add_theme_stylebox_override("grabber_area", UITheme.box("bar_frame", 2.0))
	s.add_theme_stylebox_override("grabber_area_highlight", UITheme.box("bar_frame", 2.0))
	s.value_changed.connect(handler)
	row.add_child(s)
	var v := UITheme.make_label("", 18, UITheme.TEXT_MUTED)
	v.custom_minimum_size = Vector2(64.0, 0.0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	add_child(row)
	return s


func _store(key: String, value: float) -> void:
	var ib: Node = get_node_or_null("/root/InputBindings")
	if ib != null:
		ib.call("set_setting_deferred", key, value)


func _on_pitch(v: float) -> void:
	var st: Dictionary = PlayerVoice.data().get("settings", {})
	_store(str(st.get("pitch_key", "voice_pitch")), snappedf(v, 0.01))
	_refresh_values()


func _on_volume(v: float) -> void:
	var st: Dictionary = PlayerVoice.data().get("settings", {})
	_store(str(st.get("volume_key", "voice_volume")), snappedf(v / 100.0, 0.01))
	PlayerVoice.apply_settings()
	_refresh_values()


func _on_test() -> void:
	var gs: Node = get_node_or_null("/root/GameSession")
	var c: Dictionary = {}
	if gs != null and gs.has_method("character_or_default"):
		c = gs.call("character_or_default")
	var app: Dictionary = c.get("appearance", {}) if c.get("appearance", {}) is Dictionary else {}
	PlayerVoice.preview(self, str(c.get("race", "human")), str(app.get("gender", "male")))


func _refresh_values() -> void:
	if _pitch_value != null:
		_pitch_value.text = "%.2fx" % pitch_slider.value
	if _volume_value != null:
		_volume_value.text = "%d%%" % int(volume_slider.value)
