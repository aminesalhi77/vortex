extends SceneTree

# Takes the same screenshots as cline_tasks/reference/ so the game can be
# compared with the reference pictures. Needs a real window (NOT --headless):
#   godot --path . -s res://tests/screenshots.gd
# Output: res://screenshots_now/*.png (menu, hud, inventory, crafting,
# terrain_close, cave, held_item).

const OUT := "res://screenshots_now/"
var _f: int = 0
var _menu: Node = null
var _main: Node = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Keep Godot from importing the screenshots as game assets.
	var f := FileAccess.open(OUT + ".gdignore", FileAccess.WRITE)
	if f != null:
		f.close()
	_menu = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(_menu)


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("[screenshots] saved ", OUT + name + ".png")


func _process(_d: float) -> bool:
	_f += 1
	if _f == 40:
		_save("menu")
		_menu.queue_free()
		_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(_main)
	if _main == null:
		return false
	var p: Node2D = _main.get("player")
	var inv: Variant = p.get("inventory")
	if _f == 70:
		for id: String in ["copper_pickaxe", "iron_sword", "wood", "planks", "torch", "healing_potion", "dirt", "stone",
				"wooden_axe", "apple", "copper_ore", "iron_bar", "gold_bar", "ruby", "crystal_staff", "iron_helmet",
				"emberite_sword", "mana_potion", "chest", "lantern", "cooked_meat", "sapphire_ring", "bomb", "gold_coin",
				"well_key", "golden_apple", "vortexium_pickaxe", "spore_torch", "copper_bar", "sticks"]:
			inv.call("add_item", id, 1 if ItemRegistry.get_item(id) != null and ItemRegistry.get_item(id).stack_size == 1 else 12)
		# The first ten go straight into the hotbar, so it shows real items.
		var hot: Array = ["copper_pickaxe", "iron_sword", "wood", "planks", "torch", "healing_potion", "dirt", "stone", "wooden_axe", "apple"]
		for i in hot.size():
			var def: ItemDef = ItemRegistry.get_item(hot[i])
			inv.call("set_slot", PlayerInventory.AREA_HOTBAR, i, {"item_id": hot[i], "count": 1 if def.stack_size == 1 else 12})
		inv.call("select_hotbar", 0)
	if _f == 100:
		_save("hud")
		_main.get("inventory_ui").call("open")
	if _f == 130:
		_save("inventory")
		_main.get("inventory_ui").call("close")
		_main.call("_on_crafting_toggle_requested")
	if _f == 160:
		_save("crafting")
		_main.call("_on_crafting_toggle_requested")
		p.set("zoom_target", 2.2)
	if _f == 190:
		_save("terrain_close")
		# Pause main.gd's per-frame update (it would reset the held item to
		# "not swinging") and freeze the pickaxe mid-swing for one shot.
		_main.set_process(false)
	if _f > 190 and _f <= 205:
		p.call("set_held", "copper_pickaxe", true)
	if _f == 205:
		_save("held_item")
		_main.set_process(true)
	if _f == 230:
		var w: WorldData = _main.get("world")
		var found: bool = false
		for x in range(0, 600):
			var s: int = w.get_surface_z(x, 0)
			for z in range(s - 70, s - 30):
				if not Constants.is_solid(w.get_tile(x, 0, z)) and not Constants.is_solid(w.get_tile(x, 0, z + 1)) \
						and not Constants.is_solid(w.get_tile(x, 0, z + 2)) and Constants.is_solid(w.get_tile(x, 0, z - 1)):
					p.call("set_tile_pos", Vector2(float(x) + 0.5, float(z)))
					p.set("_cam_ready", false)
					found = true
					break
			if found:
				break
	if _f == 300:
		_save("cave")
		print("[screenshots] done: compare res://screenshots_now/ with cline_tasks/reference/")
		return true
	return false
