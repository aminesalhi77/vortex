extends SceneTree

# Task 15f probe: race traits in gameplay, starting items, signature moments.
# 15_character_creation.md §1.3-§1.4, §5; brief §11-§13.
# Boots the game once per race (6 boots) with that race as GameSession.character.
# Run: godot --headless --path . -s res://tests/race_probe.gd

const TEST_SEED := 20260227
const DT := 1.0 / 60.0
const RACES: Array = ["human", "dwarf", "elf", "orc", "demon", "alien"]

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _ri: int = 0
var _boot_frame: int = 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	_boot(RACES[0])


func _boot(race: String) -> void:
	var s: Node = root.get_node("GameSession")
	s.set("world_draft", {"name": "T", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	s.set("character", CharacterData.new_character(race, "female" if race in ["elf", "orc"] else "male", "warrior", "Probe"))
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_boot_frame = _frame


func _physics_process(_d: float) -> bool:
	_frame += 1
	if _frame - _boot_frame == 8:
		print("-- ", RACES[_ri])
		_run(RACES[_ri])
		_main.queue_free()
		_main = null
		_ri += 1
		if _ri >= RACES.size():
			_shared()
			print("PASS=%d FAIL=%d" % [_pass, _fail])
			quit(0 if _fail == 0 else 1)
		else:
			_boot(RACES[_ri])
	return false


func _solid(world: WorldData, x: int, z: int) -> bool:
	return Constants.is_solid(world.get_tile(x, 0, z))


func _flat(world: WorldData, x0: int, base: int, water: bool = false) -> void:
	for x: int in range(x0 - 3, x0 + 12):
		if not _solid(world, x, base):
			world.place(x, 0, base, Constants.T_STONE)
		for z: int in range(base + 1, base + 6):
			if world.get_tile(x, 0, z) != Constants.T_AIR:
				world.edits[Vector3i(x, 0, z)] = Constants.T_AIR     # water is not diggable
				world.call("_invalidate_column", x, 0, z)
		if water:
			world.place(x, 0, base + 1, Constants.T_WATER)
			world.place(x, 0, base + 2, Constants.T_WATER)


func _run(race: String) -> void:
	_main.set_process(false)
	var world: WorldData = _main.get("world")
	var player: Node2D = _main.get("player")
	player.set_physics_process(false)
	var rt: PlayerStatsRuntime = player.get_node_or_null("StatsRuntime")
	var fx: RaceEffects = player.get_node_or_null("RaceEffects")
	var st: PlayerStats = player.get("stats")
	_check(rt != null and fx != null and st != null, "%s: player has stats, StatsRuntime and RaceEffects" % race)
	rt.tick(DT)
	var ref: Dictionary = PlayerStats.compute(player.get("character"), rt.ctx)["values"]
	_check(st.values == ref, "%s: player.stats == PlayerStats.compute(character, ctx)" % race)
	# move speed in play: walk on flat ground
	var spawn: Vector3i = world.find_spawn()
	var x0: int = spawn.x + 40 + _ri * 30
	var base: int = world.get_top_solid_z(x0, 0) + 2
	_flat(world, x0, base)
	player.call("set_tile_pos", Vector2(float(x0) + 0.5, float(base)))
	player.set("velocity", Vector2.ZERO)
	Input.action_press("move_right")
	for i: int in 40:
		rt.tick(DT)
		player.call("_physics_process", DT)
	Input.action_release("move_right")
	var want_v: float = 150.0 * st.value("move_speed")
	_check(absf(player.velocity.x - want_v) < 0.5, "%s: walk speed %.1f px/s = 150 x %.2f" % [race, player.velocity.x, st.value("move_speed")])
	# mining speed + reach wired into MiningController
	var mining: MiningController = _main.get("mining")
	rt.tick(DT)
	_check(is_equal_approx(mining.mining_speed, st.value("mining_speed")) and is_equal_approx(mining.reach_tiles, st.value("reach")),
		"%s: mining speed %.2f and reach %.0f pushed to MiningController" % [race, mining.mining_speed, mining.reach_tiles])
	var cell := Vector3i(x0 + 1, 0, base)
	mining.set_tool(null)
	var t_now: float = mining.break_time(cell)
	mining.mining_speed = 1.0
	var t_base: float = mining.break_time(cell)
	_check(is_equal_approx(t_now * st.value("mining_speed"), t_base), "%s: break time divided by mining_speed" % race)
	# light hook
	var wr: WorldRenderer = _main.get("world_renderer")
	rt.tick(DT)
	_check(is_equal_approx(wr.player_light_radius, st.value("light_radius")) and is_equal_approx(wr.player_light_min, st.value("dark_floor")),
		"%s: light radius %.1f, dark floor %.2f reach the renderer (doc §1.4 hook)" % [race, wr.player_light_radius, wr.player_light_min])
	# situational: water
	_flat(world, x0, base, true)
	player.call("set_tile_pos", Vector2(float(x0) + 2.5, float(base)))
	rt.tick(DT)
	_check(bool(rt.ctx["in_water"]), "%s: standing in water sets ctx.in_water" % race)
	var wv: Dictionary = st.values
	match race:
		"dwarf":
			_check(is_equal_approx(wv["move_speed"], 0.58), "Dense: Dwarf in water moves at 0.58")
		"demon":
			_check(is_equal_approx(wv["move_speed"], 0.70) and is_equal_approx(wv["hazard_dps"], 2.0), "Quenched: Demon in water 0.70 move, 2 dmg/s")
			fx._process(DT)
			_check(bool(fx.state()["sparks"]), "Demon signature: ember sparks drift off them in water")
		_:
			_check(is_equal_approx(wv["hazard_dps"], 0.0), "%s: water is harmless" % race)
	_flat(world, x0, base)
	player.call("set_tile_pos", Vector2(float(x0) + 2.5, float(base)))
	rt.tick(DT)
	_check(not bool(rt.ctx["in_water"]), "%s: out of the water" % race)
	if race == "demon":
		fx._process(DT)
		_check(not bool(fx.state()["sparks"]), "Demon: no sparks out of water")
	# surface / underground (Sunshy)
	var surf: bool = not bool(rt.ctx["underground"])
	if race == "alien":
		_check(surf and is_equal_approx(st.value("damage"), 0.9) and is_equal_approx(st.value("life_regen"), 0.0),
			"Sunshy: Alien on the surface -10% damage, no regen")
		_check(is_equal_approx(st.value("dark_floor"), 0.20) and is_equal_approx(st.value("notice_range"), 0.70), "Nightsight 0.20, Quiet Step 70%")
	# crawling ctx
	PlayerMotion.set_crawl(player, true)
	rt.tick(DT)
	_check(bool(rt.ctx["crawling"]) and is_equal_approx(PlayerMotion.move_mult(player), st.value("move_speed")) and st.value("move_speed") < 0.7,
		"%s: crawling ctx -> stats halve move speed (%.2f)" % [race, st.value("move_speed")])
	PlayerMotion.set_crawl(player, false)
	rt.tick(DT)
	# immunities (flags beat numbers)
	_check(rt.accepts_status("poison") == (race != "orc"), "%s: poison %s" % [race, "rejected (Sporeblood)" if race == "orc" else "accepted"])
	_check(rt.accepts_status("burn") == (race != "demon"), "%s: burning %s" % [race, "rejected (Ember Blood)" if race == "demon" else "accepted"])
	var kb: Vector2 = rt.scale_knockback(Vector2(100, -50))
	var want_kb: float = {"dwarf": 0.0, "elf": 1.5, "alien": 1.25}.get(race, 1.0)
	_check(kb.is_equal_approx(Vector2(100, -50) * want_kb), "%s: knockback x%.2f" % [race, want_kb])
	# Orc: Thick Skull −40 max mana (replacing Soft Hands −10% damage)
	if race == "orc":
		_check(is_equal_approx(st.value("max_mana"), 60.0), "Orc: Thick Skull −40 max mana (100 → 60)")
	# starting item, once
	var inv: PlayerInventory = player.get("inventory")
	var si: Dictionary = RaceItems.starting_item(race)
	if si.is_empty():
		_check(bool(player.get("starting_items_given")), "Human: nothing to grant, flag set")
	else:
		var n1: int = inv.count_item(str(si["id"]))
		_check(n1 >= int(si["count"]) and bool(player.get("starting_items_given")),
			"%s: starts with %d x %s" % [race, int(si["count"]), si["id"]])
		RaceItems.grant_once(player)
		_check(inv.count_item(str(si["id"])) == n1, "%s: granted once (a second load adds nothing)" % race)
	# signature moments (cosmetic only)
	var before: Dictionary = st.values.duplicate()
	player.call("set_tile_pos", Vector2(float(x0) + 4.5, float(base)))
	player.set("velocity", Vector2.ZERO)
	for i: int in 330:
		fx._process(DT)
	var s1: Dictionary = fx.state()
	match race:
		"elf":
			_check(int(s1["shards"]) == 3, "Elf signature: 3 crystal shards orbit after a long idle")
		"orc":
			_check(int(s1["mushrooms"]) >= 2, "Orc signature: mushrooms sprout when standing still (%d)" % int(s1["mushrooms"]))
			player.set("velocity", Vector2(150, 0))
			fx._process(DT)
			_check(fx.mushrooms_shown() == 0, "Orc: they vanish when the Orc moves on")
		"alien":
			player.set("velocity", Vector2(150, 0))
			for i: int in 30:
				player.position.x += 2.5
				fx._process(DT)
			var lag: Vector2 = s1["shadow_lag"]
			lag = fx.shadow_lag_offset()
			_check(absf(lag.x + 30.0) <= 3.0, "Alien signature: the shadow lags 0.2 s behind (offset %.1f px at 150 px/s)" % lag.x)
		"human":
			player.global_position = fx.nearest_well() + Vector2(16, 0)
			fx._process(DT)
			_check(bool(fx.state()["sigil"]), "Human signature: the Well-sigil glows on the palm near a Well (spawn until Wells exist)")
			player.global_position += Vector2(16 * 40, 0)
			fx._process(DT)
			_check(not bool(fx.state()["sigil"]), "Human: no sigil far from a Well")
		"dwarf":
			var hx: int = spawn.x + 300 + _ri * 20
			var hbase: int = world.get_top_solid_z(hx, 0)
			world.edits[Vector3i(hx, 0, hbase)] = Constants.T_COPPER
			world.edits[Vector3i(hx + 1, 0, hbase)] = Constants.T_COPPER
			world.edits[Vector3i(hx - 1, 0, hbase)] = Constants.T_COPPER
			world.call("_invalidate_column", hx, 0, hbase)
			world.call("_invalidate_column", hx + 1, 0, hbase)
			world.call("_invalidate_column", hx - 1, 0, hbase)
			player.call("set_tile_pos", Vector2(float(hx) + 0.5, float(hbase + 1)))
			fx._scan_t = 0.0
			fx._process(DT)
			_check(int(fx.state()["glints"]) > 0, "Grainsense: ore within 3 tiles glints through walls (%d glints)" % int(fx.state()["glints"]))
	_check(st.values == before, "%s: the signature moment is cosmetic (stats unchanged)" % race)
	# race items held
	if race == "alien":
		player.call("set_held", "hum_stone", false)
		fx._process(DT)
		var d: Vector2 = fx.hum_direction()
		var want_d: Vector2 = (fx.nearest_well() - player.global_position).normalized()
		_check(bool(fx.state()["arrow"]) and d.is_equal_approx(want_d), "Hum-Stone held: an arrow points to the nearest Well (spawn)")
		player.call("set_held", "", false)
	if race == "demon":
		player.call("set_held", "ember_flask", false)
		rt.tick(DT)
		fx._process(DT)
		_check(bool(fx.state()["flame"]) and is_equal_approx(st.value("light_radius"), 1.1 * 1.35), "Ember Flask held: a flame and +35% light radius")
		player.call("set_held", "", false)
	if race == "elf":
		_check(inv.count_item("tuning_shard") == 1, "Elf carries the Tuning Shard")
	if race == "orc":
		_check(RaceItems.use(player, "mendcap") and not rt.buffs.is_empty() and is_equal_approx(float(rt.buffs[0]["heal_per_sec"]), 4.0),
			"Mendcap: +20 life over 5 s (4/s buff; heals through 11A's Health)")
		for i: int in 320:
			rt.tick(DT)
		_check(rt.buffs.is_empty(), "the Mendcap buff runs out after 5 s")


func _shared() -> void:
	print("-- items")
	for id: String in ["tuning_shard", "mendcap", "ember_flask", "hum_stone", "torch"]:
		var def: ItemDef = ItemRegistry.get_item(id)
		_check(def != null and ItemRegistry.icon(id) != null, "item %s exists with an icon" % id)
	var eff_ok: bool = true
	for n: String in ["glint", "well_sigil", "shard", "mushroom_0", "mushroom_1", "mushroom_2", "spark", "ember_flame", "hum_arrow"]:
		if RaceEffects.tex(n) == null:
			eff_ok = false
	_check(eff_ok, "assets/sprites/race_effects has every particle sprite")
