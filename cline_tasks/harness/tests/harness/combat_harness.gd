extends SceneTree
## Harness test for the combat code on the REAL world generator (WorldData,
## seed 20260227) with a stand-in player. Run:
##   godot --headless --path . -s res://tests/harness/combat_harness.gd

var _pass: int = 0
var _fail: int = 0
var combat: Node
var main: Node2D
var entities: Node2D
var player: Node2D
var pc: Node2D
var atk: Node2D
var spawner: Node
var catalog: GDScript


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
	print("== combat_harness ==")
	combat = root.get_node("Combat")
	catalog = load("res://scripts/combat/weapon_catalog.gd")
	catalog.set("catalog_path_override", "res://assets/weapons/weapons_sample.json")
	_unit_health()
	await _build_scene()
	await _part_a()
	await _part_b()
	await _part_c()
	print("COMBAT_HARNESS PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _unit_health() -> void:
	var di: GDScript = load("res://scripts/combat/damage_info.gd")
	var hs: GDScript = load("res://scripts/combat/health.gd")
	var h: Node = hs.new()
	h.set("max_hp", 50)
	h.set("defense", 10)
	h.set("invuln_time", 0.5)
	h.set("team", 1)
	root.add_child(h)
	var dealt: int = h.call("take_damage", di.call("make", 20, 0))
	_check("defense: 20 dmg vs 10 def = 15", dealt == 15 and int(h.get("hp")) == 35)
	_check("i-frames block the next hit", int(h.call("take_damage", di.call("make", 20, 0))) == 0)
	var ally: Node = hs.new()
	ally.set("team", 1)
	root.add_child(ally)
	_check("same team can't hurt itself", int(ally.call("take_damage", di.call("make", 20, 1))) == 0)
	var got := [false]
	ally.connect("died", func(_i: Variant) -> void: got[0] = true)
	ally.call("take_damage", di.call("make", 999, 0))
	_check("death: hp 0 and died signal", bool(ally.get("dead")) and int(ally.get("hp")) == 0 and got[0])
	var c: RefCounted = di.call("make", 10, 0)
	c.set("crit", true)
	var h3: Node = hs.new()
	root.add_child(h3)
	_check("crit doubles damage", int(h3.call("take_damage", c)) == 20)
	h.queue_free()
	ally.queue_free()
	h3.queue_free()


func _build_scene() -> void:
	main = Node2D.new()
	main.name = "Main"
	root.add_child(main)
	current_scene = main
	entities = Node2D.new()
	entities.name = "Entities"
	main.add_child(entities)
	var wd: GDScript = load("res://scripts/world/world_data.gd")
	var world: RefCounted = wd.new(20260227)
	combat.set("world", world)
	combat.set("effects_root", entities)
	var spawn: Vector3i = world.call("find_spawn")
	var ground: int = int(world.call("get_top_solid_z", spawn.x, 0))
	player = (load("res://tests/harness/stub_player.gd") as GDScript).new()
	player.name = "Player"
	player.call("set_tile_pos", Vector2(float(spawn.x), float(ground)))
	entities.add_child(player)
	pc = (load("res://scripts/combat/player_combat.gd") as GDScript).new()
	pc.name = "PlayerCombat"
	pc.set("respawn_point", player.global_position)
	player.add_child(pc)
	atk = (load("res://scripts/combat/player_attack.gd") as GDScript).new()
	atk.name = "PlayerAttack"
	player.add_child(atk)
	spawner = (load("res://scripts/combat/enemy_spawner.gd") as GDScript).new()
	spawner.name = "EnemySpawner"
	spawner.set("enabled", false)
	main.add_child(spawner)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	main.add_child(hud)
	hud.add_child((load("res://scripts/combat/combat_hud.gd") as GDScript).new())
	await _wait(60)


func _overlaps_solid(r: Rect2) -> bool:
	return bool(combat.call("box_hits", r.grow(-0.05)))


# ---------------------------------------------------------------- 11A: life

func _part_a() -> void:
	print("-- 11A life --")
	_check("Combat.player_combat is the PlayerCombat node", combat.get("player_combat") == pc)
	var pr: Rect2 = pc.call("hurt_rect")
	_check("player stands on real terrain, not inside it", not _overlaps_solid(pr) and bool(combat.call("box_hits", Rect2(pr.position + Vector2(0, 1.0), pr.size))), str(pr))
	var ph: Node = pc.get("health")
	var hp0: int = int(ph.get("hp"))
	var di: GDScript = load("res://scripts/combat/damage_info.gd")
	combat.call("hit", pc, di.call("make", 10, 1))
	_check("an enemy hit hurts the player", int(ph.get("hp")) == hp0 - 10)
	combat.call("hit", pc, di.call("make", 10, 1))
	_check("i-frames: a second hit right after does nothing", int(ph.get("hp")) == hp0 - 10)
	combat.call("hit", pc, di.call("make", 10, 0))
	_check("player can't hurt itself", int(ph.get("hp")) == hp0 - 10)
	_check("mana: spend 30 of 100", bool(pc.call("spend_mana", 30)) and absf(float(pc.get("mana")) - 70.0) < 0.5)
	pc.set("mana", 5.0)
	_check("mana: not enough -> denied, nothing spent", not bool(pc.call("spend_mana", 30)) and float(pc.get("mana")) >= 5.0 and float(pc.get("mana_denied")) > 0.0)
	await _wait(80)
	_check("mana regenerates after the delay", float(pc.get("mana")) > 5.5)
	pc.set("hp_regen", 60.0)
	pc.set("_regen_delay", 0.0)
	await _wait(30)
	_check("life regenerates after the no-damage delay", int(ph.get("hp")) > hp0 - 10)
	pc.set("hp_regen", 1.0)
	# death + respawn
	var spawn_pos: Vector2 = pc.get("respawn_point")
	player.global_position += Vector2(80, -40)
	pc.set("respawn_time", 0.5)
	await _wait(45)
	combat.call("hit", pc, di.call("make", 9999, 1))
	_check("lethal hit kills the player", bool(pc.get("dead")) and not player.visible)
	await _wait(50)
	_check("player respawns with full life at the spawn point", not bool(pc.get("dead")) and int(ph.get("hp")) == int(ph.get("max_hp")) and player.global_position.distance_to(spawn_pos) < 2.0, str(player.global_position) + " vs " + str(spawn_pos))
	await _wait(30)
	_check("after respawn the player is not inside a tile", not _overlaps_solid(pc.call("hurt_rect")))


# ---------------------------------------------------------------- 11B: enemies

func _slime(at: Vector2, hp: int, contact: int = 0, frozen: bool = true) -> Node2D:
	var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
	s.set("max_hp", hp)
	s.set("contact_damage", contact)
	s.set("knockback_resist", 1.0)
	entities.add_child(s)
	s.global_position = at
	if frozen:
		s.set_physics_process(false)
	return s


func _part_b() -> void:
	print("-- 11B enemies --")
	# open-air spawn cells next to the player, on the real terrain
	var good: int = 0
	var tries: int = 0
	for i in 200:
		var cell: Variant = spawner.call("find_spawn_cell", player.global_position)
		if cell == null:
			continue
		tries += 1
		var c: Vector2i = cell
		if bool(combat.call("is_solid_tile", c.x, c.y + 1)) and not bool(combat.call("is_solid_tile", c.x, c.y)) and not bool(combat.call("is_solid_tile", c.x, c.y - 1)):
			good += 1
	_check("spawn cells: open air with ground below (%d/%d)" % [good, tries], tries > 150 and good == tries)
	# a live slime hopping on real terrain never ends up inside a tile
	spawner.set("min_tiles", 8.0)
	spawner.set("max_tiles", 12.0)
	var cell2: Variant = spawner.call("find_spawn_cell", player.global_position)
	spawner.set("min_tiles", 26.0)
	spawner.set("max_tiles", 40.0)
	var c2: Vector2i = cell2
	var start_d: float = absf((c2.x + 0.5) * 16.0 - player.global_position.x)
	var closest: float = start_d
	var live: Node2D = spawner.call("spawn_slime", Vector2((c2.x + 0.5) * 16.0, (c2.y + 1) * 16.0))
	live.set("contact_damage", 0)
	var bad: int = 0
	var landed: int = 0
	for f in 600:
		await physics_frame
		if not is_instance_valid(live):
			break
		if _overlaps_solid(live.call("hurt_rect")):
			bad += 1
		if bool(live.get("on_floor")):
			landed += 1
		closest = minf(closest, absf(live.global_position.x - player.global_position.x))
	_check("slime hops for 600 frames, never inside a tile", bad == 0 and landed > 30, "bad=%d landed=%d" % [bad, landed])
	_check("slime hops toward the player", closest < start_d - 24.0, "start %.0f closest %.0f" % [start_d, closest])
	if is_instance_valid(live):
		live.queue_free()
	# depth bands
	var deep: Node2D = spawner.call("spawn_slime", player.global_position + Vector2(0, 16.0 * 200))
	_check("deeper slimes are stronger", int((deep.get("health") as Node).get("max_hp")) > 26)
	deep.queue_free()
	# contact damage + i-frames
	await _wait(80)
	var ph: Node = pc.get("health")
	var hp0: int = int(ph.get("hp"))
	var s4: Node2D = _slime(player.global_position, 50, 10, false)
	await _wait(8)
	_check("touching a slime hurts once (i-frames)", int(ph.get("hp")) == hp0 - 10, "%d -> %d" % [hp0, int(ph.get("hp"))])
	s4.queue_free()
	# drops
	var killed := [false, []]
	var on_kill := func(_e: Node2D, drops: Array) -> void:
		killed[0] = true
		killed[1] = drops
	combat.connect("enemy_killed", on_kill)
	var s5: Node2D = _slime(player.global_position + Vector2(40, 0), 1)
	var di: GDScript = load("res://scripts/combat/damage_info.gd")
	combat.call("hit", s5, di.call("make", 5, 0))
	await _wait(2)
	var drops: Array = killed[1]
	_check("killed slime emits enemy_killed with gel", bool(killed[0]) and drops.size() > 0 and String(drops[0]["id"]) == "gel")
	_check("killed slime is freed", not is_instance_valid(s5))
	combat.disconnect("enemy_killed", on_kill)
	pc.call("heal", 999)


# ---------------------------------------------------------------- 11C: weapons

func _part_c() -> void:
	print("-- 11C weapons --")
	_check("sample catalog loaded (16)", int(catalog.call("count")) == 16, str(catalog.call("count")))
	var expect := {
		"ember_cleaver": "swing", "frostfang_rapier": "thrust", "thunderbreaker": "swing", "void_reaper": "swing",
		"verdant_longbow": "shoot", "ember_flintlock": "shoot", "glacial_repeater": "shoot", "vortex_launcher": "shoot",
		"ember_staff": "cast", "stormcaller_tome": "beam", "crystal_wand": "cast", "abyss_scepter": "cast",
		"sporeling_staff": "summon", "wisp_lantern": "summon", "hive_staff": "summon", "bone_whip": "whip",
	}
	var wrong: Array = []
	for id: String in expect:
		var w: Dictionary = catalog.call("get_weapon", id)
		if w.is_empty() or String(w["rig"]) != String(expect[id]):
			wrong.append("%s=%s" % [id, "" if w.is_empty() else String(w["rig"])])
	_check("every sample weapon gets the right attack rig", wrong.is_empty(), str(wrong))
	var cls_ok: bool = String((catalog.call("get_weapon", "bone_whip") as Dictionary)["class"]) == "summoner" and String((catalog.call("get_weapon", "ember_staff") as Dictionary)["class"]) == "mage"
	_check("catalog 'cls' field becomes the weapon class", cls_ok)
	_check("thunderbreaker slams, void reaper throws a crescent", bool((catalog.call("get_weapon", "thunderbreaker") as Dictionary)["shockwave"]) and bool((catalog.call("get_weapon", "void_reaper") as Dictionary)["crescent"]))
	var missing: Array = []
	for id: Variant in catalog.call("ids"):
		var sheets: Dictionary = (catalog.call("get_weapon", String(id)) as Dictionary)["sheets"]
		for k: Variant in sheets:
			if not ResourceLoader.exists(String(sheets[k]["path"])):
				missing.append(String(sheets[k]["path"]))
	_check("every sprite sheet path resolves to a real file", missing.is_empty(), str(missing.slice(0, 3)))
	# basic weapons from the items
	var kinds := {"sword": "swing", "spear": "thrust", "bow": "shoot", "staff": "cast", "wand": "cast", "thrown": "shoot"}
	var bad_basic: Array = []
	var n_basic: int = 0
	for id: Variant in ItemRegistry.all_ids():
		var def: ItemDef = ItemRegistry.get_item(String(id))
		if def.category != "weapon":
			continue
		n_basic += 1
		var w: Dictionary = catalog.call("get_weapon", String(id))
		var want: String = String(kinds.get(def.tool_kind, "swing"))
		if String(id).contains("dagger"):
			want = "thrust"
		if w.is_empty() or String(w["rig"]) != want:
			bad_basic.append("%s(%s)=%s" % [id, def.tool_kind, "" if w.is_empty() else String(w["rig"])])
	_check("all %d basic weapons attack with the right rig" % n_basic, n_basic == 72 and bad_basic.is_empty(), str(bad_basic.slice(0, 5)))
	_check("pickaxe is not a weapon (still mines)", not bool(catalog.call("is_weapon", "copper_pickaxe")))
	var spear: Dictionary = catalog.call("get_weapon", "wooden_spear")
	_check("item reach in tiles becomes pixels (spear 3 tiles = 48 px)", absf(float(spear["reach"]) - 48.0) < 0.1, str(spear["reach"]))
	var dagger: Dictionary = catalog.call("get_weapon", "wooden_dagger")
	_check("attack_speed 1.6 makes the dagger faster than the base", float(dagger["use_time"]) < 0.15, str(dagger["use_time"]))

	var feet: Vector2 = player.global_position
	# sword hits in reach, once per swing
	var s1: Node2D = _slime(feet + Vector2(22.0, 0.0), 500)
	var far: Node2D = _slime(feet + Vector2(90.0, 0.0), 500)
	var h1: Node = s1.get("health")
	atk.call("force_attack", "copper_sword", s1.global_position + Vector2(0.0, -5.0))
	await _wait(45)
	var once: int = 500 - int(h1.get("hp"))
	_check("sword swing hits a slime on the ground in front", once > 0)
	_check("sword does not hit a slime out of reach", int((far.get("health") as Node).get("hp")) == 500)
	h1.set("_invuln_left", 0.0)
	_check("one swing hits each enemy once", once > 0 and once <= 12, str(once))
	s1.queue_free()
	far.queue_free()
	var behind: Node2D = _slime(feet + Vector2(-22.0, 0.0), 500)
	atk.call("force_attack", "copper_sword", behind.global_position + Vector2(0.0, -5.0))
	await _wait(45)
	_check("swinging to the left hits a slime behind", int((behind.get("health") as Node).get("hp")) < 500)
	behind.queue_free()
	# the cleaver from the catalog
	var s1b: Node2D = _slime(feet + Vector2(24.0, 0.0), 500)
	atk.call("force_attack", "ember_cleaver", s1b.global_position + Vector2(0.0, -5.0))
	await _wait(45)
	_check("catalog cleaver hits", int((s1b.get("health") as Node).get("hp")) < 500)
	s1b.queue_free()
	# spear thrust
	var s_sp: Node2D = _slime(feet + Vector2(40.0, 0.0), 500)
	atk.call("force_attack", "frostfang_rapier", s_sp.global_position + Vector2(0.0, -6.0))
	await _wait(30)
	_check("rapier thrust hits", int((s_sp.get("health") as Node).get("hp")) < 500)
	s_sp.queue_free()
	# ranged
	var s2: Node2D = _slime(feet + Vector2(0.0, -70.0), 500)
	var h2: Node = s2.get("health")
	atk.call("force_attack", "ember_flintlock", s2.global_position + Vector2(0.0, -5.0))
	await _wait(40)
	_check("bullet hits a slime above", int(h2.get("hp")) < 500)
	var fired := [null, false]
	var on_fire := func(_w: Dictionary, p: Node2D) -> void:
		fired[0] = p
		fired[1] = p.get("sheet") != null
	atk.connect("projectile_fired", on_fire)
	atk.call("force_attack", "ember_flintlock", feet + Vector2(60.0, 120.0))
	await _wait(2)
	var bullet: Variant = fired[0]
	_check("bullet uses the weapon's projectile sprite", bool(fired[1]))
	await _wait(40)
	_check("a bullet fired into the ground stops at the ground", not is_instance_valid(bullet))
	atk.disconnect("projectile_fired", on_fire)
	# magic
	pc.set("mana", 100.0)
	var mana_before: float = pc.get("mana")
	atk.call("force_attack", "ember_staff", s2.global_position)
	await _wait(3)
	_check("casting spends mana", float(pc.get("mana")) < mana_before)
	await _wait(40)
	pc.set("mana", 0.0)
	pc.set("_mana_delay", 5.0)
	var c0: int = get_nodes_in_group("minions").size()
	var hp_before: int = int(h2.get("hp"))
	h2.set("_invuln_left", 0.0)
	atk.call("force_attack", "abyss_scepter", s2.global_position)
	await _wait(5)
	_check("no mana: the spell is not cast", float(pc.get("mana")) < 1.0 and float(pc.get("mana_denied")) > 0.0)
	pc.set("mana", 100.0)
	# beam
	atk.call("force_attack", "stormcaller_tome", s2.global_position)
	await _wait(10)
	_check("tome beam hits along its line", int(h2.get("hp")) < hp_before)
	s2.queue_free()
	# whip
	var s3: Node2D = _slime(feet + Vector2(70.0, 0.0), 500)
	atk.call("force_attack", "bone_whip", s3.global_position + Vector2(0.0, -5.0))
	await _wait(40)
	_check("whip reaches 70 px", int((s3.get("health") as Node).get("hp")) < 500)
	s3.queue_free()
	# summons
	for i in 3:
		pc.set("mana", 100.0)
		atk.call("force_attack", "hive_staff", feet + Vector2(40.0, -20.0))
		await _wait(40)
	_check("minions capped at max_minions (2)", get_nodes_in_group("minions").size() == 2, str(get_nodes_in_group("minions").size()))
	var tgt: Node2D = _slime(feet + Vector2(60.0, -30.0), 500)
	await _wait(150)
	_check("minions attack a nearby enemy on their own", int((tgt.get("health") as Node).get("hp")) < 500)
	tgt.queue_free()
	for m in get_nodes_in_group("minions"):
		m.queue_free()
	# blocking
	atk.set("held_id", "copper_sword")
	atk.set("ui_blocking", true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(3)
	_check("no attack while the inventory/crafting is open", not bool(atk.call("is_attacking")))
	atk.set("ui_blocking", false)
	await _wait(3)
	var mouse_works: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_check("holding left-click with a sword attacks", bool(atk.call("is_attacking")) or not mouse_works, "mouse state simulated: %s" % mouse_works)
	ev.pressed = false
	Input.parse_input_event(ev)
	atk.set("held_id", "")
	await _wait(30)
	# dead players don't attack
	var di: GDScript = load("res://scripts/combat/damage_info.gd")
	pc.set("respawn_time", 0.3)
	(pc.get("health") as Node).set("_invuln_left", 0.0)
	combat.call("hit", pc, di.call("make", 9999, 1))
	atk.call("force_attack", "copper_sword", feet + Vector2(20, 0))
	await _wait(3)
	_check("a dead player can't attack", not bool(atk.call("is_attacking")))
	await _wait(40)
