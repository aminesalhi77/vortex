extends Node
## Biome music system — reads audio_catalog.json music section, crossfades main/combat stems.
## Two AudioStreamPlayer for crossfade. Handles menu, biome, combat, stingers.

const CATALOG_PATH := "res://data/audio_catalog.json"
const DEFAULT_FADE := 2.0
const COMBAT_FADE := 1.0

var _catalog: Dictionary = {}
var _music_cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cur: int = 0
var _current_music_id: String = ""
var _current_stem: String = "main"
var _in_combat: bool = false
var _fade_tween: Tween = null


func _ready() -> void:
	_load_catalog()
	_create_players()
	_connect_signals()


func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		push_warning("[MusicManager] Catalog not found at %s" % CATALOG_PATH)
		return
	var txt := FileAccess.get_file_as_string(CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_error("[MusicManager] Failed to parse audio_catalog.json")
		return
	_catalog = parsed
	var music: Variant = _catalog.get("music", {})
	if music is Dictionary:
		for key in (music as Dictionary).keys():
			_music_cache[key] = (music as Dictionary)[key]


func _create_players() -> void:
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.name = "MusicPlayer_%d" % i
		m.volume_db = -80.0
		m.bus = "Music"
		add_child(m)
		_players.append(m)


func _connect_signals() -> void:
	var bosses: Node = get_node_or_null("/root/Bosses")
	if bosses != null:
		if bosses.has_signal("boss_spawned"):
			bosses.connect("boss_spawned", _on_boss_spawned)
		if bosses.has_signal("boss_defeated"):
			bosses.connect("boss_defeated", _on_boss_defeated)
	var combat: Node = get_node_or_null("/root/Combat")
	if combat != null:
		if combat.has_signal("combat_started"):
			combat.connect("combat_started", _on_combat_started)
		if combat.has_signal("combat_ended"):
			combat.connect("combat_ended", _on_combat_ended)


func _get_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _music_cache.has(path + "_stream"):
		return _music_cache[path + "_stream"]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
		_music_cache[path + "_stream"] = s
	return s


func _play_stem(music_id: String, stem: String, fade: float) -> void:
	var entry: Variant = _music_cache.get(music_id, null)
	if not (entry is Dictionary):
		return
	var stems: Variant = entry.get("stems", {})
	if not (stems is Dictionary):
		return
	var path: String = (stems as Dictionary).get(stem, "")
	if path == "":
		return
	var stream := _get_stream(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	var vol_db: float = entry.get("volume_db", -6.0)
	var old := _players[_cur]
	_cur = 1 - _cur
	var m := _players[_cur]
	m.stream = stream
	m.volume_db = -80.0
	m.play()
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(m, "volume_db", vol_db, fade)
	if old.playing:
		_fade_tween.tween_property(old, "volume_db", -80.0, fade)
		_fade_tween.tween_callback(old.stop)


## Set biome — crossfades to biome's main stem.
func set_biome(biome_id: String) -> void:
	var music_id := _biome_to_music_id(biome_id)
	if music_id == "" or music_id == _current_music_id:
		return
	_current_music_id = music_id
	_current_stem = "main"
	_in_combat = false
	_play_stem(music_id, "main", DEFAULT_FADE)


## Set combat state — crossfades between main and combat stem.
func set_combat(in_combat: bool) -> void:
	if in_combat == _in_combat:
		return
	_in_combat = in_combat
	if _current_music_id == "":
		return
	var stem := "combat" if in_combat else "main"
	if stem == _current_stem:
		return
	_current_stem = stem
	_play_stem(_current_music_id, stem, COMBAT_FADE)


## Play a one-shot stinger (menu_confirm, victory, death, discovery).
func play_stinger(stinger_id: String) -> void:
	var entry: Variant = _music_cache.get(stinger_id, null)
	if not (entry is Dictionary):
		return
	var stems: Variant = entry.get("stems", {})
	if not (stems is Dictionary):
		return
	var path: String = (stems as Dictionary).get("main", "")
	if path == "":
		return
	var stream := _get_stream(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	var p := AudioStreamPlayer.new()
	p.name = "Stinger_%s" % stinger_id
	p.bus = "Music"
	p.volume_db = entry.get("volume_db", -4.0)
	add_child(p)
	p.stream = stream
	p.play()
	p.finished.connect(func(): p.queue_free())


## Stop all music.
func stop(fade: float = 1.5) -> void:
	_current_music_id = ""
	_in_combat = false
	for m in _players:
		if m.playing:
			var tw := create_tween()
			tw.tween_property(m, "volume_db", -80.0, fade)
			tw.tween_callback(m.stop)


func _biome_to_music_id(biome: String) -> String:
	# Map biome names to catalog music IDs
	match biome:
		"verdant": return "verdant"
		"wildwood": return "wildwood"
		"dunes": return "dunes"
		"frostreach": return "frostreach"
		"mirefen": return "mirefen"
		"crag": return "crag"
		"ocean", "saltmarch": return "ocean"
		"sky_islands", "space": return "sky"
		"stonebeds", "topsoil", "granite_deeps", "old_mines": return "stonebeds"
		"crystal", "crystal_caverns", "rime_caverns": return "crystal"
		"fungal", "drowned_hollows": return "fungal"
		"ash", "ash_halls": return "ash"
		"the_mouth", "mouth": return "mouth"
		"boss": return "boss"
		_: return ""


func _on_boss_spawned(boss_id: String) -> void:
	set_biome("boss")


func _on_boss_defeated(boss_id: String) -> void:
	play_stinger("victory")
	# Return to biome music after stinger
	call_deferred("_restore_biome_music")


func _restore_biome_music() -> void:
	var player_node: Object = get_node_or_null("/root/Main/Entities/Player")
	if player_node == null:
		player_node = get_node_or_null("/root/Main/Player")
	if player_node != null and player_node.has_method("current_biome"):
		var biome: String = player_node.current_biome
		if biome != "":
			set_biome(biome)


func _on_combat_started() -> void:
	set_combat(true)


func _on_combat_ended() -> void:
	set_combat(false)