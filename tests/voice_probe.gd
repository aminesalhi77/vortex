extends SceneTree

# Task 15g probe: race + gender player voice. Task-15 brief §9.
# Run: godot --headless --path . -s res://tests/voice_probe.gd
# Restores voice_pitch / voice_volume in user://settings.json when done.

const TEST_SEED := 20260227
const DT := 1.0 / 60.0
const RACES := ["human", "hollin", "vessari", "murrow", "cindrel", "hushed"]
const GENDERS := ["male", "female"]
const CATS := ["hurt_light", "hurt_heavy", "death", "attack_light", "attack_heavy", "dodge", "land", "jump", "mine",
	"level_up", "boss_taunt", "idle_breath", "idle_sigh"]

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _ib: Node = null
var _saved: Dictionary = {}


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	_ib = root.get_node("InputBindings")
	_saved = {"voice_pitch": _ib.call("get_setting", "voice_pitch", null),
		"voice_volume": _ib.call("get_setting", "voice_volume", null)}
	_ib.call("set_setting", "voice_pitch", 1.0)
	_ib.call("set_setting", "voice_volume", 1.0)
	root.get_node("GameSession").set("world_draft", {"name": "T", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_run()
		for k: String in _saved:
			_ib.call("set_setting", k, _saved[k] if _saved[k] != null else 1.0)
		PlayerVoice.apply_settings()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


# ------------------------------------------------------------ helpers
var _player: Node2D = null
var _voice: PlayerVoice = null


func _n() -> int:
	return PlayerVoice.history.size()


func _cats_since(n0: int) -> Array:
	var out: Array = []
	for i: int in range(n0, PlayerVoice.history.size()):
		out.append(str((PlayerVoice.history[i] as Dictionary)["category"]))
	return out


func _calm() -> void:
	_player.set("_on_floor", true)
	_player.set("velocity", Vector2.ZERO)
	_player.set("dodging", false)
	_player.set("_swinging", false)
	_player.set("_swing_t", 0.0)
	_player.set("hurt_time", -1.0)
	_player.set("dead", false)
	_player.set("_held_id", "")
	_voice.stop()
	_voice.step(DT)
	_voice._cool.clear()
	_voice._idle_t = 0.0
	_voice._idle_total = 0.0
	_voice._chain = 0
	_voice._chain_t = 99.0
	_voice._next_breath = -1.0


func _tick(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 0.0001:
		_voice.step(DT)
		t += DT


func _swing(item: String) -> Array:
	var n0: int = _n()
	_player.set("_held_id", item)
	_player.set("_swinging", true)
	_player.set("_swing_t", 0.0)
	_voice.step(DT)
	_player.set("_swinging", false)
	_voice.step(DT)
	return _cats_since(n0)


func _fake_health(hp: float, mx: float) -> Node:
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar hp: float = %s\nvar max_hp: float = %s\n" % [hp, mx]
	gs.reload()
	var n := Node.new()
	n.set_script(gs)
	n.name = "Health"
	_player.add_child(n)
	return n


# ------------------------------------------------------------ the run
func _run() -> void:
	_main.set_process(false)
	_player = _main.get("player")
	_player.set_physics_process(false)
	_player.set_process(false)
	var body: Node = _player.get("body")
	if body != null:
		body.set_process(false)

	print("-- data + files (brief §9)")
	var d: Dictionary = PlayerVoice.data()
	var sets: Dictionary = d.get("sets", {})
	var n_entries: int = 0
	var all_cats: bool = true
	for r: String in RACES:
		for g: String in GENDERS:
			var s: Dictionary = sets.get("%s_%s" % [r, g], {})
			var files: Dictionary = s.get("files", {})
			n_entries += files.size()
			for c: String in CATS:
				all_cats = all_cats and str(files.get(c, "")) == "%s_%s_%s.ogg" % [r, g, c]
	_check(sets.size() == 12 and n_entries == 156 and all_cats,
		"player_voice.json: 12 voice sets x 13 categories = 156 (<race>_<gender>_<category>.ogg)")
	_check((d.get("categories", {}) as Dictionary).size() == 13, "13 categories with cooldown / chance / priority")
	var loaded: int = 0
	var len_ok: bool = true
	var bad: Array = []
	for r: String in RACES:
		for g: String in GENDERS:
			for c: String in CATS:
				var st: AudioStream = PlayerVoice.stream_for(PlayerVoice.file_for("%s_%s" % [r, g], c))
				if st != null:
					loaded += 1
					var l: float = st.get_length()
					if l < 0.08 or l > 2.5:
						len_ok = false
						bad.append("%s_%s_%s %.2f" % [r, g, c, l])
	_check(loaded == 156, "all 156 voice files load as AudioStream (%d)" % loaded)
	_check(len_ok, "every voice sound is 0.08 - 2.5 s long %s" % [bad.slice(0, 4)])
	var syl: int = 0
	for s: Variant in sets.values():
		for f: Variant in (s as Dictionary).get("syllables", []):
			if PlayerVoice.stream_for(str(d.get("dir", "")) + str(f)) != null:
				syl += 1
	_check(syl == 96, "96 speech syllables (8 per voice set) load, for task 15h (%d)" % syl)
	var ld := func(set_id: String, c: String) -> float:
		var st2: AudioStream = PlayerVoice.stream_for(PlayerVoice.file_for(set_id, c))
		return st2.get_length() if st2 != null else 0.0
	_check(ld.call("hollin_male", "death") > ld.call("cindrel_male", "death"),
		"Hollin speaks slower than Cindrel (death %.2f s vs %.2f s)" % [ld.call("hollin_male", "death"), ld.call("cindrel_male", "death")])
	_check(ld.call("hushed_female", "land") > ld.call("human_female", "land"),
		"Hushed is delayed (land %.2f s vs Human %.2f s)" % [ld.call("hushed_female", "land"), ld.call("human_female", "land")])

	print("-- the Voice node")
	_voice = _player.get_node_or_null("Voice") as PlayerVoice
	_check(_voice != null, "the player has a PlayerVoice child named Voice")
	if _voice == null:
		return
	var bi: int = AudioServer.get_bus_index("Voice")
	_check(bi >= 0 and AudioServer.get_bus_send(bi) == &"Master", "a 'Voice' audio bus exists and sends to Master")
	_check(_voice.mouth != null and _voice.mouth.bus == &"Voice", "voice sounds play on the Voice bus (separate from SFX)")
	_check(_voice.voice_set == "human_male", "default character -> human_male voice set")
	var ch: Dictionary = (_player.get("character") as Dictionary).duplicate(true)
	var stats_before: Dictionary = (_player.get("stats") as PlayerStats).values.duplicate()
	var c2: Dictionary = ch.duplicate(true)
	c2["race"] = "hushed"
	(c2["appearance"] as Dictionary)["gender"] = "female"
	_player.set("character", c2)
	_voice.refresh_set()
	_check(_voice.voice_set == "hushed_female", "a Hushed female character -> hushed_female voice set")
	_player.set("character", ch)
	_voice.refresh_set()
	_voice.deterministic = true

	print("-- events")
	_calm()
	var n0: int = _n()
	_player.set("_on_floor", false)
	_player.set("velocity", Vector2(0, -420))
	_voice.step(DT)
	_check(_cats_since(n0) == ["jump"], "leaving the floor with upward speed -> jump %s" % [_cats_since(n0)])
	_calm()
	n0 = _n()
	_player.set("_on_floor", false)
	_player.set("velocity", Vector2(0, 30))
	_voice.step(DT)
	_check(_cats_since(n0).is_empty(), "walking off a ledge is not a jump")
	_calm()
	var y0: float = _player.position.y
	_player.set("_on_floor", false)
	_voice.step(DT)
	_player.position.y = y0 + 64.0
	n0 = _n()
	_player.set("_on_floor", true)
	_voice.step(DT)
	_check(_cats_since(n0) == ["land"], "landing after a 4-tile fall -> land %s" % [_cats_since(n0)])
	_player.position.y = y0
	_calm()
	_player.set("_on_floor", false)
	_voice.step(DT)
	_player.position.y = y0 + 16.0
	n0 = _n()
	_player.set("_on_floor", true)
	_voice.step(DT)
	_check(_cats_since(n0).is_empty(), "a 1-tile drop lands quietly (same 3-tile rule as the land anim)")
	_player.position.y = y0
	_calm()
	n0 = _n()
	_player.set("dodging", true)
	_voice.step(DT)
	_check(_cats_since(n0) == ["dodge"], "dodge roll start -> dodge")
	_calm()
	n0 = _n()
	_player.set("hurt_time", 0.0)
	_voice.step(DT)
	_check(_cats_since(n0) == ["hurt_light"], "damage without task 11A's Health -> hurt_light")
	_calm()
	var h: Node = _fake_health(100.0, 100.0)
	_voice.step(DT)
	h.set("hp", 92.0)
	n0 = _n()
	_player.set("hurt_time", 0.0)
	_voice.step(DT)
	_check(_cats_since(n0) == ["hurt_light"], "8% of max life -> hurt_light")
	_calm()
	_voice.step(DT)
	h.set("hp", 60.0)
	n0 = _n()
	_player.set("hurt_time", 0.0)
	_voice.step(DT)
	_check(_cats_since(n0) == ["hurt_heavy"], "32% of max life in one hit -> hurt_heavy")
	_calm()
	h.set("hp", 22.0)
	_voice.step(DT)
	h.set("hp", 20.0)
	n0 = _n()
	_player.set("hurt_time", 0.0)
	_voice.step(DT)
	_check(_cats_since(n0) == ["hurt_heavy"], "any hit at 25% life or less -> hurt_heavy")
	h.free()
	_calm()
	n0 = _n()
	_player.set("dead", true)
	_voice.step(DT)
	_check(_cats_since(n0) == ["death"], "player.dead -> death")
	n0 = _n()
	_player.set("_on_floor", false)
	_player.set("velocity", Vector2(0, -420))
	_voice.step(DT)
	_tick(9.0)
	_check(_cats_since(n0).is_empty(), "dead: no jump, no breathing")
	_calm()
	n0 = _n()
	_player.set("dodging", true)
	_voice.step(DT)
	_check(_cats_since(n0) == ["dodge"], "revived: the voice comes back")

	print("-- swings")
	_calm()
	_check(_swing("copper_sword") == ["attack_light"], "weapon swing start -> attack_light")
	_calm()
	var chain: Array = []
	for i: int in 4:
		_voice._cool.clear()
		chain.append_array(_swing("copper_sword"))
	_check(chain == ["attack_light", "attack_light", "attack_light", "attack_heavy"],
		"every 4th swing in a chain -> attack_heavy %s" % [chain])
	_calm()
	_check(_swing("copper_pickaxe") == ["mine"], "pickaxe swing -> mine")
	_calm()
	_check(_swing("") == ["mine"], "empty-hand swing -> mine")
	_calm()
	_check(_swing("dirt").is_empty(), "placing a block -> silent")
	_calm()
	n0 = _n()
	_player.set("_held_id", "copper_pickaxe")
	_player.set("_swinging", true)
	var t: float = 0.0
	var sw_t: float = 0.0
	while t < 1.0:
		sw_t = fmod(sw_t + DT, 0.1)
		_player.set("_swing_t", sw_t)
		_voice.step(DT)
		t += DT
	_player.set("_swinging", false)
	var mines: int = _cats_since(n0).count("mine")
	_check(mines >= 2 and mines <= 3, "10 swings in 1 s -> %d mine sounds (0.5 s cooldown)" % mines)

	print("-- idle")
	_calm()
	n0 = _n()
	_tick(8.5)
	var idle: Array = _cats_since(n0)
	_check(idle.count("idle_breath") == 2 and idle.size() == 2, "standing still 8.5 s -> 2 breaths (every 4-8 s) %s" % [idle])
	n0 = _n()
	_tick(16.0)
	_check(_cats_since(n0).has("idle_sigh"), "after 20 s still -> a sigh among the breaths %s" % [_cats_since(n0)])
	_calm()
	n0 = _n()
	for i: int in 300:
		_player.set("velocity", Vector2(150.0 if (i / 60) % 2 == 0 else -150.0, 0))
		_voice.step(DT)
	_check(not _cats_since(n0).has("idle_breath"), "walking: no idle breaths")
	_calm()
	_voice.deterministic = false
	_voice.rng.seed = 7
	var gaps: Array = []
	var last_t: float = 0.0
	t = 0.0
	n0 = _n()
	while t < 60.0:
		var k0: int = _n()
		_voice.step(DT)
		t += DT
		if _n() > k0:
			gaps.append(t - last_t)
			last_t = t
		_voice._idle_total = 0.0
	var gap_ok: bool = not gaps.is_empty()
	for g: Variant in gaps:
		gap_ok = gap_ok and float(g) >= 3.99 and float(g) <= 8.05
	_check(gap_ok, "random breath gaps all within 4-8 s (%d breaths in 60 s)" % gaps.size())
	_voice.deterministic = true

	print("-- level up + boss")
	_calm()
	var ch3: Dictionary = (_player.get("character") as Dictionary)
	n0 = _n()
	(ch3["progress"] as Dictionary)["level"] = int((ch3["progress"] as Dictionary).get("level", 0)) + 1
	_tick(0.6)
	_check(_cats_since(n0).has("level_up"), "character.progress.level goes up -> level_up")
	(ch3["progress"] as Dictionary)["level"] = int((ch3["progress"] as Dictionary)["level"]) - 1
	_tick(0.6)
	_calm()
	var boss := Node2D.new()
	boss.add_to_group("boss")
	_main.add_child(boss)
	boss.global_position = _player.global_position + Vector2(300, 0)
	n0 = _n()
	_tick(0.6)
	_check(_cats_since(n0) == ["boss_taunt"], "a boss within 480 px -> boss_taunt %s" % [_cats_since(n0)])
	_voice._cool.clear()
	n0 = _n()
	_tick(1.2)
	_check(not _cats_since(n0).has("boss_taunt"), "the same boss: taunted once")
	boss.free()
	_calm()
	var lv_ok: bool = _voice.level_up()
	_voice.stop()
	_check(lv_ok and _voice.boss_taunt(), "level_up() / boss_taunt() are public for later systems")

	print("-- priority")
	_calm()
	_voice.play("death", true)
	var playing: bool = _voice.is_speaking()
	n0 = _n()
	_voice.play("jump")
	_check(not playing or _cats_since(n0).is_empty(), "a lower-priority sound never cuts off a higher one (speaking=%s)" % playing)
	_voice.stop()

	print("-- settings")
	_calm()
	_ib.call("set_setting", "voice_pitch", 0.8)
	_voice.play("jump", true)
	var p: float = float((PlayerVoice.history.back() as Dictionary)["pitch"])
	_check(p >= 0.8 * 0.96 - 0.001 and p <= 0.8 * 1.04 + 0.001, "voice_pitch 0.8 -> pitch %.3f (0.8 x jitter)" % p)
	_ib.call("set_setting", "voice_pitch", 3.0)
	_check(is_equal_approx(PlayerVoice.setting_pitch(), 1.2), "voice_pitch clamps to 0.8 - 1.2")
	_ib.call("set_setting", "voice_pitch", 1.0)
	_ib.call("set_setting", "voice_volume", 0.5)
	PlayerVoice.apply_settings()
	_check(absf(AudioServer.get_bus_volume_db(bi) - linear_to_db(0.5)) < 0.01 and not AudioServer.is_bus_mute(bi),
		"voice_volume 0.5 -> Voice bus %.1f dB" % AudioServer.get_bus_volume_db(bi))
	_ib.call("set_setting", "voice_volume", 0.0)
	PlayerVoice.apply_settings()
	_check(AudioServer.is_bus_mute(bi), "voice_volume 0 -> Voice bus muted")
	_check(not AudioServer.is_bus_mute(0), "the Master bus is never touched")
	_ib.call("set_setting", "voice_volume", 1.0)
	PlayerVoice.apply_settings()
	var km: Control = (load("res://scenes/ui/keybind_menu.tscn") as PackedScene).instantiate()
	root.add_child(km)
	var vs: VoiceSettings = km.find_child("VoiceSettings", true, false) as VoiceSettings
	_check(vs != null and vs.pitch_slider != null and vs.volume_slider != null,
		"the settings screen has the voice pitch + voice volume sliders")
	if vs != null:
		_check(is_equal_approx(vs.pitch_slider.min_value, 0.8) and is_equal_approx(vs.pitch_slider.max_value, 1.2),
			"pitch slider range 0.8x - 1.2x")
		vs.pitch_slider.value = 1.1
		vs.volume_slider.value = 40.0
		_check(is_equal_approx(float(_ib.call("get_setting", "voice_pitch", 0.0)), 1.1)
			and is_equal_approx(float(_ib.call("get_setting", "voice_volume", 0.0)), 0.4)
			and absf(AudioServer.get_bus_volume_db(bi) - linear_to_db(0.4)) < 0.01,
			"moving the sliders saves voice_pitch / voice_volume and sets the bus")
		_check(km.find_child("TestVoice", true, false) is Button, "a Test voice button plays the current voice")
		_check(not _has_flat(vs), "voice settings: UITheme frames only (no StyleBoxFlat)")
	km.free()
	_ib.call("set_setting", "voice_pitch", 1.0)
	_ib.call("set_setting", "voice_volume", 1.0)
	PlayerVoice.apply_settings()

	print("-- preview + safety")
	var host := Control.new()
	root.add_child(host)
	n0 = _n()
	var ok_prev: bool = PlayerVoice.preview(host, "vessari", "female")
	var last: Dictionary = PlayerVoice.history.back()
	_check(ok_prev and str(last["set"]) == "vessari_female" and host.get_node_or_null("VoicePreview") != null,
		"PlayerVoice.preview(owner, race, gender) plays that race's sample")
	var scr: Control = (load("res://scenes/ui/character_select.tscn") as PackedScene).instantiate()
	host.add_child(scr)
	scr.call("set_gender", "female")
	scr.call("select_race", "cindrel", true)
	last = PlayerVoice.history.back()
	_check(str(last["set"]) == "cindrel_female", "creation screen: clicking a race plays its voice (%s)" % last["set"])
	var amb: AudioStreamPlayer = scr.get_node_or_null("Ambience") as AudioStreamPlayer
	_check(amb != null and amb.stream is AudioStreamOggVorbis and (amb.stream as AudioStreamOggVorbis).loop
		and amb.stream.get_length() > 10.0, "creation screen: a looping ambience bed (hum, drips, breath)")
	host.free()
	_voice.voice_set = "nobody_none"
	_check(not _voice.play("jump", true), "an unknown voice set / missing file is skipped (no crash)")
	_voice.refresh_set()
	var stats_after: Dictionary = (_player.get("stats") as PlayerStats).values
	var same: bool = true
	for k: Variant in stats_before:
		same = same and is_equal_approx(float(stats_before[k]), float(stats_after.get(k, -999.0)))
	_check(same, "voice is cosmetic: PlayerStats values unchanged after every event")


func _has_flat(n: Node) -> bool:
	if n is Control:
		for prop: String in ["slider", "grabber_area", "grabber_area_highlight", "normal", "hover", "pressed", "separator"]:
			if (n as Control).has_theme_stylebox_override(prop) and (n as Control).get_theme_stylebox(prop) is StyleBoxFlat:
				return true
	for c: Node in n.get_children():
		if _has_flat(c):
			return true
	return false
