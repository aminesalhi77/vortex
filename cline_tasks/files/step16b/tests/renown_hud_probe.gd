extends SceneTree

# Renown HUD (task 16B): badge, title, bar numbers, popups that merge, level-up
# flash, rank-up banner queue, cap hint. Drives the real main scene.
# Run: godot --headless --path . -s res://tests/renown_hud_probe.gd

const TEST_SEED := 424242

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _hud: Control = null
var _renown: Node = null
var _stage: int = 0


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


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_part1()
	elif _frame == 12:
		_part2()
	elif _frame == 14:
		_part3()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _popups() -> Array:
	return _hud.get("_popups")


func _part1() -> void:
	_main.set_process(false)
	_renown = root.get_node_or_null("Renown")
	_hud = _main.get_node_or_null("HUD/RenownHUD")
	_check(_hud != null, "RenownHUD is on the HUD canvas")
	if _hud == null or _renown == null:
		return
	var badge: TextureRect = _hud.get("_badge")
	_check(badge.texture != null and badge.texture.get_width() == 32, "the HUD shows the 32 px rank badge")
	_check((_hud.get("_title") as Label).text == "Wanderer", "title reads Wanderer at level 1")
	_check((_hud.get("_numbers") as Label).text.begins_with("Level 1"), "numbers read 'Level 1 - 0 / 30' (%s)" % (_hud.get("_numbers") as Label).text)
	_renown.call("award", "mine", 3.0)
	_renown.call("award", "mine", 4.0)
	var pops: Array = _popups()
	_check(pops.size() == 1 and (pops[0]["label"] as Label).text == "+7 Renown", "two quick gains merge into one '+7 Renown' popup")
	_renown.call("award", "mine", 30.0)
	_check(float(_hud.get("_flash")) > 0.0, "a level-up flashes the bar")
	var has_level_label: bool = false
	for p: Variant in _popups():
		if (p as Dictionary).has("level") and ((p as Dictionary)["label"] as Label).text == "Level 2!":
			has_level_label = true
	_check(has_level_label, "a level-up pops 'Level 2!'")
	_renown.call("award", "mine", 300.0)
	_hud.call("_process", 0.016)
	var banner: PanelContainer = _hud.get("_banner")
	_check(banner.visible and (_hud.get("_banner_name") as Label).text == "Delver", "reaching level 4 shows the Delver rank-up banner")
	_check((_hud.get("_banner_perks") as Label).text == "+5% mining speed", "the banner lists the new perk")
	_hud.set("_banner_left", 0.0)
	_hud.call("_process", 0.016)
	_renown.call("award", "mine", 5000.0)
	_hud.call("_process", 0.016)


func _part2() -> void:
	if _hud == null:
		return
	_check((_hud.get("_banner_name") as Label).text == "Prospector" and (_hud.get("_banner_head") as Label).text == "RANK UP  x2",
		"two rank-ups in one gain show one banner: Prospector, 'RANK UP x2' (%s, %s)" % [(_hud.get("_banner_name") as Label).text, (_hud.get("_banner_head") as Label).text])
	_check((_hud.get("_banner_perks") as Label).text == "+10 max life, +10 max mana", "that banner lists both ranks' perks (%s)" % (_hud.get("_banner_perks") as Label).text)
	_renown.call("award", "mine", 1000000.0)
	_check((_hud.get("_hint") as Label).text == "Defeat The Buried King to rise further", "when capped the HUD names the boss (%s)" % (_hud.get("_hint") as Label).text)


func _part3() -> void:
	if _hud == null:
		return
	for i in 200:
		_hud.call("_process", 0.05)
	_check(_popups().is_empty(), "popups fade out and are freed")
	_check(not (_hud.get("_banner") as PanelContainer).visible, "banners close after their time")
	_check(str(_hud.call("fmt", 1234567)) == "1,234,567", "numbers get thousands separators")
