extends SceneTree

# Inventory UI probe (Terraria-style sheet + slot opacity). Run with
#   godot --headless --path . -s res://tests/inventory_ui_probe.gd
#
# Boots the real game scene, then checks:
#   - slot opacity: default, clamping, frames fade while icons stay opaque,
#     the settings slider writes the value
#   - layout: hotbar row on top of the HUD hotbar, 10 x 4 storage under it,
#     trash beside the last row, armor on the right edge, crafting in the
#     bottom-left without overlapping the grid, no backing panel
#   - interaction: pick up / put down, swap (no item lost), merge, split,
#     escape-cancel, trash and take back, armor on / off (no duplication),
#     craft from the column
#
# Game classes are reached through load() and the live scene, never by class
# name: a -s script compiles before the autoload globals exist.

const LMB := MOUSE_BUTTON_LEFT
const RMB := MOUSE_BUTTON_RIGHT

var _pass: int = 0
var _fail: int = 0
var _settings: Dictionary = {}


func _check(cond: bool, what: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", what)
	else:
		_fail += 1
		print("  FAIL  ", what)


func _initialize() -> void:
	_run.call_deferred()


func _near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.5


func _run() -> void:
	var ib: Node = root.get_node_or_null("InputBindings")
	_check(ib != null, "InputBindings autoload present")
	if ib == null:
		quit(1)
		return
	_settings = ib.get("_settings")
	var saved_opacity: Variant = _settings.get("slot_opacity", null)

	_opacity_basics()

	change_scene_to_file("res://scenes/main.tscn")
	for i in range(30):
		await process_frame
	var main: Node = current_scene
	var ui: Control = main.get("inventory_ui")
	var hud: Control = main.get("hud_hotbar")
	var player: Node = main.get("player")
	_check(ui != null and hud != null and player != null, "game scene has sheet, HUD hotbar, player")
	if ui == null or hud == null or player == null:
		quit(1)
		return
	var inv: Object = player.get("inventory")

	await _layout_checks(main, ui, hud)
	await _opacity_in_game(ui, hud)
	_interaction_checks(ui, inv, player)
	_crafting_checks(ui, inv)
	await _settings_block()

	if saved_opacity == null:
		_settings.erase("slot_opacity")
	else:
		_settings["slot_opacity"] = saved_opacity
	print("inventory_ui_probe: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ------------------------------------------------------------
func _opacity_basics() -> void:
	_settings.erase("slot_opacity")
	_check(is_equal_approx(UITheme.slot_opacity(), UITheme.SLOT_OPACITY_DEFAULT), "opacity default %.2f" % UITheme.SLOT_OPACITY_DEFAULT)
	_check(UITheme.SLOT_OPACITY_DEFAULT < 1.0, "default is see-through")
	_settings["slot_opacity"] = 5.0
	_check(is_equal_approx(UITheme.slot_opacity(), UITheme.SLOT_OPACITY_MAX), "too high clamps to max")
	_settings["slot_opacity"] = -1.0
	_check(is_equal_approx(UITheme.slot_opacity(), UITheme.SLOT_OPACITY_MIN), "too low clamps to min")
	_settings["slot_opacity"] = "junk"
	_check(is_equal_approx(UITheme.slot_opacity(), UITheme.SLOT_OPACITY_DEFAULT), "non-number falls back to default")
	_settings.erase("slot_opacity")


# ------------------------------------------------------------
func _layout_checks(main: Node, ui: Control, hud: Control) -> void:
	var origin: Vector2 = hud.get("ORIGIN")
	var step: float = float(hud.get("SLOT_SIZE")) + float(hud.get("GAP"))
	var screen: Vector2 = ui.get_viewport_rect().size

	var hud_cells: Array = hud.get("_slots")
	_check(hud_cells.size() == 10, "HUD hotbar has 10 cells")
	_check(_near((hud_cells[0] as Control).global_position, origin), "HUD hotbar starts at top-left ORIGIN")
	_check((hud_cells[0] as Control).global_position.y < 60.0 and origin.x < 40.0, "HUD hotbar is in the top-left corner")

	ui.call("open")
	await process_frame
	var hot: Array = ui.get("_hot_cells")
	var grid: Array = ui.get("_grid_cells")
	_check(hot.size() == 10 and grid.size() == 40, "sheet has 10 hotbar + 40 storage cells")
	var aligned: bool = true
	for i in range(10):
		if not _near((hot[i] as Control).global_position, (hud_cells[i] as Control).global_position):
			aligned = false
	_check(aligned, "sheet hotbar row sits exactly on the HUD hotbar")
	_check(_near((grid[0] as Control).global_position, origin + Vector2(0.0, step)), "storage row 1 directly under the hotbar")
	_check(_near((grid[39] as Control).global_position, origin + Vector2(9.0 * step, 4.0 * step)), "storage is 10 x 4 (slot 40 bottom-right)")

	var trash: Control = ui.get("_trash_cell")
	_check(trash.global_position.x > (grid[9] as Control).global_position.x + step - 1.0 and is_equal_approx(trash.global_position.y, (grid[39] as Control).global_position.y), "trash sits right of the last row")

	var equip: Array = ui.get("_equip_cells")
	var e0: Control = equip[0]
	_check(equip.size() == 4, "4 armor slots")
	_check(absf(screen.x - (e0.global_position.x + e0.size.x) - 20.0) < 1.0, "armor column on the right edge")
	_check(e0.global_position.y >= 140.0, "armor column below the life icons")

	var craft: Control = ui.get("_craft_block")
	var grid_rect := Rect2((hot[0] as Control).global_position, Vector2(10.0 * step, 5.0 * step))
	_check(absf(screen.y - craft.get_global_rect().end.y - 20.0) < 1.0 and craft.global_position.x < 40.0, "crafting in the bottom-left corner")
	_check(not craft.get_global_rect().intersects(grid_rect), "crafting does not overlap the grid")

	var backing: bool = false
	for child: Node in ui.get_children():
		if child is PanelContainer and (child as Control).visible and child.name != "Tooltip":
			backing = true
	_check(not backing, "no backing panel behind the slots")

	_check(not hud.visible, "HUD hotbar hidden while the sheet is open")
	var renown: Control = main.get("renown_hud")
	_check(renown == null or not renown.visible, "renown block hidden while open")
	ui.call("close")
	await process_frame
	_check(hud.visible, "HUD hotbar back when closed")


# ------------------------------------------------------------
func _opacity_in_game(ui: Control, hud: Control) -> void:
	_settings["slot_opacity"] = 0.45
	ui.call("open")
	ui.call("refresh")
	hud.call("refresh")
	await process_frame
	var cell: Control = (ui.get("_grid_cells") as Array)[0]
	var frame: Panel = cell.call("frame")
	_check(is_equal_approx(frame.self_modulate.a, 0.45), "storage frame alpha follows setting (got %.2f)" % frame.self_modulate.a)
	_check(is_equal_approx((cell.call("icon_rect") as Control).modulate.a, 1.0), "storage icon stays opaque")
	var eq: Control = (ui.get("_equip_cells") as Array)[0]
	_check(is_equal_approx((eq.call("frame") as Panel).self_modulate.a, 0.45), "armor frame alpha follows setting")
	var trash: Control = ui.get("_trash_cell")
	_check(is_equal_approx((trash.call("frame") as Panel).self_modulate.a, 0.45), "trash frame alpha follows setting")
	var hcell: Control = (hud.get("_slots") as Array)[0]
	_check(is_equal_approx((hcell.call("frame") as Panel).self_modulate.a, 0.45), "HUD hotbar frame alpha follows setting")
	cell.call("set_selected", true)
	_check(is_equal_approx(frame.self_modulate.a, 0.45), "selected slot keeps opacity")
	cell.call("set_selected", false)
	_check(not (frame.self_modulate.r == frame.self_modulate.g and frame.self_modulate.g == frame.self_modulate.b), "slots are tinted (Terraria blue), not grey")
	ui.call("close")
	_settings.erase("slot_opacity")


# ------------------------------------------------------------
func _count_all(inv: Object, ui: Control, id: String) -> int:
	var n: int = int(inv.call("count_item", id))
	var held: Variant = ui.get("_held")
	if held != null and str((held as Dictionary).get("item_id", "")) == id:
		n += int((held as Dictionary).get("count", 0))
	var trash: Variant = ui.get("_trash")
	if trash != null and str((trash as Dictionary).get("item_id", "")) == id:
		n += int((trash as Dictionary).get("count", 0))
	return n


func _clear(inv: Object) -> void:
	for i in range(40):
		inv.call("set_slot", 0, i, null)
	for i in range(10):
		inv.call("set_slot", 1, i, null)


func _interaction_checks(ui: Control, inv: Object, player: Node) -> void:
	ui.call("open")
	_clear(inv)
	var grid: Array = ui.get("_grid_cells")
	var c0: Control = grid[0]
	var c1: Control = grid[1]
	inv.call("set_slot", 0, 0, {"item_id": "wood", "count": 10})
	inv.call("set_slot", 0, 1, {"item_id": "stone", "count": 5})
	ui.call("refresh")

	# Swap: nothing may be lost.
	ui.call("_on_cell_pressed", c0, LMB)
	_check(ui.call("has_held"), "click picks the stack up")
	ui.call("_on_cell_pressed", c1, LMB)
	var held: Variant = ui.get("_held")
	_check(held != null and str((held as Dictionary)["item_id"]) == "stone", "dropping on another item swaps it onto the cursor")
	ui.call("_on_cell_pressed", c0, LMB)
	_check(not ui.call("has_held"), "swap finished")
	_check(_count_all(inv, ui, "wood") == 10 and _count_all(inv, ui, "stone") == 5, "swap kept every item (wood 10, stone 5)")
	_check(str((inv.call("get_slot", 0, 0) as Dictionary)["item_id"]) == "stone", "slots swapped")

	# Merge.
	inv.call("set_slot", 0, 2, {"item_id": "wood", "count": 3})
	ui.call("_on_cell_pressed", grid[2], LMB)
	ui.call("_on_cell_pressed", c1, LMB)
	_check(int((inv.call("get_slot", 0, 1) as Dictionary)["count"]) == 13 and not ui.call("has_held"), "same item merges")

	# Split + escape-cancel.
	ui.call("_on_cell_pressed", c1, RMB)
	var half: Variant = ui.get("_held")
	_check(half != null and int((half as Dictionary)["count"]) == 6, "right click lifts half (13 -> 6 on cursor)")
	ui.call("cancel_held")
	_check(int((inv.call("get_slot", 0, 1) as Dictionary)["count"]) == 13, "cancel puts it back")

	# Trash and take back.
	ui.call("_on_cell_pressed", c0, LMB)
	ui.call("_on_cell_pressed", ui.get("_trash_cell"), LMB)
	_check(not ui.call("has_held") and ui.get("_trash") != null, "trash takes the held stack")
	ui.call("_on_cell_pressed", ui.get("_trash_cell"), LMB)
	_check(ui.call("has_held") and ui.get("_trash") == null, "trash gives it back")
	ui.call("cancel_held")
	_check(_count_all(inv, ui, "stone") == 5, "trash round trip kept the stone")

	# Armor on / off, no duplication.
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	var eq_cells: Array = ui.get("_equip_cells")
	if equip == null:
		_check(false, "player has PlayerEquipment")
	else:
		equip.call("from_dict", {"equipped": {"head": "", "body": "", "legs": "", "feet": ""}})
		inv.call("set_slot", 0, 5, {"item_id": "iron_helmet", "count": 1})
		ui.call("refresh")
		ui.call("_on_cell_pressed", grid[5], LMB)
		ui.call("_on_cell_pressed", eq_cells[1], LMB)
		_check(ui.call("has_held"), "helmet will not go in the body slot")
		ui.call("_on_cell_pressed", eq_cells[0], LMB)
		_check(str(equip.call("get_equipped", "head")) == "iron_helmet" and not ui.call("has_held"), "helmet equips in the head slot")
		_check(int(inv.call("count_item", "iron_helmet")) == 0, "equipped helmet left the bag")
		var def_text: String = (ui.get("_defense_label") as Label).text
		_check(int(def_text) == int(equip.call("total_defense")) and int(def_text) > 0, "defense shield shows %s" % def_text)
		ui.call("_on_cell_pressed", eq_cells[0], LMB)
		_check(ui.call("has_held") and str(equip.call("get_equipped", "head")) == "", "click lifts the helmet off")
		_check(_count_all(inv, ui, "iron_helmet") == 1, "lifting armor does not duplicate it")
		ui.call("cancel_held")
		_check(str(equip.call("get_equipped", "head")) == "iron_helmet" and _count_all(inv, ui, "iron_helmet") == 0, "cancel puts the helmet back on")
		ui.call("_on_cell_pressed", eq_cells[0], RMB)
		_check(str(equip.call("get_equipped", "head")) == "" and int(inv.call("count_item", "iron_helmet")) == 1, "right click unequips to the bag")
	ui.call("close")


# ------------------------------------------------------------
func _crafting_checks(ui: Control, inv: Object) -> void:
	_clear(inv)
	inv.call("set_slot", 0, 0, {"item_id": "wood", "count": 99})
	inv.call("set_slot", 0, 1, {"item_id": "stone", "count": 99})
	ui.call("open")
	var recipes: Array = ui.call("craftable_recipes")
	_check(recipes.size() > 0, "crafting column lists recipes (%d craftable)" % recipes.size())
	if recipes.is_empty():
		ui.call("close")
		return
	var cells: Array = ui.get("_recipe_cells")
	var first: Control = cells[0]
	_check(first.visible and first.get("recipe") != null, "first recipe cell shown")
	_check(bool(first.get("selected")), "first recipe pre-selected")
	_check((ui.get("_ingredient_row") as Control).visible, "ingredients shown beside the selection")
	var recipe: Object = first.get("recipe")
	var out_id: String = str(recipe.get("output_item_id"))
	var before: int = int(inv.call("count_item", out_id))
	ui.call("_on_cell_pressed", first, LMB)
	var after: int = int(inv.call("count_item", out_id))
	_check(after == before + int(recipe.get("output_count")), "clicking the selected recipe crafts it (%s %d -> %d)" % [out_id, before, after])
	if recipes.size() > 1:
		var second: Control = cells[1]
		if second.visible:
			ui.call("_on_cell_pressed", second, LMB)
			_check(bool(second.get("selected")) and int(inv.call("count_item", out_id)) == after, "clicking another recipe only selects it")
	ui.call("close")


# ------------------------------------------------------------
func _settings_block() -> void:
	_settings["slot_opacity"] = 0.5
	var block: Node = load("res://scripts/ui/interface_settings.gd").new()
	root.add_child(block)
	await process_frame
	var slider: HSlider = block.get("opacity_slider")
	_check(is_equal_approx(slider.value, 50.0), "slider starts at saved value")
	_check(is_equal_approx(slider.min_value, 20.0) and is_equal_approx(slider.max_value, 100.0), "slider range 20-100%")
	slider.value = 35.0
	_check(is_equal_approx(UITheme.slot_opacity(), 0.35), "slider writes the setting")
	var preview: Panel = block.find_child("PreviewFrame", true, false)
	_check(preview != null and is_equal_approx(preview.self_modulate.a, 0.35), "preview slot follows slider")
	block.queue_free()
	var menu: Node = load("res://scenes/ui/keybind_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	_check(menu.find_child("InterfaceSettings", true, false) != null, "settings screen shows the Interface block")
	menu.queue_free()
