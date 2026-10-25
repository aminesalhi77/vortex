extends Node
class_name AmbienceMixer

var _players: Dictionary = {}

func _ready() -> void:
	_setup_players()
	set_process(true)

func _setup_players() -> void:
	var sounds = ["birds_day_loop", "crickets_night_loop", "rain_light_loop", "rain_heavy_loop", "wind_soft_loop", "wind_strong_loop", "thunder_near_1", "thunder_far_1"]
	for s in sounds:
		var p = AudioStreamPlayer.new()
		p.name = s
		p.bus = "Master"
		p.volume_db = -80.0
		add_child(p)
		_players[s] = p

func _fade(name: String, on: bool) -> void:
	if not _players.has(name):
		return
	var p: AudioStreamPlayer = _players[name]
	var target_linear := 0.0
	if on:
		target_linear = 1.0
	else:
		target_linear = 0.0
	target_linear = clamp(target_linear, 0.0001, 1.0)
	var target_db := linear_to_db(target_linear)
	p.volume_db = lerpf(p.volume_db, target_db, 0.05)
	if on and not p.playing:
		var path = "res://assets/audio/ambience/%s.wav" % name
		if ResourceLoader.exists(path):
			p.stream = load(path)
			p.play()
	if not on and p.playing and target_linear < 0.01:
		p.stop()

func _process(_delta: float) -> void:
	if not DayNight or not Weather:
		return
	var period = DayNight.period()
	var wtype = Weather.current_type
	_fade("birds_day_loop", period == "day" and wtype == "clear")
	_fade("crickets_night_loop", period == "night" and wtype == "clear")
	if wtype == "rain":
		_fade("rain_light_loop", true)
		_fade("rain_heavy_loop", false)
	elif wtype == "storm":
		_fade("rain_heavy_loop", true)
		_fade("wind_strong_loop", true)
		_fade("rain_light_loop", false)
	elif wtype == "snow" or wtype == "blizzard":
		_fade("wind_soft_loop", true)
		_fade("rain_light_loop", false)
		_fade("rain_heavy_loop", false)
	else:
		_fade("rain_light_loop", false)
		_fade("rain_heavy_loop", false)
		_fade("wind_soft_loop", false)
		_fade("wind_strong_loop", false)
