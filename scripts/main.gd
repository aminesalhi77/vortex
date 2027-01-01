extends Node2D

# ============================================================
#	Vortex — main scene (infinite world)
# ============================================================

# Used when the game is started without going through the world-create menu
# (e.g. F6 on main.tscn in the editor, or the headless tests).
const DEFAULT_SEED := 20260227
# Developer mode: place any tile from the [R] palette, for free, at any range.
# Off for normal play, where blocks come from the selected hotbar slot.
const CREATIVE_MODE := false
# Developer key: * (ASCII 42) opens the debug menu — give 10 weapons, give
# items, god mode, teleport to spawn, full heal, print state. Set false to ship.
const DEV_WEAPON_KEY := true
var _dev_weapon_index: int = 0
var _debug_menu: DebugMenu = null
var game_speed_mult: float = 1.0
const DROPPED_ITEM_SCENE := preload("res://scenes/entities/dropped_item.tscn")
const CHEST_SCENE := preload("res://scenes/entities/treasure_chest.tscn")
const CHEST_SCAN_INTERVAL := 30
const CHEST_SCAN_RADIUS := 20
const CHEST_DESPAWN_RADIUS := 40
const TOWNNPC_SCENE := preload("res://scripts/npc/town_npc.gd")
const TOWN_SPAWN_RADIUS := 20
const TOWN_DESPAWN_RADIUS := 40
# Hold-left-click placement: continuous placement at 20 blocks/sec.
const PLACE_INTERVAL := 0.05
var _place_cooldown: float = 0.0
# Sideways speed range (px/s) for a stack thrown out of the inventory, so it
# scatters a little instead of landing dead on the one below it.
const TOSS_SPREAD := 70.0
const INVENTORY_UI_SCENE := "res://scenes/ui/inventory_ui.tscn"
const CRAFTING_UI_SCENE := "res://scenes/ui/crafting_ui.tscn"
const ZOOM_REDRAW_DELAY := 0.2

var world_seed: int = DEFAULT_SEED
var world: WorldData

# Which user://saves/<folder> this run belongs to. Empty until the first save
# creates it; set at boot when the player loaded an existing world.
var save_folder: String = ""
# Seconds of play not yet written to a save. Added to the save's running total on
# every write, so quitting and loading keeps the world's lifetime play time.
var play_seconds: float = 0.0
var chunk_manager: ChunkManager
var world_renderer: WorldRenderer
var tree_layer: TreeLayer
var decor_layer: DecorLayer
var structure_layer: StructureLayer		# structures pack: props, guards, meteorite
# Rails pack: draws every visible rail in HD, lit by the world shader.
var rail_layer: RailLayer
var entities_root: Node2D
var player: VortexPlayer
var ambience_mixer: AmbienceMixer
var player_combat: PlayerCombat
var player_attack: PlayerAttack
var weapon_fx: WeaponFX
var hover_overlay: HoverOverlay
var mining: MiningController
var particles: ParticleBurst
var ore_sfx: OreSfx
var audio_manager: AudioManager
var music_manager: MusicManager
var ui_router: Node = null
var ui_root: Control = null
var sky: SkyLayer
var inventory_ui: Control
var crafting_ui: Control
var storage_ui: Control
var hud_label: Label
var selector_label: Label
var coord_label: Label
# HUD pieces the open inventory sheet covers (Terraria-style layout): hidden
# while it is open, shown again when it closes.
var keybind_menu: Control
var _keybind_menu_scene: PackedScene = preload("res://scenes/ui/keybind_menu.tscn")
var renown_hud: Control
var hud_hotbar: Hotbar
var npc_talk_ui: NPCTalkUI
var npc_shop_ui: NPCShopUI

var selected_tile: int = Constants.T_GRASS
var hover_cell: Vector3i = Vector3i(-9999, -9999, -9999)
# Whether the hovered tile is inside the player's mining reach. Drives the
# cursor colour: white when it can be mined, red when it is too far away.
var hover_in_reach: bool = true

var _zoom_timer: Timer
var _chest_tick: int = 0
var _chests: Dictionary = {}	# Vector3i cell → TreasureChest node
var _town_npcs: Dictionary = {}	# id → TownNPC node
var _town_spawn_tick: int = 0

const TILE_PALETTE := [
	Constants.T_GRASS, Constants.T_DIRT, Constants.T_STONE,
	Constants.T_SAND, Constants.T_WOOD, Constants.T_COPPER,
	Constants.T_IRON, Constants.T_ROCK, Constants.T_SNOW,
	Constants.T_ROAD, Constants.T_GRAVEL, Constants.T_GOLD,
	Constants.T_CRYSTAL, Constants.T_OBSIDIAN,
	# Cave blocks. T_LAVA and T_BEDROCK stay out: both are unbreakable.
	Constants.T_MOSS_STONE, Constants.T_DARK_STONE, Constants.T_DEEP_STONE,
	Constants.T_CAVE_GRAVEL, Constants.T_GLOW_MUSHROOM, Constants.T_CRYSTAL_FORMATION,
	# Placeable light source. Not terrain, but it rides the same place-a-block
	# path so it needs no separate input handling.
	Constants.T_TORCH,
]

func migrate_cloud_textures() -> void:
	# Check for the old WeatherLayer node that was removed in the fog cleanup patch.
	# WeatherLayer was a CanvasLayer at the scene root level; if still present
	# (from an unpatched main.tscn), remove it and log a message.
	var weather_layer: Node = get_tree().get_root().get_node_or_null("WeatherLayer")
	if weather_layer != null:
		print("[Vortex] Migration: removing old WeatherLayer node (cleared in fog cleanup patch).")
		weather_layer.free()
	# Substitute any missing cloud texture references with a white baseline.
	# The deleted textures (cloud_big.tres, cloud_medium.tres, cloud_noise_*.tres,
	# cloud_small.tres) are no longer referenced after the WeatherLayer removal.
	# If the base material still has old hint_color references, set base_alpha.
	var base_mat = get_node_or_null("BaseMaterial3D")
	if base_mat != null and has_node("BaseMaterial3D"):
		if not base_mat.has_meta("base_alpha"):
			base_mat.set_meta("base_alpha", 1.0)
	print("[Vortex] Migration: cloud texture migration complete.")


func _ready() -> void:
	# Accessories pack: UIRouter owns Escape / inventory / pause and is main's
	# first child so it sits above everything in the tree.
	ui_router = UIRouter.new()
	ui_router.name = "UIRouter"
	add_child(ui_router)

	RenderingServer.set_default_clear_color(Constants.SKY_COLOR)

	var world_size: String = WorldGenConfig.DEFAULT_SIZE
	var seed_text: String = str(world_seed)
	save_folder = GameSession.load_folder
	if not GameSession.world_draft.is_empty():
		world_seed = GameSession.seed_value()
		world_size = GameSession.world_size()
		seed_text = GameSession.seed_text()
		if seed_text.is_empty():
			seed_text = str(world_seed)
	GameSession.active_world = {"seed_text": seed_text, "seed_value": world_seed, "size": world_size}
	print("[Vortex] generating %s world, seed \"%s\" (%d)..." % [world_size, seed_text, world_seed])
	var t0 := Time.get_ticks_msec()
	# The creation screen usually generated this world already, for its map
	# preview; take that grid instead of making the same world twice.
	var pre: WorldGrid = GameSession.take_pregenerated(world_seed, world_size)
	# Rails pack: a save from before the world railways regenerates without
	# them, so a base built in that world is never cut through by a tunnel.
	var legacy: Array[String] = []
	if not save_folder.is_empty():
		var saved_meta: Dictionary = SaveManager.read_world(save_folder)
		if int(saved_meta.get("gen_version", 0)) < WorldGenConfig.RAILWAYS_GEN_VERSION:
			legacy = WorldData.RAILWAY_PASSES.duplicate()
			pre = null
	world = WorldData.new(world_seed, world_size, pre, legacy)
	Combat.world = world
	if pre != null:
		print("[Vortex] using the world generated for the preview")
	# The overlay goes on BEFORE anything reads the world: the renderer, the tree
	# layer and the player all query the tiles as they build.
	if not save_folder.is_empty():
		var load_err := SaveManager.load_into(self, save_folder)
		if load_err != OK:
			push_error("[Vortex] could not load '%s' (error %d)" % [save_folder, load_err])
	# Migration: gracefully handle older saves that may reference deleted cloud
	# textures (removed in fog/weather layer cleanup). Substitute a white placeholder
	# rather than crashing, and log a warning so the user knows.
		migrate_cloud_textures()
	# The overlay goes on BEFORE anything reads the world: the renderer, the tree
	# layer and the player all query the tiles as they build.
	if Pylon != null and Town != null and world != null:
		_scan_world_pylons()
	var t1 := Time.get_ticks_msec()
	print("[Vortex] world ready in %d ms (%d x %d, hash %s)" % [
		t1 - t0, world.width, world.depth, world.grid.world_hash.substr(0, 16),
	])

	chunk_manager = ChunkManager.new(world)

	# A loaded world already had its Renown restored by load_into() above, and
	# start() would reset it back to level 1, so only a NEW world starts it here.
	var renown: Node = _renown()
	if renown != null and save_folder.is_empty():
		var saved: Variant = GameSession.character_draft.get("renown", {})
		renown.call("start", saved if saved is Dictionary else {})

	_build_renderer()
	_build_entities()
	_build_player()
	# The player and its inventory only exist now, so the rest of the save lands
	# after _build_player() rather than with the tile overlay.
	if not save_folder.is_empty():
		SaveManager.apply_player_state(self, SaveManager.read_world(save_folder))
	_build_hover_overlay()
	_build_hud()

	_update_chunks()
	_sync_view_z()

	print("[Vortex] boot complete")


func _process(delta: float) -> void:
	play_seconds += delta
	_update_chunks()
	_sync_view_z()
	_update_hover()
	_update_mining(delta)
	_update_sky()
	if tree_layer != null:
		tree_layer.update()
	if structure_layer != null:
		structure_layer.update(player)
	_chest_tick += 1
	if _chest_tick % CHEST_SCAN_INTERVAL == 0:
		_spawn_treasure_chests_near_player()
	_town_spawn_tick += 1
	if _town_spawn_tick % 60 == 0:
		_update_town_npcs()
	_update_town_arrivals()

	# Hold left-click to place blocks continuously (paint style, 20/sec).
	if _place_cooldown > 0.0:
		_place_cooldown -= delta
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _place_cooldown <= 0.0:
		var cell: Vector3i = hover_cell
		if cell.x >= -1000 and world != null:
			# Don't place over enemies (let attack fire instead).
			var enemy: Node = _enemy_at_world_pos(get_global_mouse_position())
			if enemy == null:
				_place_at(cell)
				_place_cooldown = PLACE_INTERVAL


# ============================================================
#	Build
# ============================================================

func _build_renderer() -> void:
	# Sky first so the terrain mesh draws over it. Both are in world space, but
	# the sky is painted in screen coordinates and holds still.
	sky = SkyLayer.new()
	sky.name = "SkyLayer"
	add_child(sky)
	add_child(SkyGradient.new())
	add_child(load("res://scripts/world/cloud_layer.gd").new())
	# Add celestial layer for sun/moon/stars
	var cel = CelestialLayer.new()
	add_child(cel)
	# Add weather FX
	var wfx = WeatherFX.new()
	add_child(wfx)
	# Add ambience mixer
	ambience_mixer = AmbienceMixer.new()
	add_child(ambience_mixer)
	# Add night lighting
	var lightmod = DayNightLighting.new()
	add_child(lightmod)

	world_renderer = WorldRenderer.new()
	world_renderer.name = "WorldRenderer"
	world_renderer.z_index = -10
	add_child(world_renderer)
	world_renderer.setup(world, chunk_manager)

	rail_layer = RailLayer.new()
	rail_layer.name = "RailLayer"
	# Above the terrain mesh (-10), behind every entity (0).
	rail_layer.z_index = -9
	add_child(rail_layer)
	rail_layer.setup(world, world_renderer)


func _build_entities() -> void:
	entities_root = Node2D.new()
	entities_root.name = "Entities"
	entities_root.y_sort_enabled = true
	add_child(entities_root)

	tree_layer = TreeLayer.new()
	tree_layer.name = "TreeLayer"
	tree_layer.setup(world, chunk_manager, entities_root, world_seed)
	add_child(tree_layer)
	decor_layer = DecorLayer.new_with(world, chunk_manager, entities_root, world_seed, "DecorLayer")
	add_child(decor_layer)

	var spawner: Node = preload("res://scripts/combat/enemy_spawner.gd").new()
	spawner.name = "EnemySpawner"
	add_child(spawner)
	structure_layer = StructureLayer.new()
	structure_layer.name = "StructureLayer"
	add_child(structure_layer)
	structure_layer.setup(world, entities_root, world_renderer)
	Combat.enemy_killed.connect(_on_enemy_killed)


func _build_player() -> void:
	# Spawn the player at the world's safe spawn tile, on the surface.
	# Use world.find_spawn() (returns Vector3i(x, _, z)) and convert with the
	# same tile_to_screen() the renderer uses, so the player lands exactly on
	# a tile rather than off-screen.
	var spawn: Vector3i = world.find_spawn()
	var spawn_x: int = spawn.x
	var spawn_z: int = spawn.z
	var screen_pos: Vector2 = Constants.tile_to_screen(spawn_x, spawn_z)

	player = VortexPlayer.new()
	player.name = "Player"
	player.world = world
	player.character = GameSession.character_or_default()
	# Task 15f: restore the once-only starting-item flag before the player enters
	# the tree, so a loaded world does not grant its starter item a second time.
	if not save_folder.is_empty():
		var saved_player: Variant = SaveManager.read_world(save_folder).get("player", {})
		if saved_player is Dictionary and bool(saved_player.get("starting_items_given", false)):
			player.starting_items_given = true
	# Print spawn math for debugging; Y is negated by tile_to_screen() so the
	# player lands on the surface, not above/below it.
	print("SPAWN DEBUG: width=", world.width, " TILE_W=", Constants.TILE_W, " spawn_x=", spawn_x, " spawn_z=", spawn_z, " TILE_H=", Constants.TILE_H, " screen_pos=", screen_pos)
	player.set_tile_pos(Vector2(float(spawn_x) + 0.5, float(spawn_z)))
	player.crafting_toggle_requested.connect(_on_crafting_toggle_requested)
	player.drop_requested.connect(_on_drop_requested)
	player.zoom_changed.connect(_on_zoom_changed)
	entities_root.add_child(player)
	# Wire up the LiquidSystem autoload so it can emit particles around the player.
	var ls: Node = get_node_or_null("/root/LiquidSystem")
	if ls != null:
		ls.call("set_player", player, world)
	Combat.effects_root = entities_root
	# Initial biome music
	if music_manager != null:
		music_manager.set_biome(player.current_biome)
	player_combat = PlayerCombat.new()
	player_combat.name = "PlayerCombat"
	player_combat.respawn_point = player.position
	player.add_child(player_combat)
	# Accessories pack: AccessoryTriggers registers hit filters on Combat and
	# spawns accessory spirits / enemy afflictions on hits.
	var acc_triggers: AccessoryTriggers = AccessoryTriggers.new()
	acc_triggers.name = "AccessoryTriggers"
	player.add_child(acc_triggers)
	var renown: Node = _renown()
	if renown != null:
		renown.connect("changed", _apply_renown_perks)
		_apply_renown_perks()
	if player.minecart != null:
		player.minecart.light_sink = world_renderer

	# Task 37: connect armor equipment signals to reapply defense/set bonuses
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	if equip != null:
		equip.equipment_changed.connect(_apply_armor_perks)
		equip.equipment_changed.connect(_update_armor_visuals)
		equip.set_bonus_changed.connect(_apply_armor_perks)
		_apply_armor_perks()
		_update_armor_visuals()

	player_attack = PlayerAttack.new()
	player_attack.name = "PlayerAttack"
	player.add_child(player_attack)
	player_attack.player_class = GameSession.character_class().to_lower()

	weapon_fx = WeaponFX.new()
	weapon_fx.name = "WeaponFX"
	add_child(weapon_fx)
	weapon_fx.setup(player_attack)
	if ambience_mixer != null:
		ambience_mixer.setup(player)
		music_manager = MusicManager
	# Start menu music (will be overridden by biome music when player spawns)
	if music_manager != null:
		music_manager.play_stinger("menu_theme")

	# Phase 1: Spawn the Guide at spawn on a new world
	#print("[GUIDE DEBUG] save_folder empty: ", save_folder.is_empty(), " Town: ", Town != null, " entities_root: ", entities_root != null, " guide present: ", Town != null and Town.is_present("guide"))
	if Town != null and not Town.is_present("guide"):
		var gspawn: Vector3i = world.find_spawn()
		var spawn_pos: Vector2 = Constants.tile_to_screen(gspawn.x, gspawn.z)
		#print("[GUIDE DEBUG] Spawn tile: ", gspawn, " screen pos: ", spawn_pos)
		# Find open air near spawn (within 3 tiles left/right)
		var found_clear: bool = false
		for offset in [-3, -2, -1, 0, 1, 2, 3]:
			var test_x: int = gspawn.x + offset
			var test_z: int = gspawn.z
			if world.get_tile(test_x, 0, test_z) == Constants.T_AIR \
					and world.get_tile(test_x, 0, test_z + 1) == Constants.T_AIR \
					and world.get_tile(test_x, 0, test_z + 2) == Constants.T_AIR:
				spawn_pos = Constants.tile_to_screen(test_x, test_z)
				found_clear = true
				break
		var guide := TownNPC.new()
		guide.npc_id = "guide"
		guide.def = NpcRegistry.get_def("guide")
		#print("[GUIDE DEBUG] Guide def empty: ", guide.def.is_empty())
		guide.global_position = spawn_pos
		entities_root.add_child(guide)
		_town_npcs["guide"] = guide
		Town.set_present("guide", {"name": "Aldo", "house": null, "pos": Vector2(float(gspawn.x), float(gspawn.z)), "arrived_day": 0})
		#print("[GUIDE DEBUG] Guide spawned at ", spawn_pos, " children count: ", entities_root.get_child_count())


func _build_hover_overlay() -> void:
	particles = ParticleBurst.new()
	particles.name = "Particles"
	particles.z_index = 90
	add_child(particles)

	ore_sfx = OreSfx.new()
	ore_sfx.name = "OreSfx"
	add_child(ore_sfx)

	mining = MiningController.new()
	mining.name = "Mining"
	mining.z_index = 95
	add_child(mining)
	mining.setup(world, particles, ore_sfx)
	mining.tree_layer = tree_layer
	mining.tile_broken.connect(_on_tile_broken)
	mining.tree_felled.connect(_on_tree_felled)
	mining.wall_broken.connect(_on_wall_broken)

	hover_overlay = HoverOverlay.new()
	hover_overlay.name = "HoverOverlay"
	hover_overlay.z_index = 100
	add_child(hover_overlay)
	hover_overlay.setup(world)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	# ui_root is a Control child of the HUD canvas layer. UI scale is applied by
	# scaling the canvas layer and resizing ui_root inversely, so the UI keeps
	# its screen size while the game world scales around it.
	ui_root = Control.new()
	ui_root.name = "ui_root"
	ui_root.anchors_preset = Control.PRESET_FULL_RECT
	ui_root.set_script(load("res://scripts/ui/ui_root.gd"))
	canvas.add_child(ui_root)

	# Debug lines sit in the bottom-left corner (Terraria's chat corner): the
	# top-left belongs to the hotbar now.
	hud_label = _make_corner_label(78.0, 14)
	canvas.add_child(hud_label)
	selector_label = _make_corner_label(54.0, 14)
	canvas.add_child(selector_label)
	coord_label = _make_corner_label(30.0, 13)
	canvas.add_child(coord_label)

	inventory_ui = load(INVENTORY_UI_SCENE).instantiate()
	inventory_ui.visible = false
	canvas.add_child(inventory_ui)
	inventory_ui.call("setup", player)
	# The sheet opens itself on Escape and reports the result; main.gd only owns
	# the pause and the scene changes that follow.
	inventory_ui.connect("toggled", _on_inventory_toggled)
	inventory_ui.connect("settings_scene_requested", _on_settings_scene_requested)
	inventory_ui.connect("save_requested", _on_save_requested)
	inventory_ui.connect("quit_to_menu_requested", _on_quit_to_menu_requested)
	inventory_ui.connect("quit_to_desktop_requested", _on_quit_to_desktop_requested)
	# A stack released outside the sheet becomes a world drop; main.gd owns the
	# DroppedItem spawn, so the sheet only reports it.
	inventory_ui.connect("item_dropped", _on_inventory_item_dropped)

	crafting_ui = load(CRAFTING_UI_SCENE).instantiate()
	crafting_ui.visible = false
	canvas.add_child(crafting_ui)
	crafting_ui.call("setup", player)
	# The sheet's crafting column asks the crafting screen which stations are
	# in reach, and its "All" button opens that screen.
	inventory_ui.set("crafting_source", crafting_ui)
	inventory_ui.connect("crafting_screen_requested", _on_crafting_toggle_requested)
	# Chest storage UI: code-built (no .tscn), opened by interacting with a
	# chest tile. main.gd owns the node; the sheet reports when it closes.
	storage_ui = StorageUI.new()
	storage_ui.name = "StorageUI"
	storage_ui.visible = false
	canvas.add_child(storage_ui)
	storage_ui.connect("closed", _on_storage_closed)
	# Configure the UIRouter with the UI nodes it needs to route Escape and the
	# inventory key. It was added as main's first child in _ready().
	ui_router.setup(canvas, inventory_ui, crafting_ui)
	ui_router.storage_ui = storage_ui

	var hotbar := Hotbar.new()
	hotbar.name = "Hotbar"
	canvas.add_child(hotbar)
	hud_hotbar = hotbar
	var combat_hud: Control = preload("res://scripts/combat/combat_hud.gd").new()
	combat_hud.name = "CombatHUD"
	canvas.add_child(combat_hud)
	hotbar.setup(player)

	renown_hud = preload("res://scripts/ui/renown_hud.gd").new()
	renown_hud.name = "RenownHUD"
	canvas.add_child(renown_hud)

	# NPC talk / shop UI
	npc_talk_ui = NPCTalkUI.new()
	npc_talk_ui.name = "NPCTalkUI"
	canvas.add_child(npc_talk_ui)
	npc_talk_ui.connect("shop_requested", _on_npc_shop_requested)
	npc_talk_ui.connect("talk_closed", _on_npc_talk_closed)
	npc_talk_ui.connect("service_requested", _on_npc_service_requested)

	npc_shop_ui = NPCShopUI.new()
	npc_shop_ui.name = "NPCShopUI"
	canvas.add_child(npc_shop_ui)
	npc_shop_ui.connect("shop_closed", _on_npc_shop_closed)
	npc_shop_ui.connect("back_to_talk", _on_npc_back_to_talk)

	# Town signals
	Town.open_talk_requested.connect(_on_town_open_talk)
	Town.open_shop_requested.connect(_on_town_open_shop)

	# The keybind menu is an in-game overlay, not a scene change. It used to be
	# reached through GameSession.go_to(), which unloaded main.tscn and rebuilt
	# it — regenerating the world and snapping the player back to spawn every
	# time Settings was closed. It now lives on a CanvasLayer above the HUD,
	# so the world and the player are untouched while it is open.
	var settings_layer := CanvasLayer.new()
	settings_layer.name = "SettingsLayer"
	settings_layer.layer = 100
	add_child(settings_layer)
	keybind_menu = _keybind_menu_scene.instantiate()
	keybind_menu.name = "KeybindMenu"
	settings_layer.add_child(keybind_menu)
	keybind_menu.visible = false
	# Back just hides the overlay; it never changes the scene.
	keybind_menu.connect("back_pressed", _on_keybind_back)

	var renown_screen: CanvasLayer = preload("res://scripts/ui/renown_screen.gd").new()
	renown_screen.name = "RenownScreen"
	add_child(renown_screen)

	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(_update_hud)
	add_child(timer)

	var autosave := Timer.new()
	autosave.name = "Autosave"
	autosave.wait_time = SaveManager.AUTOSAVE_SECONDS
	autosave.autostart = true
	autosave.timeout.connect(_on_autosave)
	add_child(autosave)


func _make_label(pos: Vector2, size: int) -> Label:
	var l := UITheme.make_label("", size, UITheme.TEXT)
	l.position = pos
	return l


# A label pinned to the bottom-left corner, `from_bottom` px above the edge.
func _make_corner_label(from_bottom: float, size: int) -> Label:
	var l := UITheme.make_label("", size, UITheme.TEXT)
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_left = 16.0
	l.offset_top = -from_bottom
	l.offset_bottom = -from_bottom + 20.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ============================================================
#	Per-frame updates
# ============================================================

func _update_chunks() -> void:
	if player == null:
		return
	var p: Vector2 = player.get_tile_pos()
	# The 2D world is one sheet at y = 0, so the chunk row is pinned to 0 and
	# the player's Z drives the vertical bucket instead.
	chunk_manager.update(int(floor(p.x)), 0, player.current_z)


func _sync_view_z() -> void:
	if world_renderer == null or player == null:
		return
	world_renderer.set_view_z(player.current_z, player.is_underground())
	# The surface behind the player drives the underground cull, so the
	# renderer's column has to follow them horizontally.
	world_renderer.player_x = int(floor(player.get_tile_pos().x))
	world_renderer.light_tile = player.get_tile_pos()
	_push_view_band()


# The world mesh culls the surface once the player is properly underground.
# Trees and decor are separate nodes from that mesh, so they have to be given
# the same band or they keep drawing in the void above a dug-out player.
func _push_view_band() -> void:
	if world_renderer == null:
		return
	if tree_layer != null:
		tree_layer.set_view_band(world_renderer.view_z_min, world_renderer.view_z_max)
	if decor_layer != null:
		decor_layer.set_view_band(world_renderer.view_z_min, world_renderer.view_z_max)
	if structure_layer != null:
		structure_layer.set_view_band(world_renderer.view_z_min, world_renderer.view_z_max)


func _update_hover() -> void:
	if world_renderer == null:
		return
	var world_mouse: Vector2 = get_global_mouse_position()
	hover_cell = world_renderer.pick_cell(world_mouse)
	if hover_overlay == null:
		return
	if not CREATIVE_MODE:
		selected_tile = _hotbar_tile()
	hover_overlay.set_cell(hover_cell, selected_tile if selected_tile != Constants.T_AIR else Constants.T_STONE)
	# Reach is measured from the player, so it is recomputed every frame and
	# pushed into the cursor as well as the mining controller.
	var origin: Vector2 = player.position if player != null else world_mouse
	hover_in_reach = hover_cell.x > -1000 and mining != null \
		and mining.is_in_reach(hover_cell, origin)
	# Red cursor when out of reach, or when the tool is too weak for the tile.
	var minable: bool = mining == null or mining.blocked_reason.is_empty()
	hover_overlay.set_in_reach(hover_in_reach and minable)


# Mining is a hold, not a click: the controller accumulates progress on the
# cell under the cursor while the button is down and emits tile_broken when it
# completes. Right-click placing stays instant in _unhandled_input().
func _update_mining(delta: float) -> void:
	if mining == null:
		return
	# The reach test is relative to the player, so it is refreshed here before
	# the controller decides whether the hovered tile is a valid target.
	mining.player_position = player.position if player != null else Vector2.ZERO
	mining.set_tool(_hotbar_item())
	# A weapon in the hand attacks (PlayerAttack) instead of mining.
	var held: ItemDef = _hotbar_item()
	var held_id: String = held.id if held != null else ""
	var fighting: bool = WeaponCatalog.is_weapon(held_id)
	var dead: bool = player_combat != null and player_combat.dead
	if player_attack != null:
		player_attack.held_id = held_id
		player_attack.ui_blocking = (inventory_ui != null and inventory_ui.visible) \
				or (crafting_ui != null and crafting_ui.visible) \
				or (storage_ui != null and storage_ui.visible) \
				or not Bosses.player_can_attack() or Bosses.hud.altar_open()
	# The controller returns true on the frame a tile gives way; the signal it
	# emits is what actually clears the tile and spawns the debris.
	# Task 15h: no mining through the open speech menu.
	mining.update(delta, hover_cell, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not SpeechMenu.blocks_mouse() and not fighting and not dead)
	if player != null:
		# PlayerAttack draws the weapon while it attacks, so the hand sprite hides.
		var attacking: bool = player_attack != null and player_attack.is_attacking()
		# Rails pack: the cart you are sitting in is not also in your hand.
		var riding_it: bool = player.minecart != null and player.minecart.is_riding() and MinecartRider.is_cart(held_id)
		player.set_held("" if attacking or riding_it else held_id, mining.holding)


# The sky only shows while the camera is anywhere near the surface; underground
# the void colour from background_color_for_z() takes over.
func _update_sky() -> void:
	if sky == null or player == null:
		return
	var surface: int = world.get_surface_z(int(floor(player.get_tile_pos().x)), 0)
	var below: float = float(surface - player.current_z)
	sky.set_visibility(1.0 - clampf(below / float(SkyLayer.SURFACE_BUFFER_BLOCKS), 0.0, 1.0))


# ============================================================
#	HUD
# ============================================================

func _update_hud() -> void:
	if player == null:
		return
	var fps: int = Engine.get_frames_per_second()
	var p: Vector2 = player.get_tile_pos()
	var renown: Node = _renown()
	if renown != null:
		renown.call("on_depth", _depth_at(int(floor(p.x)), player.current_z))
	hud_label.text = "Vortex | FPS: %d | X: %.1f  Z %d | %s" % [
		fps, p.x, player.current_z, chunk_manager.get_stats()
	]

	if player.minecart != null and player.minecart.is_riding():
		var mc: MinecartRider = player.minecart
		var cart_def: ItemDef = ItemRegistry.get_item(mc.cart_id)
		selector_label.text = "Riding: %s | %d tiles/s | [%s] get out | [Space] jump | hold [Up]/[Down] at a fork" % [
			cart_def.item_name if cart_def != null else mc.cart_id,
			int(round(absf(player.velocity.x) / float(Constants.TILE_W))),
			OS.get_keycode_string(InputBindings.get_binding("minecart")),
		]
	elif CREATIVE_MODE:
		selector_label.text = "CREATIVE | Placing: %s | [R] cycle | [LMB] dig | [RMB] place" % _tile_display_name(selected_tile)
	else:
		var held: ItemDef = _hotbar_item()
		var held_name: String = held.item_name if held != null else "Hand"
		selector_label.text = "Holding: %s | [Space] jump | [Esc] inventory | [C] craft | [%s] drop | [1-0] hotbar | [wheel] zoom | [LMB] dig/chop | [RMB] place" % [
			held_name, OS.get_keycode_string(InputBindings.get_binding("drop")),
		]

	if hover_cell.x > -1000:
		var t: int = world.get_tile(hover_cell.x, 0, hover_cell.z)
		var line: String = "Hover: X %d  Z %d | %s" % [
			hover_cell.x, hover_cell.z, _tile_display_name(t)
		]
		# While a tile is being held, show how far through it the player is.
		if mining != null and mining.holding and mining.progress > 0.0:
			line += "  [mining %d%%]" % int(round(mining.progress * 100.0))
		if mining != null and not mining.blocked_reason.is_empty():
			line += "  — %s" % mining.blocked_reason
		elif t == Constants.T_AIR and tree_layer != null and tree_layer.has_tree_at(hover_cell.x, hover_cell.z):
			line += "  — Tree (hold [LMB] to chop)"
		coord_label.text = line
	else:
		coord_label.text = ""


func _tile_display_name(t: int) -> String:
	return Constants.tile_name(t)

# ============================================================
#	NPC talk / shop UI handlers
# ============================================================

func _on_town_open_talk(id: String) -> void:
	if npc_talk_ui != null:
		npc_talk_ui.open(id)

func _on_town_open_shop(id: String) -> void:
	if npc_shop_ui != null:
		npc_shop_ui.open(id)

func _on_npc_shop_requested() -> void:
	if npc_talk_ui != null:
		npc_talk_ui.hide()
	if npc_shop_ui != null and npc_talk_ui != null:
		npc_shop_ui.open(npc_talk_ui.npc_id)

func _on_npc_talk_closed() -> void:
	pass

func _on_npc_shop_closed() -> void:
	pass

func _on_npc_back_to_talk() -> void:
	if npc_shop_ui != null:
		npc_shop_ui.hide()
	if npc_talk_ui != null and npc_shop_ui != null:
		npc_talk_ui.open(npc_shop_ui.npc_id)

func _on_npc_service_requested(service: String) -> void:
	if npc_talk_ui == null:
		return
	var npc_id: String = npc_talk_ui.npc_id
	if npc_id.is_empty():
		return
	var result: Dictionary = _run_npc_service(service, npc_id)
	var text: String = str(result.get("text", ""))
	var close: bool = bool(result.get("close", true))
	if close:
		npc_talk_ui.close_ui()
	else:
		npc_talk_ui.show_custom_line(text)

func _run_npc_service(service: String, npc_id: String) -> Dictionary:
	match service:
		"guide_tips":
			return { "text": GuideTips.get_tip(), "close": true }
		"recipe_browser":
			return RecipeBrowserService.run(npc_id)
		"town_report":
			return TownReportService.run(npc_id)
		"housing_check":
			return HousingCheckService.run(npc_id)
		"salvage":
			return SalvageService.run(npc_id)
		"buy_ore":
			return BuyOreService.run(npc_id)
		"heal":
			return HealService.run(npc_id)
		"cure":
			return CureService.run(npc_id)
		"gem_trade":
			return GemTradeService.run(npc_id)
		"hatch_egg":
			return HatchEggService.run(npc_id)
		"read_the_land":
			return ReadTheLandService.run(npc_id)
		"daily_fish":
			return DailyFishService.run(npc_id)
		"restyle":
			return RestyleService.run(npc_id)
		"translate":
			return TranslateService.run(npc_id)
		"lore_codex":
			return LoreCodexService.run(npc_id)
		"recall":
			return RecallService.run(npc_id)
		"well_lore":
			return WellLoreService.run(npc_id)
		"counterfeit_coin":
			# Only available if player carries counterfeit_coin
			var inv: PlayerInventory = Bosses.inventory() if Bosses != null else null
			if inv == null or inv.count_item("counterfeit_coin") < 1:
				return { "text": "You don't have a counterfeit coin to show him.", "close": true }
			if Trader != null:
				var trader_pos: Vector2 = Vector2.ZERO
				if _town_npcs.has("trader"):
					var node: Variant = _town_npcs["trader"]
					if is_instance_valid(node):
						trader_pos = (node as Node2D).global_position
				Trader.counterfeit_coin(trader_pos)
			return { "text": "The Trader looks at the coin…", "close": true }
		_:
			return { "text": "Service '%s' not yet implemented." % service, "close": true }

# ============================================================
#	Hourly NPC move-in checks
# ============================================================

var _town_hour_tick: int = 0
var _town_last_hour: int = -1
const TOWN_HOUR_INTERVAL := 3600  # ticks checked every ~60 seconds at 60fps

func _update_town_arrivals() -> void:
	if Town == null or world == null or player == null or entities_root == null:
		return
	# Only during daytime
	if Bosses != null and not Bosses.is_day():
		return
	var hour_changed: bool = false
	var h: float = Bosses.hour()
	var h_int: int = int(floor(h))
	if h_int != _town_last_hour:
		_town_last_hour = h_int
		hour_changed = true
	if not hour_changed:
		return
	# Trader dawn visit
	if Trader != null:
		Trader.check_dawn_visit()
		Trader.check_leave()
		_update_trader_npc()
	# Find valid, unassigned houses near the player
	var candidate_houses: Array = _find_valid_houses(player.get_tile_pos(), 20)
	if candidate_houses.is_empty():
		return
	# Track which house tiles are already assigned
	var assigned_houses: Array = []
	for id in Town.present.keys():
		var hse: Variant = Town.get_npc(id).get("house", null)
		if hse is Vector2i:
			assigned_houses.append(Vector2i(int(hse.x), int(hse.y)))
	# Check each NPC not present
	var npcs: Array = NpcRegistry.all() if NpcRegistry != null else []
	if npcs.is_empty():
		return
	for def in npcs:
		if not (def is Dictionary):
			continue
		var id: String = str(def.get("id", ""))
		if Town.is_present(id):
			continue
		if not Town.evaluate_arrival(def):
			continue
		# Find an unassigned valid house
		var chosen_house: Vector2i = Vector2i(-1, -1)
		for house in candidate_houses:
			var already: bool = false
			for ah in assigned_houses:
				if ah == house:
					already = true
					break
			if not already:
				chosen_house = house
				break
		if chosen_house == Vector2i(-1, -1):
			continue  # no free house
		assigned_houses.append(chosen_house)
		# Spawn position: nearest screen edge, walking toward house
		var house_screen: Vector2 = Constants.tile_to_screen(chosen_house.x, chosen_house.y)
		var spawn_pos: Vector2 = _spawn_edge_position(house_screen)
		# Give NPC a name
		var names: Array = def.get("names", [])
		var name: String = str(def.get("name", id))
		if names is Array and names.size() > 0:
			var seed: int = world_seed ^ String(id).hash()
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = seed
			name = str(names[rng.randi() % names.size()])
		Town.set_present(id, {"name": name, "house": chosen_house, "pos": spawn_pos, "arrived_day": int(Bosses.day) if Bosses != null else 0})
		# Spawn the NPC
		var npc := TownNPC.new()
		npc.npc_id = id
		npc.def = def
		npc.global_position = spawn_pos
		entities_root.add_child(npc)
		_town_npcs[id] = npc
		print("[TOWN] %s the %s has arrived!" % [name, str(def.get("title", ""))])

func _update_trader_npc() -> void:
	if entities_root == null or Town == null:
		return
	if Trader.is_present() and not _town_npcs.has("trader"):
		# Spawn trader at screen edge walking toward town centre
		var town_pos: Vector2 = Vector2.ZERO
		var mayor_house: Variant = null
		for id in Town.present.keys():
			var def: Dictionary = NpcRegistry.get_def(id)
			if str(def.get("title", "")) == "Mayor":
				mayor_house = Town.get_npc(id).get("house", null)
				break
		if mayor_house != null and mayor_house is Vector2i:
			town_pos = Constants.tile_to_screen(int(mayor_house.x), int(mayor_house.y))
		else:
			# Fall back to Guide's position
			var guide_data: Dictionary = Town.get_npc("guide")
			var guide_pos: Variant = guide_data.get("pos", Vector2.ZERO)
			if guide_pos != Vector2.ZERO:
				town_pos = guide_pos
		var spawn_pos: Vector2 = _spawn_edge_position(town_pos)
		var trader := TownNPC.new()
		trader.npc_id = "trader"
		trader.def = NpcRegistry.get_def("trader")
		trader.global_position = spawn_pos
		entities_root.add_child(trader)
		_town_npcs["trader"] = trader
		Town.set_present("trader", {"name": "Pavel", "house": null, "pos": spawn_pos, "arrived_day": int(Bosses.day) if Bosses != null else 0})
		print("[TOWN] Pavel the Wandering Trader has arrived!")
	elif not Trader.is_present() and _town_npcs.has("trader"):
		# Trader left
		var node: Variant = _town_npcs["trader"]
		if is_instance_valid(node):
			(node as Node2D).queue_free()
		_town_npcs.erase("trader")
		Town.remove_npc("trader")

# Debug: spawn all NPCs near the player, ignoring housing/time requirements.
func debug_spawn_all_npcs() -> void:
	if player == null or entities_root == null or NpcRegistry == null:
		return
	var npc_ids: Array = [
		"guide", "merchant", "mayor", "cook", "blacksmith", "stonemason",
		"prospector", "healer", "arcanist", "jeweler", "alchemist",
		"beastkeeper", "druid", "angler", "tinker", "gunsmith",
		"tailor", "chronicler", "wellkeeper", "trader",
	]
	var base_pos: Vector2 = player.global_position
	for i in range(npc_ids.size()):
		var id: String = npc_ids[i]
		var def: Dictionary = NpcRegistry.get_def(id)
		if not (def is Dictionary) or def.is_empty():
			continue
		# Skip if already spawned
		if _town_npcs.has(id):
			continue
		var spawn_pos: Vector2 = base_pos + Vector2(float(i) * 48.0, 0.0)
		var npc := TownNPC.new()
		npc.npc_id = id
		npc.def = def
		npc.global_position = spawn_pos
		entities_root.add_child(npc)
		_town_npcs[id] = npc
		# Register as present without housing requirements
		Town.set_present(id, {"name": str(def.get("name", id)), "house": null, "pos": spawn_pos, "arrived_day": int(Bosses.day) if Bosses != null else 0})
		print("[DEBUG] Spawned %s the %s at %s" % [str(def.get("name", id)), str(def.get("title", "")), spawn_pos])

# Spawn a single TownNPC by id at a given position (used by TownState.respawn_npc).
func spawn_npc_by_id(npc_id: String, pos: Vector2) -> void:
	if entities_root == null or NpcRegistry == null:
		return
	if _town_npcs.has(npc_id):
		return
	var def: Dictionary = NpcRegistry.get_def(npc_id)
	if not (def is Dictionary) or def.is_empty():
		return
	var npc := TownNPC.new()
	npc.npc_id = npc_id
	npc.def = def
	npc.global_position = pos
	entities_root.add_child(npc)
	_town_npcs[npc_id] = npc
	Town.set_present(npc_id, {"name": str(def.get("name", npc_id)), "house": null, "pos": pos, "arrived_day": int(Bosses.day) if Bosses != null else 0})
	print("[TOWN] %s the %s respawned at %s" % [str(def.get("name", npc_id)), str(def.get("title", "")), pos])

# Scan for valid house rooms near a tile position.
func _find_valid_houses(center: Vector2i, radius: int) -> Array:
	var result: Array = []
	if Housing == null:
		return result
	var x0: int = center.x - radius
	var x1: int = center.x + radius
	var z0: int = center.y - radius
	var z1: int = center.y + radius
	# Check each air cell as potential room center
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if world.get_tile(x, 0, z) != Constants.T_AIR:
				continue
			var check: Dictionary = Housing.check(world, x, z)
			if bool(check.get("ok", false)):
				# Use the center of the rect as the house position
				var rect: Rect2i = check.get("rect", Rect2i())
				var hx: int = int(rect.position.x + rect.size.x / 2)
				var hz: int = int(rect.position.y + rect.size.y / 2)
				result.append(Vector2i(hx, hz))
	return result

# Pick a spawn position at the nearest screen edge, walking toward target.
func _spawn_edge_position(target: Vector2) -> Vector2:
	if player == null:
		return target
	var player_pos: Vector2 = player.global_position
	var dx: float = target.x - player_pos.x
	var dz: float = target.y - player_pos.y
	# Spawn from the edge closest to the target direction
	var margin: float = 60.0
	if absi(dx) > absi(dz):
		# Spawn from left or right edge
		var sx: float = player_pos.x + (margin if dx > 0 else -margin)
		var sy: float = player_pos.y
		return Vector2(sx, sy)
	else:
		# Spawn from top or bottom edge
		var sx: float = player_pos.x
		var sy: float = player_pos.y + (margin if dz > 0 else -margin)
		return Vector2(sx, sy)


# Find a TownNPC whose hitbox contains the given world position.
func _npc_at_world_pos(pos: Vector2) -> Node:
	for npc in get_tree().get_nodes_in_group("town_npcs"):
		if npc is TownNPC:
			var r := Rect2(npc.global_position - Vector2(16.0, 48.0), Vector2(32.0, 64.0))
			if r.has_point(pos):
				return npc
	return null

# Open the chest storage UI at the given chest cell.
func _open_chest_at(cell: Vector3i) -> void:
	if storage_ui == null or world == null or player == null:
		return
	# Close the inventory sheet if open so the two UIs don't fight over the
	# cursor and held stack.
	if inventory_ui != null and inventory_ui.visible:
		inventory_ui.call("close")
	storage_ui.setup(player, world, cell)
	storage_ui.open()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Toggle a door between open and closed.
func _toggle_door_at(cell: Vector3i) -> void:
	var t: int = world.get_tile(cell.x, 0, cell.z)
	var open_id: int
	if t == Constants.T_DOOR:
		open_id = Constants.T_DOOR_OPEN
	elif t == Constants.T_IRON_DOOR:
		# Iron door has no open variant yet; toggle to regular door open for now.
		open_id = Constants.T_DOOR_OPEN
	elif t == Constants.T_DOOR_OPEN:
		open_id = Constants.T_DOOR
	else:
		return
	world.set_tile(cell.x, 0, cell.z, open_id)
	world_renderer.notify_tile_edited(cell)
	chunk_manager.notify_tile_changed(cell.x, cell.z)

# Open pylon teleport menu at the given pylon tile.
func _open_pylon_menu(px: int, pz: int) -> void:
	if Pylon == null or player == null:
		return
	var pylons: Array = Pylon.get_pylons()
	var destinations: Array = []
	for p in pylons:
		var tile: Variant = p.get("tile", null)
		if not (tile is Vector2i):
			continue
		if int(tile.x) == px and int(tile.y) == pz:
			continue  # skip self
		if not bool(p.get("working", false)):
			continue  # skip non-working
		destinations.append(p)
	if destinations.is_empty():
		print("[PYLON] No working pylons to travel to.")
		return
	# Teleport to the first available destination (simple implementation)
	var dest: Dictionary = destinations[0]
	var dtile: Vector2i = dest.get("tile", Vector2i(0, 0))
	var dest_pos: Vector2 = Constants.tile_to_screen(dtile.x, dtile.y)
	# Fade and teleport
	if player != null:
		player.global_position = dest_pos
	print("[PYLON] Teleported to %s Pylon." % str(dest.get("biome", "unknown")))

# Scan world edits for placed pylons and register them in Town.
func _scan_world_pylons() -> void:
	if Town == null or world == null:
		return
	var pylon_tiles: Array = [
		Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
		Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
		Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL,
	]
	# Check a reasonable region around spawn for placed pylons
	# (pylons are player-placed, so they'd be near towns)
	var spawn: Vector3i = world.find_spawn()
	var radius: int = 50
	for z in range(spawn.z - radius, spawn.z + radius + 1):
		for x in range(spawn.x - radius, spawn.x + radius + 1):
			var t: int = world.get_tile(x, 0, z)
			if t in pylon_tiles:
				# Only register if not already in Town.pylons
				var already: bool = false
				for p in Town.pylons:
					var pt: Variant = p.get("tile", null)
					if pt is Vector2i and int(pt.x) == x and int(pt.y) == z:
						already = true
						break
				if not already:
					Town.pylons.append({ "id": t, "tile": Vector2i(x, z), "biome": Pylon.PYLON_TILE_BIOME.get(t, "") })
	if Town.pylons.size() > 0:
		Town.town_changed.emit()

# Find an enemy under the given world position, to avoid placing over them.
func _enemy_at_world_pos(pos: Vector2) -> Node:
	if player == null:
		return null
	var r := Rect2(pos - Vector2(16.0, 16.0), Vector2(32.0, 32.0))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var er := Rect2(enemy.global_position - Vector2(16.0, 16.0), Vector2(32.0, 32.0))
		if er.has_point(pos):
			return enemy
	return null


# The player is a box roughly one tile wide and two tall standing on the ground
# tile, so the two levels at and above the feet have to be walkable.
func _spawn_column_clear(x: int, body_z: int) -> bool:
	if Constants.is_solid(world.get_tile(x, 0, body_z)):
		return false
	# Task 15c: the 44 px body needs three clear tiles.
	for k in 3:
		if Constants.is_solid(world.get_tile(x, 0, body_z + k)):
			return false
	return true


# ============================================================
#	Input
# ============================================================

func _unhandled_input(event: InputEvent) -> void:
	if CREATIVE_MODE and event.is_action_pressed("cycle_tile"):
		_cycle(1)
		return
	# * (ASCII 42), layout-agnostic: QWERTY Shift+8 and AZERTY both produce it.
	# F8/F9 are Godot editor shortcuts and ` opens the terminal — all off-limits.
	if DEV_WEAPON_KEY and event is InputEventKey and (event as InputEventKey).pressed \
			and not (event as InputEventKey).echo and (event as InputEventKey).unicode == 42:
		_toggle_debug_menu()
		return

	# F9 drops a slime right next to the player, for testing contact damage.
	if DEV_WEAPON_KEY and event is InputEventKey and (event as InputEventKey).pressed \
			and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_F9:
		var spawner: Node = get_node_or_null("EnemySpawner")
		if spawner != null and player != null:
			var dir: float = -1.0 if player.facing.x < 0.0 else 1.0
			spawner.call("spawn_slime", player.global_position + Vector2(48.0 * dir, -2.0))
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		# Left click is handled by the hold-to-mine controller in _process, so
		# it is deliberately absent here. Right click places instantly.
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			# Rails pack: right-click a rail in reach to ride it (Terraria's way in).
			if _try_board_clicked(hover_cell):
				return
			# Boss summon items and the Altar of Calling are used, not placed (task 14).
			var held: ItemDef = _hotbar_item()
			if held != null and Bosses.try_use_item(held.id):
				return
			# Right-click with hammer breaks walls (Issue 8)
			if held != null and held.tool_kind == "hammer":
				var cell := hover_cell
				if cell.x >= -1000 and world != null:
					var wall_id: int = world.get_wall(cell.x, 0, cell.z)
					if wall_id != Constants.WALL_NONE:
						# Break the wall
						if world.dig_wall(cell.x, 0, cell.z):
							var item_id: String = ItemRegistry.item_for_wall(wall_id)
							if particles != null:
								particles.burst(
									Constants.tile_rect(cell.x, cell.z).get_center(),
									Constants.side_color(wall_id),
								)
							if audio_manager != null:
								audio_manager.play_sfx("break_stone", Constants.tile_rect(cell.x, cell.z).get_center())
							if not item_id.is_empty():
								_spawn_drop(item_id, cell)
							return
		# Right click now INTERACTS instead of placing blocks.
		# Do not interact with the world while the storage sheet is open.
		if storage_ui != null and storage_ui.visible:
			return
		var world_pos: Vector2 = get_global_mouse_position()
		var cell: Vector3i = hover_cell
		# 1. NPC under cursor?
		var npc: Node = _npc_at_world_pos(world_pos)
		if npc != null and npc is TownNPC:
			Town.open_talk(npc.npc_id)
			return
		# 2. Chest tile?
		if cell.x >= -1000 and world != null and world.get_tile(cell.x, 0, cell.z) == Constants.T_CHEST:
			_open_chest_at(cell)
			return
		# 3. Door tile?
		if cell.x >= -1000 and world != null and world.get_tile(cell.x, 0, cell.z) in [Constants.T_DOOR, Constants.T_IRON_DOOR, Constants.T_DOOR_OPEN]:
			_toggle_door_at(cell)
			return
		# 4. Pylon tile?
		if cell.x >= -1000 and world != null and Pylon != null:
			var p_tile: int = world.get_tile(cell.x, 0, cell.z)
			if Pylon.pylon_at(cell.x, cell.z) != null:
				_open_pylon_menu(cell.x, cell.z)
				return
		# 5. Crafting stations / furniture / empty → do nothing.
		return


# Rails pack: right-click on a rail in reach boards it (Terraria's way in).
func _try_board_clicked(cell: Vector3i) -> bool:
	if player == null or player.minecart == null or cell.x < -1000:
		return false
	if player.minecart.is_riding():
		return false
	if not Constants.is_rail(world.get_tile(cell.x, 0, cell.z)):
		return false
	if not hover_in_reach:
		return false
	return player.minecart.board_at(Vector2i(cell.x, cell.z))


# Gives the next `count` special weapons (cycling through all 208).
func give_next_weapons(count: int) -> void:
	var ids: Array[String] = ItemRegistry.special_weapon_ids()
	if ids.is_empty():
		return
	for i in count:
		player.inventory.add_item(ids[_dev_weapon_index % ids.size()], 1)
		_dev_weapon_index += 1


# ============================================================
#	Debug menu (the * key)
# ============================================================

func _toggle_debug_menu() -> void:
	if _debug_menu == null:
		_debug_menu = DebugMenu.new()
		_debug_menu.name = "DebugMenu"
		add_child(_debug_menu)
		_debug_menu.setup(player)
		_debug_menu.add_option("Give 10 next weapons", give_next_weapons.bind(10))
		_debug_menu.add_option("Browse Items...", _debug_menu.show_browse_items)
		_debug_menu.add_option("Give Item by ID", _debug_menu.show_give_section)
		_debug_menu.add_option("Toggle god mode", _debug_toggle_god_mode)
		_debug_menu.add_option("Toggle ghost mode", _debug_toggle_ghost_mode)
		_debug_menu.add_option("Teleport to spawn", _debug_teleport_to_spawn)
		_debug_menu.add_option("Full heal", _debug_full_heal)
		_debug_menu.add_option("Print player state", _debug_print_state)
		_debug_menu.add_option("Renown +500", _debug_renown_add.bind(500.0))
		_debug_menu.add_option("Renown: defeat the next gate boss", _debug_renown_gate)
		_debug_menu.add_option("Boss: summon next (cycles all 16)", _debug_summon_next_boss)
		_debug_menu.add_option("Boss: kill the current boss", _debug_kill_boss)
		_debug_menu.add_option("Boss: mark all beaten (wake every ore)", Bosses.debug_defeat_all)
		_debug_menu.add_option("Boss: give all summon items + altar", _debug_give_boss_items)
		_debug_menu.add_option("Game Speed: x1", _debug_set_speed.bind(1.0))
		_debug_menu.add_option("Game Speed: x2", _debug_set_speed.bind(2.0))
		_debug_menu.add_option("Game Speed: x10", _debug_set_speed.bind(10.0))
		_debug_menu.add_option("Game Speed: x100", _debug_set_speed.bind(100.0))
		_debug_menu.add_option("Spawn All NPCs", debug_spawn_all_npcs)
		var dn: Node = get_node_or_null("/root/DayNight")
		var w: Node = get_node_or_null("/root/Weather")
		if dn != null:
			_debug_menu.add_option("Time: Dawn", func(): dn.skip_to(6.0))
			_debug_menu.add_option("Time: Noon", func(): dn.skip_to(12.0))
			_debug_menu.add_option("Time: Dusk", func(): dn.skip_to(18.0))
			_debug_menu.add_option("Time: Midnight", func(): dn.skip_to(0.0))
		if w != null:
			_debug_menu.add_option("Weather: Clear", func(): if w.has_method("set_weather"): w.set_weather("clear"))
			_debug_menu.add_option("Weather: Rain", func(): if w.has_method("set_weather"): w.set_weather("rain"))
			_debug_menu.add_option("Weather: Snow", func(): if w.has_method("set_weather"): w.set_weather("snow"))
			_debug_menu.add_option("Weather: Thunderstorm", func(): if w.has_method("set_weather"): w.set_weather("storm"))
	if _debug_menu.is_open:
		_debug_menu.close()
		return
	_debug_menu.open()


# The flag lives as meta on the player so the damage pipeline (task 11A) can
# check player.get_meta("debug_god_mode", false) and return 0 damage while true.
func _debug_toggle_god_mode() -> void:
	if player == null:
		return
	var on: bool = not bool(player.get_meta(DebugMenu.GOD_MODE_META, false))
	player.set_meta(DebugMenu.GOD_MODE_META, on)
	print("[Debug] god mode: %s" % ("ON" if on else "OFF"))


# Ghost mode is noclip flight for world building: no tile collision, no gravity,
# and movement in every direction. It is stored beside god mode as player meta
# and checked at the top of VortexPlayer._physics_process. Turning it on also
# turns god mode on, because flying through rock while enemies chew on you is
# not what a build tool is for; turning god mode back off does NOT turn ghost
# mode off, so the two can be driven independently from here.
func _debug_toggle_ghost_mode() -> void:
	if player == null:
		return
	var on: bool = not bool(player.get_meta(DebugMenu.GHOST_MODE_META, false))
	player.set_meta(DebugMenu.GHOST_MODE_META, on)
	if on and not bool(player.get_meta(DebugMenu.GOD_MODE_META, false)):
		player.set_meta(DebugMenu.GOD_MODE_META, true)
		print("[Debug] god mode: ON (forced by ghost mode)")
	print("[Debug] ghost mode: %s" % ("ON" if on else "OFF"))


# Same stand-level resolution as _build_player(): find_spawn() plus the walk up
# to the first clear two-tile column, but without any death bookkeeping.
func _debug_teleport_to_spawn() -> void:
	if player == null:
		return
	var spawn: Vector3i = world.find_spawn()
	player.set_tile_pos(Vector2(float(spawn.x) + 0.5, float(spawn.z)))


func _debug_renown_add(amount: float) -> void:
	var renown: Node = _renown()
	if renown != null:
		renown.call("award", "debug", amount, "debug menu")


func _debug_renown_gate() -> void:
	var renown: Node = _renown()
	if renown == null:
		return
	var gate: Dictionary = renown.call("current_gate")
	if gate.is_empty():
		var caps: Array = (renown.get("data") as Dictionary).get("caps", [])
		var bosses: Dictionary = renown.get("bosses")
		for g: Variant in caps:
			if not bosses.has(str((g as Dictionary)["boss"])):
				gate = g
				break
	if not gate.is_empty():
		renown.call("boss_defeated", str(gate["boss"]))


var _debug_boss_index: int = 0


func _debug_summon_next_boss() -> void:
	var ids: Array = BossData.ids()
	var id: String = String(ids[_debug_boss_index % ids.size()])
	_debug_boss_index += 1
	print("[Debug] summoning %s" % id)
	Bosses.begin_summon(id, "debug")


func _debug_kill_boss() -> void:
	if Bosses.active != null and is_instance_valid(Bosses.active):
		var h: Health = Bosses.active.get("health")
		h.set("locked", false)
		h.take_damage(DamageInfo.make(999999, DamageInfo.Team.PLAYER))


func _debug_give_boss_items() -> void:
	for id: String in BossData.ids():
		player.inventory.add_item(String((BossData.get_boss(id).get("summon", {}) as Dictionary).get("item", "")), 1)
	player.inventory.add_item("altar_of_calling", 1)


func _debug_set_speed(mult: float) -> void:
	game_speed_mult = mult
	if player != null:
		player.game_speed_mult = mult
	print("[Debug] game_speed_mult = %s" % str(game_speed_mult))


func _debug_full_heal() -> void:
	print("no health system yet")


func _debug_print_state() -> void:
	if player == null:
		return
	var p: Vector2 = player.get_tile_pos()
	var biome: String = world.biome_id_at(int(floor(p.x)), player.current_z) if world != null else "unknown"
	var held: ItemDef = _hotbar_item()
	print("[Debug] position: (%.1f, %d) | chunk: c(%d, %d) | biome: %s | hp: no health system yet | item: %s | fps: %d" % [
		p.x,
		player.current_z,
		chunk_manager.last_player_chunk.x,
		chunk_manager.last_player_chunk.y,
		biome,
		held.item_name if held != null else "Hand",
		Engine.get_frames_per_second(),
	])


func _cycle(dir: int) -> void:
	var idx := TILE_PALETTE.find(selected_tile)
	if idx < 0:
		idx = 0
	idx = (idx + dir + TILE_PALETTE.size()) % TILE_PALETTE.size()
	selected_tile = TILE_PALETTE[idx]


# A tile finished mining. Clear it, throw debris, and drop whatever it yields.
func _on_tile_broken(cell: Vector3i, tile: int) -> void:
	var was_placed: bool = _is_player_placed(cell)
	if not world.dig(cell.x, 0, cell.z):
		return
	var renown: Node = _renown()
	if renown != null:
		renown.call("on_tile_mined", Constants.tile_name(tile), _depth_at(cell.x, cell.z), was_placed)
	world_renderer.notify_tile_edited(cell)
	if rail_layer != null:
		rail_layer.notify_tile_edited(cell)
	# The terrain changed but the loaded chunk set did not, so TreeLayer and
	# DecorLayer would keep their cached props floating over the new hole until
	# the player crossed a chunk boundary. Nudge them now.
	chunk_manager.notify_tile_changed(cell.x, cell.z)
	if particles != null:
		particles.burst(
			Constants.tile_rect(cell.x, cell.z).get_center(),
			Constants.side_color(tile),
		)
	if ore_sfx != null:
		ore_sfx.play_break(tile, Constants.tile_rect(cell.x, cell.z).get_center())
	if audio_manager != null:
		var material := AudioManager.get_material_for_tile(tile)
		if material != "":
			var break_sfx := AudioManager.get_break_sfx(material)
			if break_sfx != "":
				audio_manager.play_sfx(break_sfx, Constants.tile_rect(cell.x, cell.z).get_center())
	var item_id: String = ItemRegistry.item_for_tile(tile)
	if not item_id.is_empty():
		_spawn_drop(item_id, cell)
	# Bones and skulls from Stonebeds stone, mining counters for boss spawns (task 14).
	for extra: Variant in Bosses.on_tile_broken(cell, tile):
		_spawn_drop(String((extra as Dictionary)["id"]), cell, int((extra as Dictionary)["count"]))


# A tree finished chopping: remove it for good and drop its wood.
func _on_tree_felled(cell: Vector3i) -> void:
	if tree_layer == null:
		return
	var drop: Dictionary = tree_layer.fell(cell.x, cell.z)
	if drop.is_empty():
		return
	Bosses.on_tree_felled()
	if particles != null:
		particles.burst(Constants.tile_rect(cell.x, cell.z).get_center(), Color(0.45, 0.32, 0.20))
	_spawn_drop(str(drop["item_id"]), cell, int(drop["count"]))
	if audio_manager != null:
		audio_manager.play_sfx("tree_fall", Constants.tile_rect(cell.x, cell.z).get_center())
	var renown: Node = _renown()
	if renown != null:
		renown.call("on_tree_felled")


# A wall was knocked down with a hammer. Dig it and drop the wall item.
func _on_wall_broken(cell: Vector3i, wall: int) -> void:
	var item_id: String = ItemRegistry.item_for_wall(wall)
	if not world.dig_wall(cell.x, 0, cell.z):
		return
	if particles != null:
		particles.burst(
			Constants.tile_rect(cell.x, cell.z).get_center(),
			Constants.side_color(wall),
		)
	if audio_manager != null:
		audio_manager.play_sfx("break_stone", Constants.tile_rect(cell.x, cell.z).get_center())
	if not item_id.is_empty():
		_spawn_drop(item_id, cell)


# Right click places the block in the selected hotbar slot and uses one up.
# Rules: in reach, into an empty cell, not inside the player, and touching an
# existing block (no floating blocks in mid-air). CREATIVE_MODE skips them all.
func _place_at(cell: Vector3i) -> void:
	if cell.x < -1000:
		return
	# A held wall item takes the wall path behind the blocks.
	if not CREATIVE_MODE:
		var held_wall: ItemDef = _hotbar_item()
		if held_wall != null and ItemRegistry.wall_for_item(held_wall.id) != Constants.WALL_NONE:
			_place_wall_at(cell, held_wall.id)
			return
	if CREATIVE_MODE and _hotbar_wall() != Constants.WALL_NONE:
		_place_wall_at(cell, "")
		return
	var tile: int = selected_tile
	var item_id: String = ""
	if not CREATIVE_MODE:
		var held: ItemDef = _hotbar_item()
		if held == null:
			return
		item_id = held.id
		tile = ItemRegistry.tile_for_item(item_id)
		if tile == Constants.T_AIR:
			return
		if not hover_in_reach:
			return
		# Rails pack: track is a prop, so it may go where the player stands, but
		# it needs ground under it or a rail beside it to join.
		if Constants.is_rail(tile):
			if not _rail_supported(cell):
				return
			tile = _rail_tile_for_placement(cell, tile)
		else:
			if _overlaps_player(cell):
				return
			if not _has_solid_neighbour(cell):
				return
		# Pylon placement validation
		if Pylon != null and tile in [Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
				Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
				Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL]:
			var pcheck: Dictionary = Pylon.can_place_pylon(tile, cell.x, cell.z, world)
			if not bool(pcheck.get("ok", false)):
				print("[PYLON] %s" % str(pcheck.get("reason", "")))
				return
	if world.place(cell.x, 0, cell.z, tile):
		Bosses.on_tile_placed(tile)
		if not item_id.is_empty():
			player.inventory.remove_item(item_id, 1)
			var renown: Node = _renown()
			if renown != null:
				renown.call("on_tile_placed")
		world_renderer.notify_tile_edited(cell)
		if rail_layer != null:
			rail_layer.notify_tile_edited(cell)
			if Constants.is_rail(tile):
				_reshape_rails_around(cell)
		chunk_manager.notify_tile_changed(cell.x, cell.z)
		# Register pylon in Town state
		if Pylon != null and tile in [Constants.T_PYLON_VERDANT, Constants.T_PYLON_FOREST, Constants.T_PYLON_DESERT,
				Constants.T_PYLON_TUNDRA, Constants.T_PYLON_CAVERNS, Constants.T_PYLON_CRYSTAL,
				Constants.T_PYLON_FUNGAL, Constants.T_PYLON_ASH, Constants.T_PYLON_WELL]:
			var presult: Dictionary = Pylon.place_pylon(tile, cell.x, cell.z, world)
			if not bool(presult.get("ok", false)):
				print("[PYLON] %s" % str(presult.get("reason", "")))
		if audio_manager != null:
			var material := AudioManager.get_material_for_tile(tile)
			if material != "":
				var place_sfx := AudioManager.get_place_sfx(material)
				if place_sfx != "":
					audio_manager.play_sfx(place_sfx, Constants.tile_rect(cell.x, cell.z).get_center())

	# Right click with a wall item on the hotbar: writes behind the blocks.
	# Rules mirror the block path: in reach, wall cell empty, the front cell open
	# (walls go up behind open space, not inside solid blocks), and an existing
	# wall neighbour so rooms grow from rooms. The front cell may be inside the
	# player: walls are backdrop, never solid.
func _place_wall_at(cell: Vector3i, item_id: String) -> void:
	var wall: int = _hotbar_wall() if CREATIVE_MODE else ItemRegistry.wall_for_item(item_id)
	if wall == Constants.WALL_NONE:
		return
	if not CREATIVE_MODE and not hover_in_reach:
		return
	if world.get_tile(cell.x, 0, cell.z) != Constants.T_AIR:
		return
	if world.get_wall(cell.x, 0, cell.z) != Constants.WALL_NONE:
		return
	if not _has_wall_neighbour(cell):
		return
	if world.place_wall(cell.x, 0, cell.z, wall):
		if not CREATIVE_MODE and not item_id.is_empty():
			player.inventory.remove_item(item_id, 1)


# True when one of the four neighbours already has a wall, so a new room
# attaches to an old one instead of floating in the dark.
func _has_wall_neighbour(cell: Vector3i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if world.get_tile(cell.x + d.x, 0, cell.z + d.y) != Constants.T_AIR:
			return true
	return false


# The ItemDef in the selected hotbar slot, or null for an empty hand.
func _hotbar_item() -> ItemDef:
	if player == null:
		return null
	var slot: Variant = player.inventory.get_hotbar_selected()
	if slot == null:
		return null
	return ItemRegistry.get_item(str((slot as Dictionary)["item_id"]))


# The tile the selected hotbar item would place, or T_AIR.
func _hotbar_tile() -> int:
	var held: ItemDef = _hotbar_item()
	if held == null:
		return Constants.T_AIR
	return ItemRegistry.tile_for_item(held.id)


# The wall the selected hotbar item would place, or WALL_NONE.
func _hotbar_wall() -> int:
	var held: ItemDef = _hotbar_item()
	if held == null:
		return Constants.WALL_NONE
	return ItemRegistry.wall_for_item(held.id)


# Renown (task 16A). Reached by path so main.gd still runs without the autoload.
func _renown() -> Node:
	return get_node_or_null("/root/Renown")


# Tiles below the local surface (0 at or above it).
func _depth_at(x: int, z: int) -> int:
	return maxi(0, world.get_surface_z(x, 0) - z)


# True when the tile in this cell was put there by the player, not the world.
func _is_player_placed(cell: Vector3i) -> bool:
	var key := Vector3i(cell.x, 0, cell.z)
	return world.edits.has(key) and int(world.edits[key]) != Constants.T_AIR


# Renown rank perks on the player's body (task 16D): max life, max mana,
# defense. Base values are read once from PlayerCombat, so perks never stack.
# Task 15a's stats pipeline takes this over later.
var _combat_base: Dictionary = {}

func _apply_renown_perks() -> void:
	var renown: Node = _renown()
	if renown == null or player_combat == null or player_combat.health == null:
		return
	var h: Health = player_combat.health
	if _combat_base.is_empty():
		_combat_base = {"max_hp": player_combat.max_hp, "max_mana": player_combat.max_mana, "defense": h.defense}
	var hp_max: int = int(_combat_base["max_hp"]) + int(renown.call("stat_bonus", "max_life"))
	var grow: int = hp_max - h.max_hp
	player_combat.max_hp = hp_max
	h.max_hp = hp_max
	if grow > 0:
		h.heal(grow)
	h.hp = mini(h.hp, hp_max)
	player_combat.max_mana = int(_combat_base["max_mana"]) + int(renown.call("stat_bonus", "max_mana"))
	player_combat.mana = minf(player_combat.mana, float(player_combat.max_mana))
	h.defense = int(_combat_base["defense"]) + int(renown.call("stat_bonus", "defense"))


# Armor equipment perks (Task 37): defense and set bonuses layered on the same
# _combat_base so nothing stacks twice. Runs after renown so armor defense
# adds on top of base + renown defense.
func _apply_armor_perks(_slot: String = "") -> void:
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	if equip == null or player_combat == null or player_combat.health == null:
		return
	var h: Health = player_combat.health
	if _combat_base.is_empty():
		_combat_base = {"max_hp": player_combat.max_hp, "max_mana": player_combat.max_mana, "defense": h.defense}
	
	# Armor defense adds to base + renown
	var armor_def: int = equip.total_defense()
	var renown_def: int = 0
	var renown: Node = _renown()
	if renown != null:
		renown_def = int(renown.call("stat_bonus", "defense"))
	h.defense = int(_combat_base["defense"]) + renown_def + armor_def
	
	# Set bonuses: apply via renown's stat_bonus pipeline where possible
	_apply_set_bonuses(equip)


func _apply_set_bonuses(equip: Node) -> void:
	var active: Array = equip.active_set_ids()
	for set_id: String in active:
		var mech: Dictionary = ArmorSets.mechanics(set_id)
		var mods: Array = (mech.get("mods", []) as Array)
		# Mods are conditional stat multipliers like {"stat": "melee_mult", "add": 0.15, "when": {...}}
		# For now, we skip these as they require combat hooks (Task 39).
		# They will be handled by ArmorEffects when Task 39 lands.
		pass


# Armor visuals (Task 38): update CharacterRig armor layers from equipped items.
# Uses real rig sprites from assets/sprites/character/armor/ with set-based palette colors.
func _update_armor_visuals(_slot: String = "") -> void:
	#print("[ARMOR] called")
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	var body: Node = player.get_node_or_null("Body")
	#print("[ARMOR] equip=", equip, " body=", body)
	if equip == null or body == null: return
	var rig: Node = body.get("rig")
	#print("[ARMOR] rig=", rig, " has_method=", rig != null and rig.has_method("set_armor_piece"))
	if rig == null or not rig.has_method("set_armor_piece"): return
	#for slot in equip.get_all_equipped():
	#    print("[ARMOR] slot=", slot, " item=", equip.get_equipped(slot))
	
	# Get character fit (gender + body type) for rig sprite variants
	# GDScript's `or` returns a bool, not the first truthy operand, so the
	# fallbacks are spelled out (this path never ran while the equipment node
	# was unnamed, which is how `x or {}` survived here).
	var char_v: Variant = player.get("character")
	var char: Dictionary = char_v if char_v is Dictionary else {}
	var app_v: Variant = char.get("appearance", {})
	var app: Dictionary = app_v if app_v is Dictionary else {}
	var gender: String = str(app.get("gender", "male"))
	var body_type: String = str(app.get("body", "average"))
	var fit: String = "%s_%s" % [gender, body_type]

	# Read the rig's current fit (CharacterRig.fit) for per-fit overlay routing.
	# Fall back to male_average for unknown variants (e.g. a new race added later).
	var known_fits: Array = [
		"male_average", "male_fat", "male_muscular", "male_skinny",
		"female_average", "female_fat", "female_muscular", "female_skinny"
	]
	var rig_fit: String = "male_average"
	if rig is CharacterRig:
		rig_fit = (rig as CharacterRig).fit
	if not known_fits.has(rig_fit):
		push_warning("CharacterRig.fit '%s' is not a known variant, falling back to male_average" % rig_fit)
		rig_fit = "male_average"
	
	# Slot mapping: equipment slot -> rig piece
	var slot_map: Dictionary = {"head": "helmet", "body": "chest", "legs": "legs", "feet": "boots"}
	# HD armor pack: per-slot base strings for the six full-frame sprites.
	var hd_bases: Dictionary = {}
	
	# Class affinity -> rig sprite type mapping
	var class_to_type: Dictionary = {
		"warrior": "plate",
		"mage": "robe",
		"ranger": "leather",
		"summoner": "wraps"
	}
	# Helmet subtype per class
	var class_to_helmet: Dictionary = {
		"warrior": "helm",
		"mage": "hood",
		"ranger": "circlet",
		"summoner": "cowl"
	}
	
	for slot: String in equip.get_all_equipped():
		var item_id: String = equip.get_equipped(slot)
		if item_id.is_empty():
			if slot_map.has(slot):
				rig.set_armor_piece(slot_map[slot], "", [], [], "full")
			continue
		
		var def: ItemDef = ItemRegistry.get_item(item_id)
		if def == null:
			continue
		
		var piece: String = slot_map.get(slot, "")
		if piece.is_empty():
			continue

		# HD armor pack: derive the base string for this slot and record it
		# only when the HD texture actually exists (so missing art never hides
		# the piece entirely).
		var hd_base: String = ItemRegistry.armor_hd_base(item_id, slot)
		if not hd_base.is_empty():
			var hd_suffixes: Array[String]
			match slot:
				"head": hd_suffixes = CharacterRig.HD_HEAD_SUFFIXES
				"body": hd_suffixes = CharacterRig.HD_BODY_SUFFIXES
				"legs": hd_suffixes = CharacterRig.HD_LEGS_SUFFIXES
				"feet": hd_suffixes = CharacterRig.HD_FEET_SUFFIXES
				_: hd_suffixes = []
			if not hd_suffixes.is_empty() and not CharacterRig._find_hd(hd_base, hd_suffixes).is_empty():
				hd_bases[slot] = hd_base
		
		# Determine colors: use set colors if piece belongs to a set, else item colors
		var set_id: String = str(def.raw.get("armor_set_id", ""))
		var main_color: String
		var accent_color: String
		if not set_id.is_empty() and ArmorSets.has_set(set_id):
			var set_data: Dictionary = ArmorSets.get_set(set_id)
			# All pieces in a set share the same colors; grab from first piece
			var pieces: Array = set_data.get("pieces", [])
			if pieces.size() > 0:
				var first_piece: ItemDef = ItemRegistry.get_item(str(pieces[0]))
				if first_piece != null:
					main_color = str(first_piece.raw.get("icon_color", "#888888"))
					accent_color = str(first_piece.raw.get("icon_accent", "#aaaaaa"))
				else:
					main_color = str(def.raw.get("icon_color", "#888888"))
					accent_color = str(def.raw.get("icon_accent", "#aaaaaa"))
			else:
				main_color = str(def.raw.get("icon_color", "#888888"))
				accent_color = str(def.raw.get("icon_accent", "#aaaaaa"))
		else:
			main_color = str(def.raw.get("icon_color", "#888888"))
			accent_color = str(def.raw.get("icon_accent", "#aaaaaa"))
		
		var main_ramp: Array = _color_to_ramp(main_color)
		var accent_ramp: Array = _color_to_ramp(accent_color)
		
		# Build art key for rig sprite
		var art_key: String = ""
		var armor_type: String = class_to_type.get(str(def.raw.get("class_affinity", "warrior")), "plate")
		
		# Try per-set overlay first (Task 39 + Task 40 fit routing)
		var overlay_key: String = ""
		if not set_id.is_empty() and ArmorSets.has_set(set_id):
			var set_data: Dictionary = ArmorSets.get_set(set_id)
			var overlay_paths: Dictionary = set_data.get("overlay", {})
			var overlay_slot_map: Dictionary = {"head": "head", "body": "body", "legs": "leg", "feet": "foot"}
			var overlay_piece: String = overlay_slot_map.get(slot, "")
			if not overlay_piece.is_empty() and overlay_paths.has(overlay_piece):
				var overlay_path: String = str(overlay_paths[overlay_piece])
				var filename: String = overlay_path.get_file().get_basename()
				# Fit-specific overlay (Task 40) — prefer over legacy flat (Task 39)
				var fit_overlay_tex: String = "res://assets/armor/overlays/%s/%s.png" % [rig_fit, filename]
				if ResourceLoader.exists(fit_overlay_tex):
					# Relative key from ART_DIR (res://assets/sprites/character/) to armor/overlays/{fit}/
					# character/ -> sprites/ -> assets/ -> armor/overlays/{fit}/
					overlay_key = "../../armor/overlays/%s/%s" % [rig_fit, filename]
				elif ResourceLoader.exists(overlay_path):
					# Legacy flat overlay (Task 39 backwards compatibility)
					overlay_key = "../../armor/overlays/%s" % filename
		
		if not overlay_key.is_empty():
			art_key = overlay_key
		elif piece == "helmet":
			var helmet_type: String = class_to_helmet.get(str(def.raw.get("class_affinity", "warrior")), "helm")
			art_key = "armor/helmet_%s" % helmet_type
		else:
			# Rig sprites use gender_body variant (e.g., "plate_chest_male_average")
			art_key = "armor/%s_%s_%s" % [armor_type, piece, rig_fit]
		
		# Verify texture exists, fall back to male_average if not
		var tex_path: String = "res://assets/sprites/character/%s.png" % art_key
		#print("[ARMOR] art_key=", art_key, " tex_path=", tex_path, " exists=", ResourceLoader.exists(tex_path))
		if not ResourceLoader.exists(tex_path):
			var fallback_fit: String = "male_average"
			if piece == "helmet":
				# Helmet types don't have gender/body variants
				art_key = ""
			else:
				art_key = "armor/%s_%s_%s" % [armor_type, piece, fallback_fit]
				tex_path = "res://assets/sprites/character/%s.png" % art_key
				#print("[ARMOR] fallback tex_path=", tex_path, " exists=", ResourceLoader.exists(tex_path))
				if not ResourceLoader.exists(tex_path):
					art_key = ""
		
		var hair_mode: String = "full"
		if piece == "helmet":
			hair_mode = "partial"
		
		rig.set_armor_piece(piece, art_key, main_ramp, accent_ramp, hair_mode)

	# Apply the HD armor pack: six full-frame sprites that bypass the palette
	# shader. When a slot has HD art, hide the matching palette armor node so
	# the piece is not drawn twice.
	if rig.has_method("load_hd_armor"):
		rig.load_hd_armor(hd_bases)
	for slot: String in hd_bases.keys():
		var piece: String = slot_map.get(slot, "")
		if not piece.is_empty():
			rig.set_armor_piece(piece, "", [], [], "full")


# Simple 6-step ramp from a base color (lighter to darker).
func _color_to_ramp(hex_color: String) -> Array:
	var base: Color = Color(hex_color)
	var out: Array = []
	for i in 6:
		var t: float = float(i) / 5.0
		# Brighten then darken: middle is base, ends are lighter/darker
		var c: Color = base.lerp(Color(1, 1, 1), 0.3 * abs(1.0 - t * 2.0))
		out.append(c.to_html(false))
	return out


func _overlaps_player(cell: Vector3i) -> bool:
	if player == null:
		return false
	var body := Rect2(
		player.position - Vector2(VortexPlayer.HALF_W, player.body_h),
		Vector2(VortexPlayer.HALF_W * 2.0, player.body_h),
	)
	return body.grow(-1.0).intersects(Constants.tile_rect(cell.x, cell.z))


func _has_solid_neighbour(cell: Vector3i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if world.get_tile(cell.x + d.x, 0, cell.z + d.y) != Constants.T_AIR:
			return true
	return false


# ============================================================
#	Rails pack: placing track and boarding carts
# ============================================================

# Ground under the cell, or a rail in a neighbouring column it can join.
func _rail_supported(cell: Vector3i) -> bool:
	if Constants.is_solid(world.get_tile(cell.x, 0, cell.z - 1)):
		return true
	for n: Vector2i in RailShapes.neighbours(cell.x, cell.z):
		if Constants.is_rail(world.get_tile(n.x, 0, n.y)):
			return true
	return false


func _rail_get() -> Callable:
	return func(x: int, z: int) -> int: return world.get_tile(x, 0, z)


# Booster faces the way the player faces; plain track takes the slope its
# neighbours ask for.
func _rail_tile_for_placement(cell: Vector3i, tile: int) -> int:
	if tile == Constants.T_RAIL_BOOST_E or tile == Constants.T_RAIL_BOOST_W:
		return RailShapes.boost_for_facing(player.facing.x)
	return RailShapes.auto_shape(_rail_get(), cell.x, cell.z, tile)


# After a rail lands, neighbours that should now ramp up into it (or flatten)
# are re-laid through the one edit entry point (dig + place), then the new
# cell is re-checked against them.
func _reshape_rails_around(cell: Vector3i) -> void:
	var get_t: Callable = _rail_get()
	var cells: Array[Vector2i] = RailShapes.neighbours(cell.x, cell.z)
	cells.append(Vector2i(cell.x, cell.z))
	for n: Vector2i in cells:
		var t: int = world.get_tile(n.x, 0, n.y)
		if RailShapes.family_of(t).is_empty():
			continue
		var want: int = RailShapes.auto_shape(get_t, n.x, n.y, t)
		if want == t:
			continue
		if world.dig(n.x, 0, n.y) and world.place(n.x, 0, n.y, want):
			var c := Vector3i(n.x, 0, n.y)
			world_renderer.notify_tile_edited(c)
			rail_layer.notify_tile_edited(c)


func _spawn_drop(item_id: String, cell: Vector3i, count: int = 1) -> Node2D:
	var item: Node2D = DROPPED_ITEM_SCENE.instantiate()
	entities_root.add_child(item)
	item.call("setup", item_id, count, cell, world, player)
	return item


# A slime (or any enemy) died: drop its loot like a mined block.
func _on_enemy_killed(enemy: Node2D, drops: Array) -> void:
	var p: Vector2 = enemy.global_position
	var cell := Vector3i(floori(p.x / Constants.TILE_W), 0, ceili(-(p.y - 1.0) / Constants.TILE_H))
	var renown: Node = _renown()
	if renown != null:
		# A boss carries its HP on a BossHealth child, not on itself, so the
		# flat max_hp a slime has is null here and int(null) would throw.
		var hp: Variant = enemy.get("max_hp")
		if hp == null:
			var h: Node = enemy.get("health")
			hp = h.get("max_hp") if h != null else 0
		renown.call("on_enemy_killed", int(hp), _depth_at(cell.x, cell.z))
	for d: Variant in drops:
		var drop: Dictionary = d
		_spawn_drop(String(drop["id"]), cell, int(drop["count"]))


# Escape is owned by the sheet itself; this only reacts to the open/close the
# sheet reports, so pausing stays in one place.
func _on_inventory_toggled(open: bool) -> void:
	if InputBindings.get_setting("pause_on_inventory", true):
		get_tree().paused = open
	# The sheet draws its own hotbar row where the HUD one sits, its grid over
	# the renown block and its crafting column over the debug lines.
	for n: CanvasItem in [hud_hotbar, renown_hud, hud_label, selector_label, coord_label]:
		if n != null:
			n.visible = not open
	if open:
		if crafting_ui != null:
			crafting_ui.visible = false
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_settings_scene_requested() -> void:
	# The keybind menu is an in-game overlay built in _build_hud(), so opening
	# it is just a visibility toggle + a pause. It used to be a scene change
	# (GameSession.go_to(KEYBIND_MENU_SCENE)), which unloaded main.tscn and
	# rebuilt it — regenerating the world and snapping the player back to
	# spawn every time Settings was closed.
	if inventory_ui != null:
		inventory_ui.visible = false
	if keybind_menu != null:
		print("[SETTINGS] opening")
		keybind_menu.visible = true
	get_tree().paused = true
	print("[SETTINGS] opened/pause set")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_keybind_back() -> void:
	# Back just hides the overlay, unpause, and restores the inventory sheet
	# that Settings was reached from. It never changes the scene, so the world
	# and the player's position are untouched.
	if keybind_menu != null:
		keybind_menu.visible = false
	if inventory_ui != null:
		inventory_ui.visible = true
	get_tree().paused = false


func _on_storage_closed() -> void:
	# The chest sheet closed: unpause and restore mouse visibility so the
	# player can move and fight again.
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE




func _on_save_requested() -> void:
	save_game()


func _on_quit_to_menu_requested() -> void:
	get_tree().paused = false
	save_game()
	GameSession.load_folder = save_folder
	GameSession.go_to(GameSession.MAIN_MENU_SCENE)


func _on_quit_to_desktop_requested() -> void:
	get_tree().paused = false
	save_game()
	get_tree().quit()


# Writes the save. The pause menu's Save button turns into the "Saved"
# confirmation itself, so nothing has to be drawn over the HUD here.
func save_game() -> Error:
	var t0 := Time.get_ticks_usec()
	var err := SaveManager.save(self)
	if err != OK:
		push_error("[Vortex] save failed (error %d)" % err)
		return err
	print("[Vortex] saved '%s' in %.2f ms (%d edits)" % [
		save_folder, float(Time.get_ticks_usec() - t0) / 1000.0, world.edits.size(),
	])
	return OK


func _on_autosave() -> void:
	if world == null:
		return
	SaveManager.save(self)


func _on_crafting_toggle_requested() -> void:
	if crafting_ui == null:
		return
	crafting_ui.visible = not crafting_ui.visible
	if crafting_ui.visible:
		if inventory_ui != null:
			inventory_ui.visible = false
		crafting_ui.call("open")


func _on_drop_requested(item_id: String) -> void:
	var tp: Vector2 = player.get_tile_pos()
	# The drop leaves at the player's own column and level, not under the cursor.
	var cell := Vector3i(int(floor(tp.x)), 0, player.current_z)
	_spawn_drop(item_id, cell)
	if AudioManager != null:
		AudioManager.play_sfx_2d("item_drop")


# A stack thrown out of the inventory sheet. It lands at the player's feet and
# gets a small sideways shove so it does not stack perfectly on the one below.
# Also gives it an upward velocity so it flies out from the player.
func _on_inventory_item_dropped(item_id: String, count: int) -> void:
	var tp: Vector2 = player.get_tile_pos()
	var cell := Vector3i(int(floor(tp.x)), 0, player.current_z)
	var item: Node2D = _spawn_drop(item_id, cell, count)
	if item != null:
		# X: sideways spread, Y: upward (negative in Godot 2D)
		var toss := Vector2(randf_range(-TOSS_SPREAD, TOSS_SPREAD), randf_range(-200.0, -100.0))
		item.set("toss_velocity", toss)
	if AudioManager != null:
		AudioManager.play_sfx_2d("item_drop")


func _on_zoom_changed() -> void:
	# Zooming out widens the visible rect past the built mesh; the renderer only
	# rebuilds on camera movement, so nudge it once the zoom gesture settles.
	if _zoom_timer == null:
		_zoom_timer = Timer.new()
		_zoom_timer.one_shot = true
		_zoom_timer.wait_time = ZOOM_REDRAW_DELAY
		_zoom_timer.timeout.connect(_on_zoom_redraw_timer)
		add_child(_zoom_timer)
	_zoom_timer.start(ZOOM_REDRAW_DELAY)


func _on_zoom_redraw_timer() -> void:
	if world_renderer != null:
		world_renderer.request_redraw()


# Chests come from the world, not from a hand-placed list: the world answers with
# the chamber chest cells around the player and this keeps one node alive per
# cell. The scan runs on a frame counter because the player has to walk 30 tiles
# to reach a new chamber, and chests further than CHEST_DESPAWN_RADIUS view tiles
# are released again — their opened flag lives in the world, so a return trip
# respawns them in the state they were left in.
func _spawn_treasure_chests_near_player() -> void:
	if world == null or player == null or entities_root == null:
		return

	var tp: Vector2 = player.get_tile_pos()
	var px: int = int(floor(tp.x))

	var found: Array[Vector3i] = world.treasure_chests_in_region(
		px - CHEST_SCAN_RADIUS, 0,
		px + CHEST_SCAN_RADIUS, 0
	)
	for cell: Vector3i in found:
		if _chests.has(cell):
			continue
		var chest: Node2D = CHEST_SCENE.instantiate()
		chest.call("setup", cell, world, player)
		entities_root.add_child(chest)
		_chests[cell] = chest

	for cell_key: Variant in _chests.keys():
		var cell: Vector3i = cell_key
		var node: Variant = _chests[cell]
		if not is_instance_valid(node):
			_chests.erase(cell)
			continue
		if absi(cell.x - px) > CHEST_DESPAWN_RADIUS:
			var live: Node = node
			live.queue_free()
			_chests.erase(cell)


func _update_town_npcs() -> void:
	if world == null or player == null or entities_root == null or Town == null:
		return
	var tp: Vector2 = player.get_tile_pos()
	var px: int = int(floor(tp.x))

	# Spawn present NPCs within radius
	for id in Town.present.keys():
		if _town_npcs.has(id):
			continue
		var data: Dictionary = Town.get_npc(id)
		var raw_pos: Variant = data.get("pos", null)
		var pos: Vector2 = Vector2.ZERO
		if raw_pos is Vector2:
			pos = raw_pos as Vector2
		elif raw_pos is String:
			pos = _parse_vector2(raw_pos as String)
		if pos == Vector2.ZERO:
			continue
		# Stored pos is tile coordinates; convert to screen
		var spawn_screen: Vector2 = Constants.tile_to_screen(int(floor(pos.x)), int(floor(pos.y)))
		if absi(pos.x - px) <= TOWN_SPAWN_RADIUS:
			var npc := TownNPC.new()
			npc.npc_id = id
			npc.def = NpcRegistry.get_def(id)
			npc.global_position = spawn_screen
			entities_root.add_child(npc)
			_town_npcs[id] = npc

	# Despawn far NPCs
	for id in _town_npcs.keys():
		var node: Variant = _town_npcs[id]
		if not is_instance_valid(node):
			_town_npcs.erase(id)
			continue
		var npc_pos: Vector2 = (node as Node2D).global_position
		var npc_tile_x: int = int(floor(npc_pos.x / float(Constants.TILE_W)))
		if absi(npc_tile_x - px) > TOWN_DESPAWN_RADIUS:
			(node as Node2D).queue_free()
			_town_npcs.erase(id)


# Parse a Vector2 from its string form (e.g. "(x, y)" or "x,y"). Returns null on failure.
func _parse_vector2(s: String) -> Vector2:
	var t: String = s.strip_edges()
	if t.begins_with("(") and t.ends_with(")"):
		t = t.substr(1, t.length() - 2)
	var parts: PackedStringArray = t.split(",")
	if parts.size() < 2:
		return Vector2.ZERO
	var x: float = float(parts[0].strip_edges())
	var y: float = float(parts[1].strip_edges())
	return Vector2(x, y)
