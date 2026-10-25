extends Node2D

var moon_tex: Texture2D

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
		# sun
		draw_circle(Vector2(x,y), 16, Color(1.0, 0.95, 0.8, 0.95))
		draw_circle(Vector2(x,y), 22, Color(1.0, 0.85, 0.5, 0.3))
	var marc = DayNight.moon_arc()
	if marc.z > 0.5 and moon_tex:
		var mx = lerpf(rect.size.x * 0.08, rect.size.x * 0.92, marc.x)
		var my = rect.size.y * 0.74 - marc.y * rect.size.y * 0.56
		var phase = DayNight.moon_phase() if DayNight.has_method("moon_phase") else 0
		var frame_w = moon_tex.get_width() / 8.0
		var frame_h = moon_tex.get_height()
		var src = Rect2(frame_w * phase, 0, frame_w, frame_h)
		var dst = Rect2(mx - frame_w*0.5, my - frame_h*0.5, frame_w, frame_h)
		draw_texture_rect_region(moon_tex, dst, src)
	else:
		var marc2 = DayNight.moon_arc()
		if marc2.z > 0.5:
			var mx = lerpf(rect.size.x * 0.08, rect.size.x * 0.92, marc2.x)
			var my = rect.size.y * 0.74 - marc2.y * rect.size.y * 0.56
			draw_circle(Vector2(mx,my), 10, Color(0.9,0.9,1.0,0.9))
			draw_circle(Vector2(mx,my), 16, Color(0.8,0.8,1.0,0.2))
