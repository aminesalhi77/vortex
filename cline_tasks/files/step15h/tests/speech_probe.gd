extends SceneTree

# Task 15h probe: player speech — V radial menu, 67 lines, babble, bubble,
# auto-speech. Task-15 brief §10.
# Run: godot --headless --path . -s res://tests/speech_probe.gd

const TEST_SEED := 20260227
const DT := 1.0 / 60.0

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _player: Node2D = null
var _sp: PlayerSpeech = null
var _menu: SpeechMenu = null


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	root.get_node("GameSession").set("world_draft", {"name": "T", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_run()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up := InputEventKey.new()
	up.keycode = code
	up.pressed = false
	root.push_input(up)


func _click(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = pos
	_menu._gui_input(ev)


func _move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	_menu._gui_input(ev)


func _tick(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 0.0001:
		_sp.step(DT)
		t += DT


func _set_char(race: String, gender: String, cls: String) -> void:
	var c: Dictionary = CharacterData.new_character(race, gender, cls, "Probe")
	_player.set("character", c)


func _quiet() -> void:
	_sp.stop_speaking()
	_sp._last_combat = -999.0
	_sp._last_kill = -999.0
	_sp._clock = 100.0
	_sp._prev_hurt = -1.0
	_player.set("hurt_time", -1.0)
	_player.set("dead", false)


func _has_flat(n: Node) -> bool:
	if n is Control:
		for prop: String in ["panel", "normal", "hover", "pressed"]:
			if (n as Control).has_theme_stylebox_override(prop) and (n as Control).get_theme_stylebox(prop) is StyleBoxFlat:
				return true
	for c: Node in n.get_children():
		if _has_flat(c):
			return true
	return false


func _run() -> void:
	_main.set_process(false)
	_player = _main.get("player")
	_player.set_physics_process(false)
	_player.set_process(false)
	var stats_before: Dictionary = (_player.get("stats") as PlayerStats).values.duplicate()
	var char0: Dictionary = (_player.get("character") as Dictionary).duplicate(true)

	print("-- data (brief §10)")
	var d: Dictionary = PlayerSpeech.data()
	var all: Array = PlayerSpeech.all_lines()
	var ids: Dictionary = {}
	var str_ids: bool = true
	for l: Variant in all:
		ids[(l as Dictionary).get("id")] = true
		str_ids = str_ids and (l as Dictionary).get("id") is String and not str((l as Dictionary)["id"]).is_empty()
	_check(all.size() == 67 and ids.size() == 67 and str_ids, "67 lines (55+), every id a unique string (%d)" % all.size())
	var texts: Array = all.map(func(l: Variant) -> String: return str((l as Dictionary)["text"]))
	_check(texts.has("You hit like a Hollow Farmer.") and texts.has("Not... dying... today...")
		and texts.has("...where was I?") and texts.has("One spell is worth a thousand swords."),
		"the brief's lines, word for word")
	var cats: Array = d.get("categories", [])
	var five: bool = true
	for i: int in 5:
		five = five and ((cats[i] as Dictionary).get("lines", []) as Array).size() == 5
	_check(cats.size() == 8 and five, "8 categories; Greetings / Confidence / Taunts / Fear-Pain / Lore have 5 lines each")
	var rl: Dictionary = d.get("race_lines", {})
	var cl: Dictionary = d.get("class_lines", {})
	var r3: bool = rl.size() == 6
	for v: Variant in rl.values():
		r3 = r3 and (v as Array).size() == 3
	var c3: bool = cl.size() == 4
	for v: Variant in cl.values():
		c3 = c3 and (v as Array).size() == 3
	_check(r3 and c3, "3 lines per race (18) and per class (12)")
	_check((d.get("contexts", []) as Array).size() == 6, "6 situational contexts (cave, low HP, boss, kill, surface, water)")

	print("-- binding + nodes")
	var ib: Node = root.get_node("InputBindings")
	_check(int((ib.get("DEFAULT_BINDINGS") as Dictionary).get("speech", 0)) == KEY_V and InputMap.has_action("speech"),
		"'speech' action, default V, rebindable (keybind menu lists it)")
	_sp = _player.get_node_or_null("Speech") as PlayerSpeech
	_check(_sp != null, "the player has a PlayerSpeech child named Speech")
	if _sp == null:
		return
	_menu = _sp.menu
	_check(_menu != null and _sp.bubble != null and _sp.layer is CanvasLayer, "menu + bubble live on their own CanvasLayer")
	_set_char("hollin", "male", "warrior")
	_quiet()

	print("-- radial menu")
	_key(KEY_V)
	_check(_menu.visible and SpeechMenu.blocks_mouse(), "V opens the radial menu (and blocks hold-to-mine)")
	_check(_menu.slices.size() == 8, "8 slices")
	var ring_ok: bool = true
	var no_overlap: bool = true
	for i: int in 8:
		var p: PanelContainer = _menu.slices[i]
		var c: Vector2 = p.position + p.size * 0.5
		ring_ok = ring_ok and absf(c.distance_to(_menu.center) - _menu.radius) < 2.0
		for j: int in range(i + 1, 8):
			var q: PanelContainer = _menu.slices[j]
			no_overlap = no_overlap and not Rect2(p.position, p.size).grow(-1).intersects(Rect2(q.position, q.size).grow(-1))
	_check(ring_ok and no_overlap, "slices sit on a circle (r %d) without overlapping" % int(_menu.radius))
	var labels: Array = _sp.slice_labels()
	_check(labels[0] == "Greetings" and labels[5] == "Hollin" and labels[6] == "Warrior" and labels[7] == "Here & Now",
		"slice labels: %s" % [labels])
	var cen: Vector2 = _menu.center
	_check(_menu.slice_at(cen + Vector2(0, -130)) == 0 and _menu.slice_at(cen + Vector2(130, 0)) == 2
		and _menu.slice_at(cen + Vector2(0, 130)) == 4 and _menu.slice_at(cen + Vector2(5, 5)) == -1,
		"slice by angle: top 0, right 2, bottom 4, centre none")
	_move(cen + Vector2(-130, 0))
	var p6: PanelContainer = _menu.slices[6]
	_check(_menu.hovered == 6 and p6.get_theme_stylebox("panel") == UITheme.box("slot_hover", 4.0),
		"hovering a slice highlights it (UITheme slot_hover)")
	_click(_menu.slice_center(0))
	var shown: Array = _menu.lines_shown()
	_check(shown == ["Hello there.", "Well met.", "Traveler.", "You look lost.", "Greetings."],
		"click Greetings -> 5 lines %s" % [shown])
	_check((_menu.slices[0] as PanelContainer).get_theme_stylebox("panel") == UITheme.box("slot_selected", 4.0),
		"the open slice shows slot_selected")
	var n0: int = PlayerSpeech.said_total
	(_menu.line_buttons[1] as Button).pressed.emit()
	_check(not _menu.visible and not SpeechMenu.blocks_mouse(), "click a line -> the menu closes")
	_check(PlayerSpeech.said_total == n0 + 1 and str((PlayerSpeech.said.back() as Dictionary)["text"]) == "Well met."
		and _sp.bubble.visible, "... and the player says it (bubble up)")
	_quiet()
	_key(KEY_V)
	_click(_menu.slice_center(2))
	n0 = PlayerSpeech.said_total
	_click(cen, MOUSE_BUTTON_RIGHT)
	_check(not _menu.visible and PlayerSpeech.said_total == n0, "right-click closes without speaking")
	_key(KEY_V)
	var inv: Node = _main.get("inventory_ui")
	_key(KEY_ESCAPE)
	var pm: Variant = inv.get("_pause_menu") if inv != null else null
	_check(not _menu.visible and PlayerSpeech.said_total == n0 and not paused
		and not (pm is Control and (pm as Control).visible),
		"Escape closes without speaking (and does not open the pause menu)")
	_key(KEY_V)
	_key(KEY_V)
	_check(not _menu.visible, "V again closes")
	_key(KEY_V)
	_key(KEY_3)
	_check(_menu.lines_shown().size() == 5 and str(_menu.lines_shown()[0]) == "Is that all?", "key 3 -> Taunts")
	_key(KEY_2)
	_check(str((PlayerSpeech.said.back() as Dictionary)["text"]) == "You hit like a Hollow Farmer." and not _menu.visible,
		"key 2 -> says the 2nd line")
	_quiet()
	_set_char("hushed", "female", "mage")
	_check(_sp.lines_for(5).map(func(l: Variant) -> String: return str((l as Dictionary)["text"]))
		== ["...where was I?", "I forgot my own name again.", "The dark is friendlier than the sun."]
		and str(_sp.lines_for(6)[0]["text"]) == "Knowledge is a weapon.",
		"race / class slices follow the character (Hushed, Mage)")
	var surf: int = int((_player.get("world") as WorldData).get_surface_z(int(floor((_player.get("tile_pos") as Vector2).x)), 0))
	var z0: int = int(_player.get("current_z"))
	_player.set("current_z", surf + 1)
	var ctx_s: Array = _sp.contexts_now()
	_player.set("current_z", surf - 12)
	var ctx_c: Array = _sp.contexts_now()
	_check(ctx_s.has("on_surface") and not ctx_s.has("in_cave") and ctx_c.has("in_cave") and not ctx_c.has("on_surface"),
		"context: surface %s / cave %s" % [ctx_s, ctx_c])
	_check(str(_sp.lines_for(7)[0]["text"]) == "It's dark down here.", "Here & Now underground -> cave lines")
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar hp: float = 20.0\nvar max_hp: float = 100.0\n"
	gs.reload()
	var h := Node.new()
	h.set_script(gs)
	h.name = "Health"
	_player.add_child(h)
	var boss := Node2D.new()
	boss.add_to_group("boss")
	_main.add_child(boss)
	boss.global_position = _player.global_position + Vector2(200, 0)
	_sp.notify_kill()
	var ctx_all: Array = _sp.contexts_now()
	_check(ctx_all == ["near_boss", "low_hp", "after_kill", "in_cave"], "contexts in priority order %s" % [ctx_all])
	var here: Array = _sp.lines_for(7).map(func(l: Variant) -> String: return str((l as Dictionary)["text"]))
	_check(here.size() == 5 and here[0] == "Let's finish this." and here.has("Not... dying... today..."),
		"Here & Now lists what is true, up to 5 %s" % [here])

	print("-- auto-speech")
	_quiet()
	_sp.rng.seed = 11
	var near: int = 0
	var other_ok: bool = true
	var race_ids: Array = (rl["hushed"] as Array).map(func(l: Variant) -> String: return str((l as Dictionary)["id"]))
	var cls_ids: Array = (cl["mage"] as Array).map(func(l: Variant) -> String: return str((l as Dictionary)["id"]))
	for i: int in 200:
		var l: Dictionary = _sp.auto_pick()
		var lid: String = str(l.get("id", ""))
		if lid.begins_with("ctx.near_boss."):
			near += 1
		else:
			other_ok = other_ok and (race_ids.has(lid) or cls_ids.has(lid))
	_check(near >= 120 and near <= 160 and other_ok, "auto pick near a boss: %d/200 boss lines, the rest race/class" % near)
	boss.free()
	h.free()
	_sp._last_kill = -999.0
	_player.set("current_z", z0)
	var prev: String = ""
	var repeat: bool = false
	for i: int in 40:
		_quiet()
		_sp.auto_speak_now()
		var lid2: String = str((PlayerSpeech.said.back() as Dictionary)["id"])
		repeat = repeat or lid2 == prev
		prev = lid2
	_check(not repeat, "auto-speech never says the same line twice in a row (40 lines)")
	_quiet()
	_check(_sp.auto_t >= 0.0 and _sp.auto_t <= 480.0, "auto timer in 3-8 min (%.0f s left)" % _sp.auto_t)
	_sp.auto_t = 0.01
	n0 = PlayerSpeech.said_total
	_sp.step(DT)
	_check(PlayerSpeech.said_total == n0 + 1 and bool((PlayerSpeech.said.back() as Dictionary)["auto"])
		and _sp.auto_t >= 180.0 and _sp.auto_t <= 480.0, "the timer runs out -> one line, next in 3-8 min")
	_quiet()
	_player.set("hurt_time", 0.0)
	_sp.step(DT)
	_sp.auto_t = 0.01
	n0 = PlayerSpeech.said_total
	_sp.step(DT)
	_check(_sp.in_combat() and PlayerSpeech.said_total == n0 and is_equal_approx(_sp.auto_t, 20.0),
		"in combat (hit in the last 8 s): silent, retry in 20 s")
	_tick(8.1)
	_sp.auto_t = 0.01
	_sp.step(DT)
	_check(not _sp.in_combat() and PlayerSpeech.said_total == n0 + 1, "8 s after the fight: it speaks")
	_quiet()
	_player.set("_held_id", "copper_sword")
	_player.set("_swinging", true)
	_sp.step(DT)
	_player.set("_swinging", false)
	_check(_sp.in_combat() and not _sp.auto_speak_now(), "swinging a weapon counts as combat")
	_quiet()
	_player.set("dead", true)
	_sp.open_menu()
	_check(not _menu.visible and not _sp.say("greetings.hello_there"), "dead: no menu, no speech")
	_player.set("dead", false)

	print("-- babble + bubble")
	var a1: Array = PlayerSpeech.babble_plan("Hello there.", "human")
	_check(a1 == PlayerSpeech.babble_plan("Hello there.", "human") and a1.size() == 6,
		"babble: 1 syllable per 2 letters, same line -> same sound (%d)" % a1.size())
	var rev_ok: bool = int(a1.back()["reveal"]) == "Hello there.".length()
	for i: int in range(1, a1.size()):
		rev_ok = rev_ok and int(a1[i]["reveal"]) >= int(a1[i - 1]["reveal"]) and float(a1[i]["t"]) > float(a1[i - 1]["t"])
	_check(rev_ok, "text reveals with the syllables, in order")
	var aq: Array = PlayerSpeech.babble_plan("What did they find?", "human")
	var ae: Array = PlayerSpeech.babble_plan("Ow!", "human")
	var at: Array = PlayerSpeech.babble_plan("Not... dying... today...", "human")
	var ah: Array = PlayerSpeech.babble_plan("...where was I?", "hushed")
	_check(float(aq.back()["pitch"]) > 1.1 and float(ae[0]["pitch"]) >= 1.08 * 0.95 and float(at.back()["pitch"]) < 0.96
		and float(ah[0]["t"]) >= 0.3, "pitch rises on ?, lifts on !, falls on ...; a leading ... waits")
	var ho: Array = PlayerSpeech.babble_plan("The stone remembers me.", "hollin")
	var ci: Array = PlayerSpeech.babble_plan("The stone remembers me.", "cindrel")
	_check(float(ho.back()["t"]) > float(ci.back()["t"]) * 1.3, "Hollin talks slower than Cindrel (%.2f vs %.2f s)" % [ho.back()["t"], ci.back()["t"]])
	_check(PlayerSpeech.babble_plan("One spell is worth a thousand swords. One spell is worth a thousand swords.", "human").size() == 16,
		"long lines cap at 16 syllables")
	_quiet()
	_set_char("hollin", "male", "warrior")
	_sp.say("race.hollin.the_stone_remembers_me")
	_tick(0.12)
	var bub: Control = _sp.bubble
	var lab: Label = bub.get("label")
	_check(lab.visible_characters > 0 and lab.visible_characters < lab.text.length(), "the bubble types the line out (%d/%d)" % [lab.visible_characters, lab.text.length()])
	var heard: Array = []
	var mouths: Dictionary = {}
	var rig: CharacterRig = (_player.get("body") as Object).get("rig")
	for i: int in 60:
		_sp.step(DT)
		mouths[rig.mouth_state] = true
		for p: Variant in _sp._pool:
			var st: AudioStream = (p as AudioStreamPlayer).stream
			if st != null and not heard.has(st.resource_path.get_file()):
				heard.append(st.resource_path.get_file())
	var all_hollin: bool = not heard.is_empty()
	for f: Variant in heard:
		all_hollin = all_hollin and str(f).begins_with("hollin_male_syl")
	_check(all_hollin and (_sp._pool[0] as AudioStreamPlayer).bus == &"Voice", "babble = the Hollin male syllables on the Voice bus %s" % [heard])
	_check(mouths.has("open") and mouths.has("neutral"), "the mouth flaps while talking")
	var panel: PanelContainer = bub.get("panel")
	var head: Vector2 = _player.get_global_transform_with_canvas() * Vector2(0, -float(_player.get("body_h")))
	_check(panel.get_global_rect().end.y < head.y and absf(panel.get_global_rect().get_center().x - head.x) < panel.size.x * 0.5 + 1.0,
		"the bubble sits above the head")
	var sb: StyleBox = panel.get_theme_stylebox("panel")
	_check(sb is StyleBoxTexture and (sb as StyleBoxTexture).texture.resource_path.ends_with("speech_bubble/bubble.png"),
		"normal line -> bubble.png")
	_tick(4.0)
	_check(not _sp.is_speaking() and not bub.visible, "the bubble fades when the line is done")
	_quiet()
	_sp.say("Ow!")
	sb = panel.get_theme_stylebox("panel")
	_check((sb as StyleBoxTexture).texture.resource_path.ends_with("bubble_shout.png"), "a line ending in ! -> bubble_shout.png")
	_quiet()
	_set_char("hushed", "female", "mage")
	_sp.say("race.hushed.where_was_i")
	sb = panel.get_theme_stylebox("panel")
	_check((sb as StyleBoxTexture).texture.resource_path.ends_with("bubble_whisper.png"), "Hushed speak in whisper bubbles")
	_quiet()

	print("-- task 14 bubble + safety")
	var fake := GDScript.new()
	fake.source_code = "extends Node2D\nvar last: String = \"\"\nvar secs: float = 0.0\nfunc say(text: String, seconds: float) -> void:\n\tlast = text\n\tsecs = seconds\n"
	fake.reload()
	PlayerSpeech.bubble_script_override = fake
	_sp.say("greetings.traveler")
	var t14: Node = _player.get_node_or_null("Task14Bubble")
	_check(t14 != null and str(t14.get("last")) == "Traveler." and float(t14.get("secs")) > 1.0 and not _sp.bubble.visible,
		"task 14's speech_bubble.gd (say(text, seconds)) is used when present")
	PlayerSpeech.bubble_script_override = null
	if t14 != null:
		t14.free()
	_sp.task14_bubble = null
	_quiet()
	_sp.say("greetings.traveler")
	_check(_sp.bubble.visible, "without it: the built-in bubble")
	_quiet()
	_check(not _has_flat(_menu) and not _has_flat(_sp.bubble), "menu + bubble: UITheme frames and bubble art only (no StyleBoxFlat)")
	_player.set("character", char0)
	var srt: Node = _player.get_node_or_null("StatsRuntime")
	if srt != null:
		srt.set("character", char0)
		srt.call("tick", 0.0)
	var stats_after: Dictionary = (_player.get("stats") as PlayerStats).values
	var same: bool = stats_after.size() == stats_before.size()
	for k: Variant in stats_before:
		same = same and is_equal_approx(float(stats_before[k]), float(stats_after.get(k, -999.0)))
	_check(same, "speech is cosmetic: PlayerStats values unchanged")
