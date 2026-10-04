class_name BossAudio
extends Node
## Boss music (crossfaded, looping), one-shot stingers, positional SFX from a
## pool, voice lines, and the bus tricks Waterlogged (muffle) and Silenced
## (mute) need. Every file is optional: a missing .ogg is skipped quietly.

const MUSIC_DB := -7.0
const POOL := 14

var _music: Array[AudioStreamPlayer] = []
var _cur: int = 0
var _sting: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer2D] = []
var _next: int = 0
var _cache: Dictionary = {}
var _lowpass_idx: int = -1
var _muffled: bool = false
var _muted: bool = false
var music_path: String = ""


func _ready() -> void:
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	_sting = AudioStreamPlayer.new()
	add_child(_sting)
	for i in POOL:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = 1500.0
		p.attenuation = 1.2
		add_child(p)
		_pool.append(p)


func stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _cache.has(path):
		return _cache[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	_cache[path] = s
	return s


func play_music(path: String, fade: float = 1.0) -> void:
	var s: AudioStream = stream(path)
	music_path = path
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var old: AudioStreamPlayer = _music[_cur]
	_cur = 1 - _cur
	var m: AudioStreamPlayer = _music[_cur]
	m.stream = s
	m.volume_db = -40.0
	m.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(m, "volume_db", MUSIC_DB, fade)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.chain().tween_callback(old.stop)


func stop_music(fade: float = 1.5) -> void:
	music_path = ""
	for m: AudioStreamPlayer in _music:
		if m.playing:
			var tw := create_tween()
			tw.tween_property(m, "volume_db", -60.0, fade)
			tw.tween_callback(m.stop)


func is_music_playing() -> bool:
	return _music[0].playing or _music[1].playing


func stinger(path: String, db: float = -4.0) -> void:
	var s: AudioStream = stream(path)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	_sting.stream = s
	_sting.volume_db = db
	_sting.play()


func play_at(path: String, pos: Vector2, db: float = -6.0, pitch: float = 1.0) -> void:
	var s: AudioStream = stream(path)
	if s == null:
		return
	var p: AudioStreamPlayer2D = _pool[_next]
	_next = (_next + 1) % POOL
	p.stream = s
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## One voice "grumble" per line, pitched a little at random so lines differ.
func voice(path: String, pos: Vector2, chars: int) -> void:
	play_at(path, pos, -5.0, randf_range(0.9, 1.1) * (1.05 if chars < 30 else 0.97))


func set_muffle(muffle: bool, mute: bool) -> void:
	if muffle != _muffled:
		_muffled = muffle
		if _lowpass_idx < 0:
			var lp := AudioEffectLowPassFilter.new()
			lp.cutoff_hz = 700.0
			AudioServer.add_bus_effect(0, lp)
			_lowpass_idx = AudioServer.get_bus_effect_count(0) - 1
		AudioServer.set_bus_effect_enabled(0, _lowpass_idx, muffle)
	if mute != _muted:
		_muted = mute
		AudioServer.set_bus_volume_db(0, -18.0 if mute else 0.0)
