class_name PlayerVoice
extends Node

# ============================================================
#	PlayerVoice — race + gender voice (task 15g)
# ============================================================
# 15_character_creation.md (races, gender) + the task-15 brief §9. A child of the
# player named "Voice". It watches the player's state every physics tick and
# voices what happens: jump, land, dodge, hurt (light / heavy), death, attack and
# mine on the start of each swing, a calm breath every 4-8 s standing still and a
# rare sigh. level_up() and boss_taunt() are public for the systems that will
# own those moments; until then a level rise in character.progress and a node in
# group "boss" coming close trigger them.
#
# One voice at a time (one mouth): a sound only cuts in over the current one when
# its priority is the same or higher. Every category has a cooldown and a chance
# (data/player_voice.json). Cosmetic only: nothing here reads or writes stats.
#
# Files: res://assets/audio/voice/player/<race>_<gender>_<category>.ogg. A missing
# file is skipped silently (one warning), so new recordings drop in by name.
#
# Settings (InputBindings, user://settings.json):
#   voice_pitch  0.8 .. 1.2, multiplies every voice sound (x a small jitter)
#   voice_volume 0 .. 1, the volume of the "Voice" audio bus (separate from SFX)

const DATA_PATH := "res://data/player_voice.json"

static var _data: Dictionary = {}
static var _streams: Dictionary = {}       # path -> AudioStream (or null when missing)
static var _warned: Dictionary = {}
static var history: Array = []             # last 64 sounds: {category, set, file, pitch, played}
static var _preview_player: AudioStreamPlayer = null

var player: Node2D = null
var voice_set: String = "human_male"
var mouth: AudioStreamPlayer = null
var current_category: String = ""
var current_priority: int = -1
var deterministic: bool = false            # probes: every chance = 1
var rng := RandomNumberGenerator.new()

var _cool: Dictionary = {}                 # category -> seconds left
var _prev: Dictionary = {}
var _air_top: float = 0.0
var _idle_t: float = 0.0
var _idle_total: float = 0.0
var _next_breath: float = 6.0
var _chain: int = 0
var _chain_t: float = 99.0
var _last_hp: float = -1.0
var _poll_t: float = 0.0
var _level: int = -1
var _boss_seen: Dictionary = {}


func _init() -> void:
	name = "Voice"


func _ready() -> void:
	player = get_parent() as Node2D
	ensure_loaded()
	ensure_bus()
	apply_settings()
	mouth = AudioStreamPlayer.new()
	mouth.name = "Mouth"
	mouth.bus = str(_data.get("bus", "Voice"))
	mouth.finished.connect(_on_finished)
	add_child(mouth)
	rng.randomize()
	refresh_set()
	_next_breath = _breath_gap()
	_level = _char_level()
	if player != null:
		_prev = _snapshot()


# ------------------------------------------------------------ data
static func ensure_loaded() -> void:
	if not _data.is_empty():
		return
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("[PlayerVoice] %s missing: the player is silent" % DATA_PATH)
		_data = {"sets": {}, "categories": {}}
		return
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(DATA_PATH)) != OK or not (j.data is Dictionary):
		push_warning("[PlayerVoice] %s is not valid JSON" % DATA_PATH)
		_data = {"sets": {}, "categories": {}}
		return
	_data = j.data


static func data() -> Dictionary:
	ensure_loaded()
	return _data


static func set_id_for(race: String, gender: String) -> String:
	ensure_loaded()
	var k := "%s_%s" % [race, gender]
	var sets: Dictionary = _data.get("sets", {})
	return k if sets.has(k) else str(_data.get("fallback_set", "human_male"))


static func file_for(set_id: String, category: String) -> String:
	ensure_loaded()
	var s: Dictionary = (_data.get("sets", {}) as Dictionary).get(set_id, {})
	var f: String = str((s.get("files", {}) as Dictionary).get(category, ""))
	return "" if f.is_empty() else str(_data.get("dir", "res://assets/audio/voice/player/")) + f


static func stream_for(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	if s == null and not _warned.has(path):
		_warned[path] = true
		push_warning("[PlayerVoice] missing voice file %s (skipped)" % path)
	_streams[path] = s
	return s


# ------------------------------------------------------------ settings + bus
static func ensure_bus() -> int:
	ensure_loaded()
	var bus: String = str(_data.get("bus", "Voice"))
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus)
		AudioServer.set_bus_send(idx, "Master")
	return idx


static func _bindings() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("InputBindings")
	return null


static func setting_pitch() -> float:
	ensure_loaded()
	var st: Dictionary = _data.get("settings", {})
	var v: float = float(st.get("pitch_default", 1.0))
	var ib: Node = _bindings()
	if ib != null:
		v = float(ib.call("get_setting", str(st.get("pitch_key", "voice_pitch")), v))
	return clampf(v, float(st.get("pitch_min", 0.8)), float(st.get("pitch_max", 1.2)))


static func setting_volume() -> float:
	ensure_loaded()
	var st: Dictionary = _data.get("settings", {})
	var v: float = float(st.get("volume_default", 1.0))
	var ib: Node = _bindings()
	if ib != null:
		v = float(ib.call("get_setting", str(st.get("volume_key", "voice_volume")), v))
	return clampf(v, 0.0, 1.0)


# Pushes voice_volume to the Voice bus. VoiceSettings calls this on every change.
static func apply_settings() -> void:
	var idx: int = ensure_bus()
	var vol: float = setting_volume()
	AudioServer.set_bus_mute(idx, vol <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.001)))


# ------------------------------------------------------------ the voice set
func refresh_set() -> void:
	var c: Variant = player.get("character") if player != null else null
	var cd: Dictionary = c if c is Dictionary else {}
	var app: Dictionary = cd.get("appearance", {}) if cd.get("appearance", {}) is Dictionary else {}
	voice_set = set_id_for(str(cd.get("race", "human")), str(app.get("gender", "male")))


# ------------------------------------------------------------ playing
# Plays one category now (cooldown, chance and priority apply). Returns true when
# a sound started.
func play(category: String, force: bool = false) -> bool:
	var cats: Dictionary = _data.get("categories", {})
	if not cats.has(category):
		return false
	var cd: Dictionary = cats[category]
	if not force:
		if float(_cool.get(category, 0.0)) > 0.0:
			return false
		if not deterministic and rng.randf() > float(cd.get("chance", 1.0)):
			return false
		if _dead() and category != "death":
			return false
	var pri: int = int(cd.get("priority", 0))
	if mouth != null and mouth.playing and pri < current_priority:
		return false
	var path: String = file_for(voice_set, category)
	var s: AudioStream = stream_for(path)
	_cool[category] = float(cd.get("cooldown", 0.0))
	if s == null:
		return false
	var jit: float = float(_data.get("pitch_jitter", 0.04))
	var pitch: float = setting_pitch() * (1.0 + rng.randf_range(-jit, jit))
	mouth.stream = s
	mouth.pitch_scale = pitch
	mouth.volume_db = float(cd.get("volume_db", 0.0))
	mouth.play()
	current_category = category
	current_priority = pri
	_log(category, voice_set, path, pitch)
	return true


func level_up() -> bool:
	return play("level_up", true)


func boss_taunt() -> bool:
	return play("boss_taunt")


func stop() -> void:
	if mouth != null:
		mouth.stop()
	_on_finished()


func is_speaking() -> bool:
	return mouth != null and mouth.playing


func _on_finished() -> void:
	current_category = ""
	current_priority = -1


static func _log(category: String, set_id: String, path: String, pitch: float) -> void:
	history.append({"category": category, "set": set_id, "file": path.get_file(), "pitch": pitch,
		"played": Time.get_ticks_msec()})
	if history.size() > 64:
		history.pop_front()


# Creation screen (task 15d): clicking a race plays a sample of its voice.
static func preview(owner: Node, race: String, gender: String) -> bool:
	ensure_loaded()
	ensure_bus()
	apply_settings()
	if owner == null or not owner.is_inside_tree():
		return false
	var set_id: String = set_id_for(race, gender)
	var cat: String = str(_data.get("preview_category", "boss_taunt"))
	var path: String = file_for(set_id, cat)
	var s: AudioStream = stream_for(path)
	if s == null:
		return false
	if is_instance_valid(_preview_player):
		_preview_player.queue_free()
	var p := AudioStreamPlayer.new()
	p.name = "VoicePreview"
	p.bus = str(_data.get("bus", "Voice"))
	p.stream = s
	p.pitch_scale = setting_pitch()
	owner.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	_preview_player = p
	_log(cat, set_id, path, p.pitch_scale)
	return true


# ------------------------------------------------------------ watching the player
func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if player == null:
		return
	for k: Variant in _cool.keys():
		_cool[k] = maxf(float(_cool[k]) - delta, 0.0)
	_chain_t += delta
	var now: Dictionary = _snapshot()
	if bool(now["ghost"]):
		_prev = now
		return
	# death first: it cuts in over everything
	if bool(now["dead"]) and not bool(_prev.get("dead", false)):
		play("death", true)
	elif not bool(now["dead"]):
		_events(now, delta)
	_poll_t -= delta
	if _poll_t <= 0.0:
		_poll_t = 0.5
		_poll()
	_prev = now


func _events(now: Dictionary, delta: float) -> void:
	var on_floor: bool = now["floor"]
	var was_floor: bool = _prev.get("floor", true)
	var y: float = now["y"]
	# hurt: hurt_time restarts at 0 (PlayerBody.on_damaged / 11A Health)
	var ht: float = now["hurt_time"]
	var pht: float = _prev.get("hurt_time", -1.0)
	if ht >= 0.0 and (pht < 0.0 or ht < pht):
		play("hurt_heavy" if _heavy_hit() else "hurt_light")
	_last_hp = _hp()[0]
	# dodge
	if bool(now["dodging"]) and not bool(_prev.get("dodging", false)):
		play("dodge")
	# jump / fall / land
	if not on_floor:
		if was_floor:
			_air_top = y
			if float(now["vy"]) < -60.0 and not bool(now["dodging"]):
				play("jump")
		_air_top = minf(_air_top, y)
	elif not was_floor and y - _air_top > 48.0:
		play("land")
	# swing start: attack (weapon) or mine (tool / empty hand)
	var sw: bool = now["swinging"]
	var st: float = now["swing_t"]
	if sw and (not bool(_prev.get("swinging", false)) or st < float(_prev.get("swing_t", 0.0))):
		_on_swing(str(now["held"]), str(now["action"]))
	# idle breath / sigh
	var idle: bool = on_floor and absf(float(now["vx"])) < 12.0 and not sw and not bool(now["dodging"])
	if idle:
		if _next_breath < 0.0:
			_next_breath = _breath_gap()
		_idle_t += delta
		_idle_total += delta
		if _idle_t >= _next_breath:
			_idle_t = 0.0
			_next_breath = _breath_gap()
			var idle_d: Dictionary = _data.get("idle", {})
			if _idle_total >= float(idle_d.get("sigh_after", 20.0)) and play("idle_sigh"):
				pass
			else:
				play("idle_breath")
	else:
		_idle_t = 0.0
		_idle_total = 0.0
		_next_breath = -1.0        # a fresh 4-8 s gap when the player stops


func _on_swing(held: String, action: String) -> void:
	var cat: String = _item_category(held)
	if cat == "weapon":
		if _chain_t > float(_data.get("chain_gap", 1.2)):
			_chain = 0
		_chain += 1
		_chain_t = 0.0
		var every: int = int(_data.get("chain_heavy_every", 4))
		var heavy: bool = (every > 0 and _chain % every == 0) or (action == "cast" and (deterministic or rng.randf() < 0.5))
		if not (heavy and play("attack_heavy")):
			play("attack_light")
	elif cat == "tool" or held.is_empty():
		play("mine")


static func _item_category(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	var def: Variant = ItemRegistry.get_item(item_id)
	return str((def as Object).get("category")) if def is Object else ""


func _poll() -> void:
	refresh_set()
	var lv: int = _char_level()
	if _level >= 0 and lv > _level:
		level_up()
	_level = lv
	if not is_inside_tree():
		return
	var rng_px: float = float(_data.get("boss_range_px", 480.0))
	for b: Node in get_tree().get_nodes_in_group("boss"):
		if b is Node2D and not _boss_seen.has(b.get_instance_id()):
			if (b as Node2D).global_position.distance_to(player.global_position) <= rng_px:
				_boss_seen[b.get_instance_id()] = true
				boss_taunt()


func _char_level() -> int:
	var c: Variant = player.get("character") if player != null else null
	if not (c is Dictionary):
		return 0
	var pr: Variant = (c as Dictionary).get("progress", {})
	return int((pr as Dictionary).get("level", 0)) if pr is Dictionary else 0


func _snapshot() -> Dictionary:
	var v: Variant = player.get("velocity")
	var vel: Vector2 = v if v is Vector2 else Vector2.ZERO
	return {
		"floor": _b("_on_floor"), "dead": _b("dead"), "dodging": _b("dodging"), "swinging": _b("_swinging"),
		"swing_t": _f("_swing_t", 0.0), "hurt_time": _f("hurt_time", -1.0), "y": player.position.y,
		"vx": vel.x, "vy": vel.y, "held": str(player.get("_held_id")) if player.get("_held_id") != null else "",
		"action": str(player.get("action")) if player.get("action") != null else "",
		"ghost": player.has_method("is_ghost") and bool(player.call("is_ghost")),
	}


func _b(k: String) -> bool:
	var v: Variant = player.get(k)
	return bool(v) if v != null else false


func _f(k: String, d: float) -> float:
	var v: Variant = player.get(k)
	return float(v) if v != null else d


func _dead() -> bool:
	return player != null and _b("dead")


# [hp, max] from task 11A's Health / PlayerCombat when they exist; [-1, -1] otherwise.
func _hp() -> Array:
	return hp_of(player)


# Duck-typed: player.health / player.combat (11A) or a child named Health / Combat,
# with hp | current | life and max_hp | max_life | max. Also used by PlayerSpeech (15h).
static func hp_of(p: Node) -> Array:
	if p == null:
		return [-1.0, -1.0]
	for key: String in ["Health", "Combat", "health", "combat"]:
		var o: Variant = p.get_node_or_null(key) if key[0] != key[0].to_lower() else p.get(key)
		if o is Object:
			var hp: float = -1.0
			var mx: float = -1.0
			for k: String in ["hp", "current", "life"]:
				if k in (o as Object):
					hp = float((o as Object).get(k))
					break
			for k: String in ["max_hp", "max_life", "max"]:
				if k in (o as Object):
					mx = float((o as Object).get(k))
					break
			if hp >= 0.0 and mx > 0.0:
				return [hp, mx]
	return [-1.0, -1.0]


func _heavy_hit() -> bool:
	var h: Array = _hp()
	var hp: float = h[0]
	var mx: float = h[1]
	if mx <= 0.0:
		return false
	var lost: float = (_last_hp - hp) if _last_hp >= 0.0 else 0.0
	return lost >= mx * float(_data.get("hurt_heavy_fraction", 0.2)) or hp <= mx * float(_data.get("hurt_heavy_low_life", 0.25))


func _breath_gap() -> float:
	var idle_d: Dictionary = _data.get("idle", {})
	var lo: float = float(idle_d.get("breath_min", 4.0))
	var hi: float = float(idle_d.get("breath_max", 8.0))
	return lo if deterministic else rng.randf_range(lo, hi)
