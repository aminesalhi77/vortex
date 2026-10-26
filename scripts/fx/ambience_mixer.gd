extends Node
class_name AmbienceMixer

var _players: Dictionary = {}
const WEATHER_VOLUME_LINEAR := 0.25
const BIOME_VOLUME_LINEAR := 0.5
const GLOBAL_VOLUME_LINEAR := 0.35
const FADE_SPEED_BED := 0.15
const FADE_SPEED_WEATHER := 0.1
const FADE_SPEED_GLOBAL := 0.1

const BIOME_BEDS: Dictionary = {
	"verdant": {"day": "verdant_day.ogg", "night": "night_crickets.ogg"},
	"wildwood": {"day": "wildwood.ogg", "night": "wildwood.ogg"},
	"dunes": {"day": "dunes_wind.ogg", "night": "dunes_wind.ogg"},
	"frostreach": {"day": "frost_wind.ogg", "night": "frost_wind.ogg"},
	"crag": {"day": "crag_wind.ogg", "night": "crag_wind.ogg"},
	"mirefen": {"day": "mirefen.ogg", "night": "mirefen.ogg"},
	"old_mines": {"day": "old_mines.ogg", "night": "old_mines.ogg"},
	"magma_sea": {"day": "lava_rumble_loop.wav", "night": "lava_rumble_loop.wav"},
	"forge_ruins": {"day": "ash_rumble.ogg", "night": "ash_rumble.ogg"},
	"charred_forest": {"day": "ash_rumble.ogg", "night": "ash_rumble.ogg"},
	"void_reefs": {"day": "void_hum_loop.wav", "night": "space.ogg"},
	"glowcap_forest": {"day": "glowcap.ogg", "night": "spore_drift_loop.wav"},
	"silkveil_nests": {"day": "silkveil.ogg", "night": "silkveil.ogg"},
	"basalt_colonnade": {"day": "ash_rumble.ogg", "night": "ash_rumble.ogg"},
	"obsidian_spires": {"day": "ash_rumble.ogg", "night": "ash_rumble.ogg"},
	"amethyst_deeps": {"day": "crystal_hum_loop.wav", "night": "crystal_hum_loop.wav"},
	"prism_lakes": {"day": "ocean_waves.ogg", "night": "ocean_waves.ogg"},
	"singing_hollows": {"day": "hum_rift.ogg", "night": "hum_rift.ogg"},
	"the_mouth": {"day": "mouth_note.ogg", "night": "mouth_note.ogg"},
	"bone_pits": {"day": "cave_drips.ogg", "night": "cave_drips.ogg"},
	"echo_chasms": {"day": "cave_drips.ogg", "night": "cave_drips.ogg"},
	"drowned_hollows": {"day": "ocean_waves.ogg", "night": "ocean_waves.ogg"},
	"tidecaves": {"day": "cave_drips.ogg", "night": "cave_drips.ogg"},
	"rime_caverns": {"day": "frost_wind.ogg", "night": "frost_wind.ogg"},
	"granite_deeps": {"day": "stonebeds_pulse.ogg", "night": "stonebeds_pulse.ogg"},
	"buried_halls": {"day": "stonebeds_pulse.ogg", "night": "stonebeds_pulse.ogg"},
	"hollow_roots": {"day": "stonebeds_pulse.ogg", "night": "stonebeds_pulse.ogg"},
	"impossible_gardens": {"day": "spore_drift_loop.wav", "night": "glowcap.ogg"},
	"sky_islands": {"day": "sky_wind.ogg", "night": "sky_wind.ogg"},
	"rot_marsh": {"day": "fungal_wet.ogg", "night": "fungal_wet.ogg"},
	"chitin_hive": {"day": "spore_drift_loop.wav", "night": "spore_drift_loop.wav"},
}

var player: VortexPlayer = null
var _bed_players: Dictionary = {}
var _current_bed: String = ""

func setup(player_ref: VortexPlayer) -> void:
	player = player_ref
	if player != null:
		player.biome_changed.connect(_on_biome_changed)

func _on_biome_changed(_new_biome: String) -> void:
	_current_bed = ""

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
	p.volume_db = lerpf(p.volume_db, target_db, speed)
	if on and not p.playing:
		var path = "res://assets/audio/ambience/%s.wav" % name
		if ResourceLoader.exists(path):
			p.stream = load(path)
			p.play()
	if not on and p.playing and target < 0.01:
		p.stop()

func _bed_player(file: String) -> AudioStreamPlayer:
	if not _bed_players.has(file):
		var p = AudioStreamPlayer.new()
		p.name = file
		p.bus = "Master"
		p.volume_db = -80.0
		var path = "res://assets/audio/ambience/%s" % file
		if ResourceLoader.exists(path):
			p.stream = load(path)
		add_child(p)
		_bed_players[file] = p
	return _bed_players[file]

func _apply_bed(p: AudioStreamPlayer, on: bool, target_linear: float) -> void:
	var target := 0.0
	if on:
		target = clampf(target_linear, 0.0001, 1.0)
	var target_db := linear_to_db(target)
	p.volume_db = lerpf(p.volume_db, target_db, FADE_SPEED_BED)
	if on and not p.playing:
		p.play()
	if not on and p.playing and target < 0.01:
		p.stop()

func _biome_bed_file(biome: String, is_night: bool) -> String:
	if biome.is_empty():
		return ""
	var entry = BIOME_BEDS.get(biome, null)
	if entry != null:
		return entry.get("night" if is_night else "day", "")
	for key in BIOME_BEDS.keys():
		if biome.begins_with(key):
			var entry2 = BIOME_BEDS.get(key)
			return entry2.get("night" if is_night else "day", "")
	return "night_crickets.ogg" if is_night else "verdant_day.ogg"

func _process(_delta: float) -> void:
	if not DayNight or not Weather or player == null:
		return
	var period = DayNight.period()
	var wtype = Weather.current_type
	var is_night = period == "night"
	var is_day = period == "day"
	var clear = wtype == "clear"
	_fade("birds_day_loop", is_day and clear, GLOBAL_VOLUME_LINEAR)
	_fade("crickets_night_loop", is_night and clear, GLOBAL_VOLUME_LINEAR)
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
	var bed_file := _biome_bed_file(player.current_biome, is_night)
	var want_bed := clear and not bed_file.is_empty()
	if want_bed:
		var bp := _bed_player(bed_file)
		_apply_bed(bp, true, BIOME_VOLUME_LINEAR)
		if _current_bed != bed_file:
			if _current_bed != "" and _bed_players.has(_current_bed):
				var prev: AudioStreamPlayer = _bed_players[_current_bed]
				if prev != bp:
					_apply_bed(prev, false, BIOME_VOLUME_LINEAR)
		_current_bed = bed_file
	else:
		if _current_bed != "" and _bed_players.has(_current_bed):
			var p: AudioStreamPlayer = _bed_players[_current_bed]
			_apply_bed(p, false, BIOME_VOLUME_LINEAR)
		_current_bed = ""
