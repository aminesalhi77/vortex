extends Node2D

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not DayNight:
		return
	var vp = get_viewport()
	if not vp:
		return
	var rect = vp.get_visible_rect()
	var sarc = DayNight.sun_arc()
	if sarc.z > 0.5:
		var x = lerpf(rect.size.x * 0.08, rect.size.x * 0.92, sarc.x)
		var y = rect.size.y * 0.74 - sarc.y * rect.size.y * 0.56
		draw_circle(Vector2(x,y), 12, Color(1,1,0.9,0.9))
		draw_circle(Vector2(x,y), 18, Color(1,0.9,0.6,0.25))
	var marc = DayNight.moon_arc()
	if marc.z > 0.5:
		var mx = lerpf(rect.size.x * 0.08, rect.size.x * 0.92, marc.x)
		var my = rect.size.y * 0.74 - marc.y * rect.size.y * 0.56
		draw_circle(Vector2(mx,my), 10, Color(0.9,0.9,1.0,0.9))
		draw_circle(Vector2(mx,my), 16, Color(0.8,0.8,1.0,0.2))
