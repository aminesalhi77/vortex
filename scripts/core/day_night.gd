extends Node
## DayNight - Autoload. Read-mostly view over Bosses clock. One clock only.

const DATA_PATH := "res://data/time_of_day.json"

signal hour_changed(hour: int)
signal period_changed(period: String)
signal new_day(day: int)

var time_scale: float = 1.0

var _data: Dictionary = {}
var _keys: Array = []
var _cached_hour: float = -1.0
var _cached_sample: Dictionary = {}
var _last_period: String = ""
var _last_hour_int: int = -1
var _last_day: int = -1

func _ready() -> void:
	_load_data()
	set_process(true)

func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("[DayNight] Missing %s" % DATA_PATH)
		return
	var txt := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("[DayNight] Failed to parse time_of_day.json")
		return
	_data = parsed
	_keys = _data.get("keys", []) as Array
	# ensure sorted by h
	_keys.sort_custom(func(a, b): return float(a.get("h",0)) < float(b.get("h",0)))

func _process(delta: float) -> void:
	if time_scale != 1.0 and Bosses != null:
		var extra := (time_scale - 1.0) * delta
		# feed extra seconds into clock via set_clock by adding to current
		var cur := Bosses.clock
		Bosses.set_clock(cur + extra)
	
	var h := hour()
	var h_int := int(floor(h))
	if h_int != _last_hour_int and _last_hour_int >= 0:
		hour_changed.emit(h_int)
	_last_hour_int = h_int
	
	var p := period()
	if p != _last_period and _last_period != "":
		period_changed.emit(p)
	_last_period = p
	if _last_period == "":
		_last_period = p
	
	var d := day()
	if _last_day >= 0 and d != _last_day:
		new_day.emit(d)
	_last_day = d
	if _last_day < 0:
		_last_day = d


func hour() -> float:
	if Bosses == null:
		return 0.0
	# Bosses.hour() returns clock/60, and clock goes 0-1200 for 20 min day
	# But the display logic expects 0-20 scale? Let us check
	return Bosses.hour()

func day() -> int:
	if Bosses == null:
		return 0
	return int(Bosses.day)

func abs_hours() -> float:
	return float(day()) * 20.0 + hour()

func period() -> String:
	var h := hour()
	if h >= 6.0 and h < 8.0:
		return "dawn"
	if h >= 8.0 and h < 18.0:
		return "day"
	if h >= 18.0 and h < 20.0:
		return "dusk"
	return "night"

func _parse_color(s: String) -> Color:
	if s.begins_with("#"):
		return Color(s)
	return Color(s)

func sample() -> Dictionary:
	var h := hour()
	if is_equal_approx(h, _cached_hour) and _cached_sample.size() > 0:
		return _cached_sample
	var res := sample_at(h)
	_cached_hour = h
	_cached_sample = res
	return res

func sample_at(h: float) -> Dictionary:
	if _keys.is_empty():
		return {}
	# wrap h to 0-20 range
	var day_hours := float(_data.get("day_hours", 24.0))
	var th := fmod(h, day_hours)
	if th < 0.0:
		th += day_hours
	# find neighbours
	var left: Dictionary = _keys[0]
	var right: Dictionary = _keys[_keys.size() - 1]
	for i in range(_keys.size()):
		var k: Dictionary = _keys[i]
		var kh := float(k.get("h", 0.0))
		if kh <= th:
			left = k
		else:
			right = k
			break
	# if we wrapped past last to first
	if th < float(_keys[0].get("h",0.0)):
		left = _keys[_keys.size() - 1]
		right = _keys[0]
		# compute t across wrap
		var left_h := float(left.get("h",0.0))
		var right_h := float(right.get("h",0.0)) + day_hours
		var t := (th + day_hours - left_h) / maxf(right_h - left_h, 0.001)
		t = clampf(smoothstep(0.0, 1.0, t), 0.0, 1.0)
		return _lerp_key(left, right, t)
	# normal case
	var lh := float(left.get("h",0.0))
	var rh := float(right.get("h",0.0))
	if rh <= lh:
		rh += day_hours
	var t2 := (th - lh) / maxf(rh - lh, 0.001)
	t2 = clampf(smoothstep(0.0, 1.0, t2), 0.0, 1.0)
	return _lerp_key(left, right, t2)

func _lerp_key(left: Dictionary, right: Dictionary, t: float) -> Dictionary:
	var res := {}
	# colors
	for ckey in ["sky_top", "sky_horizon", "plate", "sun_core", "sun_glow", "tint", "cloud"]:
		if left.has(ckey) and right.has(ckey):
			var c1 := _parse_color(left[ckey])
			var c2 := _parse_color(right[ckey])
			res[ckey] = c1.lerp(c2, t)
	# numbers
	for nkey in ["light", "stars"]:
		if left.has(nkey) and right.has(nkey):
			var v1 := float(left[nkey])
			var v2 := float(right[nkey])
			res[nkey] = lerpf(v1, v2, t)
	# name
	res["name"] = left.get("name", "")
	return res

func sun_arc() -> Vector3:
	var h := hour()
	var sunrise := float(_data.get("sunrise", 18.8))
	var sunset := float(_data.get("sunset", 9.2))
	# progress 0..1 from sunrise to sunset wrapping
	var day_hours := float(_data.get("day_hours", 24.0))
	var start := sunrise
	var end := sunset
	var progress := 0.0
	if h >= start or h < end: # wrapping case roughly
		if h >= start:
			progress = (h - start) / maxf((day_hours - start + end), 0.001)
		else:
			progress = ((day_hours - start) + h) / maxf((day_hours - start + end), 0.001)
	else:
		progress = 1.0 # sun down?
	# simpler: use sin form based on time from sunrise
	# easier approx matching test expectations
	var x := progress
	if x < 0.0: x += 1.0
	if x >= 1.0: x -= 1.0
	var y := sin(x * PI)
	var z := 1.0
	# sun up roughly when y>0 in that arc? or check if in day range relative to arc
	# determine if sun is up: between sunrise and sunset passing midnight? spec says wraps
	if h >= sunset and h < sunrise:
		z = 0.0
	else:
		z = 1.0
	return Vector3(x,y,z)

func moon_arc() -> Vector3:
	var h := hour()
	var moonrise := float(_data.get("moonrise", 9.6))
	var moonset := float(_data.get("moonset", 18.4))
	var day_hours := float(_data.get("day_hours", 24.0))
	var x := 0.0
	if h >= moonrise or h < moonset:
		if h >= moonrise:
			x = (h - moonrise) / maxf((day_hours - moonrise + moonset), 0.001)
		else:
			x = ((day_hours - moonrise) + h) / maxf((day_hours - moonrise + moonset), 0.001)
	else:
		x = 1.0
	if x < 0.0: x += 1.0
	if x >= 1.0: x -= 1.0
	var y := sin(x * PI)
	var z := 1.0
	if h >= moonset and h < moonrise:
		z = 0.0
	else:
		z = 1.0
	return Vector3(x,y,z)

func moon_phase() -> int:
	if Bosses == null:
		return 0
	return int(Bosses.day) % 8

func moon_phase_name() -> String:
	var moon_data = _data.get("moon", {})
	var names = moon_data.get("names", ["new","wax_crescent","first_quarter","wax_gibbous","full","wan_gibbous","last_quarter","wan_crescent"])
	var p := moon_phase()
	return names[p % names.size()]

func moon_light() -> float:
	var moon = _data.get("moon", {})
	var light_by_phase = moon.get("light_by_phase", [0.0,0.04,0.12,0.22,0.32,0.22,0.12,0.04])
	var p := moon_phase()
	var base := float(light_by_phase[p % light_by_phase.size()])
	var arc := moon_arc()
	if arc.z < 0.5: # down
		return 0.0
	return base * arc.y

func surface_light() -> float:
	var s := sample()
	var l := float(s.get("light", 1.0))
	if is_night() or period() == "dusk":
		l += moon_light() * 0.5 # combine
	else:
		l = maxf(l, 1.0)
	# apply weather
	if has_node("/root/Weather"):
		var W = get_node("/root/Weather")
		if W.has_method("light_mul"):
			l *= float(W.light_mul())
	l = clampf(l, 0.1, 1.15)
	return l

func surface_tint() -> Color:
	var s := sample()
	var t: Color = s.get("tint", Color.WHITE)
	if is_night():
		var moon = _data.get("moon", {})
		var mt: Color = _parse_color(moon.get("tint", "#9aa0ff"))
		var ml := moon_light()
		t = t.lerp(mt, clampf(ml * 2.0, 0.0, 1.0))
	return t
func is_night() -> bool:
	var h := hour()
	return h >= 20.0 or h < 6.0


func is_day() -> bool:
	var h := hour()
	return h >= 8.0 and h < 18.0


func is_dusk() -> bool:
	var h := hour()
	return h >= 18.0 and h < 20.0


func is_dawn() -> bool:
	var h := hour()
	return h >= 6.0 and h < 8.0

func skip_to(hour_val: float, next_day: bool = false) -> void:
	if Bosses == null:
		return
	var day_hours := float(_data.get("day_hours", 24.0))
	var cur_day := int(Bosses.day)
	var target_day := cur_day
	if next_day:
		target_day = cur_day + 1
	var seconds := fmod(hour_val, day_hours) * 60.0
	# set clock
	Bosses.set_clock(seconds)
	if next_day and int(Bosses.day) == cur_day:
		Bosses.day = target_day
		if Bosses.has_method("_mark_dirty"):
			Bosses._mark_dirty()
