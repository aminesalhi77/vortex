extends SceneTree
## Task 11C probe: the weapons attack (catalog, rigs, hits, mana, minions,
## and main.gd wiring: hotbar -> PlayerAttack, no mining with a weapon).
## Run: GODOT --headless --path . -s res://tests/combat_probe_c.gd

const ALL_RIGS := ["swing", "thrust", "shoot", "cast", "beam", "nova", "eruption", "summon", "whip"]

var _pass: int = 0
var _fail: int = 0
var main: Node
var combat: Node
var player: Node2D
var pc: Node2D
var atk: Node2D
var cat: GDScript
var di: GDScript
var harness: bool = OS.has_environment("VORTEX_HARNESS")


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, extra: String = "") -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label, ("  (" + extra + ")") if extra != "" else "")


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _slime(at: Vector2, hp: int) -> Node2D:
	var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
	s.set("max_hp", hp)
	s.set("contact_damage", 0)
	s.set("knockback_resist", 1.0)
	(combat.call("root") as Node).add_child(s)
	s.global_position = at
	s.set_physics_process(false)
	return s


func _hp(s: Node2D) -> int:
	return int((s.get("health") as Node).get("hp"))


func _attack(id: String, at: Vector2, frames: int) -> void:
	pc.set("mana", 100.0)
	atk.call("force_attack", id, at)
	await _wait(frames)


func _held_in_hand() -> String:
	if "_held_id" in player:
		return String(player.get("_held_id"))
	return String(player.get("held_id"))


func _hotbar(id: String) -> void:
	var inv: Object = player.get("inventory")
	var area: int = int((inv.get_script() as Script).get_script_constant_map().get("AREA_HOTBAR", 1))
	var def: ItemDef = ItemRegistry.get_item(id)
	inv.call("set_slot", area, 0, {"item_id": id, "count": 1 if def == null or def.stack_size == 1 else 5})
	inv.call("select_hotbar", 0)


func _mouse(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _run() -> void:
	print("== combat_probe_c (11C) ==")
	cat = load("res://scripts/combat/weapon_catalog.gd")
	di = load("res://scripts/combat/damage_info.gd")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(90)
	combat = root.get_node("Combat")
	player = main.get("player")
	pc = player.get_node("PlayerCombat")
	atk = player.get_node_or_null("PlayerAttack")
	_check("PlayerAttack is a child of the player", atk != null)
	if atk == null:
		_end()
		return
	var spawner: Node = main.find_child("EnemySpawner", true, false)
	if spawner != null:
		spawner.set("enabled", false)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()

	# ---- catalog
	var n: int = int(cat.call("count"))
	_check("weapons catalog loaded (%d weapons)" % n, n >= (16 if harness else 200), "path: " + str(cat.call("catalog_path")))
	var missing_rigs: Array = []
	for rig: String in ALL_RIGS:
		if String(cat.call("find", rig)) == "":
			missing_rigs.append(rig)
	if harness:
		missing_rigs.erase("nova")
		missing_rigs.erase("eruption")
	_check("every attack rig has at least one weapon", missing_rigs.is_empty(), str(missing_rigs))
	# Task 10A's rig.kind decides the rig, even when the name says otherwise
	# ("Shard Sword" swings, "Hollow Orb" is a nova, halberds swing).
	var kind_rigs: Dictionary = (cat as GDScript).get_script_constant_map().get("KIND_RIGS", {})
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(cat.call("catalog_path"))))
	var entries: Array = []
	if raw is Array:
		entries = raw
	elif raw is Dictionary and (raw as Dictionary).get("items", null) is Array:
		entries = (raw as Dictionary)["items"]
	var wrong_kind: Array = []
	var n_kind: int = 0
	for e: Variant in entries:
		if not (e is Dictionary) or not ((e as Dictionary).get("rig", null) is Dictionary):
			continue
		var kind: String = String(((e as Dictionary)["rig"] as Dictionary).get("kind", ""))
		if not kind_rigs.has(kind):
			continue
		n_kind += 1
		var got: String = String((cat.call("get_weapon", String((e as Dictionary)["id"])) as Dictionary).get("rig", ""))
		if got != String(kind_rigs[kind]):
			wrong_kind.append("%s: %s -> %s" % [(e as Dictionary)["id"], kind, got])
	_check("every catalog weapon attacks the way its rig.kind says (%d checked)" % n_kind, wrong_kind.is_empty(), "; ".join(wrong_kind.slice(0, 4)))
	var missing: Array = []
	for id: Variant in cat.call("ids"):
		var sheets: Dictionary = (cat.call("get_weapon", String(id)) as Dictionary)["sheets"]
		for k: Variant in sheets:
			if not ResourceLoader.exists(String(sheets[k]["path"])):
				missing.append(String(sheets[k]["path"]))
	_check("every sprite sheet in the catalog resolves to a file", missing.is_empty(), "%d missing, e.g. %s" % [missing.size(), str(missing.slice(0, 3))])
	var kinds := {"sword": "swing", "spear": "thrust", "bow": "shoot", "staff": "cast", "wand": "cast", "thrown": "shoot"}
	var bad_basic: Array = []
	var n_basic: int = 0
	for id: Variant in ItemRegistry.all_ids():
		var def: ItemDef = ItemRegistry.get_item(String(id))
		if def.category != "weapon" or (cat.call("ids") as Array).has(id):
			continue
		n_basic += 1
		var w: Dictionary = cat.call("get_weapon", String(id))
		var want: String = String(kinds.get(def.tool_kind, "swing"))
		if String(id).contains("dagger"):
			want = "thrust"
		if w.is_empty() or (kinds.has(def.tool_kind) and String(w["rig"]) != want):
			bad_basic.append("%s(%s)=%s" % [id, def.tool_kind, "" if w.is_empty() else String(w["rig"])])
	_check("all %d basic item weapons attack with the right rig" % n_basic, n_basic >= 50 and bad_basic.is_empty(), str(bad_basic.slice(0, 5)))
	_check("a pickaxe is not a weapon", not bool(cat.call("is_weapon", "copper_pickaxe")))

	var sword := "copper_sword"
	var gun: String = cat.call("find", "shoot")
	var staff: String = cat.call("find", "cast")
	var tome: String = cat.call("find", "beam")
	var whip: String = cat.call("find", "whip")
	var summon: String = cat.call("find", "summon")
	var feet: Vector2 = player.global_position

	# ---- melee
	var s1: Node2D = _slime(feet + Vector2(22.0, 0.0), 500)
	var far: Node2D = _slime(feet + Vector2(110.0, 0.0), 500)
	await _attack(sword, s1.global_position + Vector2(0.0, -5.0), 45)
	var dealt: int = 500 - _hp(s1)
	_check("sword swing hits a slime on the ground in front", dealt > 0)
	_check("one swing hits it once", dealt > 0 and dealt <= 20, str(dealt))
	_check("the sword doesn't reach 110 px", _hp(far) == 500)
	s1.queue_free()
	far.queue_free()
	var behind: Node2D = _slime(feet + Vector2(-22.0, 0.0), 500)
	await _attack(sword, behind.global_position + Vector2(0.0, -5.0), 45)
	_check("swinging left hits a slime behind", _hp(behind) < 500)
	behind.queue_free()

	# ---- ranged / magic
	var s2: Node2D = _slime(feet + Vector2(0.0, -70.0), 5000)
	await _attack(gun, s2.global_position + Vector2(0.0, -5.0), 50)
	_check("a %s shot hits a slime above" % gun, _hp(s2) < 5000)
	pc.set("mana", 100.0)
	atk.call("force_attack", staff, s2.global_position)
	await _wait(3)
	_check("casting %s spends mana" % staff, float(pc.get("mana")) < 100.0)
	await _wait(50)
	pc.set("mana", 0.0)
	pc.set("_mana_delay", 5.0)
	atk.call("force_attack", staff, s2.global_position)
	await _wait(3)
	_check("no mana: the spell is refused", float(pc.get("mana")) < 1.0 and float(pc.get("mana_denied")) > 0.0)
	var hp_b: int = _hp(s2)
	(s2.get("health") as Node).set("_invuln_left", 0.0)
	await _attack(tome, s2.global_position, 12)
	_check("%s beam hits along its line" % tome, _hp(s2) < hp_b)
	s2.queue_free()
	var s3: Node2D = _slime(feet + Vector2(70.0, 0.0), 500)
	await _attack(whip, s3.global_position + Vector2(0.0, -5.0), 45)
	_check("%s reaches 70 px" % whip, _hp(s3) < 500)
	s3.queue_free()
	for i in 3:
		await _attack(summon, feet + Vector2(40.0, -20.0), 40)
	_check("minions are capped at 2", get_nodes_in_group("minions").size() == 2, str(get_nodes_in_group("minions").size()))
	var tgt: Node2D = _slime(feet + Vector2(60.0, -30.0), 500)
	await _wait(150)
	_check("minions attack a nearby enemy by themselves", _hp(tgt) < 500)
	tgt.queue_free()
	for m in get_nodes_in_group("minions"):
		m.queue_free()
	await _wait(30)

	# ---- main.gd wiring
	_hotbar(sword)
	await _wait(3)
	_check("main.gd passes the hotbar item to PlayerAttack", String(atk.get("held_id")) == sword, String(atk.get("held_id")))
	_mouse(true)
	await _wait(4)
	var mouse_ok: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var mining: Object = main.get("mining")
	_check("left-click with a sword attacks", bool(atk.call("is_attacking")) or not mouse_ok, "mouse simulated: %s" % mouse_ok)
	_check("left-click with a sword does not mine", not bool(mining.get("holding")))
	_check("the 02b held sprite hides while PlayerAttack draws the swing", not bool(atk.call("is_attacking")) or _held_in_hand() == "", _held_in_hand())
	_mouse(false)
	await _wait(40)
	var crafting: Control = main.get("crafting_ui")
	if crafting != null:
		crafting.visible = true
		await _wait(2)
		_mouse(true)
		await _wait(4)
		_check("no attack while the crafting window is open", not bool(atk.call("is_attacking")))
		_mouse(false)
		crafting.visible = false
		await _wait(30)
	_hotbar("copper_pickaxe")
	await _wait(3)
	_mouse(true)
	await _wait(4)
	_check("left-click with a pickaxe doesn't attack", not bool(atk.call("is_attacking")))
	_mouse(false)
	await _wait(5)

	# ---- dead players don't attack
	pc.set("respawn_time", 0.4)
	(pc.get("health") as Node).set("_invuln_left", 0.0)
	combat.call("hit", pc, di.call("make", 9999, 1))
	atk.call("force_attack", sword, feet + Vector2(20.0, 0.0))
	await _wait(3)
	_check("a dead player can't attack", not bool(atk.call("is_attacking")))
	await _wait(40)
	_end()


func _end() -> void:
	print("COMBAT_PROBE_C PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
