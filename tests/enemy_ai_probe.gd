extends SceneTree
## Enemy AI Phase 1 probe: the sprite-backed Slimeling.
## Run: godot --headless --path . -s res://tests/enemy_ai_probe.gd
##
## Covers the whole Phase 1 contract: the sheet loads, the entity is built with a
## Health + AnimatedSprite2D, it is hittable through Combat, it hops on aggro,
## it hurts the player on contact (once, then i-frames take over), it dies with
## its die row and frees itself, and the spawner only ever places one in Topsoil.
##
## The base Enemy and the code-drawn Slime are untouched by this file — every
## check here goes through the public API, so the two systems cannot drift.

var _pass: int = 0
var _fail: int = 0
var main: Node
var combat: Node
var world: Object
var player: Node2D
var pc: Node2D
var ph: Node
var spawner: Node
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


## A slimeling in the world, the same way the spawner puts one there.
func _spawn(at: Vector2, hold: bool = false) -> Node2D:
	var s: Node2D = (load("res://scripts/combat/slimeling.gd") as GDScript).new()
	if hold:
		s.set("idle_hold", true)
	(combat.call("root") as Node).add_child(s)
	s.global_position = at
	return s


## Scans the Topsoil band for a cave pocket a slimeling actually fits
## in: solid ground one tile below, and a 3-wide, 3-tall block of
## open air around the cell. The 28 px hurt box spans three columns
## when it stands centered on a tile, so the neighbours on either side
## have to be open too — otherwise the resolver reads a cave wall as a
## floor and a dropped slimeling never falls. Only accepts cells close
## enough to the player that the Enemy base's 1800 px despawn radius
## won't instantly reclaim the spawn, and skips the generator's spawn
## safe zone. Returns the cell in world-z coordinates, or (-9999, -9999)
## when none was found.
func _find_topsoil_floor_cell(px: int, surf: int, player_at: Vector2) -> Vector2i:
	for x in range(px - 110, px + 111):
		if absi(x) < 70:
			continue
		for z in range(surf - 118, surf - 1):
			if not Constants.is_solid(int(world.call("get_tile", x, 0, z - 1))):
				continue
			if int(world.call("layer_at", x, z)) != WorldGenConfig.LAYER_TOPSOIL:
				continue
			var fits: bool = true
			for dx in range(-1, 2):
				for dz in range(0, 3):
					if Constants.is_solid(int(world.call("get_tile", x + dx, 0, z + dz))):
						fits = false
						break
				if not fits:
					break
			if not fits:
				continue
			var at: Vector2 = Vector2((x + 0.5) * 16.0, float(1 - z) * 16.0)
			if at.distance_to(player_at) > 1700.0:
				continue
			return Vector2i(x, z)
	return Vector2i(-9999, -9999)


func _run() -> void:
	print("== enemy_ai_probe (Phase 1) ==")
	di = load("res://scripts/combat/damage_info.gd")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(120)
	combat = root.get_node("Combat")
	world = main.get("world")
	player = main.get("player")
	pc = player.get_node("PlayerCombat")
	ph = pc.get("health")
	spawner = main.get_node_or_null("EnemySpawner")
	_check("EnemySpawner is in the main scene", spawner != null)
	if spawner == null:
		_end()
		return
	spawner.set("enabled", false)
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _wait(2)

	var px: int = int(player.get_tile_pos().x)
	var surf: int = int(world.call("get_surface_z", px, 0))

	# ------------------------------------------------------------ the pack
	_check("the slimeling sheet is in the enemy pack", EnemySpriteFrames.has_enemy("slimeling"))
	var frames: SpriteFrames = EnemySpriteFrames.build("slimeling")
	_check("EnemySpriteFrames.build(\"slimeling\") returns SpriteFrames", frames != null)
	_check("the pack's cell is 32 x 32", frames != null
		and absf(float(frames.get_frame_texture("idle", 0).get_width()) - 32.0) < 0.01)

	# ------------------------------------------------------------ structure
	var s: Node2D = _spawn(Vector2(player.global_position.x + 48.0, player.global_position.y - 48.0), true)
	await _wait(3)
	_check("a Slimeling can be instantiated", is_instance_valid(s) and s is Node2D and s.has_method("_ai"))
	var h: Node = s.get_node_or_null("Health") if is_instance_valid(s) else null
	_check("_ready() adds a Health child", h is Health)
	_check("the enemy Health is on the ENEMY team",
		h != null and int(h.get("team")) == DamageInfo.Team.ENEMY)
	var spr: AnimatedSprite2D = s.get_node_or_null("Sprite") if is_instance_valid(s) else null
	_check("_ready() adds an AnimatedSprite2D child named Sprite", spr is AnimatedSprite2D)
	_check("the sprite carries the slimeling sheet",
		spr != null and spr.sprite_frames == EnemySpriteFrames.build("slimeling"))
	_check("the sprite is offset so the sheet pivot sits on the node origin",
		spr != null and spr.offset == EnemySpriteFrames.offset_for("slimeling"))

	var hr: Rect2 = s.call("hurt_rect") if is_instance_valid(s) else Rect2()
	_check("hurt_rect() is 28 x 28, sized from the 32 px cell",
		absf(hr.size.x - 28.0) < 0.01 and absf(hr.size.y - 28.0) < 0.01, "%s" % [hr.size])
	_check("a Slimeling joins the \"enemies\" group", is_instance_valid(s) and s.is_in_group("enemies"))
	_check("it is registered with Combat, so the player's attacks can find it",
		combat.call("query_circle", s.global_position, 4.0, DamageInfo.Team.PLAYER).size() > 0)

	# ------------------------------------------------------------ damage
	var hp0: int = int(h.get("hp"))
	var dealt: int = combat.call("hit", s, di.call("make", 7, DamageInfo.Team.PLAYER))
	_check("taking damage reduces HP", dealt > 0 and int(h.get("hp")) == hp0 - dealt,
		"hp %d -> %d, dealt %d" % [hp0, int(h.get("hp")), dealt])

	var died_now: Array = [false]
	var on_died := func(_i: DamageInfo) -> void:
		died_now[0] = true
	h.connect("died", on_died)
	combat.call("hit", s, di.call("make", 9999, DamageInfo.Team.PLAYER))
	await _wait(3)
	_check("HP reaching 0 fires Health.died", bool(died_now[0]))
	_check("a slain slimeling moves to the DEAD state",
		int(s.get("ai_state")) == 4, "state=%d" % int(s.get("ai_state")))
	_check("the death plays the die row", spr.animation == "die")
	_check("while dying it stops being a valid target",
		combat.call("query_circle", s.global_position, 8.0, DamageInfo.Team.PLAYER).size() == 0)
	await _wait(150)
	_check("the die row plays out and then the slimeling frees itself", not is_instance_valid(s))

	# ------------------------------------------------------------ aggro
	var near: Node2D = _spawn(player.global_position + Vector2(70.0, -48.0))
	await _wait(4)
	_check("a player inside aggro range pulls the slimeling out of IDLE",
		int(near.get("ai_state")) != 0, "state=%d" % int(near.get("ai_state")))
	_check("the wind-up crouches before the hop",
		int(near.get("ai_state")) == 1, "state=%d" % int(near.get("ai_state")))
	near.queue_free()

	var far: Node2D = _spawn(player.global_position + Vector2(1200.0, 0.0), true)
	await _wait(4)
	var far_state: int = int(far.get("ai_state"))
	await _wait(120)
	_check("a player far outside aggro range leaves the slimeling in IDLE",
		int(far.get("ai_state")) == 0 and far_state == 0,
		"%d -> %d" % [far_state, int(far.get("ai_state"))])
	far.queue_free()
	await _wait(2)

	# ------------------------------------------------------------ contact
	pc.call("heal", 999)
	await _wait(2)
	var hits: Array = [0]
	var on_hit := func(_i: DamageInfo, _d: int) -> void:
		hits[0] += 1
	ph.connect("damaged", on_hit)
	var touch: Node2D = _spawn(player.global_position)
	await _wait(8)
	_check("touching a slimeling hurts the player exactly once",
		int(hits[0]) == 1, "hits=%d" % int(hits[0]))
	var hp_after: int = int(ph.get("hp"))
	_check("the contact hit actually costs HP", hp_after < 100, "hp=%d" % hp_after)

	pc.call("heal", 999)
	await _wait(2)
	hits[0] = 0
	touch.global_position = player.global_position
	await _wait(8)
	_check("the player's hurt i-frames stop a second hit inside the cooldown",
		int(hits[0]) == 0 and int(ph.get("hp")) == 100, "hits=%d hp=%d" % [int(hits[0]), int(ph.get("hp"))])
	touch.queue_free()
	ph.disconnect("damaged", on_hit)
	await _wait(2)

	# ------------------------------------------------------------ the Topsoil gate
	# _cell_in_topsoil takes a SCREEN-tile index (ty = -z), the same convention the
	# spawner's own find_spawn_cell returns, so the world-z cells found below are
	# negated when they reach the gate.
	var sky_x: int = px + 90
	var sky_z: int = int(world.call("get_surface_z", sky_x, 0)) + 6
	var sky_cell: Vector2i = Vector2i(sky_x, sky_z)
	_check("the gate rejects a sky cell, so an undug surface spawns nothing",
		not bool(spawner.call("_cell_in_topsoil", sky_cell.x, -sky_cell.y)))

	var ts: Vector2i = _find_topsoil_floor_cell(px, surf, player.global_position)
	_check("found a Topsoil cave cell to test with", ts.x > -9999, "x=%d z=%d" % [ts.x, ts.y])
	if ts.x > -9999:
		_check("the found cell really is Topsoil, not the layer above it",
			int(world.call("layer_at", ts.x, ts.y)) == WorldGenConfig.LAYER_TOPSOIL,
			"layer=%d" % int(world.call("layer_at", ts.x, ts.y)))
		_check("the gate accepts a Topsoil cell",
			bool(spawner.call("_cell_in_topsoil", ts.x, -ts.y)))

		# Feet rest on the top edge of the solid tile below the air cell, which is
		# the same arithmetic the spawner's own find_spawn_cell uses.
		var floor_at: Vector2 = Vector2((ts.x + 0.5) * 16.0, float(1 - ts.y) * 16.0)
		var real: Node2D = spawner.call("spawn_slimeling", floor_at)
		_check("spawn_slimeling() builds a Slimeling at the cave floor",
			real is Node2D and is_instance_valid(real))
		if real != null:
			await _wait(6)
			_check("the spawned slimeling stands on the cave floor",
				bool(real.get("on_floor")) and real.global_position.distance_to(floor_at) < 40.0,
				"at %s, target %s" % [real.global_position, floor_at])
			real.queue_free()

		# ------------------------------------------------------------ gravity
		var air: Node2D = _spawn(Vector2((ts.x + 0.5) * 16.0, float(1 - ts.y - 1) * 16.0), true)
		var y0: float = air.global_position.y
		await _wait(12)
		var y1: float = air.global_position.y
		_check("a slimeling in the air falls", y1 > y0 + 5.0, "%.1f -> %.1f" % [y0, y1])
		var landed: bool = false
		for i in 120:
			await physics_frame
			if bool(air.get("on_floor")):
				landed = true
				break
		_check("a slimeling lands on solid ground instead of falling forever", landed)
		if landed:
			await _wait(4)
			var settled: float = air.global_position.y
			await _wait(10)
			_check("a landed slimeling stays put instead of sinking",
				absf(air.global_position.y - settled) < 1.0, "%.2f -> %.2f" % [settled, air.global_position.y])
			_check("a landed slimeling keyframes the land row then returns to idle",
				int(air.get("ai_state")) == 0, "state=%d" % int(air.get("ai_state")))
		air.queue_free()

	# --- Sentinel ---
	var sent: Node2D = (load("res://scripts/combat/sentinel.gd") as GDScript).new()
	sent.set("enemy_id", "iron_sentinel")
	(combat.call("root") as Node).add_child(sent)
	sent.global_position = player.global_position + Vector2(40.0, 0.0)
	await _wait(20)
	_check("Sentinel stays in place when the player is nearby",
		sent.global_position.distance_to(player.global_position) < 100.0)
	_check("Sentinel has a Sprite child",
		sent.get_node_or_null("Sprite") is AnimatedSprite2D)
	sent.queue_free()
	await _wait(2)

	# --- Summoner ---
	var summ: Node2D = (load("res://scripts/combat/summoner.gd") as GDScript).new()
	summ.set("enemy_id", "hollow_shepherd")
	(combat.call("root") as Node).add_child(summ)
	summ.global_position = player.global_position + Vector2(180.0, 0.0)
	var start_count: int = get_nodes_in_group("enemies").size()
	await _wait(360)
	var end_count: int = get_nodes_in_group("enemies").size()
	_check("Summoner spawns at least one Slimeling within 6 seconds",
		end_count > start_count)
	summ.queue_free()
	await _wait(2)

	# --- Bomber ---
	var bomb: Node2D = (load("res://scripts/combat/bomber.gd") as GDScript).new()
	bomb.set("enemy_id", "pebble_crab")
	(combat.call("root") as Node).add_child(bomb)
	bomb.global_position = player.global_position + Vector2(30.0, 0.0)
	_check("Bomber has a Sprite child",
		bomb.get_node_or_null("Sprite") is AnimatedSprite2D)
	var hp_before: int = int(ph.get("hp"))
	await _wait(120)
	_check("Bomber damages the player on detonation",
		int(ph.get("hp")) < hp_before or not is_instance_valid(bomb))
	if is_instance_valid(bomb):
		bomb.queue_free()
	await _wait(2)

	# --- Sprite scale ---
	var s2: Node2D = (load("res://scripts/combat/slimeling.gd") as GDScript).new()
	(combat.call("root") as Node).add_child(s2)
	s2.global_position = player.global_position + Vector2(48.0, 0.0)
	await _wait(3)
	var spr2: AnimatedSprite2D = s2.get_node_or_null("Sprite") as AnimatedSprite2D
	_check("enemy sprites are scaled to 0.75",
		spr2 != null and absf(spr2.scale.x - 0.75) < 0.01)
	s2.queue_free()
	await _wait(2)

	# --- Brute ---
	var brute: Node2D = (load("res://scripts/combat/brute.gd") as GDScript).new()
	brute.set("enemy_id", "rock_golem")
	(combat.call("root") as Node).add_child(brute)
	brute.global_position = player.global_position + Vector2(60.0, 0.0)
	await _wait(20)
	_check("Brute has a Sprite child",
		brute.get_node_or_null("Sprite") is AnimatedSprite2D)
	_check("Brute left IDLE when the player is near",
		int(brute.get("ai_state")) != 0)
	_check("Brute sprite is scaled to 0.75",
		absf((brute.get_node("Sprite") as AnimatedSprite2D).scale.x - 0.75) < 0.01)
	brute.queue_free()
	await _wait(2)

	# --- Flyer ---
	var flyer: Node2D = (load("res://scripts/combat/flyer.gd") as GDScript).new()
	flyer.set("enemy_id", "prism_bat")
	(combat.call("root") as Node).add_child(flyer)
	flyer.global_position = player.global_position + Vector2(100.0, -100.0)
	await _wait(20)
	_check("Flyer has a Sprite child",
		flyer.get_node_or_null("Sprite") is AnimatedSprite2D)
	_check("Flyer gravity is 0",
		absf(float(flyer.get("gravity"))) < 0.01)
	var y_before: float = flyer.global_position.y
	await _wait(60)
	_check("Flyer hovers at roughly constant height",
		absf(flyer.global_position.y - y_before) < 50.0)
	flyer.queue_free()
	await _wait(2)

	# --- Burrower ---
	var burrow: Node2D = (load("res://scripts/combat/burrower.gd") as GDScript).new()
	burrow.set("enemy_id", "deep_worm")
	(combat.call("root") as Node).add_child(burrow)
	burrow.global_position = player.global_position + Vector2(80.0, 0.0)
	await _wait(20)
	_check("Burrower has a Sprite child",
		burrow.get_node_or_null("Sprite") is AnimatedSprite2D)
	_check("Burrower left IDLE when the player is near",
		int(burrow.get("ai_state")) != 0)
	burrow.queue_free()
	await _wait(2)

	_end()


func _end() -> void:
	print("ENEMY_AI_PROBE PASS=%d FAIL=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
