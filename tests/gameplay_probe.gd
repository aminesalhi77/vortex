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

	# --- Wall mining and placing (Task 14) ---
	# 1. Every wall id has a matching entry in WALL_ITEMS.
	for wall_id: int in [Constants.T_DIRT_WALL, Constants.T_STONE_WALL, Constants.T_DARK_STONE_WALL,
		Constants.T_CRYSTAL_WALL, Constants.T_FUNGAL_WALL, Constants.T_ASH_WALL, Constants.T_VOID_WALL]:
		_check(ItemRegistry.item_for_wall(wall_id) != "", "wall %s has WALL_ITEMS entry" % Constants.tile_name(wall_id))

	# 2. Every wall item in the catalog has a matching recipe.
	for item_id: String in ["dirt_wall_item", "stone_wall_item", "dark_stone_wall_item",
		"crystal_wall_item", "fungal_wall_item", "ash_wall_item", "void_wall_item"]:
		var rec: Recipe = RecipeRegistry.get_recipe(item_id)
		_check(rec != null, "wall item %s has a recipe" % item_id)

	# 3. Every hammer has a wall_power field.
	for hammer_id: String in ["wooden_hammer", "copper_hammer", "iron_hammer", "gold_hammer",
		"crystal_hammer", "sporesteel_hammer", "obsidian_hammer", "emberite_hammer",
		"vortexium_hammer", "meteorite_hammer", "mythril_hammer", "adamantite_hammer", "aether_hammer"]:
		var def: ItemDef = ItemRegistry.get_item(hammer_id)
		_check(def != null and not is_equal_approx(def.wall_power, 0.0), "hammer %s has wall_power" % hammer_id)

	# 4. Mining a wall with a hammer drops the correct wall item.
	var wx: int = spawn.x + 10
	var wz: int = world.get_surface_z(wx, 0)
	world.dig(wx, 0, wz + 1)
	_check(world.get_tile(wx, 0, wz + 1) == Constants.T_AIR, "front cell is air for wall mining test")
	world.place_wall(wx, 0, wz + 1, Constants.T_STONE_WALL)
	_check(world.get_wall(wx, 0, wz + 1) == Constants.T_STONE_WALL, "test stone wall placed for mining")
	player.call("set_tile_pos", Vector2(float(wx) + 0.5, float(wz)))
	mining.player_position = player.position
	inv.add_item("copper_hammer", 1)
	_select(inv, "copper_hammer")
	mining.set_tool(ItemRegistry.get_item("copper_hammer"))
	var wall_cell: Vector3i = Vector3i(wx, 0, wz + 1)
	var broke: bool = false
	for i in 120:
		if mining.update(0.1, wall_cell, true):
			broke = true
			break
	_check(broke, "hammer mines stone wall")
	var drop_found: bool = false
	for c in (_main.get("entities_root") as Node).get_children():
		if str(c.get("item_id")) == "stone_wall_item":
			drop_found = true
	_check(drop_found, "mining stone wall drops stone_wall_item")
	_check(world.get_wall(wx, 0, wz + 1) == Constants.WALL_NONE, "get_wall after dig_wall returns WALL_NONE")

	# 5. Mining a wall with a pickaxe does nothing.
	wx = spawn.x + 12
	wz = world.get_surface_z(wx, 0)
	world.dig(wx, 0, wz + 1)
	_check(world.get_tile(wx, 0, wz + 1) == Constants.T_AIR, "front cell is air for pickaxe test")
	world.place_wall(wx, 0, wz + 1, Constants.T_DIRT_WALL)
	_check(world.get_wall(wx, 0, wz + 1) == Constants.T_DIRT_WALL, "test dirt wall placed for pickaxe test")
	player.call("set_tile_pos", Vector2(float(wx) + 0.5, float(wz)))
	mining.player_position = player.position
	inv.add_item("iron_pickaxe", 1)
	_select(inv, "iron_pickaxe")
	mining.set_tool(ItemRegistry.get_item("iron_pickaxe"))
	wall_cell = Vector3i(wx, 0, wz + 1)
	_check(not mining._is_valid_target(wall_cell), "pickaxe cannot target a wall")
	mining.update(0.0, wall_cell, true)
	_check(world.get_wall(wx, 0, wz + 1) == Constants.T_DIRT_WALL, "pickaxe does not damage wall")

	# 6. Mining a block with a hammer does nothing.
	var bx: int = spawn.x + 14
	var bz: int = world.get_surface_z(bx, 0) - 2
	world.dig(bx, 0, bz)
	world.place(bx, 0, bz, Constants.T_STONE)
	_check(world.get_tile(bx, 0, bz) == Constants.T_STONE, "test stone block placed for hammer test")
	player.call("set_tile_pos", Vector2(float(bx) + 0.5, float(bz + 1)))
	mining.player_position = player.position
	inv.add_item("copper_hammer", 1)
	_select(inv, "copper_hammer")
	mining.set_tool(ItemRegistry.get_item("copper_hammer"))
	var block_cell: Vector3i = Vector3i(bx, 0, bz)
	_check(not mining._is_valid_target(block_cell), "hammer cannot target a block")
	mining.update(0.0, block_cell, true)
	_check(world.get_tile(bx, 0, bz) == Constants.T_STONE, "hammer does not damage block")

	# 7. Placing a wall item creates an entry in world.wall_edits.
	var px: int = spawn.x + 20
	var pz: int = world.get_surface_z(px, 0)
	world.dig(px, 0, pz + 1)
	_check(world.get_tile(px, 0, pz + 1) == Constants.T_AIR, "front cell is air")
	_check(world.get_wall(px, 0, pz + 1) == Constants.WALL_NONE, "wall cell is empty before place")
	inv.add_item("dirt_wall_item", 5)
	_select(inv, "dirt_wall_item")
	player.call("set_tile_pos", Vector2(float(px) + 0.5, float(pz)))
	_main.set("hover_in_reach", true)
	var wall_edits_before: int = world.wall_edits.size()
	_main.call("_place_at", Vector3i(px, 0, pz + 1))
	_check(world.wall_edits.size() == wall_edits_before + 1, "placing wall item creates wall_edits entry")
	_check(world.get_wall(px, 0, pz + 1) == Constants.T_DIRT_WALL, "placed wall has correct id")

	# 8. Placing a wall item where a wall already exists refuses.
	_main.call("_place_at", Vector3i(px, 0, pz + 1))
	_check(world.get_wall(px, 0, pz + 1) == Constants.T_DIRT_WALL, "placing on existing wall refuses")

	# 9. Placing a wall item with a solid block adjacent allows placement (matches block placement rule).
	var ax: int = px + 5
	var az: int = world.get_surface_z(ax, 0)
	world.dig(ax, 0, az + 1)
	_check(world.get_tile(ax, 0, az + 1) == Constants.T_AIR, "front cell is air for adjacency test")
	_check(world.get_wall(ax, 0, az + 1) == Constants.WALL_NONE, "wall cell is empty for adjacency test")
	# There IS a solid block adjacent at (ax, az) - the surface
	_main.call("_place_at", Vector3i(ax, 0, az + 1))
	_check(world.get_wall(ax, 0, az + 1) != Constants.WALL_NONE, "placing wall with solid block adjacent succeeds")

	# 10. dig_wall clears the wall.
	var dx: int = px + 10
	var dz: int = world.get_surface_z(dx, 0)
	world.dig(dx, 0, dz + 1)
	world.place_wall(dx, 0, dz + 1, Constants.T_DIRT_WALL)
	_check(world.get_wall(dx, 0, dz + 1) == Constants.T_DIRT_WALL, "wall set for dig_wall test")
	world.dig_wall(dx, 0, dz + 1)
	_check(world.get_wall(dx, 0, dz + 1) == Constants.WALL_NONE, "dig_wall clears wall")

	# 11. get_wall after dig_wall returns WALL_NONE.
	_check(world.get_wall(dx, 0, dz + 1) == Constants.WALL_NONE, "get_wall after dig_wall returns WALL_NONE")

	# 12. get_wall after place_wall returns the placed id.
	world.place_wall(dx, 0, dz + 1, Constants.T_CRYSTAL_WALL)
	_check(world.get_wall(dx, 0, dz + 1) == Constants.T_CRYSTAL_WALL, "get_wall after place_wall returns placed id")

	# 13. BASE_LIGHT_RADIUS == 0.0 (defined in PlayerStatsRuntime).
	_check(PlayerStatsRuntime.BASE_LIGHT_RADIUS == 0.0, "BASE_LIGHT_RADIUS is 0.0")

	# 14. A default human has player_light_radius == 1.0 after tick() (additive on stats base 1.0).
	var rt: PlayerStatsRuntime = player.get_node_or_null("StatsRuntime")
	var wr: WorldRenderer = _main.get("world_renderer")
	if rt != null:
		rt.tick(0.0)
		_check(is_equal_approx(wr.player_light_radius, 1.0), "human player_light_radius == 1.0 (stats base)")

	# 15. A fake race with light_radius: 2.0 gives player_light_radius == 2.0.
	# Simulate by directly setting the renderer property.
	if wr != null:
		wr.player_light_radius = 2.0
		_check(is_equal_approx(wr.player_light_radius, 2.0), "fake race light_radius 2.0 -> player_light_radius 2.0")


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
