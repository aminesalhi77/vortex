extends Node2D
## Harness stand-in for scripts/main.gd. It has the same variables the probes
## read (world, player, entities_root, mining, crafting_ui) and contains the
## EXACT wiring the 11A/11B/11C/12 task files tell Cline to add to main.gd,
## so the probes and the wiring are tested together. Not shipped to the game.

const DEFAULT_SEED := 20260227
const DEBUG_KEYS := true

class MockMining extends Node2D:
	var holding: bool = false
	func update(_delta: float, _cell: Vector3i, pressed: bool) -> void:
		holding = pressed

class MockDrop extends Node2D:
	# Mirrors DroppedItem's fall rule after the 11B fix (_ground_z).
	var item_id: String = ""
	var count: int = 1
	var tile_x: int = 0
	var tile_z: float = 0.0
	var world: WorldData = null

	func setup(id: String, amount: int, cell: Vector3i, world_ref: WorldData, _p: Node) -> void:
		item_id = id
		count = amount
		tile_x = cell.x
		tile_z = float(cell.z)
		world = world_ref

	func _process(delta: float) -> void:
		var target: float = float(_ground_z())
		if not is_equal_approx(tile_z, target):
			tile_z = move_toward(tile_z, target, 12.0 * delta)
		position = Constants.tile_to_screen(tile_x, int(ceilf(tile_z))) + Vector2(8.0, 0.0)

	func _ground_z() -> int:
		var z: int = int(ceilf(tile_z))
		for i in 256:
			if z - i < 0:
				break
			if Constants.is_solid(world.get_tile(tile_x, 0, z - i)):
				return z - i
		return world.get_top_solid_z(tile_x, 0)

var world: WorldData
var entities_root: Node2D
var player: Node2D
var mining: MockMining
var crafting_ui: Control
var hover_cell: Vector3i = Vector3i(-9999, 0, -9999)

# ---- 11A
var player_combat: PlayerCombat
# ---- 11C
var player_attack: PlayerAttack
# ---- 12
var weapon_fx: WeaponFX


func _ready() -> void:
	if OS.has_environment("VORTEX_HARNESS"):
		WeaponCatalog.catalog_path_override = "res://assets/weapons/weapons_sample.json"
	world = WorldData.new(DEFAULT_SEED)
	Combat.world = world                                           # 11A
	entities_root = Node2D.new()
	entities_root.name = "Entities"
	entities_root.y_sort_enabled = true
	add_child(entities_root)
	# 11B: enemy spawner (in _build_entities)
	var spawner: Node = preload("res://scripts/combat/enemy_spawner.gd").new()
	spawner.name = "EnemySpawner"
	add_child(spawner)
	Combat.enemy_killed.connect(_on_enemy_killed)
	_build_player()
	mining = MockMining.new()
	add_child(mining)
	_build_hud()


func _build_player() -> void:
	var spawn: Vector3i = world.find_spawn()
	var ground: int = world.get_top_solid_z(spawn.x, 0)
	player = (load("res://tests/harness/stub_player.gd") as GDScript).new()
	player.name = "Player"
	player.call("set_tile_pos", Vector2(float(spawn.x), float(ground + 1)))
	entities_root.add_child(player)
	# ---- 11A: life, mana, death
	Combat.effects_root = entities_root
	player_combat = PlayerCombat.new()
	player_combat.name = "PlayerCombat"
	player_combat.respawn_point = player.position
	player.add_child(player_combat)
	# ---- 11C: weapon attacks
	player_attack = PlayerAttack.new()
	player_attack.name = "PlayerAttack"
	player.add_child(player_attack)
	# ---- 12: weapon animations
	weapon_fx = WeaponFX.new()
	weapon_fx.name = "WeaponFX"
	add_child(weapon_fx)
	weapon_fx.setup(player_attack)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	crafting_ui = Control.new()
	crafting_ui.visible = false
	canvas.add_child(crafting_ui)
	# ---- 11A: hearts, mana stars, death screen
	var combat_hud: Control = preload("res://scripts/combat/combat_hud.gd").new()
	combat_hud.name = "CombatHUD"
	canvas.add_child(combat_hud)


func _process(delta: float) -> void:
	_update_mining(delta)


func _hotbar_item() -> ItemDef:
	var slot: Variant = player.get("inventory").call("get_hotbar_selected")
	if slot == null:
		return null
	return ItemRegistry.get_item(str((slot as Dictionary)["item_id"]))


func _update_mining(delta: float) -> void:
	# ---- 11C: a weapon in the hand attacks instead of mining
	var held: ItemDef = _hotbar_item()
	var held_id: String = held.id if held != null else ""
	var fighting: bool = WeaponCatalog.is_weapon(held_id)
	var dead: bool = player_combat != null and player_combat.dead
	if player_attack != null:
		player_attack.held_id = held_id
		player_attack.ui_blocking = crafting_ui != null and crafting_ui.visible
	mining.update(delta, hover_cell, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not fighting and not dead)
	var attacking: bool = player_attack != null and player_attack.is_attacking()
	player.call("set_held", "" if attacking else held_id, mining.holding)


func _spawn_drop(item_id: String, cell: Vector3i, count: int = 1) -> void:
	var item := MockDrop.new()
	entities_root.add_child(item)
	item.call("setup", item_id, count, cell, world, player)


# ---- 11B: enemy drops use the same function as mined blocks
func _on_enemy_killed(enemy: Node2D, drops: Array) -> void:
	var p: Vector2 = enemy.global_position
	var cell := Vector3i(floori(p.x / Constants.TILE_W), 0, ceili(-(p.y - 1.0) / Constants.TILE_H))
	for d: Variant in drops:
		var drop: Dictionary = d
		_spawn_drop(String(drop["id"]), cell, int(drop["count"]))


func _unhandled_input(event: InputEvent) -> void:
	# ---- 11B: F9 spawns a slime in front of the player (debug only)
	if DEBUG_KEYS and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F9:
		var dir: float = signf(float(player.get("facing").x))
		var spawner: Node = get_node_or_null("EnemySpawner")
		if spawner != null:
			spawner.call("spawn_slime", player.global_position + Vector2(48.0 * (dir if dir != 0.0 else 1.0), -2.0))
