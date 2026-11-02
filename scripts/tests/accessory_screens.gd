extends SceneTree

# Accessories pack — screenshots (not a pass/fail probe). Run with a display:
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
#       --resolution 1280x720 -s res://tests/accessory_screens.gd
# Writes user://acc_*.png: the inventory with the equipment grid filled, a
# refusal tooltip, flight with a trail, the settings overlay, UI scale 125 %.

func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = "user://acc_%s.png" % name
	img.save_png(path)
	print("[screens] ", ProjectSettings.globalize_path(path))


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in range(40):
		await process_frame
	var main: Node = current_scene
	var player: Node2D = main.get("player")
	var acc: Node = player.get_node("PlayerAccessories")
	var eq: Node = player.get_node("PlayerEquipment")
	var inv: Object = player.get("inventory")
	var ui: Control = main.get("inventory_ui")
	eq.call("equip", "head", "iron_helmet")
	eq.call("equip", "body", "iron_chestplate")
	for p: Array in [["acc0", "shadow_tabi"], ["acc1", "crystal_heart"], ["acc2", "magma_stone"], ["acc3", "mirror_buckler"],
			["acc4", "depth_meter"], ["acc5", "honey_locket"], ["wings", "harpy_wings"]]:
		acc.call("place", "equip", p[0], p[1])
	acc.call("place", "vanity", "wings", "phoenix_wings")
	acc.call("place", "dye", "wings", "sapphire_dye")
	acc.call("place", "vanity", "acc1", "nazar_charm")
	acc.call("place", "dye", "body", "crimson_dye")
	inv.call("add_item", "starfall_aegis", 1)
	inv.call("add_item", "oathkeeper", 1)
	inv.call("add_item", "broadleaf_glider", 1)
	inv.call("add_item", "gill_charm", 1)
	inv.call("add_item", "tinkerers_workshop", 1)
	ui.call("open")
	await _shot("inventory")
	var cells: Dictionary = ui.get("_acc_cells")
	ui.call("show_acc_tooltip", "equip", "acc2")
	(ui.get("_tooltip") as Control).position = (cells["equip/acc2"] as Control).global_position + Vector2(-330.0, 0.0)
	await _shot("tooltip")
	ui.call("hide_tooltip")
	ui.call("close")
	# flight: up in the air, hold jump, zoomed in so the wings and trail read
	acc.call("take", "vanity", "wings")
	acc.call("place", "dye", "wings", "amethyst_dye")
	var cam: Camera2D = player.get("camera")
	player.set("zoom_target", 2.2)
	cam.zoom = Vector2(2.2, 2.2)
	player.position += Vector2(0.0, -4.0 * 16.0)
	Input.action_press("jump")
	Input.action_press("move_right")
	for i in range(40):
		await physics_frame
	await _shot("flight")
	Input.action_release("move_right")
	Input.action_release("jump")
	player.set("zoom_target", 1.3)
	cam.zoom = Vector2(1.3, 1.3)
	for i in range(30):
		await physics_frame
	var router: Node = main.get("ui_router")
	router.call("open_pause")
	router.call("open_settings")
	await _shot("settings")
	router.call("close_pause")
	(main.get("ui_root") as Control).call("apply_ui_scale", 1.25)
	ui.call("open")
	await _shot("scale125")
	quit(0)
