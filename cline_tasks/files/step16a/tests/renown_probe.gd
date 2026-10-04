extends SceneTree

# Renown (task 16A): level math, ranks, boss caps, every earning rule, perks,
# save round trip, then the real wiring in main.gd (mine, place, chop, depth).
# Run: godot --headless --path . -s res://tests/renown_probe.gd

const TEST_SEED := 424242

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _levels_seen: Array[int] = []
var _ranks_seen: Array[int] = []
var _caps_seen: Array[String] = []


func _initialize() -> void:
	_unit_tests()
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_wiring_tests()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _fresh() -> Node:
	var r: Node = (load("res://scripts/core/renown.gd") as GDScript).new()
	r.call("_load_data")
	r.call("start", {})
	return r


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


# ============================================================
#	Unit tests on a private instance (the autoload stays untouched)
# ============================================================

func _unit_tests() -> void:
	var r: Node = _fresh()
	var data: Dictionary = r.get("data")
	var ranks: Array = data.get("ranks", [])
	_check(ranks.size() == 15, "15 ranks in data/renown.json (%d)" % ranks.size())
	var missing: Array[String] = []
	for i in ranks.size():
		for px: int in [32, 64, 96]:
			var p: String = str(r.call("badge_path", px, i))
			if not FileAccess.file_exists(p):
				missing.append(p)
	_check(missing.is_empty(), "every rank has its 32/64/96 badge file (missing: %s)" % str(missing))
	var caps: Array = data.get("caps", [])
	var ascending: bool = true
	for i in range(1, caps.size()):
		if int((caps[i] as Dictionary)["level"]) <= int((caps[i - 1] as Dictionary)["level"]):
			ascending = false
	_check(caps.size() == 5 and ascending, "5 boss gates at rising levels")

	_check(int(r.get("level")) == 1 and int(r.call("rank_index")) == 0 and int(r.call("stars")) == 1,
		"a new character starts at level 1, rank 1 (Wood), 1 star")
	_check(str(r.call("title")) == "Wanderer", "rank 1 title is Wanderer")
	_check(_near(float(r.call("rp_needed", 1)), 30.0), "level 1 -> 2 needs 30 Renown")

	r.connect("level_up", func(l: int) -> void: _levels_seen.append(l))
	r.connect("rank_up", func(k: int) -> void: _ranks_seen.append(k))
	r.connect("capped", func(_l: int, boss: String) -> void: _caps_seen.append(boss))
	r.call("award", "mine", 30.0)
	_check(int(r.get("level")) == 2, "30 Renown -> level 2")
	r.call("award", "mine", 600.0)
	_check(int(r.get("level")) == 5 and _levels_seen == [2, 3, 4, 5], "one big gain crosses several levels (now %d, saw %s)" % [int(r.get("level")), str(_levels_seen)])
	_check(_ranks_seen == [1], "rank-up fires once when level 4 starts Bronze (saw %s)" % str(_ranks_seen))
	_check(str(r.call("title")) == "Delver" and int(r.call("stars")) == 2, "level 5 = Delver, 2 stars")
	_check(int(r.get("talent_points")) == 4, "one talent point per level gained (4)")

	r.call("award", "mine", 1000000.0)
	_check(int(r.get("level")) == 12, "without the first boss the level stops at 12 (got %d)" % int(r.get("level")))
	_check(bool(r.call("is_capped")) and _caps_seen == ["The Buried King"], "capped fires once, naming The Buried King")
	r.call("award", "mine", 10.0)
	_check(_caps_seen.size() == 1, "capped is not repeated on every gain")
	_check(float(r.get("rp_in_level")) > float(r.call("rp_needed", 12)), "Renown earned while capped is kept as overflow")
	r.call("boss_defeated", "buried_king")
	_check(int(r.get("level")) == 21, "beating The Buried King spends the overflow up to the next gate (21, got %d)" % int(r.get("level")))
	for b: String in ["the_choir", "rotmother", "mouths_keeper", "the_mouth"]:
		r.call("boss_defeated", b)
	r.call("award", "mine", 10000000.0)
	_check(int(r.get("level")) == 45 and int(r.call("rank_index")) == 14, "all bosses + enough Renown -> level 45, rank 15")
	_check(str(r.call("title")) == "Keeper of the Wells", "rank 15 title is Keeper of the Wells")
	_check(_near(float(r.call("progress_ratio")), 1.0) and _near(float(r.get("rp_in_level")), 0.0), "at max level the bar is full and nothing accumulates")
	var before: int = _levels_seen.size()
	r.call("award", "mine", 999999.0)
	_check(_levels_seen.size() == before, "no level_up past the max level")

	_check(_near(float(r.call("stat_bonus", "mining_speed")), 0.15), "max-rank perks: +15% mining speed")
	_check(_near(float(r.call("stat_bonus", "max_life")), 40.0), "max-rank perks: +40 max life")
	_check(_near(float(r.call("stat_bonus", "max_mana")), 30.0), "max-rank perks: +30 max mana")
	_check(_near(float(r.call("stat_bonus", "reach")), 1.0) and _near(float(r.call("stat_bonus", "defense")), 4.0), "max-rank perks: +1 reach, +4 defense")
	_check(_near(float(r.call("stat_bonus", "damage")), 0.06) and _near(float(r.call("stat_bonus", "move_speed")), 0.05), "max-rank perks: +6% damage, +5% move speed")
	var r1: Node = _fresh()
	_check(_near(float(r1.call("stat_bonus", "mining_speed")), 0.0), "rank 1 has no perks")
	r1.free()

	# earning rules
	var e: Node = _fresh()
	_check(_near(float(e.call("on_tile_mined", "Dirt", 0, false)), 1.0), "a natural dirt tile at the surface = 1")
	_check(_near(float(e.call("on_tile_mined", "Copper in Stone", 0, false)), 3.0), "copper ore = 1 + 2 bonus")
	_check(_near(float(e.call("on_tile_mined", "Stone", 600, false)), 2.0), "600 tiles deep doubles it")
	_check(_near(float(e.call("depth_multiplier", 100000)), 4.0), "depth multiplier caps at x4")
	for i in 10:
		e.call("on_tile_placed")
	_check(_near(float((e.get("sources") as Dictionary).get("build", 0.0)), 5.0), "10 new blocks placed = 5")
	var refund: float = 0.0
	for i in 10:
		refund += float(e.call("on_tile_mined", "Planks", 0, true))
	_check(_near(refund, 0.0) and int(e.get("placed_alive")) == 0, "mining your own placed blocks gives nothing")
	var again: float = 0.0
	for i in 10:
		again += float(e.call("on_tile_placed"))
	_check(_near(again, 0.0), "placing them again gives nothing (no place/break farming)")
	_check(_near(float(e.call("on_tile_placed")), 0.5), "the 11th block above your record pays again")
	_check(_near(float(e.call("on_crafted", "torch")), 15.0) and _near(float(e.call("on_crafted", "torch")), 0.0), "first craft of a recipe = 15, repeats = 0")
	_check(_near(float(e.call("on_tree_felled")), 6.0), "a felled tree = 6")
	_check(_near(float(e.call("on_chest_opened", 0)), 30.0), "a treasure chest at the surface = 30")
	var d1: float = float(e.call("on_depth", 60))
	_check(int(e.get("depth_best")) == 50 and d1 > 20.0, "reaching 60 deep pays two depth records (25, 50)")
	_check(_near(float(e.call("on_depth", 60)), 0.0), "the same depth pays nothing twice")
	_check(_near(float(e.call("discover", "biome", "frostreach")), 60.0) and _near(float(e.call("discover", "biome", "frostreach")), 0.0), "a new biome = 60, once")
	_check(_near(float(e.call("on_enemy_killed", 26, 0)), 6.5), "a 26-life slime at the surface = 6.5")
	_check(_near(float(e.call("boss_defeated", "buried_king")), 1500.0) and _near(float(e.call("boss_defeated", "buried_king")), 150.0), "first boss kill = 1500, repeats = 10%")
	var bd: Dictionary = e.call("source_breakdown")
	_check(bd.has("Exploration") and float(bd["Exploration"]) > 60.0, "depth and discoveries both count as Exploration")

	# save / load
	var saved: Dictionary = e.call("to_dict")
	var l: Node = _fresh()
	l.call("from_dict", JSON.parse_string(JSON.stringify(saved)))
	_check(int(l.get("level")) == int(e.get("level")) and _near(float(l.get("total_rp")), float(e.get("total_rp"))), "save -> JSON -> load keeps level and total Renown")
	_check(_near(float(l.call("on_crafted", "torch")), 0.0) and _near(float(l.call("discover", "biome", "frostreach")), 0.0), "crafted recipes and discoveries survive a save")
	_check(int(l.get("placed_best")) == int(e.get("placed_best")) and (l.get("bosses") as Dictionary).has("buried_king"), "building record and bosses survive a save")
	var old: Node = _fresh()
	old.call("from_dict", {"level": 7})
	_check(int(old.get("level")) == 7 and int(old.get("talent_points")) == 6, "an old save with missing fields loads with defaults")
	var future: Node = _fresh()
	future.call("from_dict", {"version": 99, "level": 30})
	_check(int(future.get("level")) == 1, "a save from a newer version is refused, not half-loaded")

	var p: Node = _fresh()
	var t0: int = Time.get_ticks_usec()
	for i in 20000:
		p.call("on_tile_mined", "Stone", 300, false)
	var us: float = float(Time.get_ticks_usec() - t0) / 20000.0
	_check(us < 50.0, "one mined tile costs %.1f us (< 50)" % us)
	for n: Node in [r, e, l, old, future, p]:
		n.free()


# ============================================================
#	Wiring in the real game (main.gd)
# ============================================================

func _wiring_tests() -> void:
	_main.set_process(false)
	var renown: Node = root.get_node_or_null("Renown")
	_check(renown != null, "Renown autoload is registered")
	if renown == null:
		return
	_check(int(renown.get("level")) == 1 and _near(float(renown.get("total_rp")), 0.0), "a new game starts Renown from zero")
	var world: WorldData = _main.get("world")
	var player: Node2D = _main.get("player")
	var tp: Vector2 = player.call("get_tile_pos")
	var x: int = int(floor(tp.x)) + 3
	var top: int = world.get_top_solid_z(x, 0)
	var tile: int = world.get_tile(x, 0, top)
	var before: float = float(renown.get("total_rp"))
	_main.call("_on_tile_broken", Vector3i(x, 0, top), tile)
	_check(float(renown.get("total_rp")) > before, "mining a natural tile in the game earns Renown")

	var inv: Object = player.get("inventory")
	inv.call("add_item", "dirt", 5)
	var placed_before: int = int(renown.get("placed_alive"))
	var target := Vector3i(x, 0, top)
	_main.set("hover_in_reach", true)
	player.call("set_tile_pos", Vector2(float(x) + 6.0, float(top + 1)))
	var slot_ok: bool = _select_hotbar_item(player, "dirt")
	_main.call("_place_at", target)
	_check(slot_ok and int(renown.get("placed_alive")) == placed_before + 1, "placing a block in the game counts toward building")
	var mined_before: float = float(renown.get("total_rp"))
	_main.call("_on_tile_broken", target, world.get_tile(target.x, 0, target.z))
	_check(_near(float(renown.get("total_rp")), mined_before), "mining that placed block in the game earns nothing")

	var depth_rp: float = float((renown.get("sources") as Dictionary).get("depth", 0.0))
	var surf: int = world.get_surface_z(x, 0)
	player.call("set_tile_pos", Vector2(float(x) + 0.5, float(surf - 60)))
	_main.call("_update_hud")
	_check(float((renown.get("sources") as Dictionary).get("depth", 0.0)) > depth_rp, "going 60 tiles down earns depth records")
	_check(_main.get_node_or_null("HUD") != null, "HUD still builds")

	# rank perks reach gameplay: mining speed and reach
	var mining: MiningController = _main.get("mining")
	mining.set_tool(null)
	var stone_cell := Vector3i(x, 0, surf - 20)
	var t_rank1: float = mining.break_time(stone_cell)
	var origin: Vector2 = player.position
	var far_cell := Vector3i(int(floor(origin.x / 16.0)) + 6, 0, player.get("current_z"))
	var reach_rank1: bool = mining.is_in_reach(far_cell, origin)
	renown.call("boss_defeated", "buried_king")
	renown.call("award", "debug", 1000000.0)
	_check(int(renown.call("rank_index")) == 6, "after the first boss Renown can climb to Emerald (rank 7)")
	_check(_near(mining.break_time(stone_cell), t_rank1 / 1.10), "rank perks mine 10%% faster by Emerald (%.3f -> %.3f s)" % [t_rank1, mining.break_time(stone_cell)])
	_check(not reach_rank1 and mining.is_in_reach(far_cell, origin), "the Crystal rank perk adds one tile of reach")


func _select_hotbar_item(player: Node2D, item_id: String) -> bool:
	var inv: Object = player.get("inventory")
	var count: int = maxi(int(inv.call("count_item", item_id)), 1)
	inv.call("remove_item", item_id, count)
	inv.call("set_slot", PlayerInventory.AREA_HOTBAR, 0, {"item_id": item_id, "count": count})
	inv.call("select_hotbar", 0)
	return inv.call("get_hotbar_selected") != null
