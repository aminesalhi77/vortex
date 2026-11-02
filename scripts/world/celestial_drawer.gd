extends Node2D

var moon_tex: Texture2D
var _redraw_t: float = 0.0

func _process(_delta: float) -> void:
	_redraw_t += _delta
	if _redraw_t < 0.05:	# redraw at ~20 Hz instead of every frame
		return
	_redraw_t = 0.0
	queue_redraw()

func _draw() -> void:
	if not DayNight:
		return
	var vp = get_viewport()
	if not vp:
		return
	var rect = vp.get_visible_rect()
	var h = DayNight.hour()
	var screen_w = rect.size.x
	var screen_h = rect.size.y
	if DayNight.is_day():
		var day_progress = (h - 8.0) / 10.0
		var sun_x = lerpf(0.0, screen_w, day_progress)
		var sun_y = screen_h * 0.75 - sin(day_progress * PI) * screen_h * 0.65
		draw_circle(Vector2(sun_x, sun_y), 28, Color(1.0, 0.98, 0.9, 0.98))
		draw_circle(Vector2(sun_x, sun_y), 40, Color(1.0, 0.9, 0.6, 0.25))
	elif DayNight.is_night():
		var night_progress = 0.0
		if h >= 20.0:
			night_progress = (h - 20.0) / 10.0
		else:
			night_progress = (h + 4.0) / 10.0
		var moon_x = lerpf(0.0, screen_w, night_progress)
		var moon_y = screen_h * 0.75 - sin(night_progress * PI) * screen_h * 0.65
		if moon_tex:
			var phase = 3
			var frame_w = moon_tex.get_width() / 8.0
			var frame_h = moon_tex.get_height()
			var src = Rect2(frame_w * phase, 0, frame_w, frame_h)
			var dst = Rect2(moon_x - frame_w*0.7, moon_y - frame_h*0.7, frame_w*1.4, frame_h*1.4)
			draw_texture_rect_region(moon_tex, dst, src, Color(1, 1, 1, 1))
		else:
			draw_circle(Vector2(moon_x, moon_y), 26, Color(1, 1, 1, 0.95))
			draw_circle(Vector2(moon_x, moon_y), 40, Color(1, 1, 1, 0.2))
	else:
		# dusk/dawn - show appropriate
		if h >= 18.0 and h < 20.0:
			var night_progress = (h - 18.0) / 2.0
			var moon_x = lerpf(0.0, screen_w * 0.3, night_progress)
			var moon_y = screen_h * 0.75 - sin(min(night_progress, 1.0) * PI) * screen_h * 0.4
			if moon_tex:
				var phase = 3
				var frame_w = moon_tex.get_width() / 8.0
				var frame_h = moon_tex.get_height()
				var src = Rect2(frame_w * phase, 0, frame_w, frame_h)
				var dst = Rect2(moon_x - frame_w*0.5, moon_y - frame_h*0.5, frame_w, frame_h)
				draw_texture_rect_region(moon_tex, dst, src, Color(1, 1, 1, 1))
		else:
			var day_progress = (h - 6.0) / 2.0 # dawn 6-8
			var sun_x = lerpf(screen_w * 0.7, screen_w, day_progress)
			var sun_y = screen_h * 0.75 - sin(min(day_progress, 1.0) * PI) * screen_h * 0.5
			draw_circle(Vector2(sun_x, sun_y), 24, Color(1.0, 0.95, 0.8, 0.95))
