extends CanvasModulate
class_name DayNightLighting

func _ready() -> void:
	name = "DayNightLighting"
	color = Color.WHITE
	set_process(true)

func _process(_delta: float) -> void:
	if not DayNight:
		return
	var p = DayNight.period()
	var h = DayNight.hour()
	if h >= 10.0 and h < 18.0: # night period per spec
		# pitch black at midnight (h around 14), brighter near edges
		if h >= 12.0 and h < 16.0:
			color = Color(0.05, 0.07, 0.12)
		elif h < 12.0:
			color = Color(0.15, 0.18, 0.28)
		else:
			color = Color(0.15, 0.18, 0.28)
	elif h >= 8.0 and h < 10.0: # dusk
		color = Color(0.9, 0.7, 0.5)
	elif h >= 18.0 and h < 20.0: # dawn
		color = Color(1.0, 0.8, 0.6)
	else: # day
		color = Color.WHITE
