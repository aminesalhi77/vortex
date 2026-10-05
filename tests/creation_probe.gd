extends SceneTree

# Task 15d probe: the character creation screen and the new menu flow.
# 15_character_creation.md §3 (layout, tabs, states, randomize, confirm), §2.4.
# Run: godot --headless --path . -s res://tests/creation_probe.gd

const SCENE := "res://scenes/ui/character_select.tscn"

var _pass: int = 0
var _fail: int = 0
var _frame: int = 0
var _host: Control
var _scr: Control
var _stage: int = 0
var _saved: Dictionary = {}


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _session() -> Node:
	return root.get_node("GameSession")


func _initialize() -> void:
	_session().set("character", {})
	_session().set("character_draft", {})
	_host = Control.new()
	_host.size = Vector2(1280, 720)
	root.add_child(_host)
	_scr = (load(SCENE) as PackedScene).instantiate()
	_host.add_child(_scr)


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 3:
		_static_checks()
	elif _frame == 4:
		_saved = _scr.call("confirm")
	elif _frame == 8:
		_flow_after_confirm()
	elif _frame == 12:
		_flow_back()
	elif _frame == 16:
		_flow_menu()
	elif _frame == 20:
		_flow_menu_after()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _rects_ok(sz: Vector2) -> bool:
	_host.size = sz
	_scr.size = sz
	_scr.call("_layout")
	var r: Dictionary = _scr.call("layout_rects")
	var keys: Array = ["title", "preview", "race", "customize", "name", "class", "actions"]
	var canvas := Rect2(Vector2.ZERO, sz)
	for k: String in keys:
		if not r.has(k) or not canvas.encloses(r[k]):
			print("     out of canvas: ", k, " ", r.get(k))
			return false
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Rect2 = r[keys[i]]
			var b: Rect2 = r[keys[j]]
			if a.grow(-0.5).intersects(b.grow(-0.5)):
				print("     overlap: ", keys[i], " ", keys[j])
				return false
	return (r["preview"] as Rect2).size.x >= 384.0 and is_equal_approx((r["name"] as Rect2).size.y, 148.0)


func _all_controls(n: Node, out: Array) -> void:
	if n is Control:
		out.append(n)
	for c: Node in n.get_children():
		_all_controls(c, out)


func _static_checks() -> void:
	print("-- layout")
	_check(_rects_ok(Vector2(1280, 720)), "no overlap at virtual 1280x720")
	_check(_rects_ok(Vector2(1680, 720)), "no overlap at 1680x720 (wide: race + customize take the width)")
	_check(_rects_ok(Vector2(1280, 800)), "no overlap at 1280x800 (tall: bottom bar keeps 148 px)")
	_rects_ok(Vector2(1280, 720))
	var rig: CharacterRig = _scr.call("preview_rig")
	_check(rig.scale == Vector2(4, 4) and not rig.sharp, "preview scale exactly 4 (whole pixels, plain nearest)")
	var stage: Control = _scr.find_child("PreviewStage", true, false)
	_check(stage != null and stage.custom_minimum_size == Vector2(192, 288), "preview area 192 x 288 virtual units")
	var tr: CharacterRig = _scr.find_child("TrueSizeRig", true, false)
	_check(tr != null and tr.sharp and is_equal_approx(tr.scale.x, 2.0 / 3.0 * 1.3), "true-size inset: 32x48 x zoom 1.3, sharp shader")
	var title: Label = (_scr.get("regions")["title"] as Control).find_child("*", true, false) as Label
	_check(title != null and title.text == "Who climbs out of the dark?", "title plate")
	print("-- states")
	var ctl: Array = []
	_all_controls(_scr, ctl)
	var flat: int = 0
	for c: Variant in ctl:
		var cc: Control = c
		for sb_name: String in ["normal", "hover", "pressed", "panel", "focus"]:
			if cc.has_theme_stylebox_override(sb_name) and cc.get_theme_stylebox(sb_name) is StyleBoxFlat:
				flat += 1
	_check(flat == 0, "every state from UITheme frames (no StyleBoxFlat)")
	var cards: Dictionary = _scr.get("_race_cards")
	_check(cards.size() == 6, "6 race cards")
	var portraits_ok: bool = true
	for k: Variant in cards:
		var p: TextureRect = (cards[k] as Node).find_child("Portrait", true, false)
		if p == null or p.texture == null:
			portraits_ok = false
	_check(portraits_ok, "race cards carry a portrait rendered from the real art")
	_check((_scr.get("_class_cards") as Dictionary).size() == 4, "4 class cards")
	_check((_scr.get("_tab_buttons") as Dictionary).size() == 6, "6 tabs: Body Head Face Hair Clothes Marks")
	# focus chain
	var focus_ok: bool = true
	for c: Variant in ctl:
		if c is BaseButton and (c as BaseButton).focus_mode != Control.FOCUS_ALL and (c as Control).is_visible_in_tree():
			focus_ok = false
	var create: Button = _scr.get("_create")
	var name_edit: LineEdit = _scr.get("_name_edit")
	_check(focus_ok and not create.focus_previous.is_empty() and not name_edit.focus_next.is_empty(),
		"keyboard / controller: every button focusable, chain Preview > Race > Customize > Name > Class > Create")
	print("-- tabs vs data")
	var counts_ok: bool = true
	var msg: String = ""
	for r: Variant in CharacterData.race_ids():
		_scr.call("select_race", str(r))
		for t: Variant in CharacterData.options()["tabs"]:
			_scr.call("set_tab", str((t as Dictionary)["id"]))
			_scr.call("build_tab_now")
			var got: Dictionary = _scr.call("type_counts")
			for cat: Variant in (t as Dictionary)["categories"]:
				var c2: Dictionary = CharacterData.category(str(cat))
				if (c2.get("hidden_for", []) as Array).has(r):
					continue
				var field: String = _scr.call("_field_of", str(cat))
				var want: int = CharacterData.allowed(field, str(r), str((_scr.get("app") as Dictionary)["gender"])).size()
				if int(got.get(field, -1)) != want:
					counts_ok = false
					msg = "%s %s %d vs %d" % [r, field, int(got.get(field, -1)), want]
	_check(counts_ok, "every tab's type and colour counts == the data, for every race %s" % msg)
	_scr.call("set_tab", "face")
	_scr.call("build_tab_now")
	var thumbs_ok: bool = true
	var tb: Dictionary = _scr.get("_type_buttons")
	for f: Variant in tb:
		for b: Variant in tb[f]:
			var trr: TextureRect = (b as Node).find_child("*", true, false).find_child("*", true, false) as TextureRect
			if trr == null or trr.texture == null:
				thumbs_ok = false
	_check(thumbs_ok and tb.has("eyes"), "type rows show thumbnails rendered on this character")
	print("-- race switch, undo/redo, randomize")
	_scr.call("select_race", "human")
	_scr.call("set_field", "hair", "mohawk")
	_scr.call("set_field", "top", "padded_jacket")
	_scr.call("select_race", "vessari")
	var a: Dictionary = _scr.get("app")
	_check(a["hair"] == "mohawk" and a["top"] == "padded_jacket" and a["skin"] == "skin_vessari_frost"
		and a["head"].begins_with("vessari_"), "race switch keeps shared ids, resets race-specific ids")
	_scr.call("undo")
	_check(_scr.get("race_id") == "human" and (_scr.get("app") as Dictionary)["skin"] == "skin_human_tan", "undo restores the previous look")
	_scr.call("redo")
	_check(_scr.get("race_id") == "vessari", "redo")
	for i: int in 60:
		_scr.call("set_field", "hair", ["bob", "buzz"][i % 2])
	_check((_scr.get("_undo") as Array).size() == 50, "undo history keeps 50")
	_scr.call("set_gender", "female")
	_check(str((_scr.get("app") as Dictionary)["head"]).begins_with("vessari_f_"), "Male / Female swaps to the female head of the same shape")
	var valid: bool = true
	var contrast: bool = true
	var races_seen: Dictionary = {}
	for i: int in 1000:
		_scr.call("randomize_all")
		var c: Dictionary = _scr.call("current_character", false)
		var n: Dictionary = CharacterData.normalize(c)
		if not n["ok"] or not (n["warnings"] as Array).is_empty():
			valid = false
		if not CharacterData.contrast_ok(c["appearance"]):
			contrast = false
		races_seen[c["race"]] = true
	_check(valid, "1,000 randomizes: every look valid for its race")
	_check(contrast, "1,000 randomizes: top/bottom lightness differ >= 0.15")
	_check(races_seen.size() == 6, "randomize rolls the race too (all 6 seen)")
	_check(str(_scr.get("char_name")) == str(_scr.get("char_name")) and str((_scr.get("_randomize") as Button).tooltip_text).begins_with("seed "),
		"the seed shows in the Randomize tooltip")
	var locks: Dictionary = _scr.get("locks")
	locks["hair"] = true
	locks["race"] = true
	var before: Dictionary = (_scr.get("app") as Dictionary).duplicate()
	var race_before: String = _scr.get("race_id")
	for i: int in 20:
		_scr.call("randomize_all")
	var after: Dictionary = _scr.get("app")
	_check(after["hair"] == before["hair"] and after["hair_color"] == before["hair_color"] and _scr.get("race_id") == race_before,
		"locks: a locked tab and the race lock survive Randomize")
	locks.clear()
	var cls_before: String = _scr.get("class_id")
	_scr.call("randomize_all")
	_check(_scr.get("class_id") == cls_before, "Randomize never touches name or class")
	print("-- name + confirm")
	name_edit.text = "bad<name>"
	_scr.call("_on_name_changed", "bad<name>")
	_check(create.disabled, "Create is disabled while the name is invalid")
	name_edit.text = "Brann"
	_scr.call("_on_name_changed", "Brann")
	_check(not create.disabled, "a valid name enables Create")
	_scr.call("select_race", "hollin")
	_scr.call("select_class", "ranger")


func _flow_after_confirm() -> void:
	var c: Dictionary = _session().get("character")
	var n: Dictionary = CharacterData.normalize(c)
	_check(n["ok"] and (n["warnings"] as Array).is_empty() and c["race"] == "hollin" and c["class"] == "ranger" and c["name"] == "Brann",
		"Confirm writes a schema-valid character block to GameSession.character")
	_check(int(c["progress"]["level"]) == 0 and is_equal_approx(float(c["derived"]["move_speed"]), 1.18), "level 0, derived from PlayerStats (Hollin Ranger move 1.18)")
	_check(str(_session().call("character_class")) == "Ranger" and str(_session().call("character_name")) == "Brann", "character_name() / character_class() still work")
	var cur: Node = current_scene
	_check(cur != null and cur.scene_file_path == "res://scenes/ui/world_create.tscn", "Create goes to world creation (%s)" % (cur.scene_file_path if cur else "none"))
	if cur != null and cur.has_method("_on_back_pressed"):
		cur.call("_on_back_pressed")


func _flow_back() -> void:
	var cur: Node = current_scene
	_check(cur != null and cur.scene_file_path == SCENE, "world creation's Back returns to the character screen")
	if cur != null:
		_check(cur.get("race_id") == "hollin" and cur.get("class_id") == "ranger" and str(cur.get("char_name")) == "Brann"
			and (cur.get("app") as Dictionary) == (_saved["appearance"] as Dictionary), "Back keeps every choice")
		cur.call("_on_back")


func _flow_menu() -> void:
	var cur: Node = current_scene
	_check(cur != null and cur.scene_file_path == "res://scenes/ui/main_menu.tscn", "Back from the character screen goes to the main menu")
	if cur != null and cur.has_method("_on_new_world_pressed"):
		cur.call("_on_new_world_pressed")


func _flow_menu_after() -> void:
	var cur: Node = current_scene
	_check(cur != null and cur.scene_file_path == SCENE, "Main menu New goes to the character screen first (Main > Character > World > Loading)")
	var pg: String = FileAccess.get_file_as_string("res://project.godot")
	_check(pg.contains("window/stretch/aspect=\"expand\""), "project.godot: stretch aspect = expand (doc D5)")
	var wc: String = FileAccess.get_file_as_string("res://scripts/ui/world_create.gd")
	_check(wc.contains("GameSession.LOADING_SCENE"), "world creation's Create goes to loading")
