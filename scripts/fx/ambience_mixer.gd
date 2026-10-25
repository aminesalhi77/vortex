extends Node
class_name AmbienceMixer

var _players: Dictionary = {}

func _ready() -> void:
	_setup_players()

func _setup_players() -> void:
	var sounds = ["birds_day_loop", "crickets_night_loop", "rain_light_loop", "rain_heavy_loop", "wind_soft_loop", "wind_strong_loop", "thunder_near_1", "thunder_far_1"]
	for s in sounds:
		var p = AudioStreamPlayer.new()
		p.name = s
		p.bus = "Master"
		add_child(p)
		_players[s] = p

func _process(_delta: float) -> void:
	if not DayNight or not Weather:
		return
	var period = DayNight.period()
	# simple crossfade
	_fade("birds_day_loop", period == "day" and Weather.current_type == "clear")
	_fade("crickets_night_loop", period == "night" and Weather.current_type == "clear")
	if Weather.current_type == "rain":
		_fade("rain_light_loop", true)
		_fade("rain_heavy_loop", false)
	if Weather.current_type == "storm":
		_fade("rain_heavy_loop", true)
		_fade("wind_strong_loop", true)
	if Weather.current_type == "snow" or Weather.current_type == "blizzard":
		_fade("wind_soft_loop", true)

func _fade(name: String, on: bool) -> void:
	if not _players.has(name): return
	var p: AudioStreamPlayer = _players[name]
	var target = 1.0 if on else 0.0
	p.volume_db = lerpf(p.volume_db, linear_to_db(target), 0.05)
	if on and not p.playing:
		var path = "res://assets/audio/ambience/%s.wav" % name
		if ResourceLoader.exists(path):
			p.stream = load(path)
			p.play()
	if not on and p.playing and db_to_linear(p.volume_db) < 0.01:
		p.stop()
