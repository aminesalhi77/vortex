class_name PlayerSpeech
extends Node

# ============================================================
#	PlayerSpeech — voice lines, speech bubble, auto-speech (task 15h)
# ============================================================
# Task-15 brief §10. A child of the player named "Speech".
#   V (action "speech")  opens the radial SpeechMenu: 8 slices -> up to 5 lines.
#   say_line(line)       shows the line in a speech bubble over the head and voices
#                        it as "babble": the race x gender syllables of task 15g
#                        (assets/audio/voice/player/speech/<race>_<gender>_syl0..7.ogg),
#                        one per ~2 letters, rising on "?", lifted on "!", falling
#                        and slowing on "...". The mouth flaps with the syllables.
#   auto-speech          every 3-8 min one line plays by itself, picked from what is
#                        true right now (near a boss, low life, in water, just after a
#                        kill, cave or surface); never during combat.
#
# Lines and every number: data/player_speech.json. Cosmetic only (no stats).
# Task 14's speech_bubble.gd is used instead of the built-in bubble when it exists
# and has a say(text, seconds) method (bubble.task14_script in the json).

const DATA_PATH := "res://data/player_speech.json"
const LAYER := 12

static var _data: Dictionary = {}
static var said: Array = []                 # last 32 lines: {id, text, set, auto}
static var said_total: int = 0              # every line ever said this run
static var bubble_script_override: Script = null   # probes: stands in for task 14's bubble

var player: Node2D = null
var layer: CanvasLayer = null
var menu: SpeechMenu = null
var bubble: Control = null                  # the built-in bubble (always built)
var task14_bubble: Node = null              # task 14's bubble, when compatible
var rng := RandomNumberGenerator.new()

var current_line: Dictionary = {}
var plan: Array = []                        # babble events: {t, syl, pitch, reveal}
var _plan_i: int = 0
var _t: float = 0.0
var _show_t: float = 0.0
var _hold: float = 0.0
var _pool: Array = []
var _pool_i: int = 0
var _mouth_open_t: float = 0.0
var auto_t: float = 300.0
var _last_combat: float = -999.0
var _last_kill: float = -999.0
var _clock: float = 0.0
var _recent: Array = []
var _prev_hurt: float = -1.0
var _prev_swing: bool = false


func _init() -> void:
	name = "Speech"


func _ready() -> void:
	player = get_parent() as Node2D
	ensure_loaded()
	rng.randomize()
	var a: Dictionary = _data.get("auto", {})
	auto_t = rng.randf_range(float(a.get("min_s", 180.0)), float(a.get("max_s", 480.0)))
	layer = CanvasLayer.new()
	layer.name = "SpeechLayer"
	layer.layer = LAYER
	add_child(layer)
	bubble = Bubble.new()
	bubble.name = "SpeechBubble"
	layer.add_child(bubble)
	menu = SpeechMenu.new()
	menu.name = "SpeechMenu"
	layer.add_child(menu)
	menu.setup(self)
	PlayerVoice.ensure_bus()
	for i: int in 3:
		var p := AudioStreamPlayer.new()
		p.name = "Babble%d" % i
		p.bus = str(PlayerVoice.data().get("bus", "Voice"))
		p.volume_db = float((_data.get("babble", {}) as Dictionary).get("volume_db", -2.0))
		add_child(p)
		_pool.append(p)
	_hook_kills()


# ------------------------------------------------------------ data
static func ensure_loaded() -> void:
	if not _data.is_empty():
		return
	var j := JSON.new()
	if not FileAccess.file_exists(DATA_PATH) or j.parse(FileAccess.get_file_as_string(DATA_PATH)) != OK \
			or not (j.data is Dictionary):
		push_warning("[PlayerSpeech] %s missing or invalid: no speech" % DATA_PATH)
		_data = {"categories": [], "race_lines": {}, "class_lines": {}, "contexts": []}
		return
	_data = j.data


static func data() -> Dictionary:
	ensure_loaded()
	return _data


static func all_lines() -> Array:
	ensure_loaded()
	var out: Array = []
	for c: Variant in _data.get("categories", []):
		out.append_array((c as Dictionary).get("lines", []))
	for v: Variant in (_data.get("race_lines", {}) as Dictionary).values():
		out.append_array(v)
	for v: Variant in (_data.get("class_lines", {}) as Dictionary).values():
		out.append_array(v)
	for c: Variant in _data.get("contexts", []):
		out.append_array((c as Dictionary).get("lines", []))
	return out


static func find_line(id: String) -> Dictionary:
	for l: Variant in all_lines():
		if str((l as Dictionary).get("id", "")) == id:
			return l
	return {}


# ------------------------------------------------------------ the player
func character() -> Dictionary:
	var c: Variant = player.get("character") if player != null else null
	return c if c is Dictionary else {}


func race_id() -> String:
	return str(character().get("race", "human"))


func class_id() -> String:
	return str(character().get("class", "warrior"))


func gender() -> String:
	var app: Variant = character().get("appearance", {})
	return str((app as Dictionary).get("gender", "male")) if app is Dictionary else "male"


func voice_set() -> String:
	return PlayerVoice.set_id_for(race_id(), gender())


# ------------------------------------------------------------ the menu's content
func slice_labels() -> Array:
	var out: Array = []
	for c: Variant in _data.get("categories", []):
		var cd: Dictionary = c
		var nm: String = str(cd.get("name", ""))
		match str(cd.get("kind", "")):
			"race":
				nm = str(CharacterData.race(race_id()).get("name", race_id().capitalize()))
			"class":
				nm = str(CharacterData.class_info(class_id()).get("name", class_id().capitalize()))
		out.append(nm)
	return out


func lines_for(slice: int) -> Array:
	var cats: Array = _data.get("categories", [])
	if slice < 0 or slice >= cats.size():
		return []
	var cd: Dictionary = cats[slice]
	var per: int = int((_data.get("menu", {}) as Dictionary).get("lines_per_page", 5))
	match str(cd.get("kind", "lines")):
		"race":
			return ((_data.get("race_lines", {}) as Dictionary).get(race_id(), []) as Array).slice(0, per)
		"class":
			return ((_data.get("class_lines", {}) as Dictionary).get(class_id(), []) as Array).slice(0, per)
		"situational":
			var out: Array = []
			for cid: String in contexts_now():
				out.append_array(context_lines(cid))
			return out.slice(0, per)
	return (cd.get("lines", []) as Array).slice(0, per)


static func context_lines(cid: String) -> Array:
	for c: Variant in data().get("contexts", []):
		if str((c as Dictionary).get("id", "")) == cid:
			return (c as Dictionary).get("lines", [])
	return []


# What is true right now, in auto-speech priority order. Cave or surface always is.
func contexts_now() -> Array:
	var a: Dictionary = _data.get("auto", {})
	var out: Array = []
	if player == null:
		return out
	if _boss_near(float(a.get("boss_range_px", 600.0))):
		out.append("near_boss")
	var h: Array = PlayerVoice.hp_of(player)
	if float(h[1]) > 0.0 and float(h[0]) <= float(h[1]) * float(a.get("low_hp", 0.3)):
		out.append("low_hp")
	var sr: Node = player.get_node_or_null("StatsRuntime")
	if sr != null and sr.get("ctx") is Dictionary and bool((sr.get("ctx") as Dictionary).get("in_water", false)):
		out.append("in_water")
	if _clock - _last_kill <= float(a.get("kill_memory_s", 20.0)):
		out.append("after_kill")
	var under: bool = player.has_method("is_underground") and bool(player.call("is_underground"))
	out.append("in_cave" if under else "on_surface")
	var order: Array = a.get("priority", [])
	out.sort_custom(func(x: Variant, y: Variant) -> bool: return order.find(x) < order.find(y))
	return out


func _boss_near(px: float) -> bool:
	if not is_inside_tree():
		return false
	for b: Node in get_tree().get_nodes_in_group("boss"):
		if b is Node2D and (b as Node2D).global_position.distance_to(player.global_position) <= px:
			return true
	return false


# ------------------------------------------------------------ menu
func toggle_menu() -> void:
	if menu.visible:
		menu.close()
	else:
		open_menu()


func open_menu() -> void:
	if player != null and bool(player.get("dead")):
		return
	var c: Vector2 = player.get_global_transform_with_canvas().origin + Vector2(0, -40) if player != null \
		else menu.get_viewport_rect().size * 0.5
	menu.open(c)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("speech") and not (event is InputEventKey and (event as InputEventKey).echo):
		toggle_menu()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------ speaking
func say(id_or_text: String, auto: bool = false) -> bool:
	var l: Dictionary = find_line(id_or_text)
	if l.is_empty():
		l = {"id": "", "text": id_or_text}
	return say_line(l, auto)


func say_line(line: Dictionary, auto: bool = false) -> bool:
	var text: String = str(line.get("text", ""))
	if text.is_empty() or player == null or bool(player.get("dead")):
		return false
	current_line = line
	plan = babble_plan(text, race_id())
	_plan_i = 0
	_t = 0.0
	var b: Dictionary = _data.get("bubble", {})
	var end_t: float = float(plan.back()["t"]) if not plan.is_empty() else 0.0
	_hold = maxf(end_t + 0.6, float(b.get("base_s", 1.4)) + float(b.get("per_char_s", 0.055)) * text.length())
	_show_t = 0.0
	var style: String = "whisper" if race_id() in (b.get("whisper_races", []) as Array) else ("shout" if text.ends_with("!") else "")
	(bubble as Bubble).show_text(text, style, b)
	_task14_say(text, _hold)
	said.append({"id": str(line.get("id", "")), "text": text, "set": voice_set(), "auto": auto})
	said_total += 1
	if said.size() > 32:
		said.pop_front()
	_recent.append(str(line.get("id", text)))
	if _recent.size() > int((_data.get("auto", {}) as Dictionary).get("no_repeat", 4)):
		_recent.pop_front()
	return true


func is_speaking() -> bool:
	return not current_line.is_empty()


func stop_speaking() -> void:
	current_line = {}
	plan = []
	(bubble as Bubble).hide_now()
	for p: Variant in _pool:
		(p as AudioStreamPlayer).stop()


# The babble for one line: deterministic (same line, same race -> same sound).
static func babble_plan(text: String, race: String) -> Array:
	ensure_loaded()
	var bd: Dictionary = _data.get("babble", {})
	var gap: float = float(bd.get("gap_s", 0.085)) * float((bd.get("race_tempo", {}) as Dictionary).get(race, 1.0))
	var lps: int = maxi(int(bd.get("letters_per_syllable", 2)), 1)
	var words: PackedStringArray = text.split(" ", false)
	var events: Array = []
	var t: float = 0.0
	var pos: int = 0
	var t_trim: String = text.strip_edges()
	if t_trim.begins_with("..."):
		t += float(bd.get("ellipsis_pause_s", 0.3))
	for w: String in words:
		var start: int = text.find(w, pos)
		pos = start + w.length() if start >= 0 else pos
		var letters: int = 0
		for ch: String in w:
			if ch.to_upper() != ch.to_lower() or ch.is_valid_int():
				letters += 1
		var n: int = maxi(1, int(ceil(float(letters) / float(lps)))) if letters > 0 else 0
		for i: int in n:
			var syl: int = absi(("%s%d" % [w.to_lower(), i]).hash()) % 8
			events.append({"t": t, "syl": syl, "pitch": 1.0, "reveal": start + int(float(w.length()) * float(i + 1) / float(n))})
			t += gap
		if w.ends_with("..."):
			t += float(bd.get("ellipsis_pause_s", 0.3))
		elif w.ends_with(",") or w.ends_with(";"):
			t += float(bd.get("comma_pause_s", 0.12))
		elif w.ends_with(".") or w.ends_with("!") or w.ends_with("?"):
			t += float(bd.get("period_pause_s", 0.18))
	# at most max_syllables: squeeze evenly
	var mx: int = int(bd.get("max_syllables", 16))
	if events.size() > mx:
		var kept: Array = []
		for i: int in mx:
			kept.append(events[int(float(i) * float(events.size()) / float(mx))])
		kept[mx - 1] = events.back()
		events = kept
	var mn: int = int(bd.get("min_syllables", 2))
	while events.size() < mn and not events.is_empty():
		var last: Dictionary = (events.back() as Dictionary).duplicate()
		last["t"] = float(last["t"]) + gap
		last["syl"] = (int(last["syl"]) + 3) % 8
		events.append(last)
	# pitch contour
	var n_ev: int = events.size()
	var contour: float = float(bd.get("contour", 0.05))
	var q: bool = t_trim.ends_with("?")
	var ex: bool = t_trim.ends_with("!")
	var trail: bool = t_trim.ends_with("...")
	for i: int in n_ev:
		var p: float = 1.0 + contour * sin(float(i) * 1.7)
		if ex:
			p *= float(bd.get("exclaim_lift", 1.08))
		if q and i >= n_ev - 2:
			p *= 1.0 + (float(bd.get("question_rise", 1.15)) - 1.0) * float(i - (n_ev - 3)) / 2.0
		if trail and i >= n_ev - 3:
			p *= float(bd.get("trail_fall", 0.9))
		(events[i] as Dictionary)["pitch"] = p
	for i: int in n_ev:
		(events[i] as Dictionary)["reveal"] = mini(int((events[i] as Dictionary)["reveal"]), text.length())
	if n_ev > 0:
		(events[n_ev - 1] as Dictionary)["reveal"] = text.length()
	return events


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if player == null:
		return
	_clock += delta
	_watch_combat()
	# babble playback + reveal
	if not current_line.is_empty():
		_t += delta
		_show_t += delta
		while _plan_i < plan.size() and float((plan[_plan_i] as Dictionary)["t"]) <= _t:
			_play_syllable(plan[_plan_i])
			(bubble as Bubble).reveal(int((plan[_plan_i] as Dictionary)["reveal"]))
			_plan_i += 1
		if _show_t >= _hold:
			current_line = {}
			(bubble as Bubble).fade_out(float((_data.get("bubble", {}) as Dictionary).get("fade_s", 0.3)))
	(bubble as Bubble).fade_step(delta)
	_mouth_open_t = maxf(_mouth_open_t - delta, 0.0)
	_lip_flap()
	_place_bubble()
	# auto-speech
	auto_t -= delta
	if auto_t <= 0.0:
		var a: Dictionary = _data.get("auto", {})
		if in_combat() or bool(player.get("dead")) or is_speaking() or menu.visible:
			auto_t = float(a.get("retry_s", 20.0))
		else:
			auto_speak_now()
			auto_t = rng.randf_range(float(a.get("min_s", 180.0)), float(a.get("max_s", 480.0)))


func _play_syllable(ev: Dictionary) -> void:
	var sets: Dictionary = PlayerVoice.data().get("sets", {})
	var s: Dictionary = sets.get(voice_set(), {})
	var syl: Array = s.get("syllables", [])
	if syl.is_empty():
		return
	var path: String = str(PlayerVoice.data().get("dir", "")) + str(syl[int(ev["syl"]) % syl.size()])
	var st: AudioStream = PlayerVoice.stream_for(path)
	_mouth_open_t = 0.06
	if st == null:
		return
	var p: AudioStreamPlayer = _pool[_pool_i % _pool.size()]
	_pool_i += 1
	p.stream = st
	p.pitch_scale = PlayerVoice.setting_pitch() * float(ev["pitch"])
	p.play()


func _lip_flap() -> void:
	var body: Variant = player.get("body")
	if not (body is Object) or not bool((body as Object).get("active")):
		return
	var rig: Variant = (body as Object).get("rig")
	var anim: Variant = (body as Object).get("anim")
	if rig is CharacterRig and anim is Object and is_speaking():
		(rig as CharacterRig).set_face(str((anim as Object).get("eyes")), "open" if _mouth_open_t > 0.0 else "neutral",
			str((anim as Object).get("sway")))


func _place_bubble() -> void:
	if not bubble.visible:
		return
	var b: Dictionary = _data.get("bubble", {})
	var h: float = float(player.get("body_h")) if player.get("body_h") != null else 44.0
	var head: Vector2 = player.get_global_transform_with_canvas() * Vector2(0.0, -h - 8.0)
	(bubble as Bubble).place(head - Vector2(0.0, float(b.get("head_offset_px", 6))), bubble.get_viewport_rect().size)


# ------------------------------------------------------------ auto-speech
func in_combat() -> bool:
	var a: Dictionary = _data.get("auto", {})
	return _clock - _last_combat <= float(a.get("combat_quiet_s", 8.0))


func _watch_combat() -> void:
	var ht: float = float(player.get("hurt_time")) if player.get("hurt_time") != null else -1.0
	if ht >= 0.0 and (_prev_hurt < 0.0 or ht < _prev_hurt):
		_last_combat = _clock
	_prev_hurt = ht
	var sw: bool = bool(player.get("_swinging")) if player.get("_swinging") != null else false
	if sw and not _prev_swing:
		var held: String = str(player.get("_held_id")) if player.get("_held_id") != null else ""
		if PlayerVoice._item_category(held) == "weapon":
			_last_combat = _clock
	_prev_swing = sw


func auto_pick() -> Dictionary:
	var a: Dictionary = _data.get("auto", {})
	var pool_w: Dictionary = a.get("pool", {})
	var r: float = rng.randf()
	var pool: Array = []
	if r < float(pool_w.get("context", 0.7)):
		var ctx: Array = contexts_now()
		if not ctx.is_empty():
			pool = context_lines(str(ctx[0]))
	elif r < float(pool_w.get("context", 0.7)) + float(pool_w.get("race", 0.2)):
		pool = (_data.get("race_lines", {}) as Dictionary).get(race_id(), [])
	else:
		pool = (_data.get("class_lines", {}) as Dictionary).get(class_id(), [])
	var fresh: Array = pool.filter(func(l: Variant) -> bool: return not _recent.has(str((l as Dictionary).get("id", ""))))
	if fresh.is_empty():
		var last: String = str(_recent.back()) if not _recent.is_empty() else ""
		fresh = pool.filter(func(l: Variant) -> bool: return str((l as Dictionary).get("id", "")) != last)
	if fresh.is_empty():
		fresh = pool
	return fresh[rng.randi() % fresh.size()] if not fresh.is_empty() else {}


func auto_speak_now() -> bool:
	if in_combat() or bool(player.get("dead")):
		return false
	var l: Dictionary = auto_pick()
	return false if l.is_empty() else say_line(l, true)


func notify_kill() -> void:
	_last_kill = _clock


func _hook_kills() -> void:
	var n: Node = player.get_parent() if player != null else null
	while n != null:
		if n.has_signal("enemy_killed"):
			n.connect("enemy_killed", func(_a: Variant = null, _b: Variant = null) -> void: notify_kill())
			return
		n = n.get_parent()


# ------------------------------------------------------------ task 14's bubble
func _task14_say(text: String, seconds: float) -> void:
	var scr: Script = bubble_script_override
	if scr == null:
		var path: String = str((_data.get("bubble", {}) as Dictionary).get("task14_script", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			scr = load(path) as Script
	if scr == null:
		return
	var ok: bool = false
	for m: Dictionary in scr.get_script_method_list():
		if str(m.get("name", "")) == "say":
			ok = true
	if not ok:
		return
	if task14_bubble == null or not is_instance_valid(task14_bubble):
		var inst: Variant = scr.new()
		if not (inst is Node):
			return
		task14_bubble = inst
		task14_bubble.name = "Task14Bubble"
		player.add_child(task14_bubble)
		if task14_bubble is Node2D:
			(task14_bubble as Node2D).position = Vector2(0.0, -float(player.get("body_h") if player.get("body_h") != null else 44.0) - 10.0)
	task14_bubble.call("say", text, seconds)
	bubble.visible = false           # one bubble on screen: task 14's


# ============================================================
#	Bubble — the built-in speech bubble (screen space, UITheme font)
# ============================================================
class Bubble:
	extends Control

	var panel: PanelContainer = null
	var label: Label = null
	var tail: TextureRect = null
	var _fade_left: float = -1.0
	var _fade_len: float = 0.3
	var full_text: String = ""
	var style: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		panel = PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		label = Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		label.add_theme_font_override("font", UITheme.font())
		panel.add_child(label)
		tail = TextureRect.new()
		tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(tail)

	func _box(dir: String, file: String) -> StyleBox:
		var path: String = dir + file
		if not ResourceLoader.exists(path):
			return UITheme.box("tooltip")
		var t := StyleBoxTexture.new()
		t.texture = load(path) as Texture2D
		for side: int in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			t.set_texture_margin(side, 10.0)
		t.content_margin_left = 12.0
		t.content_margin_right = 12.0
		t.content_margin_top = 7.0
		t.content_margin_bottom = 9.0
		return t

	func show_text(text: String, st: String, cfg: Dictionary) -> void:
		full_text = text
		style = st
		var dir: String = str(cfg.get("dir", "res://assets/sprites/speech_bubble/"))
		var suffix: String = "" if st.is_empty() else "_" + st
		panel.add_theme_stylebox_override("panel", _box(dir, "bubble%s.png" % suffix))
		var tp: String = dir + "tail%s.png" % suffix
		tail.texture = load(tp) as Texture2D if ResourceLoader.exists(tp) else null
		var fs: int = int(cfg.get("font_size", 16))
		label.add_theme_font_size_override("font_size", fs)
		label.add_theme_color_override("font_color", Color("3a3450") if st == "whisper" else Color("1b1726"))
		var w: float = UITheme.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 4.0
		label.custom_minimum_size = Vector2(minf(w, float(cfg.get("max_width", 260))), 0.0)
		label.text = text
		label.visible_characters = 0
		_fade_left = -1.0
		modulate.a = 1.0
		visible = true
		panel.reset_size()

	func reveal(n: int) -> void:
		label.visible_characters = n

	# Driven by PlayerSpeech.step(), so it pauses with the game.
	func fade_out(seconds: float) -> void:
		label.visible_characters = -1
		_fade_len = maxf(seconds, 0.01)
		_fade_left = _fade_len

	func fade_step(delta: float) -> void:
		if _fade_left < 0.0:
			return
		_fade_left -= delta
		modulate.a = clampf(_fade_left / _fade_len, 0.0, 1.0)
		if _fade_left <= 0.0:
			_fade_left = -1.0
			visible = false

	func hide_now() -> void:
		_fade_left = -1.0
		visible = false

	# `tip` = where the tail points (just above the head), in screen px.
	func place(tip: Vector2, screen: Vector2) -> void:
		panel.reset_size()
		var ps: Vector2 = panel.size
		var tsz: Vector2 = tail.texture.get_size() if tail.texture != null else Vector2(14, 10)
		var x: float = clampf(tip.x - ps.x * 0.5, 4.0, maxf(screen.x - ps.x - 4.0, 4.0))
		var y: float = clampf(tip.y - tsz.y - ps.y + 2.0, 4.0, maxf(screen.y - ps.y - tsz.y, 4.0))
		position = Vector2.ZERO
		panel.position = Vector2(round(x), round(y))
		tail.size = tsz
		tail.position = Vector2(round(clampf(tip.x - tsz.x * 0.5, x + 8.0, x + ps.x - tsz.x - 8.0)), round(y + ps.y - 2.0))
