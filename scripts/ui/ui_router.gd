class_name UIRouter
extends Node

# ============================================================
#	UIRouter — who answers Escape and the inventory key (brief E3, E4)
# ============================================================
# The first child of main.gd, PROCESS_MODE_ALWAYS. Godot hands _unhandled_input
# to the last node in the tree first, so every screen added after this one
# (renown screen, speech menu, debug menu, the key-capture in the settings
# overlay) sees a key before the router does; the router is the fallback.
#
# Escape (ui_cancel / "pause"), first match wins:
#   1. the settings overlay is open   -> close it (back to the pause menu)
#   2. the pause menu is open         -> close it, unpause
#   3. a stack rides the cursor       -> put it back (never lost)
#   4. the inventory sheet is open    -> close it
#   5. the crafting screen is open    -> close it
#   6. otherwise                      -> open the pause menu, pause
# Inventory key ("inventory", E by default): toggles the sheet; ignored while
# paused. The sheet's Settings button asks for the pause menu (step 6).
#
# Only the pause menu pauses the tree. The inventory and crafting screens never
# do: the world keeps running and main.gd blocks mining and attacks while they
# are open (PlayerAttack.ui_blocking).
#
# Settings (E4): the pause menu's Settings used to change scene to the keybind
# menu, and its Back changed scene to main.tscn — a full world regeneration
# (~40 s, every unsaved change lost) that looked like a freeze. The same menu
# now opens as an overlay over the paused game, and Back just closes it.

signal pause_changed(paused: bool)

const OVERLAY_LAYER := 60

var inventory_ui: Control = null
var crafting_ui: Control = null
var storage_ui: Control = null
var pause_menu: PauseMenu = null
var settings_overlay: Control = null
var _overlay_layer: CanvasLayer = null
var _host: Node = null      # where the pause menu lives (the scaled HUD root)


func _init() -> void:
	name = "UIRouter"
	process_mode = Node.PROCESS_MODE_ALWAYS


# host: the Control the pause menu goes under (it fills it).
func setup(host: Node, inv: Control, craft: Control) -> void:
	_host = host
	inventory_ui = inv
	crafting_ui = craft
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	host.add_child(pause_menu)
	pause_menu.resumed.connect(close_pause)
	pause_menu.settings_pressed.connect(open_settings)
	if inventory_ui != null and inventory_ui.has_signal("pause_requested"):
		inventory_ui.connect("pause_requested", open_pause)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		escape()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		toggle_inventory()
		get_viewport().set_input_as_handled()


# The Escape sequence above. Returns which step ran (probes).
func escape() -> String:
	if settings_overlay != null:
		close_settings()
		return "settings"
	if pause_menu != null and pause_menu.visible:
		close_pause()
		return "pause"
	if inventory_ui != null and inventory_ui.visible:
		if bool(inventory_ui.call("cancel_held")):
			return "held"
		inventory_ui.call("close")
		return "inventory"
	if storage_ui != null and storage_ui.visible:
		if bool(storage_ui.call("cancel_held")):
			return "held"
		storage_ui.call("close")
		return "storage"
	if crafting_ui != null and crafting_ui.visible:
		crafting_ui.visible = false
		return "crafting"
	open_pause()
	return "opened_pause"


func toggle_inventory() -> void:
	if is_paused() or inventory_ui == null:
		return
	if inventory_ui.visible:
		if not bool(inventory_ui.call("cancel_held")):
			inventory_ui.call("close")
	else:
		inventory_ui.call("open")


func is_paused() -> bool:
	return (pause_menu != null and pause_menu.visible) or settings_overlay != null


func open_pause() -> void:
	if pause_menu == null or pause_menu.visible:
		return
	if inventory_ui != null and inventory_ui.visible:
		inventory_ui.call("cancel_held")
		inventory_ui.call("hide_tooltip")
	pause_menu.open()
	get_tree().paused = true
	pause_changed.emit(true)


func close_pause() -> void:
	if pause_menu == null:
		return
	close_settings()
	pause_menu.close()
	get_tree().paused = false
	pause_changed.emit(false)


func open_settings() -> void:
	if settings_overlay != null:
		return
	if _overlay_layer == null:
		_overlay_layer = CanvasLayer.new()
		_overlay_layer.name = "SettingsOverlay"
		_overlay_layer.layer = OVERLAY_LAYER
		_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_overlay_layer)
	var menu: Control = Control.new()
	menu.name = "SettingsMenu"
	menu.anchors_preset = Control.PRESET_FULL_RECT
	_overlay_layer.add_child(menu)
	settings_overlay = menu
	# UI scale slider: exposed in the settings overlay so the player can adjust
	# HUD scale. apply_ui_scale() on ui_root does the actual scaling.
	var slider := HSlider.new()
	slider.name = "UIScaleSlider"
	slider.min_value = 0.75
	slider.max_value = 1.5
	slider.value = 1.0
	slider.anchors_preset = Control.PRESET_TOP_LEFT
	slider.position = Vector2(20.0, 140.0)
	slider.size = Vector2(200.0, 20.0)
	slider.process_mode = Node.PROCESS_MODE_ALWAYS
	menu.add_child(slider)
	if pause_menu != null:
		pause_menu.visible = false


func close_settings() -> void:
	if settings_overlay == null:
		return
	settings_overlay.queue_free()
	settings_overlay = null
	if pause_menu != null and get_tree().paused:
		pause_menu.open()
