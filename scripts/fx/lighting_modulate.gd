extends CanvasModulate
class_name DayNightLighting

func _ready() -> void:
	name = "DayNightLighting"
	color = Color.WHITE
	set_process(true)

func _process(_delta: float) -> void:
	if not DayNight:
		color = Color.WHITE
		return
	if DayNight.is_day():
		color = Color.WHITE
		return
	if DayNight.is_night():
		color = Color(0.2, 0.2, 0.3)
		return
	var h = DayNight.hour()
	if h >= 18.0 and h < 20.0:
		color = Color(0.9, 0.75, 0.6)
	elif h >= 6.0 and h < 8.0:
		color = Color(1.0, 0.9, 0.75)
	else:
		color = Color.WHITE
