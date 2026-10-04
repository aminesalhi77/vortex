extends SceneTree

# Renown screen (task 16C): N opens it and pauses, Esc closes it, the ladder has
# 15 ranks + 5 boss seals, the current rank is highlighted, sources are listed,
# it refreshes while open, and it never opens on top of another paused screen.
# Run: godot --headless --path . -s res://tests/renown_screen_probe.gd

const TEST_SEED := 424242

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _screen: CanvasLayer = null
var _renown: Node = null


func _initialize() -> void:
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	root.push_input(up)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		10:
			_main.set_process(false)
			_renown = root.get_node_or_null("Renown")
			_screen = _main.get_node_or_null("RenownScreen")
			_check(_screen != null, "RenownScreen is in the game scene")
			_check(InputMap.has_action("renown"), "the 'renown' action exists (InputBindings, default N)")
			_check(int(root.get_node("InputBindings").call("get_binding", "renown")) == KEY_N, "it is bound to N by default")
			if _screen == null:
				_finish()
				return true
			_renown.call("award", "mine", 400.0)
			_renown.call("on_tree_felled")
			_press("renown")
		12:
			_check(bool(_screen.get("is_open")) and paused, "pressing N opens the screen and pauses the game")
			var rows: Array = _screen.get("_rows")
			var gates: Array = _screen.get("_gate_rows")
			_check(rows.size() == 15 and gates.size() == 5, "the ladder shows 15 ranks and 5 boss seals")
			var idx: int = int(_renown.call("rank_index"))
			var parts: Dictionary = (rows[idx] as PanelContainer).get_meta("parts")
			_check((parts["state"] as Label).text == "Current", "the current rank (%d) is marked Current" % (idx + 1))
			var locked: Dictionary = (rows[14] as PanelContainer).get_meta("parts")
			_check((locked["state"] as Label).text == "Locked" and (locked["badge"] as TextureRect).modulate.a < 0.5, "higher ranks are Locked and dimmed")
			_check((gates[0] as Label).text == "Sealed above level 12 until The Buried King falls", "the first seal names The Buried King (%s)" % (gates[0] as Label).text)
			_check((_screen.get("_name") as Label).text == str(_renown.call("title")), "the big title matches the rank")
			var src: VBoxContainer = _screen.get("_sources")
			var grid: GridContainer = src.get_child(0)
			_check(grid.get_child_count() >= 7, "every source has a row (%d)" % grid.get_child_count())
			var before: String = (_screen.get("_total") as Label).text
			_renown.call("award", "mine", 123.0)
			_check((_screen.get("_total") as Label).text != before, "the screen refreshes while open")
			var view: Vector2 = root.get_visible_rect().size
			var p: Control = (_screen.get("_root") as Control).get_node("Panel")
			var rect: Rect2 = p.get_global_rect()
			_check(rect.position.x >= 0.0 and rect.end.x <= view.x and rect.position.y >= 0.0 and rect.end.y <= view.y,
				"the panel fits on screen (%s in %s)" % [str(rect), str(view)])
			_press("ui_cancel")
		14:
			_check(not bool(_screen.get("is_open")) and not paused, "Esc closes it and unpauses")
			paused = true
			_press("renown")
		16:
			_check(not bool(_screen.get("is_open")), "it does not open on top of another paused screen")
			paused = false
			_press("renown")
		18:
			_check(bool(_screen.get("is_open")), "N opens it again")
			_press("renown")
		20:
			_check(not bool(_screen.get("is_open")) and not paused, "N also closes it")
			_finish()
			return true
	return false


func _finish() -> void:
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
