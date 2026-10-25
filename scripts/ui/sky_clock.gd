extends Control
class_name SkyClock

var _label: Label

func _ready() -> void:
	custom_minimum_size = Vector2(120, 40)
	_label = Label.new()
	add_child(_label)
	set_process(true)

func _process(_delta: float) -> void:
	if not DayNight:
		_label.text = ""
		return
	var p = DayNight.period()
	var h = DayNight.hour()
	var d = DayNight.day()
	var w = ""
	if Weather and Weather.has_method("current_type"):
		w = " " + Weather.current_type
	_label.text = "Day %d | %s %.1f%s" % [d, p, h, w]
