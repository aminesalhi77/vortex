class_name InterfaceSettings
extends VBoxContainer

# ============================================================
#	InterfaceSettings — inventory slot opacity slider
# ============================================================
# A self-contained block the settings screen (keybind_menu.gd) adds above the
# Voice block, built the same way as VoiceSettings. The value goes through
# InputBindings (the owner of user://settings.json) under
# UITheme.SLOT_OPACITY_KEY. InventoryUI and Hotbar read it through
# UITheme.slot_opacity() whenever they restyle a slot, so the next time the
# world is shown the slots use it.
# A preview slot beside the slider shows the result while dragging.
# All styling comes from UITheme (no StyleBoxFlat).

const ROW_FONT := 20
const SLIDER_W := 220.0
const PREVIEW_SIZE := 44.0
const PREVIEW_ICON := "wood"

var opacity_slider: HSlider = null
var _opacity_value: Label = null
var _preview_frame: Panel = null


func _init() -> void:
	name = "InterfaceSettings"
	add_theme_constant_override("separation", 4)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	var head := UITheme.make_label("Interface", ROW_FONT, UITheme.GOLD_LIGHT)
	add_child(head)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := UITheme.make_label("Slot opacity", ROW_FONT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)

	row.add_child(_make_preview())

	var s := HSlider.new()
	s.name = "SlotOpacitySlider"
	s.min_value = UITheme.SLOT_OPACITY_MIN * 100.0
	s.max_value = UITheme.SLOT_OPACITY_MAX * 100.0
	s.step = 5.0
	s.value = round(UITheme.slot_opacity() * 100.0)
	s.custom_minimum_size = Vector2(SLIDER_W - 76.0, 28.0)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_stylebox_override("slider", UITheme.box("inset", 2.0))
	s.add_theme_stylebox_override("grabber_area", UITheme.box("bar_frame", 2.0))
	s.add_theme_stylebox_override("grabber_area_highlight", UITheme.box("bar_frame", 2.0))
	s.value_changed.connect(_on_opacity)
	row.add_child(s)
	opacity_slider = s

	var v := UITheme.make_label("", 18, UITheme.TEXT_MUTED)
	v.custom_minimum_size = Vector2(64.0, 0.0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	_opacity_value = v
	add_child(row)

	# Pause on inventory toggle
	var pause_row := HBoxContainer.new()
	pause_row.add_theme_constant_override("separation", 12)
	var pause_label := UITheme.make_label("Pause on inventory", ROW_FONT)
	pause_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_row.add_child(pause_label)
	var pause_check := CheckBox.new()
	pause_check.name = "PauseOnInventoryCheck"
	pause_check.button_pressed = InputBindings.get_setting("pause_on_inventory", true)
	pause_check.toggled.connect(_on_pause_toggled)
	pause_row.add_child(pause_check)
	add_child(pause_row)

	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", UITheme.box("scroll_track", 0.0))
	add_child(sep)
	_refresh()


# A real slot frame with an item in it, drawn exactly like an inventory slot
# (same frame, same Terraria-blue tint), so the slider shows what the player
# will get.
func _make_preview() -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(PREVIEW_SIZE, PREVIEW_SIZE)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_preview_frame = Panel.new()
	_preview_frame.name = "PreviewFrame"
	_preview_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.INV_SLOT))
	_preview_frame.self_modulate = UITheme.slot_color(UITheme.SLOT_TINT_STORAGE)
	holder.add_child(_preview_frame)

	var icon := UITheme.make_icon(PREVIEW_ICON, 32.0)
	icon.position = Vector2((PREVIEW_SIZE - 32.0) * 0.5, (PREVIEW_SIZE - 32.0) * 0.5)
	holder.add_child(icon)
	return holder


func _store(key: String, value: float) -> void:
	var ib: Node = get_node_or_null("/root/InputBindings")
	if ib != null:
		ib.call("set_setting_deferred", key, value)


func _on_opacity(v: float) -> void:
	_store(UITheme.SLOT_OPACITY_KEY, snappedf(v / 100.0, 0.01))
	_refresh()


func _on_pause_toggled(pressed: bool) -> void:
	_store("pause_on_inventory", pressed)
	_refresh()


func _refresh() -> void:
	if opacity_slider == null:
		return
	if _opacity_value != null:
		_opacity_value.text = "%d%%" % int(opacity_slider.value)
	if _preview_frame != null:
		_preview_frame.self_modulate.a = opacity_slider.value / 100.0
