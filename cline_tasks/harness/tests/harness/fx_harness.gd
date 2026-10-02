extends SceneTree
## Harness test for task 12 (WeaponFX) with the 16-weapon sample catalog.
##   godot --headless --path . -s res://tests/harness/fx_harness.gd

var _pass: int = 0
var _fail: int = 0
var combat: Node
var entities: Node2D
var player: Node2D
var pc: Node2D
var atk: Node2D
var fx: Node
var catalog: GDScript
var _seen: Array = []      # texture paths of every FxSprite created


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


func _run() -> void:
	print("== fx_harness ==")
	combat = root.get_node("Combat")
	catalog = load("res://scripts/combat/weapon_catalog.gd")
	catalog.set("catalog_path_override", "res://assets/weapons/weapons_sample.json")
	var main := Node2D.new()
	root.add_child(main)
	current_scene = main
	entities = Node2D.new()
	main.add_child(entities)
	entities.child_entered_tree.connect(_on_child)
	var world: RefCounted = (load("res://scripts/world/world_data.gd") as GDScript).new(20260227)
	combat.set("world", world)
	combat.set("effects_root", entities)
	var spawn: Vector3i = world.call("find_spawn")
	var ground: int = int(world.call("get_top_solid_z", spawn.x, 0))
	player = (load("res://tests/harness/stub_player.gd") as GDScript).new()
	player.call("set_tile_pos", Vector2(float(spawn.x), float(ground)))
	entities.add_child(player)
	pc = (load("res://scripts/combat/player_combat.gd") as GDScript).new()
	player.add_child(pc)
	atk = (load("res://scripts/combat/player_attack.gd") as GDScript).new()
	player.add_child(atk)
	fx = (load("res://scripts/combat/weapon_fx.gd") as GDScript).new()
	main.add_child(fx)
	fx.call("setup", atk)
	await _wait(60)

	# which events produce which sheets, per weapon
	var expect := {
		"ember_cleaver": ["swing_fx", "hit_fx"],
		"frostfang_rapier": ["thrust_fx", "hit_fx"],
		"thunderbreaker": ["swing_fx", "slam_fx"],
		"void_reaper": ["swing_fx", "hit_fx"],
		"verdant_longbow": ["trail_fx", "hit_fx"],
		"ember_flintlock": ["muzzle_fx", "hit_fx"],
		"glacial_repeater": ["trail_fx", "hit_fx"],
		"vortex_launcher": ["muzzle_fx", "exhaust_fx", "trail_fx", "hit_fx"],
		"ember_staff": ["cast_fx", "hit_fx"],
		"stormcaller_tome": ["cast_fx", "beam_fx", "hit_fx"],
		"crystal_wand": ["cast_fx", "hit_fx"],
		"abyss_scepter": ["cast_fx", "hit_fx"],
		"sporeling_staff": ["cast_fx"],
		"wisp_lantern": ["cast_fx"],
		"hive_staff": ["cast_fx"],
		"bone_whip": ["hit_fx"],
	}
	var feet: Vector2 = player.global_position
	for id: String in expect:
		_seen.clear()
		pc.set("mana", 100.0)
		var w: Dictionary = catalog.call("get_weapon", id)
		var rig: String = w["rig"]
		var target: Vector2 = feet + Vector2(26.0, 0.0)
		if rig in ["shoot", "cast", "beam"]:
			target = feet + Vector2(70.0, -30.0)
		if rig == "whip":
			target = feet + Vector2(70.0, 0.0)
		var s: Node2D = _slime(target, 9999)
		atk.call("force_attack", id, s.global_position + Vector2(0.0, -5.0))
		await _wait(70)
		var missing: Array = []
		for key: String in expect[id]:
			var found := false
			for p: String in _seen:
				if p.ends_with("/" + key + ".png"):
					found = true
			if not found:
				missing.append(key)
		_check("%s plays %s" % [id, ", ".join(expect[id])], missing.is_empty(), "missing " + str(missing) + " seen " + str(_seen))
		s.queue_free()
		for m in get_nodes_in_group("minions"):
			m.queue_free()
		await _wait(5)

	# fallbacks: a weapon without sheets still gets the code-drawn effects
	_check("covers(): a sheet weapon replaces the drawn arc", bool(fx.call("covers", catalog.call("get_weapon", "ember_cleaver"), "swing")))
	_check("covers(): the copper sword (no sheets) keeps the drawn arc", not bool(fx.call("covers", catalog.call("get_weapon", "copper_sword"), "swing")))
	_seen.clear()
	var s2: Node2D = _slime(feet + Vector2(24.0, 0.0), 9999)
	atk.call("force_attack", "copper_sword", s2.global_position + Vector2(0.0, -5.0))
	await _wait(40)
	_check("copper sword attack creates no sheet FX (and no errors)", _seen.is_empty(), str(_seen))
	s2.queue_free()
	# one-shot FX free themselves
	await _wait(120)
	var left: int = 0
	for c in entities.get_children():
		if c.get_script() == load("res://scripts/combat/fx_sprite.gd"):
			left += 1
	_check("one-shot animations free themselves", left == 0, str(left))
	var unknown: Array = []
	for id: Variant in catalog.call("ids"):
		unknown.append_array((load("res://scripts/combat/weapon_fx.gd") as GDScript).call("unknown_keys", catalog.call("get_weapon", String(id))))
	_check("every sample sprite name is mapped to an event", unknown.is_empty(), str(unknown))
	print("FX_HARNESS PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _on_child(n: Node) -> void:
	if n.get_script() == load("res://scripts/combat/fx_sprite.gd"):
		var t: Texture2D = n.get("tex")
		if t != null:
			_seen.append(t.resource_path)
	for c in n.get_children():
		_on_child(c)
	if n.get_script() == load("res://scripts/combat/projectile.gd"):
		n.child_entered_tree.connect(_on_child)


func _slime(at: Vector2, hp: int) -> Node2D:
	var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
	s.set("max_hp", hp)
	s.set("contact_damage", 0)
	s.set("knockback_resist", 1.0)
	entities.add_child(s)
	s.global_position = at
	s.set_physics_process(false)
	return s
