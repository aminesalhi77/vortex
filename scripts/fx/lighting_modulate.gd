extends CanvasModulate
class_name DayNightLighting

func _ready() -> void:
	name = "DayNightLighting"
	color = Color.WHITE
	set_process(true)

func _process(_delta: float) -> void:
	if not DayNight:
		return
	var h = DayNight.hour()
	if h >= 18.0 and h < 20.0: # dawn (18-20)
		color = Color(1.0, 0.9, 0.7)
	elif h >= 0.0 and h < 8.0: # day (0-8)
		color = Color(1.0, 1.0, 1.0)
	elif h >= 8.0 and h < 10.0: # dusk (8-10)
		color = Color(0.95, 0.75, 0.55)
	elif h >= 10.0 and h < 18.0: # night (10-18)
		if h >= 12.0 and h < 16.0:
			color = Color(0.15, 0.18, 0.28)
		elif h >= 8.0 and h < 10.0: # should not happen
			color = Color(0.4, 0.45, 0.6)
		else:
			color = Color(0.2, 0.24, 0.35)
	else:
		color = Color(1.0, 1.0, 1.0)
