extends Node
## General SFX system — reads audio_catalog.json, pools players, plays by catalog ID.
## All files optional: missing .wav/.ogg is a silent warning, never an error.

const CATALOG_PATH := "res://data/audio_catalog.json"
const POOL_2D_SIZE := 32
const POOL_1D_SIZE := 8

var _catalog: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _pool_2d: Array[AudioStreamPlayer2D] = []
var _pool_1d: Array[AudioStreamPlayer] = []
var _next_2d: int = 0
var _next_1d: int = 0


func _ready() -> void:
	_load_catalog()
	_create_pools()
	set_process(false)


func _load_catalog() -> void:
	if not FileAccess.file_exists(CATALOG_PATH):
		push_warning("[AudioManager] Catalog not found at %s" % CATALOG_PATH)
		return
	var txt := FileAccess.get_file_as_string(CATALOG_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_error("[AudioManager] Failed to parse audio_catalog.json")
		return
	_catalog = parsed
	var sfx: Variant = _catalog.get("sfx", {})
	if sfx is Dictionary:
		for key in (sfx as Dictionary).keys():
			_sfx_cache[key] = (sfx as Dictionary)[key]


func _create_pools() -> void:
	for i in POOL_2D_SIZE:
		var p := AudioStreamPlayer2D.new()
		p.name = "SfxPool2D_%d" % i
		p.max_distance = 1500.0
		p.attenuation = 1.2
		p.volume_db = 0.0
		add_child(p)
		_pool_2d.append(p)
	for i in POOL_1D_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SfxPool1D_%d" % i
		p.volume_db = 0.0
		add_child(p)
		_pool_1d.append(p)


func _get_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _sfx_cache.has(path):
		return _sfx_cache[path] as AudioStream
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
		_sfx_cache[path] = s
	return s


func _pick_file(sfx_id: String) -> String:
	var entry: Variant = _sfx_cache.get(sfx_id, null)
	if not (entry is Dictionary):
		push_warning("[AudioManager] SFX id not in catalog: %s" % sfx_id)
		return ""
	var files: Variant = entry.get("files", [])
	if not (files is Array) or files.is_empty():
		push_warning("[AudioManager] SFX %s has no files" % sfx_id)
		return ""
	return files[randi() % files.size()]


func _apply_entry(entry: Dictionary, player: Node, pitch_jitter: float) -> void:
	var vol: float = entry.get("volume_db", 0.0)
	var pj: float = entry.get("pitch_jitter", 0.0)
	if pitch_jitter >= 0.0:
		pj = pitch_jitter
	if player is AudioStreamPlayer:
		player.volume_db = vol
		if pj > 0.0:
			player.pitch_scale = randf_range(1.0 - pj, 1.0 + pj)
		else:
			player.pitch_scale = 1.0
	elif player is AudioStreamPlayer2D:
		player.volume_db = vol
		if pj > 0.0:
			player.pitch_scale = randf_range(1.0 - pj, 1.0 + pj)
		else:
			player.pitch_scale = 1.0


## Play by catalog ID at world position (uses bus from catalog, defaults to SFX).
func play_sfx(sfx_id: String, position: Vector2, pitch_jitter: float = -1.0) -> void:
	var entry: Variant = _sfx_cache.get(sfx_id, null)
	if not (entry is Dictionary):
		push_warning("[AudioManager] SFX id not in catalog: %s" % sfx_id)
		return
	var file := _pick_file(sfx_id)
	if file == "":
		return
	var stream := _get_stream(file)
	if stream == null:
		return
	var bus_name: String = entry.get("bus", "SFX")
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		bus_idx = AudioServer.get_bus_index("SFX")
	var p := _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % POOL_2D_SIZE
	p.stream = stream
	p.global_position = position
	p.bus = bus_name
	_apply_entry(entry, p, pitch_jitter)
	p.play()


## Play non-positional (UI, Voice) — uses bus from catalog.
func play_sfx_2d(sfx_id: String, pitch_jitter: float = -1.0) -> void:
	var entry: Variant = _sfx_cache.get(sfx_id, null)
	if not (entry is Dictionary):
		push_warning("[AudioManager] SFX id not in catalog: %s" % sfx_id)
		return
	var file := _pick_file(sfx_id)
	if file == "":
		return
	var stream := _get_stream(file)
	if stream == null:
		return
	var bus_name: String = entry.get("bus", "SFX")
	var p := _pool_1d[_next_1d]
	_next_1d = (_next_1d + 1) % POOL_1D_SIZE
	p.stream = stream
	p.bus = bus_name
	_apply_entry(entry, p, pitch_jitter)
	p.play()


## Play with explicit bus override.
func play_sfx_on_bus(sfx_id: String, position: Vector2, bus: String, pitch_jitter: float = -1.0) -> void:
	var entry: Variant = _sfx_cache.get(sfx_id, null)
	if not (entry is Dictionary):
		push_warning("[AudioManager] SFX id not in catalog: %s" % sfx_id)
		return
	var file := _pick_file(sfx_id)
	if file == "":
		return
	var stream := _get_stream(file)
	if stream == null:
		return
	var bus_idx: int = AudioServer.get_bus_index(bus)
	if bus_idx < 0:
		bus_idx = AudioServer.get_bus_index("SFX")
	var p := _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % POOL_2D_SIZE
	p.stream = stream
	p.global_position = position
	p.bus = bus
	_apply_entry(entry, p, pitch_jitter)
	p.play()


## Material → sfx_id lookups from catalog material_sets / block_material.
var _material_cache: Dictionary = {}


func _get_material_sets() -> Dictionary:
	var ms: Variant = _catalog.get("material_sets", {})
	return ms if ms is Dictionary else {}


func _get_block_material() -> Dictionary:
	var bm: Variant = _catalog.get("block_material", {})
	return bm if bm is Dictionary else {}


func get_material_for_tile(tile_id: int) -> String:
	if _material_cache.has(tile_id):
		return _material_cache[tile_id]
	var tile_name: String = Constants.tile_name(tile_id)
	var bm: Dictionary = _get_block_material()
	var mat: String = bm.get(tile_name, "")
	_material_cache[tile_id] = mat
	return mat


func get_pick_sfx(material: String) -> String:
	var ms: Dictionary = _get_material_sets()
	var m: Variant = ms.get(material, {})
	return (m as Dictionary).get("pick", "") if m is Dictionary else ""


func get_break_sfx(material: String) -> String:
	var ms: Dictionary = _get_material_sets()
	var m: Variant = ms.get(material, {})
	return (m as Dictionary).get("break", "") if m is Dictionary else ""


func get_place_sfx(material: String) -> String:
	var ms: Dictionary = _get_material_sets()
	var m: Variant = ms.get(material, {})
	return (m as Dictionary).get("place", "") if m is Dictionary else ""


func get_step_sfx(material: String) -> String:
	var ms: Dictionary = _get_material_sets()
	var m: Variant = ms.get(material, {})
	return (m as Dictionary).get("step", "") if m is Dictionary else ""


func get_land_sfx(material: String, fall_distance_tiles: float = 0.0) -> String:
	if fall_distance_tiles > 8.0:
		return "land_heavy"
	var ms: Dictionary = _get_material_sets()
	var m: Variant = ms.get(material, {})
	return (m as Dictionary).get("land", "") if m is Dictionary else ""