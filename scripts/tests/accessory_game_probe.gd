extends SceneTree

# Accessories pack — in-game probe. Run with
#   godot --headless --path . -s res://tests/accessory_game_probe.gd
#
# Boots the real game scene once (~45 s of world generation), then checks:
#   slots     PlayerAccessories rules (lineage, wings row, vanity, dye, armor vanity),
#             save round trip, a hand-edited duplicate is dropped and returned
#   stats     armor + accessory defense reach Health (the overwrite bug), max life,
#             conditional "when" blocks, flags, nothing written permanently
#   combat    damage stats, dodge, on-hit afflictions, procs never chain, life
#             steal, thorns, on-kill, second wind, boss immunity by wearing
#   flight    wings climb / glide / refill, glider, extra jumps, dash, low gravity,
#             liquid walking, the worn sprite and its trail
#   hazards   lava + lava charm, falls, breath
#   ui        the equipment grid, slot tints, click / right-click / refusal,
#             no pause, Escape routing, settings overlay (no scene change), UI scale
#   sources   chest roll is deterministic per chest, boss drops resolve
#
# Game classes are reached through load() and the live scene, never by class
# name: a -s script compiles before the autoload globals exist.

const LMB := MOUSE_BUTTON_LEFT
const RMB := MOUSE_BUTTON_RIGHT
const DT := 1.0 / 60.0

var _pass: int = 0
var _fail: int = 0
var main: Node = null
var player: Node2D = null
var acc: Node = null
var rt: Node = null
var flight: Node = null
var pc: Node2D = null
var health: Node = null
var combat: Node = null
var ui: Control = null


func _check(cond: bool, what: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", what)
	else:
		_fail += 1
		print("  FAIL  ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in range(30):
		await process_frame
	main = current_scene
	player = main.get("player")
	ui = main.get("inventory_ui")
	combat = root.get_node_or_null("Combat")
	_check(player != null and ui != null and combat != null, "game scene booted (player, sheet, Combat)")
	if player == null:
		quit(1)
		return
	acc = player.get_node_or_null("PlayerAccessories")
	rt = player.get_node_or_null("StatsRuntime")
	flight = player.get_node_or_null("PlayerFlight")
	pc = player.get_node_or_null("PlayerCombat")
	health = pc.get("health") if pc != null else null
	_check(acc != null and flight != null and rt != null and pc != null and health != null,
		"player has PlayerAccessories, PlayerFlight, StatsRuntime, PlayerCombat")
	_check(player.get_node_or_null("AccessoryTriggers") != null and player.get_node_or_null("WingVisual") != null,
		"player has AccessoryTriggers and WingVisual")
	player.set_meta("debug_god_mode", false)

	_slot_rules()
	_stats_checks()
	await _combat_checks()
	await _flight_checks()
	_hazard_checks()
	await _ui_checks()
	await _router_checks()
	await _scale_checks()
	_save_checks()
	_source_checks()

	print("accessory_game_probe: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _strip() -> void:
	acc.call("clear")
	var eq: Node = player.get_node_or_null("PlayerEquipment")
	if eq != null:
		eq.call("from_dict", {"equipped": {"head": "", "body": "", "legs": "", "feet": ""}})
	rt.set("buffs", [])
	rt.call("tick", 0.0)
	# flight flags are per physics frame; clear what the last frame left behind
	for f: String in ["flying", "gliding", "hovering", "rocketing", "clinging", "slow_falling"]:
		flight.set(f, false)


func _stat(id: String) -> float:
	return float((player.get("stats") as Object).call("value", id, 0.0))


# ------------------------------------------------------------ slots
func _slot_rules() -> void:
	_strip()
	_check(str(acc.call("can_place", "equip", "acc0", "surefoot_treads")) == "", "an accessory fits an accessory row")
	acc.call("place", "equip", "acc0", "surefoot_treads")
	var why: String = str(acc.call("can_place", "equip", "acc1", "surefoot_treads"))
	_check(why.begins_with("Already wearing"), "the same accessory twice is refused (%s)" % why)
	_check(acc.call("place", "equip", "acc1", "surefoot_treads") == null, "place() returns null when refused")
	why = str(acc.call("can_place", "equip", "acc1", "pathfinder_boots"))
	_check(not why.is_empty(), "a tinkered item next to one of its own parts is refused")
	_check(not str(acc.call("can_place", "equip", "acc1", "harpy_wings")).is_empty()
		and not str(acc.call("can_place", "equip", "wings", "surefoot_treads")).is_empty(), "wings only in the wing row, accessories only in accessory rows")
	_check(str(acc.call("can_place", "vanity", "acc1", "surefoot_treads")) == "", "vanity takes a copy of a worn accessory")
	_check(not str(acc.call("can_place", "dye", "acc1", "surefoot_treads")).is_empty()
		and str(acc.call("can_place", "dye", "wings", "crimson_dye")) == "", "dye column takes dyes only")
	_check(str(acc.call("can_place", "vanity", "head", "iron_helmet")) == ""
		and not str(acc.call("can_place", "vanity", "head", "iron_boots")).is_empty(), "armor vanity takes that row's armor only")
	acc.call("place", "vanity", "acc1", "crystal_heart")
	var ids: Array = acc.call("functional_ids")
	_check(ids.has("surefoot_treads") and not ids.has("crystal_heart"), "vanity items do nothing (not functional)")
	var saved: Dictionary = acc.call("to_dict")
	acc.call("clear")
	var dropped: Array = acc.call("from_dict", saved)
	_check(str(acc.call("get_item", "equip", "acc0")) == "surefoot_treads" and str(acc.call("get_item", "vanity", "acc1")) == "crystal_heart"
		and dropped.is_empty(), "to_dict / from_dict round trip")
	var hacked: Dictionary = {"slots": {"equip/acc0": "surefoot_treads", "equip/acc3": "surefoot_treads", "equip/acc4": "no_such_item"}}
	dropped = acc.call("from_dict", hacked)
	_check(dropped.size() == 2 and (acc.call("functional_ids") as Array).size() == 1, "a hand-edited save cannot stack a duplicate (dropped %s)" % str(dropped))
	_strip()


# ------------------------------------------------------------ stats
func _stats_checks() -> void:
	_strip()
	var base_def: int = int(health.get("defense"))
	var eq: Node = player.get_node_or_null("PlayerEquipment")
	eq.call("equip", "head", "iron_helmet")
	rt.call("tick", 0.0)
	var armor: int = int(eq.call("total_defense"))
	_check(armor > 0 and int(health.get("defense")) == base_def + armor, "armor defense reaches Health (%d + %d)" % [base_def, armor])
	for i in range(3):
		await_physics_safe()
	_check(int(health.get("defense")) == base_def + armor, "... and a stats tick no longer wipes it")
	acc.call("place", "equip", "acc0", "obsidian_sabatons")
	_check(int(health.get("defense")) == base_def + armor + 2, "an accessory's +2 defense adds on top")
	var life0: int = int(health.get("max_hp"))
	acc.call("place", "equip", "acc1", "crystal_heart")
	var want: int = int(round(_stat("max_life")))
	_check(int(health.get("max_hp")) == want and int(pc.get("max_hp")) == want and want > life0,
		"+30 max life reaches Health and PlayerCombat (%d -> %d, stats %d)" % [life0, int(health.get("max_hp")), want])
	acc.call("take", "equip", "acc1")
	_check(int(health.get("max_hp")) == life0 and int(health.get("hp")) <= life0, "taking it off puts max life back (and clamps life)")
	acc.call("place", "equip", "acc2", "iron_signet")
	_check(is_equal_approx(_stat("damage"), 1.04), "+4%% damage accessory -> damage %.2f" % _stat("damage"))
	acc.call("place", "equip", "acc3", "maw_bulwark")
	_check(_stat("knockback_taken") == 0.0, "immune_knockback flag beats the number")
	# conditional: only while the condition holds
	acc.call("place", "equip", "acc4", "sprinters_spats")
	var sets_off: Array = acc.call("modsets", {"sprinting": false})
	var sets_on: Array = acc.call("modsets", {"sprinting": true})
	_check(sets_on.size() == sets_off.size() + 1, "\"when\" block joins only while its condition holds")
	var eff: GDScript = load("res://scripts/entities/accessory_effects.gd")
	_check(bool(eff.call("condition", {"on_tile": ["ice"]}, {"on_tile": ["ice"]})) and not bool(eff.call("condition", {"night": true}, {})),
		"conditions: a stated match holds, missing information never fires")
	_strip()
	_check(int(health.get("defense")) == base_def and is_equal_approx(_stat("damage"), 1.0), "stripping everything restores the base numbers")
	# stats that had no reader before the pack
	var enemy_s: GDScript = load("res://scripts/combat/enemy.gd")
	var n0: float = float(enemy_s.call("notice", 480.0))
	acc.call("place", "equip", "acc0", "hush_veil")
	var n1: float = float(enemy_s.call("notice", 480.0))
	_check(n1 < n0 - 100.0, "hush veil: enemies notice you from %.0f px instead of %.0f" % [n1, n0])
	acc.call("place", "equip", "acc1", "mycelium_crown_ring")
	_check(is_equal_approx(_stat("minion_slots"), 2.0), "a minion-slot ring raises minion_slots to 2")
	_strip()


func await_physics_safe() -> void:
	rt.call("tick", DT)


# ------------------------------------------------------------ combat
func _slime() -> Node2D:
	var spawner: Node = main.get_node_or_null("EnemySpawner")
	if spawner == null:
		return null
	var before: Array = get_nodes_in_group_safe("enemies")
	spawner.call("spawn_slime", player.global_position + Vector2(40.0, -2.0))
	for e: Node in get_nodes_in_group_safe("enemies"):
		if not before.has(e):
			var s: Node2D = e as Node2D
			s.set_physics_process(false)
			return s
	return null


func get_nodes_in_group_safe(g: String) -> Array:
	return root.get_tree().get_nodes_in_group(g)


func _hit(target: Node2D, amount: int, weapon: String = "ember_blade") -> int:
	var info: RefCounted = load("res://scripts/combat/damage_info.gd").call("make", amount, 0, Vector2.ZERO, main.get("player_attack"))
	info.set("weapon_id", weapon)
	return int(combat.call("hit", target, info))


func _combat_checks() -> void:
	_strip()
	var rng: RandomNumberGenerator = combat.get("rng")
	rng.seed = 424242
	var s: Node2D = _slime()
	_check(s != null, "a slime to test on")
	if s == null:
		return
	var sh: Node = s.get("health")
	sh.set("max_hp", 100000)
	sh.set("hp", 100000)
	sh.set("defense", 0)
	var trig: Node = player.get_node_or_null("AccessoryTriggers")
	var d0: int = _hit(s, 100)
	acc.call("place", "equip", "acc0", "iron_signet")
	var d1: int = _hit(s, 100)
	_check(d1 > d0 or (d0 >= 200 and d1 >= 200), "a damage accessory raises dealt damage (%d -> %d)" % [d0, d1])
	_strip()
	# on-hit burn (magma stone, melee only)
	acc.call("place", "equip", "acc0", "magma_stone")
	for i in range(30):
		_hit(s, 5)
	var aff: Node = s.get_node_or_null("EnemyAffliction")
	_check(aff != null and bool(aff.call("has", "burn")), "magma stone sets a melee target burning (seeded Combat.roll)")
	var procs_before: int = (trig.get("events") as Array).size()
	var info: RefCounted = load("res://scripts/combat/damage_info.gd").call("make", 5, 0, Vector2.ZERO, aff)
	info.set("weapon_id", "acc:burn")
	combat.call("hit", s, info)
	_check((trig.get("events") as Array).size() == procs_before, "accessory damage never procs accessories again")
	var hp_before: int = int(sh.get("hp"))
	for i in range(130):
		aff.call("_physics_process", DT)
	_check(int(sh.get("hp")) < hp_before, "the burn ticks damage over time")
	_strip()
	# ranged hits do not proc a melee-only trigger
	for e: Node in s.get_children():
		if e.name == "EnemyAffliction":
			e.free()
	acc.call("place", "equip", "acc0", "magma_stone")
	for i in range(30):
		_hit(s, 5, "royal_shortbow")
	_check(s.get_node_or_null("EnemyAffliction") == null, "a melee-only trigger ignores ranged hits")
	_strip()
	# life steal
	acc.call("place", "equip", "acc0", "ghost_iron_choker")
	health.set("hp", 10)
	for i in range(10):
		_hit(s, 100)
	_check(int(health.get("hp")) > 10, "life steal heals on hit (hp %d)" % int(health.get("hp")))
	_strip()
	# thorns: a contact hit from the slime hurts the slime
	acc.call("place", "equip", "acc0", "bone_ward")
	health.set("hp", int(health.get("max_hp")))
	var shp: int = int(sh.get("hp"))
	health.set("_invuln_left", 0.0)
	var touch: RefCounted = load("res://scripts/combat/damage_info.gd").call("make", 20, 1, Vector2.ZERO, s)
	combat.call("hit", pc, touch)
	_check(int(sh.get("hp")) < shp, "thorns return part of a contact hit")
	_strip()
	# dodge: over many seeded hits some are dodged, most land
	rt.call("set_buff", "probe", {"add": {"dodge_chance": 0.4}}, 30.0)
	rt.call("tick", 0.0)
	var dodged: int = 0
	var landed: int = 0
	for i in range(40):
		health.set("_invuln_left", 0.0)
		health.set("hp", int(health.get("max_hp")))
		var hit_info: RefCounted = load("res://scripts/combat/damage_info.gd").call("make", 5, 1, Vector2.ZERO, s)
		if int(combat.call("hit", pc, hit_info)) == 0:
			dodged += 1
		else:
			landed += 1
	_check(dodged > 0 and landed > dodged, "dodge chance 40%%: %d dodged, %d landed" % [dodged, landed])
	_strip()
	# second wind
	acc.call("place", "equip", "acc0", "heart_of_vael")
	health.set("_invuln_left", 0.0)
	health.set("hp", 5)
	var big: RefCounted = load("res://scripts/combat/damage_info.gd").call("make", 9999, 1, Vector2.ZERO, s)
	combat.call("hit", pc, big)
	_check(not bool(health.get("dead")) and int(health.get("hp")) >= int(int(health.get("max_hp")) * 0.29), "second wind turns a killing blow into %d life" % int(health.get("hp")))
	health.set("_invuln_left", 0.0)
	big = load("res://scripts/combat/damage_info.gd").call("make", 9999, 1, Vector2.ZERO, s)
	_check(bool(trig.call("filter", pc, big)), "second wind is on cooldown after it fires")
	_strip()
	# on-kill heal
	acc.call("place", "equip", "acc0", "hearthfang")
	health.set("hp", 20)
	sh.set("hp", 1)
	_hit(s, 50)
	await process_frame
	_check(int(health.get("hp")) >= 26, "on-kill heal (+6) when the slime dies (hp %d)" % int(health.get("hp")))
	_strip()
	# boss immunity: worn, not carried
	var bosses: Node = root.get_node_or_null("Bosses")
	var inv: Object = player.get("inventory")
	inv.call("add_item", "honey_locket", 1)
	_check(not bool(bosses.call("player_immune", "venom")), "carrying a boss trinket no longer blocks its effects")
	acc.call("place", "equip", "acc0", "honey_locket")
	_check(bool(bosses.call("player_immune", "venom")) and bool(bosses.call("player_immune", "honeyed")), "wearing it does")
	inv.call("remove_item", "honey_locket", 1)
	_strip()
	health.set("hp", int(health.get("max_hp")))


# ------------------------------------------------------------ flight
func _air(tiles: float) -> void:
	player.position = player.position + Vector2(0.0, -tiles * 16.0)
	player.set("_on_floor", false)
	player.set("velocity", Vector2.ZERO)


func _flight_checks() -> void:
	_strip()
	player.set_physics_process(false)
	var start: Vector2 = player.position
	acc.call("place", "equip", "wings", "harpy_wings")
	rt.call("tick", 0.0)
	# land once to fill the wings
	player.set("_on_floor", true)
	for i in range(40):
		flight.call("vertical", DT, false)
	var fmax: float = float(flight.get("flight_max"))
	_check(is_equal_approx(fmax, 1.6) and is_equal_approx(float(flight.get("flight_left")), fmax), "landing fills the wings (%.2fs)" % fmax)
	acc.call("take", "equip", "wings")
	flight.call("vertical", DT, false)
	acc.call("place", "equip", "wings", "harpy_wings")
	_air(3.0)
	flight.call("vertical", DT, false)
	_check(is_equal_approx(float(flight.get("flight_left")), 1.6), "newly worn wings start full")
	player.set("_on_floor", true)
	_air(30.0)
	Input.action_press("jump")
	for i in range(20):
		flight.call("vertical", DT, false)
	var v: Vector2 = player.get("velocity")
	_check(bool(flight.get("flying")) and v.y < -150.0, "holding jump climbs (vy %.0f)" % v.y)
	_check(float(flight.get("flight_left")) < fmax - 0.3, "the climb spends flight time")
	for i in range(200):
		flight.call("vertical", DT, false)
	player.set("velocity", Vector2(0.0, 600.0))
	flight.call("vertical", DT, false)
	v = player.get("velocity")
	_check(bool(flight.get("gliding")) and v.y <= 110.0 + 0.01, "spent wings glide (fall capped at %.0f)" % v.y)
	_check(bool(flight.call("breaks_fall")), "gliding breaks fall damage")
	Input.action_release("jump")
	# flight_time stat scales the climb
	rt.call("set_buff", "probe", {"pct": {"flight_time": 0.5}}, 30.0)
	rt.call("tick", 0.0)
	_check(is_equal_approx(float((flight.call("wing") as Dictionary)["time"]), 2.4), "flight_time +50% -> 2.4 s")
	rt.set("buffs", [])
	rt.call("tick", 0.0)
	# glider: no climb, glide only
	acc.call("place", "equip", "wings", "broadleaf_glider")
	player.set("_on_floor", true)
	flight.call("vertical", DT, false)
	_air(10.0)
	Input.action_press("jump")
	player.set("velocity", Vector2(0.0, 500.0))
	flight.call("vertical", DT, false)
	v = player.get("velocity")
	_check(not bool(flight.get("flying")) and is_equal_approx(v.y, 90.0), "a glider never climbs and caps the fall at 90")
	Input.action_release("jump")
	_check(float(flight.call("air_speed_mult")) > 1.1, "wings speed up air movement (x%.2f)" % float(flight.call("air_speed_mult")))
	acc.call("take", "equip", "wings")
	# extra jump
	acc.call("place", "equip", "acc0", "bottled_gust")
	player.set("_on_floor", true)
	flight.call("vertical", DT, false)
	_air(10.0)
	player.set("velocity", Vector2(0.0, 200.0))
	Input.action_press("jump")
	flight.call("vertical", DT, false)
	Input.action_release("jump")
	v = player.get("velocity")
	_check(v.y < -200.0 and int(flight.get("jumps_left")) == 0, "a mid-air press uses the extra jump (vy %.0f)" % v.y)
	Input.action_press("jump")
	player.set("velocity", Vector2(0.0, 200.0))
	await process_frame
	Input.action_release("jump")
	Input.action_press("jump")
	flight.call("vertical", DT, false)
	Input.action_release("jump")
	_check((player.get("velocity") as Vector2).y > 0.0, "no second extra jump before landing")
	_strip()
	# dash: the accessory replaces the roll's numbers
	acc.call("place", "equip", "acc0", "shadow_tabi")
	var motion: GDScript = load("res://scripts/entities/player_motion.gd")
	_check(is_equal_approx(float((motion.call("dash_params", player) as Dictionary).get("distance", 0.0)), 112.0), "dash accessory: 112 px roll")
	_strip()
	# low gravity / slow fall / liquid walking
	acc.call("place", "equip", "acc0", "gravity_lens")
	Input.action_press("jump")
	_check(is_equal_approx(float(flight.call("gravity_mult")), 0.55), "gravity lens: 55% gravity while jump is held")
	Input.action_release("jump")
	_check(is_equal_approx(float(flight.call("gravity_mult")), 1.0), "... and 100% when released")
	acc.call("place", "equip", "acc1", "skimmer_boots")
	var consts: GDScript = load("res://scripts/core/constants.gd")
	_check(bool(flight.call("liquid_floor", int(consts.get("T_WATER")))) and not bool(flight.call("liquid_floor", int(consts.get("T_LAVA")))),
		"water walking holds water, not lava")
	_strip()
	_check(not bool(flight.call("liquid_floor", int(consts.get("T_WATER")))), "no water walking without the boots")
	# the worn sprite
	acc.call("place", "equip", "wings", "harpy_wings")
	await process_frame
	await process_frame
	var wv: Node = _find_named(player, "WingVisual")
	var spr: Sprite2D = wv.get("sprite") if wv != null else null
	_check(wv != null and (wv as CanvasItem).visible and spr != null and spr.texture != null, "worn wings are drawn")
	_check(spr != null and spr.texture != null and spr.texture.get_width() == 160 and spr.texture.get_height() == 40, "wing sheet is 160x40 (furled, up, mid, down)")
	# the flap cycle: fly for a while and collect the frames shown
	player.set_physics_process(true)
	_air(12.0)
	Input.action_press("jump")
	var seen: Dictionary = {}
	var climbing: int = 0
	for i in range(40):
		await physics_frame
		await process_frame
		seen[int(wv.get("frame_index"))] = true
		if bool(flight.get("flying")):
			climbing += 1
	Input.action_release("jump")
	player.set_physics_process(false)
	_check(seen.has(1) and seen.has(2) and seen.has(3), "flying flaps the wings through up / mid / down frames %s" % str(seen.keys()))
	_check(climbing >= 25, "the climb is continuous once started (%d of 40 frames flying)" % climbing)
	acc.call("place", "vanity", "wings", "phoenix_wings")
	acc.call("place", "dye", "wings", "sapphire_dye")
	await process_frame
	_check(str(acc.call("visual_wing")) == "phoenix_wings" and spr.texture != null and spr.texture.resource_path.ends_with("phoenix_wings.png"), "vanity wings replace the look")
	_check(spr.modulate != Color.WHITE, "a dye tints the wings")
	_strip()
	player.position = start
	player.set("velocity", Vector2.ZERO)
	player.set_physics_process(true)


func _find_named(n: Node, nm: String) -> Node:
	if n.name == nm:
		return n
	for c: Node in n.get_children():
		var f: Node = _find_named(c, nm)
		if f != null:
			return f
	return null


# ------------------------------------------------------------ hazards
func _hazard_checks() -> void:
	_strip()
	var v: Dictionary = (player.get("stats") as Object).get("values")
	health.set("hp", int(health.get("max_hp")))
	var ctx: Dictionary = rt.get("ctx")
	ctx["in_lava"] = true
	rt.set("ctx", ctx)
	rt.call("_lava", v, 1.0)
	_check(int(health.get("hp")) <= int(health.get("max_hp")) - 24, "lava burns 25/s without protection")
	acc.call("place", "equip", "acc0", "emberheart_locket")
	rt.call("tick", 0.0)
	rt.set("lava_charm_left", 7.0)
	ctx = rt.get("ctx")
	ctx["in_lava"] = true
	rt.set("ctx", ctx)
	var hp1: int = int(health.get("hp"))
	rt.call("_lava", v, 1.0)
	_check(int(health.get("hp")) == hp1 and float(rt.get("lava_charm_left")) < 7.0, "the lava charm spends its seconds instead")
	_strip()
	# falls: 30 tiles -> damage; with no_fall_damage -> none
	health.set("hp", int(health.get("max_hp")))
	rt.set("_was_floor", false)
	rt.set("_fall_top", player.position.y - 30.0 * 16.0)
	player.set("_on_floor", true)
	player.set("velocity", Vector2(0.0, 400.0))
	rt.set("ctx", {})
	rt.call("_fall", v)
	var lost: int = int(health.get("max_hp")) - int(health.get("hp"))
	_check(lost == 96, "a 30-tile fall costs (30 - 14) x 6 = 96 (lost %d)" % lost)
	acc.call("place", "equip", "acc0", "iron_horseshoe")
	rt.call("tick", 0.0)
	var v2: Dictionary = (player.get("stats") as Object).get("values")
	health.set("hp", int(health.get("max_hp")))
	health.set("_invuln_left", 0.0)
	rt.set("_was_floor", false)
	rt.set("_fall_top", player.position.y - 30.0 * 16.0)
	player.set("velocity", Vector2(0.0, 400.0))
	rt.set("ctx", {})
	rt.call("_fall", v2)
	_check(int(health.get("hp")) == int(health.get("max_hp")), "the horseshoe (no_fall_damage) takes nothing")
	_strip()
	# breath
	rt.set("breath_left", 12.0)
	rt.set("ctx", {"head_in_water": true})
	rt.call("_breath", v, 5.0)
	_check(is_equal_approx(float(rt.get("breath_left")), 7.0), "breath runs down underwater (12 -> 7)")
	acc.call("place", "equip", "acc0", "gill_charm")
	rt.call("tick", 0.0)
	rt.set("ctx", {"head_in_water": true})
	rt.call("_breath", (player.get("stats") as Object).get("values"), 5.0)
	_check(float(rt.get("breath_left")) > 7.0, "the gill charm breathes water")
	_strip()
	health.set("hp", int(health.get("max_hp")))


# ------------------------------------------------------------ inventory sheet
func _ui_checks() -> void:
	_strip()
	ui.call("open")
	await process_frame
	_check(not paused, "opening the inventory does not pause the game")
	await process_frame
	await process_frame
	var attack: Node = main.get("player_attack")
	_check(bool(attack.get("ui_blocking")), "attacks are blocked while the sheet is open")
	var cells: Dictionary = ui.get("_acc_cells")
	var equip_cells: Array = ui.get("_equip_cells")
	_check(cells.size() == 29 and equip_cells.size() == 4, "equipment grid: 4 armor + 29 accessory / vanity / dye cells")
	var dye0: Control = cells["dye/acc0"]
	var van0: Control = cells["vanity/acc0"]
	var eq0: Control = cells["equip/acc0"]
	_check(dye0.global_position.x < van0.global_position.x and van0.global_position.x < eq0.global_position.x, "columns run Dye | Vanity | Equip")
	var wing: Control = cells["equip/wings"]
	var screen: Vector2 = (ui as Control).size
	_check(wing.get_global_rect().end.y <= screen.y - 20.0, "the wing row fits on a 720 px screen")
	var settings_btn: Control = ui.get("_settings_button")
	var block: Control = ui.get("_equip_block")
	_check(not settings_btn.get_global_rect().intersects(block.get_global_rect()), "Settings never sits under the equipment grid")
	var tints: Array = []
	var theme_s: GDScript = load("res://scripts/ui/ui_theme.gd")
	for k: String in ["SLOT_TINT_STORAGE", "SLOT_TINT_HOTBAR", "SLOT_TINT_ARMOR", "SLOT_TINT_ACCESSORY", "SLOT_TINT_VANITY", "SLOT_TINT_DYE", "SLOT_TINT_TRASH"]:
		var c: Color = theme_s.get(k)
		if not tints.has(c):
			tints.append(c)
	_check(tints.size() == 7, "seven distinct slot tints (storage, hotbar, armor, accessory, vanity, dye, trash)")
	var hot: Control = (ui.get("_hot_cells") as Array)[0]
	_check(Color(hot.get("tint")) == theme_s.get("SLOT_TINT_HOTBAR") and Color(eq0.get("tint")) == theme_s.get("SLOT_TINT_ACCESSORY")
		and Color(van0.get("tint")) == theme_s.get("SLOT_TINT_VANITY") and Color(dye0.get("tint")) == theme_s.get("SLOT_TINT_DYE"), "each slot uses its type's tint")
	# click to equip
	var inv: Object = player.get("inventory")
	for i in range(40):
		inv.call("set_slot", 0, i, null)
	inv.call("set_slot", 0, 0, {"item_id": "surefoot_treads", "count": 1})
	inv.call("set_slot", 0, 1, {"item_id": "surefoot_treads", "count": 1})
	inv.call("set_slot", 0, 2, {"item_id": "harpy_wings", "count": 1})
	ui.call("refresh")
	var grid: Array = ui.get("_grid_cells")
	ui.call("_on_cell_pressed", grid[0], LMB)
	ui.call("_on_cell_pressed", eq0, LMB)
	_check(str(acc.call("get_item", "equip", "acc0")) == "surefoot_treads" and not bool(ui.call("has_held")), "click a held accessory into an accessory slot")
	ui.call("_on_cell_pressed", grid[1], LMB)
	ui.call("_on_cell_pressed", cells["equip/acc1"], LMB)
	_check(bool(ui.call("has_held")) and str(acc.call("get_item", "equip", "acc1")) == "", "a duplicate stays on the cursor")
	var tip: Control = ui.get("_tooltip")
	_check(tip.visible and str((ui.get("_tooltip_desc") as Label).text).begins_with("Already wearing"), "... and the tooltip says why")
	ui.call("cancel_held")
	_check(int(inv.call("count_item", "surefoot_treads")) == 1, "cancel puts it back in the bag")
	ui.call("_on_cell_pressed", grid[2], RMB)
	_check(str(acc.call("get_item", "equip", "wings")) == "harpy_wings" and int(inv.call("count_item", "harpy_wings")) == 0, "right click in the bag equips wings")
	ui.call("_on_cell_pressed", cells["equip/wings"], RMB)
	_check(str(acc.call("get_item", "equip", "wings")) == "" and int(inv.call("count_item", "harpy_wings")) == 1, "right click on the slot takes them off")
	ui.call("_on_cell_pressed", eq0, LMB)
	_check(bool(ui.call("has_held")) and str(acc.call("get_item", "equip", "acc0")) == "", "click lifts a worn accessory")
	ui.call("cancel_held")
	_check(str(acc.call("get_item", "equip", "acc0")) == "surefoot_treads", "cancel puts it back on")
	ui.call("close")
	await process_frame
	await process_frame
	_check(not bool(attack.get("ui_blocking")) or not bool(root.get_node("Bosses").call("player_can_attack")), "attacks come back when the sheet closes")
	_strip()


# ------------------------------------------------------------ Escape routing
func _router_checks() -> void:
	var router: Node = main.get("ui_router")
	_check(router != null and router.get_index() == 0, "UIRouter is main's first child")
	ui.call("open")
	_check(str(router.call("escape")) == "inventory" and not ui.visible and not paused, "Escape closes the inventory first, no pause")
	_check(str(router.call("escape")) == "opened_pause" and paused, "Escape again opens the pause menu and pauses")
	router.call("toggle_inventory")
	_check(not ui.visible, "the inventory key does nothing while paused")
	var scene_before: Node = current_scene
	(router.get("pause_menu") as Node).emit_signal("settings_pressed")
	await process_frame
	var overlay: Control = router.get("settings_overlay")
	_check(overlay != null and current_scene == scene_before and paused, "Settings opens over the paused world (no scene change)")
	_check(overlay != null and overlay.find_child("UIScaleSlider", true, false) != null, "the settings overlay has the UI scale slider")
	if overlay != null:
		overlay.call("_on_back_pressed")
	await process_frame
	_check(router.get("settings_overlay") == null and (router.get("pause_menu") as Control).visible and current_scene == scene_before,
		"Back closes the overlay into the pause menu, same world")
	_check(str(router.call("escape")) == "pause" and not paused, "Escape closes the pause menu and unpauses")


# ------------------------------------------------------------ UI scale
func _scale_checks() -> void:
	var rootc: Control = main.get("ui_root")
	var layer: CanvasLayer = rootc.get_parent() as CanvasLayer
	rootc.call("apply_ui_scale", 1.25)
	await process_frame
	var vp: Vector2 = rootc.get_viewport_rect().size
	_check(is_equal_approx(layer.scale.x, 1.25) and rootc.size.is_equal_approx(vp / 1.25), "UI scale 125%: layer scaled, root = viewport / 1.25")
	ui.call("open")
	await process_frame
	var eq: Control = (ui.get("_equip_cells") as Array)[0]
	var right: float = eq.get_global_rect().end.x
	var wing: Control = (ui.get("_acc_cells") as Dictionary)["equip/wings"]
	_check(absf(rootc.size.x - right - 20.0) < 1.0, "the equipment grid still hugs the right edge")
	_check(wing.get_global_rect().end.y <= rootc.size.y - 20.0, "... and shrinks to keep the wing row on screen")
	ui.call("close")
	rootc.call("apply_ui_scale", 1.0)
	var ib: Node = root.get_node("InputBindings")
	var settings: Dictionary = ib.get("_settings")
	var had: Variant = settings.get("ui_scale", null)
	settings["ui_scale"] = 9.0
	var theme_s: GDScript = load("res://scripts/ui/ui_theme.gd")
	_check(is_equal_approx(float(theme_s.call("ui_scale")), 1.5), "a saved scale is clamped to 150%")
	if had == null:
		settings.erase("ui_scale")
	else:
		settings["ui_scale"] = had


# ------------------------------------------------------------ save
func _save_checks() -> void:
	_strip()
	acc.call("place", "equip", "acc0", "crystal_heart")
	acc.call("place", "equip", "wings", "harpy_wings")
	acc.call("place", "dye", "wings", "crimson_dye")
	var sm: GDScript = load("res://scripts/core/save_manager.gd")
	var data: Dictionary = sm.call("build_world_data", main)
	_check(data.has("accessories") and int(data.get("format_version", 0)) == 1, "the save has an accessories block, FORMAT_VERSION still 1")
	var hp_saved: int = int(health.get("max_hp"))
	(data["player"] as Dictionary)["hp"] = hp_saved
	_strip()
	sm.call("apply_player_state", main, data)
	_check(str(acc.call("get_item", "equip", "wings")) == "harpy_wings" and str(acc.call("get_item", "dye", "wings")) == "crimson_dye",
		"loading restores accessories, wings and dyes")
	_check(int(health.get("hp")) == hp_saved, "saved life above the base max survives the load (%d)" % int(health.get("hp")))
	data.erase("accessories")
	sm.call("apply_player_state", main, data)
	_check((acc.call("functional_ids") as Array).is_empty() and str(acc.call("get_item", "dye", "wings")) == "",
		"an old save without the block loads with nothing equipped")
	_strip()
	health.set("hp", int(health.get("max_hp")))


# ------------------------------------------------------------ sources
func _source_checks() -> void:
	var cat: GDScript = load("res://scripts/items/accessory_catalog.gd")
	var state: Array = [12345]
	var lcg := func() -> float:
		state[0] = (int(state[0]) * 1103515245 + 12345) & 0x7fffffff
		return float(state[0]) / 2147483648.0
	var picks: Array = []
	for i in range(200):
		var id: String = cat.call("chest_roll", 900.0, lcg)
		if not id.is_empty():
			picks.append(id)
	var pool: Array = cat.call("chest_pool", "crystal")
	var ok: bool = not picks.is_empty()
	for p: Variant in picks:
		var found: bool = false
		for e: Variant in pool:
			if str((e as Dictionary)["id"]) == str(p):
				found = true
		ok = ok and found
	_check(ok and picks.size() > 20 and picks.size() < 70, "crystal-band chests: %d of 200 hold an accessory from the band pool" % picks.size())
	state[0] = 777
	var a: String = cat.call("chest_roll", 900.0, lcg)
	state[0] = 777
	var b: String = cat.call("chest_roll", 900.0, lcg)
	_check(a == b, "the same chest seed always rolls the same accessory")
	var drops: Array = cat.call("boss_drops", "hive_mother")
	_check(drops.size() >= 2, "the hive mother drops pack items (%s)" % str(drops))
