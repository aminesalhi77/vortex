extends SceneTree

# Biome runtime effects probe (task 14l).
# Run headless: godot --headless -s res://tests/biome_effects_probe.gd
#
# Test scripts compile before autoloads exist, so the player is driven through
# Node2D + get()/set()/call(), never typed as VortexPlayer.

const SEED := 20260227

var _pass := 0
var _fail := 0


var _main: Node = null
var _frame: int = 0


func _initialize() -> void:
	_lookup_checks()
	_tracker_checks()
	# Boot the real game, like gameplay_probe, for the player checks.
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(SEED), "seed_value": SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_player_checks()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _lookup_checks() -> void:
	_check(is_equal_approx(BiomeEffects.friction_mult(Constants.T_ICE), 0.15)
		and is_equal_approx(BiomeEffects.friction_mult(Constants.T_ICE_STONE), 0.15)
		and is_equal_approx(BiomeEffects.accel_mult(Constants.T_ICE), 0.4),
		"ice and ice stone: friction x0.15, accel x0.4 (from biomes.json)")
	_check(is_equal_approx(BiomeEffects.move_mult(Constants.T_MUD), 0.75)
		and is_equal_approx(BiomeEffects.move_mult(Constants.T_SWAMP_GRASS), 0.75),
		"mud and swamp grass: walk speed x0.75")
	_check(is_equal_approx(BiomeEffects.friction_mult(Constants.T_STONE), 1.0)
		and is_equal_approx(BiomeEffects.move_mult(Constants.T_GRASS), 1.0)
		and is_equal_approx(BiomeEffects.friction_mult(Constants.T_AIR), 1.0),
		"every other tile (and air) leaves movement alone")
	var space := BiomeData.num_of("space")
	_check(is_equal_approx(BiomeEffects.gravity_mult(space), 0.4) and is_equal_approx(BiomeEffects.max_fall_mult(space), 0.6)
		and is_equal_approx(BiomeEffects.gravity_mult(BiomeData.num_of("verdant")), 1.0)
		and is_equal_approx(BiomeEffects.gravity_mult(WorldGenConfig.BIOME_NONE), 1.0),
		"Space: gravity x0.4, max fall x0.6; everywhere else x1")


func _tracker_checks() -> void:
	var t: Node = load("res://scripts/entities/biome_tracker.gd").new()
	var events: Array = []
	t.connect("biome_changed", func(a: String, b: String) -> void: events.append([a, b]))
	var v := BiomeData.num_of("verdant")
	var f := BiomeData.num_of("frostreach")
	t.call("observe", v, 0.016)
	_check(events.size() == 1 and events[0] == ["", "verdant"], "the first biome settles at once (%s)" % str(events))
	for i in 30:
		t.call("observe", f if i % 2 == 0 else v, 0.05)
	_check(events.size() == 1, "flickering across a border for 1.5 s fires nothing (%d events)" % events.size())
	for i in 19:
		t.call("observe", f, 0.05)
	_check(events.size() == 1, "0.95 s in a new biome is not enough")
	t.call("observe", f, 0.06)
	_check(events.size() == 2 and events[1] == ["verdant", "frostreach"], "1 s in a new biome fires biome_changed(verdant, frostreach)")
	t.free()


func _player_checks() -> void:
	_main.set_process(false)
	var world: WorldData = _main.get("world")
	var p: Node2D = _main.get("player")
	var spawn := world.find_spawn()
	p.call("set_tile_pos", Vector2(float(spawn.x) + 0.5, float(spawn.z)))
	_step(p, 3)
	var tracker: Node = p.get_node_or_null("BiomeTracker")
	var here := str(tracker.call("current_id")) if tracker != null else "none"
	_check(tracker != null and (here == "verdant" or here == "rootways"),
		"the player has a BiomeTracker; at spawn it reports the spawn Verdant (%s)" % here)

	# Slide test: the same push, then let go, on stone and on ice.
	var dist_stone := _coast(p, world, Constants.T_STONE)
	var dist_ice := _coast(p, world, Constants.T_ICE)
	_check(dist_ice > dist_stone * 3.0, "letting go on ice slides %.1f px, on stone %.1f px (> 3x)" % [dist_ice, dist_stone])
	var dist_mud := _walk(p, world, Constants.T_MUD)
	var dist_dirt := _walk(p, world, Constants.T_STONE)
	_check(dist_mud < dist_dirt * 0.85 and dist_mud > dist_dirt * 0.6,
		"walking on mud covers %.1f px vs %.1f px on stone (x0.75)" % [dist_mud, dist_dirt])

	# Space: gravity x0.4. The same 12-step fall in the sky and in Space.
	var fall_sky := _fall(p, float(world.get_surface_z(spawn.x, 0) + 60))
	var fall_space := _fall(p, 3940.0)
	_check(fall_space > 0.0 and fall_space < fall_sky * 0.6,
		"a fall in Space covers %.1f px vs %.1f px in the sky below it (< 60%%)" % [fall_space, fall_sky])

	# The spawner asks the biome for its pool.
	var sp: Node = _main.get_node_or_null("EnemySpawner")
	if sp == null:
		sp = load("res://scripts/combat/enemy_spawner.gd").new()
	# Under spawn, below the rock line: Rootways, pool topsoil_caves. In the
	# soil above it (surface biome, underground) the layer decides: also
	# topsoil_caves. Deep in a region: its own pool.
	var deep_z := spawn.z - 100
	var pool := str(sp.call("_biome_for", spawn.x, -deep_z))
	var soil := str(sp.call("_biome_for", spawn.x, -(spawn.z - 20)))
	var air := str(sp.call("_biome_for", spawn.x, -(spawn.z + 3)))
	_check(world.biome_id_at(spawn.x, deep_z) == "rootways" and pool == "topsoil_caves" and soil == "topsoil_caves" and air == "verdant_hills",
		"the enemy spawner reads the biome's enemy_pool (%s -> %s; soil -> %s; open air -> %s)" % [world.biome_id_at(spawn.x, deep_z), pool, soil, air])


func _step(p: Node2D, n: int) -> void:
	for i in n:
		p.call("_physics_process", 1.0 / 60.0)


# A flat strip of `floor_tile` at x 40..100 with headroom; the player stands on it.
func _strip(p: Node2D, world: WorldData, floor_tile: int) -> void:
	var x := 70
	var z := world.get_surface_z(x, 0)
	for dx in range(-30, 31):
		world.dig(x + dx, 0, z)
		world.place(x + dx, 0, z, floor_tile)
		for dz in range(1, 6):
			world.dig(x + dx, 0, z + dz)
	p.call("set_tile_pos", Vector2(float(x - 25) + 0.5, float(z + 1)))
	p.set("velocity", Vector2.ZERO)
	_step(p, 6)


func _coast(p: Node2D, world: WorldData, floor_tile: int) -> float:
	_strip(p, world, floor_tile)
	p.set("velocity", Vector2(240.0, 0.0))
	var x0: float = p.position.x
	_step(p, 30)
	return absf(p.position.x - x0)


# Holds "move right" for 30 steps from rest.
func _walk(p: Node2D, world: WorldData, floor_tile: int) -> float:
	_strip(p, world, floor_tile)
	var x0: float = p.position.x
	# Stepping physics by hand never ends the frame, so is_action_just_pressed
	# stays true and reads as a double tap (a dodge roll). Hold the roll's
	# cooldown so this measures walking only.
	p.set_meta("dodge_cd", 999.0)
	Input.action_press("move_right")
	_step(p, 30)
	Input.action_release("move_right")
	return absf(p.position.x - x0)


func _fall(p: Node2D, z: float) -> float:
	p.call("set_tile_pos", Vector2(-20.5, z))
	p.set("velocity", Vector2.ZERO)
	_step(p, 2)
	var y0: float = p.position.y
	_step(p, 12)
	return p.position.y - y0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   %s" % label)
	else:
		_fail += 1
		print("  FAIL %s" % label)
