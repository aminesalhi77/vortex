extends Node
## Weather - Autoload
const DATA_PATH := "res://data/weather.json"

signal weather_changed(new_type: String)

var _data: Dictionary = {}
var current_type: String = "clear"
var _transition: float = 1.0
var _last_type: String = "clear"
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_load_data()
	set_process(true)

func _load_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("[Weather] Missing %s" % DATA_PATH)
		return
	var txt := FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		_data = parsed

func _process(delta: float) -> void:
	if _transition < 1.0:
		var trans = float(_data.get("climate",{}).get("transition_seconds",25.0))
		_transition += delta / maxf(trans, 0.001)
		if _transition >= 1.0:
			_transition = 1.0
			if current_type != _last_type:
				_last_type = current_type
				weather_changed.emit(current_type)

func set_weather(t: String) -> void:
	if t == current_type and _transition >= 1.0:
		return
	current_type = t
	_transition = 0.0

func light_mul() -> float:
	var types = _data.get("types", [])
	for tt in types:
		var tdict = tt
		if tdict.get("id") == current_type:
			return float(tdict.get("light_mul", 1.0))
	return 1.0

func cloud_cover() -> float:
	var types = _data.get("types", [])
	for tt in types:
		var tdict = tt
		if tdict.get("id") == current_type:
			return float(tdict.get("clouds", 0.25))
	return 0.25

func sky_dim() -> float:
	var types = _data.get("types", [])
	for tt in types:
		var tdict = tt
		if tdict.get("id") == current_type:
			return float(tdict.get("sky_dim", 0.0))
	return 0.0

func rainbow_alpha() -> float:
	if current_type == "rain" and _transition >= 1.0:
		if DayNight != null and (DayNight.period() == "dusk" or DayNight.period() == "dawn"):
			return 0.6
	return 0.0
