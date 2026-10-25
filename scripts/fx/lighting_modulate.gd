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
	if h >= 18.0 or h < 6.0: # night
		if h >= 22.0 or h < 4.0:
			color = Color(0.08, 0.1, 0.18)
		elif h >= 18.0 and h < 20.0:
			color = Color(0.6, 0.5, 0.4)
		elif h >= 4.0 and h < 6.0:
			color = Color(0.7, 0.6, 0.5)
		else:
			color = Color(0.12, 0.14, 0.25)
	elif h >= 6.0 and h < 18.0: # day
		color = Color.WHITE
	elif h >= 18.0 and h < 20.0: # dusk
		color = Color(0.9, 0.7, 0.5)
	else: # dawn
		color = Color(1.0, 0.8, 0.6)
