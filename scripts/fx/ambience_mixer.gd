extends Node
class_name AmbienceMixer

## Biome ambience + weather ambience — driven by audio_catalog.json.
## Loads ambience entries at startup, uses catalog volume/bus/loop settings.

const CATALOG_PATH := "res://data/audio_catalog.json"
const WEATHER_VOLUME_LINEAR := 0.25
const BIOME_VOLUME_LINEAR := 0.5
const GLOBAL_VOLUME_LINEAR := 0.35
const FADE_SPEED_BED := 0.15
const FADE_SPEED_WEATHER := 0.1
const FADE_SPEED_GLOBAL := 0.1

var _catalog: Dictionary = {}
var _ambience_cache: Dictionary = {}
var _weather_cache: Dictionary = {}
var _players: Dictionary = {}
var _bed_players: Dictionary = {}
var _current_bed: String = ""
var _current_weather: String = ""

var player: VortexPlayer = null


func setup(p: VortexPlayer) -> void:
	player = p


func _ready() -> void:
	_load_catalog()
	_setup_players()
	set_process(true)


func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		push_warning("[AmbienceMixer] Catalog not found at %s" % CATALOG_PATH)
		return
	var txt := FileAccess.get_file_as_string(CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_error("[AmbienceMixer] Failed to parse audio_catalog.json")
		return
	_catalog = parsed
	var amb: Variant = _catalog.get("ambience", {})
	if amb is Dictionary:
		for key in (amb as Dictionary).keys():
			_ambience_cache[key] = (amb as Dictionary)[key]


func _setup_players() -> void:
	# Global day/night loops
	var sounds = ["birds_day_loop", "crickets_night_loop", "rain_light_loop", "rain_heavy_loop", "wind_soft_loop", "wind_strong_loop", "thunder_near_1", "thunder_far_1"]
	for s in sounds:
		var p = AudioStreamPlayer.new()
		p.name = s
		p.bus = "Master"
		p.volume_db = -80.0
		add_child(p)
		_players[s] = p


func _get_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _ambience_cache.has(path + "_stream"):
		return _ambience_cache[path + "_stream"]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
		_ambience_cache[path + "_stream"] = s
	return s


func _fade(name: String, on: bool, target_linear: float = 1.0) -> void:
	if not _players.has(name):
		return
	var p: AudioStreamPlayer = _players[name]
	var target := 0.0
	if on:
		target = clampf(target_linear, 0.0001, 1.0)
	var target_db := linear_to_db(target)
	var speed := FADE_SPEED_GLOBAL
	if name.begins_with("rain") or name.begins_with("wind") or name.begins_with("thunder"):
		speed = FADE_SPEED_WEATHER
	var safe_vol: float = -80.0 if (is_nan(target_db) or is_inf(target_db)) else clampf(target_db, -80.0, 6.0)
	p.volume_db = lerpf(p.volume_db, safe_vol, speed)
	if on and not p.playing:
		var entry: Variant = _ambience_cache.get(name, {})
		if entry is Dictionary:
			var path: String = entry.get("file", "")
			if path != "" and ResourceLoader.exists(path):
				p.stream = load(path)
				p.play()
		elif ResourceLoader.exists("res://assets/audio/ambience/%s.wav" % name):
			p.stream = load("res://assets/audio/ambience/%s.wav" % name)
			p.play()
	if not on and p.playing and target < 0.01:
		p.stop()


func _bed_player(ambience_id: String) -> AudioStreamPlayer:
	if not _bed_players.has(ambience_id):
		var p = AudioStreamPlayer.new()
		p.name = ambience_id
		p.bus = "Master"
		p.volume_db = -80.0
		var entry: Variant = _ambience_cache.get(ambience_id, {})
		if entry is Dictionary:
			var path: String = entry.get("file", "")
			if path != "" and ResourceLoader.exists(path):
				p.stream = load(path)
		add_child(p)
		_bed_players[ambience_id] = p
	return _bed_players[ambience_id]


func _apply_bed(p: AudioStreamPlayer, on: bool, target_linear: float) -> void:
	var target := 0.0
	if on:
		target = clampf(target_linear, 0.0001, 1.0)
	var target_db := linear_to_db(target)
	if is_inf(target_db) or is_nan(target_db):
		target_db = -80.0
	target_db = clampf(target_db, -80.0, 6.0)
	p.volume_db = lerpf(p.volume_db, target_db, FADE_SPEED_BED)
	if on and not p.playing:
		p.play()
	if not on and p.playing and target < 0.01:
		p.stop()


func _biome_to_ambience_id(biome: String, is_night: bool) -> String:
	if biome.is_empty():
		return ""
	# Check direct match first
	if _ambience_cache.has(biome):
		return biome
	# Check biome-specific day/night variants
	var night_suffix := "_night" if is_night else "_day"
	if _ambience_cache.has(biome + night_suffix):
		return biome + night_suffix
	# Check fallback patterns
	if is_night and _ambience_cache.has("night_crickets"):
		return "night_crickets"
	if not is_night and _ambience_cache.has("verdant_day"):
		return "verdant_day"
	# Generic cave fallback
	if biome.begins_with("cave") or biome.begins_with("mine") or biome.begins_with("hollow") or biome.begins_with("root"):
		if _ambience_cache.has("cave_drips"):
			return "cave_drips"
	if biome.begins_with("stone") or biome.begins_with("granite") or biome.begins_with("echo") or biome.begins_with("buried"):
		if _ambience_cache.has("stonebeds_pulse"):
			return "stonebeds_pulse"
	if biome.begins_with("fungal") or biome.begins_with("rot") or biome.begins_with("chitin") or biome.begins_with("drowned") or biome.begins_with("glowcap"):
		if _ambience_cache.has("fungal_wet"):
			return "fungal_wet"
	if biome.begins_with("ash") or biome.begins_with("forge") or biome.begins_with("charred") or biome.begins_with("basalt") or biome.begins_with("obsidian") or biome.begins_with("magma"):
		if _ambience_cache.has("ash_rumble"):
			return "ash_rumble"
	if biome.begins_with("crystal") or biome.begins_with("rime") or biome.begins_with("amethyst") or biome.begins_with("prism"):
		if _ambience_cache.has("crystal_resonance"):
			return "crystal_resonance"
	if biome.begins_with("silk") or biome.begins_with("bone"):
		if _ambience_cache.has("silkveil"):
			return "silkveil"
	if biome.begins_with("void") or biome.begins_with("space"):
		if _ambience_cache.has("void_hum_loop"):
			return "void_hum_loop"
		if _ambience_cache.has("space"):
			return "space"
	if biome.begins_with("sky"):
		if _ambience_cache.has("sky_wind"):
			return "sky_wind"
	if biome.begins_with("frost") or biome.begins_with("dunes"):
		if _ambience_cache.has("frost_wind"):
			return "frost_wind"
		if _ambience_cache.has("dunes_wind"):
			return "dunes_wind"
	if biome.begins_with("mire") or biome.begins_with("wildwood"):
		if _ambience_cache.has(biome):
			return biome
		if _ambience_cache.has("wildwood"):
			return "wildwood"
	if biome.begins_with("mouth"):
		if _ambience_cache.has("mouth_note"):
			return "mouth_note"
	if biome.begins_with("the_mouth"):
		if _ambience_cache.has("mouth_note"):
			return "mouth_note"
	if biome.begins_with("impossible") or biome.begins_with("gardens"):
		if is_night and _ambience_cache.has("glowcap"):
			return "glowcap"
		if _ambience_cache.has("spore_drift_loop"):
			return "spore_drift_loop"
	if biome.begins_with("ocean") or biome.begins_with("drowned") or biome.begins_with("prism") or biome.begins_with("tide"):
		if _ambience_cache.has("ocean_waves"):
			return "ocean_waves"
	if biome.begins_with("crag") or biome.begins_with("greyspire"):
		if _ambience_cache.has("crag_wind"):
			return "crag_wind"
	if biome.begins_with("old") or biome.begins_with("hollow"):
		if _ambience_cache.has("old_mines"):
			return "old_mines"
	# Default fallback
	return "night_crickets" if is_night else "verdant_day"


func _weather_to_ambience_id(weather: String) -> String:
	match weather:
		"rain": return "rain"
		"storm": return "rain"
		"snow": return "rain"
		"blizzard": return "rain"
		_: return ""


func _process(_delta: float) -> void:
	if not DayNight or not Weather or player == null:
		return
	var period = DayNight.period()
	var wtype = Weather.current_type
	var is_night = period == "night"
	var is_day = period == "day"
	var clear = wtype == "clear"
	# Global day/night loops
	_fade("birds_day_loop", is_day and clear, GLOBAL_VOLUME_LINEAR)
	_fade("crickets_night_loop", is_night and clear, GLOBAL_VOLUME_LINEAR)
	# Weather loops
	if wtype == "rain":
		_fade("rain_light_loop", true, WEATHER_VOLUME_LINEAR)
		_fade("rain_heavy_loop", false)
	elif wtype == "storm":
		_fade("rain_heavy_loop", true, WEATHER_VOLUME_LINEAR)
		_fade("wind_strong_loop", true, WEATHER_VOLUME_LINEAR)
		_fade("rain_light_loop", false)
	elif wtype == "snow" or wtype == "blizzard":
		_fade("wind_soft_loop", true, WEATHER_VOLUME_LINEAR)
		_fade("rain_light_loop", false)
		_fade("rain_heavy_loop", false)
	else:
		_fade("rain_light_loop", false)
		_fade("rain_heavy_loop", false)
		_fade("wind_soft_loop", false)
		_fade("wind_strong_loop", false)
	# Biome ambience bed
	var ambience_id: String = _biome_to_ambience_id(player.current_biome, is_night)
	var want_bed := clear and not ambience_id.is_empty()
	if want_bed:
		var bp := _bed_player(ambience_id)
		# Use volume from catalog, fallback to BIOME_VOLUME_LINEAR
		var vol := BIOME_VOLUME_LINEAR
		var entry: Variant = _ambience_cache.get(ambience_id, {})
		if entry is Dictionary and entry.has("volume_db"):
			vol = db_to_linear(float(entry.get("volume_db", -8.0)))
		_apply_bed(bp, true, vol)
		if _current_bed != ambience_id:
			if _current_bed != "" and _bed_players.has(_current_bed):
				var prev: AudioStreamPlayer = _bed_players[_current_bed]
				if prev != bp:
					_apply_bed(prev, false, BIOME_VOLUME_LINEAR)
		_current_bed = ambience_id
	else:
		if _current_bed != "" and _bed_players.has(_current_bed):
			var p: AudioStreamPlayer = _bed_players[_current_bed]
			_apply_bed(p, false, BIOME_VOLUME_LINEAR)
		_current_bed = ""