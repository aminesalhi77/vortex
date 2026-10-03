extends SceneTree
## Task 11B probe: slimes, spawner, contact damage, drops, F9.
## Run: GODOT --headless --path . -s res://tests/combat_probe_b.gd

var _pass: int = 0
var _fail: int = 0
var main: Node
var combat: Node
var player: Node2D
var pc: Node2D
var spawner: Node
var entities: Node
var di: GDScript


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


func _overlaps_solid(r: Rect2) -> bool:
	return bool(combat.call("box_hits", r.grow(-0.05)))


func _slime(at: Vector2, hp: int, contact: int = 0, frozen: bool = true) -> Node2D:
	var s: Node2D = (load("res://scripts/combat/slime.gd") as GDScript).new()
	s.set("max_hp", hp)
	s.set("contact_damage", contact)
	s.set("knockback_resist", 1.0)
	(combat.call("root") as Node).add_child(s)
	s.global_position = at
	if frozen:
		s.set_physics_process(false)
	return s


func _drops_named(id: String) -> Array:
	var out: Array = []
	for n in entities.get_children():
		if "item_id" in n and String(n.get("item_id")) == id:
			out.append(n)
	return out


func _run() -> void:
	print("== combat_probe_b (11B) ==")
	di = load("res://scripts/combat/damage_info.gd")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(90)
	combat = root.get_node("Combat")
	player = main.get("player")
	pc = player.get_node("PlayerCombat")
	entities = main.get("entities_root")
	spawner = main.find_child("EnemySpawner", true, false)
	_check("EnemySpawner is in the main scene", spawner != null)
	if spawner == null:
		_end()
		return
	spawner.set("enabled", false)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _wait(2)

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
	_check("spawn cells are open air with ground below (%d/%d)" % [good, tries], tries > 100 and good == tries)

	# a live slime 8-12 tiles away, inside its 30-tile chase range
	spawner.set("min_tiles", 8.0)
	spawner.set("max_tiles", 12.0)
	var cell2: Variant = spawner.call("find_spawn_cell", player.global_position)
	spawner.set("min_tiles", 26.0)
	spawner.set("max_tiles", 40.0)
	var c2: Vector2i = cell2
	var start_x: float = (c2.x + 0.5) * 16.0
	var live: Node2D = spawner.call("spawn_slime", Vector2(start_x, (c2.y + 1) * 16.0))
	live.set("contact_damage", 0)
	var bad: int = 0
	var landed: int = 0
	var start_d: float = absf(start_x - player.global_position.x)
	var closest: float = start_d
	for f in 600:
		await physics_frame
		if not is_instance_valid(live):
			break
		if _overlaps_solid(live.call("hurt_rect")):
			bad += 1
		if bool(live.get("on_floor")):
			landed += 1
		closest = minf(closest, absf(live.global_position.x - player.global_position.x))
	_check("a slime hops on real terrain for 600 frames, never inside a tile", bad == 0 and landed > 30, "bad=%d landed=%d" % [bad, landed])
	_check("the slime hops toward the player", closest < start_d - 24.0, "start %.0f px, closest %.0f px" % [start_d, closest])
	if is_instance_valid(live):
		live.queue_free()
	var deep: Node2D = spawner.call("spawn_slime", player.global_position + Vector2(0.0, 16.0 * 200.0))
	_check("deeper slimes are stronger", int((deep.get("health") as Node).get("max_hp")) > 26)
	deep.queue_free()

	await _wait(80)
	var ph: Node = pc.get("health")
	pc.call("heal", 999)
	var hp0: int = int(ph.get("hp"))
	var s4: Node2D = _slime(player.global_position, 50, 10, false)
	await _wait(8)
	_check("touching a slime hurts once (i-frames)", int(ph.get("hp")) == hp0 - 10, "%d -> %d" % [hp0, int(ph.get("hp"))])
	s4.queue_free()

	var killed := [false, []]
	var on_kill := func(_e: Node2D, drops: Array) -> void:
		killed[0] = true
		killed[1] = drops
	combat.connect("enemy_killed", on_kill)
	var before: int = _drops_named("gel").size()
	var s5: Node2D = _slime(player.global_position + Vector2(40.0, 0.0), 1)
	combat.call("hit", s5, di.call("make", 5, 0))
	await _wait(3)
	var drops: Array = killed[1]
	_check("a killed slime emits enemy_killed with gel", bool(killed[0]) and drops.size() > 0 and String(drops[0]["id"]) == "gel")
	_check("the killed slime is freed", not is_instance_valid(s5))
	_check("main.gd spawns the gel as a dropped item", _drops_named("gel").size() > before)
	combat.disconnect("enemy_killed", on_kill)

	# a drop inside a cave lands on the cave floor (it used to rise to the surface)
	var world: Object = main.get("world")
	var px: int = floori(player.global_position.x / 16.0)
	var found := false
	for x in range(px - 200, px + 200):
		var surf: int = int(world.call("get_surface_z", x, 0))
		for z in range(surf - 60, surf - 12):
			# Z increases downward: the cave floor is z + 1, the ceiling is z - 1.
			if not Constants.is_solid(int(world.call("get_tile", x, 0, z))) and Constants.is_solid(int(world.call("get_tile", x, 0, z + 1))) and Constants.is_solid(int(world.call("get_tile", x, 0, z - 1))):
				var n0: int = _drops_named("cloth").size()
				main.call("_spawn_drop", "cloth", Vector3i(x, 0, z), 1)
				await _wait(120)
				var list: Array = _drops_named("cloth")
				var ok := list.size() > n0
				if ok:
					var d: Node = list[list.size() - 1]
					ok = absf(float(d.get("tile_z")) - float(z + 1)) < 0.6
				_check("a drop in a cave lands on the cave floor, not the surface", ok)
				found = true
				break
		if found:
			break
	_check("found a cave to test drops in", found)

	var n_before: int = get_nodes_in_group("enemies").size()
	var ev := InputEventKey.new()
	ev.keycode = KEY_F9
	ev.physical_keycode = KEY_F9
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(3)
	ev.pressed = false
	Input.parse_input_event(ev)
	_check("F9 spawns a slime (debug key)", get_nodes_in_group("enemies").size() > n_before)
	_end()


func _end() -> void:
	print("COMBAT_PROBE_B PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
