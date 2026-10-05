class_name SpeechMenu
extends Control

# ============================================================
#	SpeechMenu — the V radial menu (task 15h)
# ============================================================
# Task-15 brief §10: 8 slices in a circle; hover a slice -> it highlights; click
# -> a sub-menu of up to 5 lines; click a line -> the player says it and the menu
# closes; right-click or Escape -> close without speaking. Keys 1-8 pick a slice,
# 1-5 a line once a sub-menu is open, V again closes.
#
# Full-screen, MOUSE_FILTER_STOP, so clicks never reach the world; main.gd also
# skips hold-to-mine while blocks_mouse() is true. The game keeps running (no
# pause): you can taunt mid-fight. Frames are UITheme's slot / panel / button
# boxes (no StyleBoxFlat); the dim disc behind the ring is drawn in _draw().

static var _open_menus: int = 0

var speech: Node = null                    # PlayerSpeech
var center: Vector2 = Vector2.ZERO
var radius: float = 132.0
var dead_zone: float = 44.0
var slice_size: Vector2 = Vector2(128, 40)
var hovered: int = -1
var open_slice: int = -1
var slices: Array = []                      # PanelContainer per slice
var _slice_labels: Array = []
var sub: PanelContainer = null
var sub_box: VBoxContainer = null
var line_buttons: Array = []
var _lines: Array = []
var _hint: Label = null


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_INHERIT


static func blocks_mouse() -> bool:
	return _open_menus > 0


func setup(s: Node) -> void:
	speech = s
	var m: Dictionary = (PlayerSpeech.data().get("menu", {}) as Dictionary)
	radius = float(m.get("radius", 132))
	dead_zone = float(m.get("dead_zone", 44))
	var ss: Array = m.get("slice_size", [128, 40])
	slice_size = Vector2(float(ss[0]), float(ss[1]))
	for i: int in int(m.get("slices", 8)):
		var p := PanelContainer.new()
		p.name = "Slice%d" % i
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.custom_minimum_size = slice_size
		p.add_theme_stylebox_override("panel", UITheme.box("slot", 4.0))
		var l := UITheme.make_label("", 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		add_child(p)
		slices.append(p)
		_slice_labels.append(l)
	_hint = UITheme.make_label("Say...", 18, UITheme.GOLD_LIGHT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	sub = PanelContainer.new()
	sub.name = "Lines"
	sub.add_theme_stylebox_override("panel", UITheme.box("panel"))
	sub.visible = false
	add_child(sub)
	sub_box = VBoxContainer.new()
	sub_box.add_theme_constant_override("separation", 4)
	sub.add_child(sub_box)


# ------------------------------------------------------------ open / close
func open(at: Vector2) -> void:
	var scr: Vector2 = get_viewport_rect().size
	var margin: float = radius + slice_size.x * 0.5 + 8.0
	center = Vector2(clampf(at.x, margin, maxf(scr.x - margin, margin)),
		clampf(at.y, radius + slice_size.y + 8.0, maxf(scr.y - radius - slice_size.y - 8.0, radius + slice_size.y + 8.0)))
	var labels: Array = speech.call("slice_labels") if speech != null else []
	for i: int in slices.size():
		(_slice_labels[i] as Label).text = "%d  %s" % [i + 1, str(labels[i]) if i < labels.size() else ""]
		var p: PanelContainer = slices[i]
		p.reset_size()
		p.size = slice_size
		p.position = (slice_center(i) - slice_size * 0.5).round()
	_hint.reset_size()
	_hint.position = (center - _hint.size * 0.5).round()
	hovered = -1
	open_slice = -1
	sub.visible = false
	if not visible:
		_open_menus += 1
	visible = true
	_restyle()
	queue_redraw()


func close() -> void:
	if visible:
		_open_menus = maxi(_open_menus - 1, 0)
	visible = false
	sub.visible = false
	open_slice = -1
	hovered = -1


func _exit_tree() -> void:
	close()


# ------------------------------------------------------------ geometry
func slice_center(i: int) -> Vector2:
	var a: float = TAU * float(i) / float(maxi(slices.size(), 1))      # 0 = top, clockwise
	return center + Vector2(sin(a), -cos(a)) * radius


func slice_at(pos: Vector2) -> int:
	var d: Vector2 = pos - center
	if d.length() < dead_zone or d.length() > radius + slice_size.x * 0.75:
		return -1
	var n: int = maxi(slices.size(), 1)
	var a: float = fposmod(atan2(d.x, -d.y), TAU)
	return int(round(a / (TAU / float(n)))) % n


# ------------------------------------------------------------ choosing
func hover(i: int) -> void:
	if i != hovered:
		hovered = i
		_restyle()


func choose_slice(i: int) -> void:
	if i < 0 or i >= slices.size():
		return
	open_slice = i
	_lines = speech.call("lines_for", i) if speech != null else []
	for b: Variant in line_buttons:
		(b as Node).queue_free()
	line_buttons.clear()
	for j: int in _lines.size():
		var b := Button.new()
		b.name = "Line%d" % j
		b.text = "%d  %s" % [j + 1, str((_lines[j] as Dictionary).get("text", ""))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UITheme.style_button(b, 16)
		b.custom_minimum_size = Vector2(300, 34)
		b.pressed.connect(choose_line.bind(j))
		sub_box.add_child(b)
		line_buttons.append(b)
	sub.visible = not _lines.is_empty()
	sub.reset_size()
	var scr: Vector2 = get_viewport_rect().size
	var right: float = center.x + radius + slice_size.x * 0.5 + 12.0
	var x: float = right if right + sub.size.x < scr.x - 8.0 else center.x - radius - slice_size.x * 0.5 - 12.0 - sub.size.x
	sub.position = Vector2(round(clampf(x, 8.0, scr.x - sub.size.x - 8.0)),
		round(clampf(center.y - sub.size.y * 0.5, 8.0, scr.y - sub.size.y - 8.0)))
	_restyle()


func choose_line(j: int) -> void:
	if j < 0 or j >= _lines.size():
		return
	var l: Dictionary = _lines[j]
	close()
	if speech != null:
		speech.call("say_line", l)


func lines_shown() -> Array:
	var out: Array = []
	for l: Variant in _lines:
		out.append(str((l as Dictionary).get("text", "")))
	return out if sub.visible else []


func _restyle() -> void:
	for i: int in slices.size():
		var nm: String = "slot_selected" if i == open_slice else ("slot_hover" if i == hovered else "slot")
		(slices[i] as PanelContainer).add_theme_stylebox_override("panel", UITheme.box(nm, 4.0))
		(_slice_labels[i] as Label).add_theme_color_override("font_color",
			UITheme.GOLD_LIGHT if i == open_slice or i == hovered else UITheme.TEXT)


func _draw() -> void:
	draw_circle(center, radius + slice_size.x * 0.5 + 10.0, Color(0.03, 0.03, 0.08, 0.55))
	draw_arc(center, radius + slice_size.x * 0.5 + 10.0, 0.0, TAU, 96, UITheme.GOLD_DARK, 2.0)
	draw_arc(center, dead_zone, 0.0, TAU, 48, UITheme.GOLD_DARK, 2.0)
	if hovered >= 0:
		draw_line(center, slice_center(hovered), UITheme.GOLD, 2.0)


# ------------------------------------------------------------ input
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover(slice_at((event as InputEventMouseMotion).position))
		queue_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var i: int = slice_at(mb.position)
			if i >= 0:
				choose_slice(i)
			elif not sub.get_global_rect().has_point(mb.position):
				close()
	accept_event()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("speech"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k: int = (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_9:
			var n: int = k - KEY_1
			if open_slice >= 0 and sub.visible:
				choose_line(n)
			else:
				choose_slice(n)
			get_viewport().set_input_as_handled()
