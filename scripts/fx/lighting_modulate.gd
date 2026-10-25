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
	if h >= 6.0 and h < 18.0: # day
		color = Color(1.0, 1.0, 1.0)
	elif h >= 18.0 and h < 20.0: # dusk
		color = Color(0.95, 0.75, 0.55)
	elif h >= 20.0 or h < 6.0: # night
		if h >= 22.0 or h < 4.0:
			color = Color(0.15, 0.18, 0.28)
		elif h >= 4.0 and h < 6.0:
			color = Color(0.4, 0.45, 0.6)
		else:
			color = Color(0.2, 0.24, 0.35)
	else: # dawn
		color = Color(1.0, 0.9, 0.7)
