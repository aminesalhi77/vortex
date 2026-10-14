extends Node
## Spawns enemies just off-screen around the player. main.gd adds it as "EnemySpawner".
## Phase 1: sprite-backed Slimelings, in the Topsoil layer only.
## Phase 2 batch 3 + Phase 3: per-biome spawn pools, 10 archetypes.

@export var max_enemies: int = 10
@export var interval: float = 3.5
@export var min_tiles: float = 26.0
@export var max_tiles: float = 40.0

const SLIME_COLORS := [Color(0.45, 0.85, 0.35), Color(0.3, 0.62, 1.0), Color(0.72, 0.4, 1.0), Color(1.0, 0.45, 0.25)]
## Depth in tiles below the local surface where each slime band starts.
const BANDS := [-9999, 25, 140, 320]

const BIOME_POOLS := {
	"topsoil_caves":  ["slimeling", "fungal_grunt", "burrow_rat",
					   "web_lurker", "lost_delver", "bone_thrower",
					   "prism_bat", "deep_worm"],
	"verdant_hills":  ["hill_wolf", "alpha_wolf", "satchel_fox",
					   "roadside_bandit", "bramble_archer"],
	"stonebeds":      ["rock_golem", "iron_sentinel", "stone_stalker",
					   "boulder_thrower", "deep_worm",
					   "sentinel_id"],
	"crystal_caverns":["crystal_spider", "prism_bat", "crystal_brute",
					   "shard_thrower", "summoner_id"],
	"fungal_deeps":   ["mushroom_knight", "cap_crawler", "rot_hound",
					   "spore_thrower", "bomber_id", "rock_golem"],
	"ash_halls":      ["magma_hound", "ember_wisp", "cinder_knight",
					   "molten_archer", "slag_golem", "rock_golem", "prism_bat"],
	"the_mouth":      ["pale_echo", "voidwarden", "afterimage",
					   "unmade_man", "deep_worm"],
}

## Replace sentinel_id, summoner_id, bomber_id with
## the actual ids picked in Step 0.
const SENTINEL_ID := "iron_sentinel"
const SUMMONER_ID := "hollow_shepherd"
const BOMBER_ID := "pebble_crab"
const BRUTE_ID := "rock_golem"
const FLYER_ID := "prism_bat"
const BURROWER_ID := "deep_worm"

var enabled: bool = true
var _t: float = 3.0


func _process(delta: float) -> void:
	var pc: Node2D = Combat.player_combat
	if not enabled or pc == null or bool(pc.get("dead")):
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = interval
	if get_tree().get_nodes_in_group("enemies").size() >= max_enemies:
		return
	var cell: Variant = find_spawn_cell(pc.global_position)
	if cell != null:
		var c: Vector2i = cell
		var biome: String = _biome_for(c.x, c.y)
		var pool: Array = BIOME_POOLS.get(biome, BIOME_POOLS["topsoil_caves"])
		if pool.is_empty():
			return
		var id: String = pool[Combat.rng.randi_range(0, pool.size() - 1)]
		id = _resolve_placeholder(id)
		if not EnemySpriteFrames.has_enemy(id):
			push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
			return
		var archetype: String = EnemySpriteFrames.index()[id].get("archetype", "")
		var spawn_at: Vector2 = Vector2((c.x + 0.5) * Combat.TILE, (c.y + 1) * Combat.TILE)
		match archetype:
			"slimeling":
				spawn_slimeling(spawn_at)
			"brawler":
				spawn_brawler(id, spawn_at)
			"charger":
				spawn_charger(id, spawn_at)
			"ranged":
				spawn_ranged(id, spawn_at)
			"sentinel":
				spawn_sentinel(id, spawn_at)
			"summoner":
				spawn_summoner(id, spawn_at)
			"bomber":
				spawn_bomber(id, spawn_at)
			"brute":
				spawn_brute(id, spawn_at)
			"flyer":
				spawn_flyer(id, spawn_at)
			"burrower":
				spawn_burrower(id, spawn_at)
			_:
				push_error("[EnemySpawner] unknown archetype '%s' for id '%s'" % [archetype, id])


func _resolve_placeholder(id: String) -> String:
	match id:
		"sentinel_id":
			return SENTINEL_ID
		"summoner_id":
			return SUMMONER_ID
		"bomber_id":
			return BOMBER_ID
		_:
			return id


func _biome_for(tx: int, ty: int) -> String:
	var world: WorldData = Combat.world
	if world == null:
		return "topsoil_caves"
	var layer: int = world.layer_at(tx, -ty)
	match layer:
		WorldGenConfig.LAYER_TOPSOIL:
			return "topsoil_caves"
		WorldGenConfig.LAYER_STONEBEDS:
			return "stonebeds"
		WorldGenConfig.LAYER_CRYSTAL:
			return "crystal_caverns"
		WorldGenConfig.LAYER_FUNGAL:
			return "fungal_deeps"
		WorldGenConfig.LAYER_ASH:
			return "ash_halls"
		WorldGenConfig.LAYER_MOUTH:
			return "the_mouth"
		_:
			return "verdant_hills"


func _cell_in_topsoil(tx: int, ty: int) -> bool:
	var world: WorldData = Combat.world
	if world == null:
		return false
	return world.layer_at(tx, -ty) == WorldGenConfig.LAYER_TOPSOIL


func spawn_slimeling(at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(Slimeling.ENEMY_ID):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % Slimeling.ENEMY_ID)
		return null
	var s: Node2D = Slimeling.new()
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_brawler(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var b: Node2D = Brawler.new()
	b.enemy_id = id
	Combat.root().add_child(b)
	b.global_position = at
	return b


func spawn_charger(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var c: Node2D = Charger.new()
	c.enemy_id = id
	var tx: int = floori(at.x / Combat.TILE)
	var ty: int = floori(at.y / Combat.TILE)
	if Combat.is_solid_tile(tx, ty - 1):
		c.hang = true
		c.global_position = Vector2((tx + 0.5) * Combat.TILE, ty * Combat.TILE + Combat.CELL)
	else:
		c.hang = false
		c.global_position = Vector2((tx + 0.5) * Combat.TILE, (ty + 1) * Combat.TILE)
	Combat.root().add_child(c)
	return c


func spawn_ranged(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var r: Node2D = Ranged.new()
	r.enemy_id = id
	Combat.root().add_child(r)
	r.global_position = at
	return r


func spawn_sentinel(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var s: Node2D = load("res://scripts/combat/sentinel.gd").new()
	s.enemy_id = id
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_summoner(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var s: Node2D = load("res://scripts/combat/summoner.gd").new()
	s.enemy_id = id
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_bomber(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var b: Node2D = load("res://scripts/combat/bomber.gd").new()
	b.enemy_id = id
	Combat.root().add_child(b)
	b.global_position = at
	return b


func spawn_brute(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var n: Node2D = (load("res://scripts/combat/brute.gd") as GDScript).new()
	n.enemy_id = id
	Combat.root().add_child(n)
	n.global_position = at
	return n


func spawn_flyer(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var n: Node2D = (load("res://scripts/combat/flyer.gd") as GDScript).new()
	n.enemy_id = id
	Combat.root().add_child(n)
	n.global_position = at
	return n


func spawn_burrower(id: String, at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var n: Node2D = (load("res://scripts/combat/burrower.gd") as GDScript).new()
	n.enemy_id = id
	Combat.root().add_child(n)
	n.global_position = at
	return n


func find_spawn_cell(around: Vector2) -> Variant:
	var ptx: float = around.x / Combat.TILE
	var pty: int = floori(around.y / Combat.TILE)
	for attempt in 12:
		var side: float = -1.0 if Combat.rng.randf() < 0.5 else 1.0
		var tx: int = floori(ptx + side * Combat.rng.randf_range(min_tiles, max_tiles))
		for ty in range(pty - 14, pty + 14):
			if Combat.is_solid_tile(tx, ty + 1) and not Combat.is_solid_tile(tx, ty) and not Combat.is_solid_tile(tx, ty - 1):
				return Vector2i(tx, ty)
	return null


func depth_at(at: Vector2) -> int:
	var tx: int = floori(at.x / Combat.TILE)
	var z: int = -floori((at.y - 0.5) / Combat.TILE)
	if Combat.world == null:
		return 0
	return Combat.world.get_surface_z(tx, 0) - z


func spawn_slime(at: Vector2) -> Node2D:
	var depth: int = depth_at(at)
	var band: int = 0
	for i in BANDS.size():
		if depth >= int(BANDS[i]):
			band = i
	var s := Slime.new()
	s.body_color = SLIME_COLORS[band]
	s.max_hp = 26 + band * 24
	s.contact_damage = 9 + band * 7
	s.defense = band * 3
	Combat.root().add_child(s)
	s.global_position = at
	return s