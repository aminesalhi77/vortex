extends SceneTree

# Gameplay regression suite: boots the real game scene and checks the survival
# loop rules — menu seed, tree chopping, tool tiers and speed, block placing.
# Run headless: godot --headless -s res://tests/gameplay_probe.gd
# Exits non-zero if any check fails.

const TEST_SEED := 424242

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0


func _initialize() -> void:
	# Pretend the player came through the world-create menu with this seed.
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {"name": "Test", "seed_text": str(TEST_SEED), "seed_value": TEST_SEED})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	# Let the scene settle (chunks, trees) before poking at it.
	if _frame == 10:
		_run()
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


func _run() -> void:
	_main.set_process(false)	# stop the mouse from overwriting hover_cell
	var world: WorldData = _main.get("world")
	# Untyped: VortexPlayer depends on the InputBindings autoload, which a -s
	# script cannot see at compile time.
	var player: Node2D = _main.get("player")
	var mining: MiningController = _main.get("mining")
	var trees: TreeLayer = _main.get("tree_layer")
	var inv: PlayerInventory = player.get("inventory")

	# --- Seed from the menu ---
	_check(world.seed_value == TEST_SEED, "world uses the seed chosen in the menu (%d)" % world.seed_value)

	# --- Tree chopping gives wood ---
	var tree_key: Variant = null
	for key_v: Variant in trees.spawned.keys():
		var k: Vector2i = key_v
		if int(trees.spawned_kind.get(k, -1)) == TreeLayer.Kind.OAK or int(trees.spawned_kind.get(k, -1)) == TreeLayer.Kind.PINE:
			tree_key = k
			break
	_check(tree_key != null, "a surface tree spawned near the player")
	if tree_key != null:
		var k: Vector2i = tree_key
		var support: int = int(trees.spawned_support_z[k])
		var cell := Vector3i(k.x, 0, support + 1)
		player.call("set_tile_pos", Vector2(float(k.x) + 0.5, float(support)))
		mining.player_position = player.position
		mining.set_tool(null)
		_check(trees.has_tree_at(cell.x, cell.z), "the cell above the tree's ground is choppable")
		var t_hand: float = mining.break_time(cell)
		var broke: bool = false
		for i in 60:
			if mining.update(0.1, cell, true):
				broke = true
				break
		_check(broke, "holding LMB on a tree chops it (%.1fs by hand)" % t_hand)
		_check(not trees.has_tree_at(cell.x, cell.z), "the chopped tree is gone")
		_check(world.is_tree_felled(k.x, 0), "the felled tree is remembered (will not grow back)")
		var wood_drop: bool = false
		for c in (_main.get("entities_root") as Node).get_children():
			# Untyped for the same reason: DroppedItem references VortexPlayer.
			if str(c.get("item_id")) == "wood" and int(c.get("count")) >= 2:
				wood_drop = true
		_check(wood_drop, "the tree dropped 2+ wood")
		inv.add_item("wooden_axe", 1)
		_select(inv, "wooden_axe")
		mining.set_tool(ItemRegistry.get_item("wooden_axe"))
		var t_axe: float = mining.break_time(cell)
		_check(t_axe < t_hand, "an axe chops faster than the hand (%.1fs vs %.1fs)" % [t_axe, t_hand])

	# --- Tool tiers ---
	# The tier rules are a mining question, not a generation one, so the probe
	# puts its own gold block in solid ground. Where gold generates (520-1,040
	# deep since task 14a) is checked by worldgen_probe W18-W19.
	# Task 14 gates ores behind bosses (gold wakes when the Rotmother falls).
	# This section tests tool tiers, so every boss counts as beaten here.
	var bosses: Node = root.get_node_or_null("Bosses")
	if bosses != null:
		bosses.set("test_mode", true)
		bosses.call("debug_defeat_all")
	var gx := 40
	var gz: int = world.get_surface_z(gx, 0) - 6
	world.dig(gx, 0, gz)
	world.place(gx, 0, gz, Constants.T_GOLD)
	var ore_cell: Variant = Vector3i(gx, 0, gz) if world.get_tile(gx, 0, gz) == Constants.T_GOLD else null
	_check(ore_cell != null, "a gold ore block sits in the ground")
	if ore_cell != null:
		var oc: Vector3i = ore_cell
		player.call("set_tile_pos", Vector2(float(oc.x) + 0.5, float(oc.z + 1)))
		mining.player_position = player.position
		mining.set_tool(null)
		mining.update(0.0, oc, true)
		_check(not mining.blocked_reason.is_empty(), "hand cannot mine gold: \"%s\"" % mining.blocked_reason)
		mining.set_tool(ItemRegistry.get_item("wooden_pickaxe"))
		mining.update(0.0, oc, true)
		_check(not mining.blocked_reason.is_empty(), "wooden pickaxe cannot mine gold either")
		# Pickaxe chain (task 14a, decision D3): an ore needs the pickaxe one tier
		# below the one it makes, so gold (-> gold pickaxe, tier 4) needs iron (3).
		mining.set_tool(ItemRegistry.get_item("copper_pickaxe"))
		mining.update(0.0, oc, true)
		_check(not mining.blocked_reason.is_empty(), "copper pickaxe cannot mine gold")
		mining.set_tool(ItemRegistry.get_item("iron_pickaxe"))
		mining.update(0.0, oc, true)
		_check(mining.blocked_reason.is_empty(), "iron pickaxe can mine gold")
		var fast: float = mining.break_time(oc)
		mining.set_tool(ItemRegistry.get_item("gold_pickaxe"))
		_check(mining.break_time(oc) < fast, "a better pickaxe mines faster")

	# --- Placing blocks from the hotbar ---
	var spawn: Vector3i = world.find_spawn()
	var ground: int = world.get_top_solid_z(spawn.x, 0)
	player.call("set_tile_pos", Vector2(float(spawn.x) + 0.5, float(ground)))
	_main.set("hover_in_reach", true)
	inv.add_item("dirt", 5)
	_select(inv, "dirt")
	var before: int = inv.count_item("dirt")

	var inside := Vector3i(spawn.x, 0, ground + 1)
	_main.call("_place_at", inside)
	_check(world.get_tile(inside.x, 0, inside.z) == Constants.T_AIR, "cannot place a block inside the player")

	var floating := Vector3i(spawn.x + 2, 0, ground + 6)
	_main.call("_place_at", floating)
	_check(world.get_tile(floating.x, 0, floating.z) == Constants.T_AIR, "cannot place a block floating in mid-air")

	var target := Vector3i(spawn.x + 3, 0, world.get_top_solid_z(spawn.x + 3, 0) + 1)
	_main.call("_place_at", target)
	_check(world.get_tile(target.x, 0, target.z) == Constants.T_DIRT, "placing on the ground works")
	_check(inv.count_item("dirt") == before - 1, "placing uses one block from the inventory")

	_main.set("hover_in_reach", false)
	var far := Vector3i(target.x, 0, target.z + 1)
	_main.call("_place_at", far)
	_check(world.get_tile(far.x, 0, far.z) == Constants.T_AIR, "cannot place out of reach")

	_main.set("hover_in_reach", true)
	_select(inv, "")
	var empty_hand := Vector3i(target.x, 0, target.z + 1)
	_main.call("_place_at", empty_hand)
	_check(world.get_tile(empty_hand.x, 0, empty_hand.z) == Constants.T_AIR, "an empty hand places nothing")

	# --- Crafted blocks are placeable and drop themselves ---
	inv.add_item("planks", 8)
	_select(inv, "planks")
	var wall := Vector3i(target.x + 1, 0, world.get_top_solid_z(target.x + 1, 0) + 1)
	_main.call("_place_at", wall)
	_check(world.get_tile(wall.x, 0, wall.z) == Constants.T_PLANKS, "planks from the hotbar place T_PLANKS")

	inv.add_item("stone_brick", 8)
	_select(inv, "stone_brick")
	var brick := Vector3i(wall.x, 0, world.get_top_solid_z(wall.x, 0) + 1)
	_main.call("_place_at", brick)
	_check(world.get_tile(brick.x, 0, brick.z) == Constants.T_STONE_BRICK,
		"stone_brick from the hotbar places T_STONE_BRICK")

	player.call("set_tile_pos", Vector2(float(brick.x) + 0.5, float(brick.z) + 1.0))
	mining.player_position = player.position
	mining.set_tool(ItemRegistry.get_item("iron_pickaxe"))
	for i in 60:
		if mining.update(0.2, brick, true):
			break
	_check(world.get_tile(brick.x, 0, brick.z) == Constants.T_AIR, "T_STONE_BRICK can be mined back out")
	var brick_drop: bool = false
	for c in (_main.get("entities_root") as Node).get_children():
		if str(c.get("item_id")) == "stone_brick" and int(c.get("count")) >= 1:
			brick_drop = true
	_check(brick_drop, "mining T_STONE_BRICK drops stone_brick")

	# --- Dark stone is worth mining ---
	var dark_recipe: Recipe = RecipeRegistry.get_recipe("stone_brick_from_dark_stone")
	_check(dark_recipe != null, "the dark stone -> stone_brick recipe exists")
	if dark_recipe != null:
		inv.add_item("dark_stone", 1)
		_check(RecipeRegistry.can_craft(dark_recipe, inv), "1 dark_stone crafts 4 stone_brick by hand")
	_check(RecipeRegistry.get_recipe("stone_brick_from_deep_stone") != null,
		"the deep stone -> stone_brick recipe exists")
	_check(RecipeRegistry.get_recipe("furnace_from_dark_stone") != null,
		"the dark stone -> furnace recipe exists")


# Puts `item_id` in hotbar slot 0 and selects it ("" = select an empty slot).
func _select(inv: PlayerInventory, item_id: String) -> void:
	if item_id.is_empty():
		for i in PlayerInventory.HOTBAR_SIZE:
			if inv.get_slot(PlayerInventory.AREA_HOTBAR, i) == null:
				inv.select_hotbar(i)
				return
		inv.set_slot(PlayerInventory.AREA_HOTBAR, 9, null)
		inv.select_hotbar(9)
		return
	var count: int = maxi(inv.count_item(item_id), 1)
	inv.remove_item(item_id, count)
	inv.set_slot(PlayerInventory.AREA_HOTBAR, 0, {"item_id": item_id, "count": count})
	inv.select_hotbar(0)
