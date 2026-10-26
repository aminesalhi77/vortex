extends CanvasLayer
class_name SkyGradient

var _rect: ColorRect
var _current_color: Color = Color.WHITE

func _ready() -> void:
	layer = -20
	name = "SkyGradient"
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	set_process(true)

func _process(_delta: float) -> void:
	if not DayNight:
		return
	var h = DayNight.hour()
	var target: Color
	if h >= 8.0 and h < 18.0:
		# Day
		target = Color(0.4, 0.7, 1.0)
	elif h >= 6.0 and h < 8.0:
		# Dawn
		target = Color(0.6, 0.4, 0.7)
	elif h >= 18.0 and h < 20.0:
		# Dusk
		target = Color(1.0, 0.5, 0.3)
	elif h >= 20.0 or h < 6.0:
		# Night
		target = Color(0.05, 0.08, 0.15)
	_current_color = _current_color.lerp(target, 0.05)
	_rect.color = _current_color
