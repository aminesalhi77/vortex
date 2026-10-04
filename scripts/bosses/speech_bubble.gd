class_name SpeechBubble
extends Node2D
## A boss's line in a bubble over its head: typed out at 40 characters a second,
## held, then faded. Follows the boss; outlives it by its own timer.

const WIDTH := 170.0

var target: Node2D = null
var text: String = ""
var color: Color = Color.WHITE
var _label: Label
var _panel: PanelContainer
var _t: float = 0.0
var _life: float = 3.0
var _anchor: Vector2 = Vector2.ZERO


func _ready() -> void:
	z_index = 120
	z_as_relative = false
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.09, 0.86)
	sb.border_color = color.darkened(0.15)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	UITheme.style_label(_label, 9, color.lerp(Color.WHITE, 0.55), 3)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(minf(WIDTH, 14.0 + text.length() * 5.2), 0)
	_label.text = text
	_label.visible_characters = 0
	_panel.add_child(_label)
	add_child(_panel)
	_life = 2.2 + text.length() / 40.0 + text.length() * 0.035
	_follow()


func _follow() -> void:
	if target != null and is_instance_valid(target):
		var h: float = 60.0
		if "box" in target:
			h = (target.get("box") as Vector2).y
		_anchor = target.global_position + Vector2(0.0, -h - 10.0)
	global_position = _anchor
	_panel.position = Vector2(-_panel.size.x * 0.5, -_panel.size.y - 6.0)


func _process(delta: float) -> void:
	_t += delta
	_label.visible_characters = int(_t * 40.0)
	_follow()
	if _t > _life:
		modulate.a = maxf(1.0 - (_t - _life) / 0.5, 0.0)
		if _t > _life + 0.5:
			queue_free()
	queue_redraw()


func _draw() -> void:
	var c := Color(0.05, 0.03, 0.09, 0.86)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, -7), Vector2(5, -7), Vector2(0, 0)]), c)
