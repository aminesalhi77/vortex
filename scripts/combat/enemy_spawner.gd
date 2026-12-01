extends Node
## Spawns enemies just off-screen around the player. main.gd adds it as "EnemySpawner".
## Phase 1: Slimelings in the Topsoil layer. Phase 2 batch 3 + Phase 3: per-biome
## spawn pools, 10 archetypes. Art pass: every enemy id from enemy_sheets.json
## (113) spawns in its own biome and is drawn in code by EnemyArt — no sheets.
## Archetype, size class and death timing come from EnemyInfo.

@export var max_enemies: int = 10
@export var interval: float = 3.5
@export var min_tiles: float = 26.0
@export var max_tiles: float = 40.0
@export var camera_margin_tiles: float = 3.0  # Extra tiles beyond camera view to spawn (smaller = more spawns)

const SLIME_COLORS := [Color(0.45, 0.85, 0.35), Color(0.3, 0.62, 1.0), Color(0.72, 0.4, 1.0), Color(1.0, 0.45, 0.25)]
## Depth in tiles below the local surface where each slime band starts.
const BANDS := [-9999, 25, 140, 320]

## Every enemy, in the biome its art was made for. Keys are the biome ids
## Combat.world.biome_id_at() returns (see BIOME_ALIASES for other spellings).
const BIOME_POOLS := {
	# topsoil caves — 19
	"topsoil_caves": [
		"cave_troll", "fungal_grunt", "blind_prophet", "spore_caller", "bone_thrower",
		"tunnel_scout", "rat_lord", "mother_slime", "web_lurker", "lost_delver", "rootbat_swarm",
		"lamp_mole", "slimeling", "burrow_rat", "ghost_rat", "bramble_shaman", "crowned_gnawer",
		"web_matron", "moldmask_crone",
	],
	# verdant hills — 17
	"verdant": [
		"roadside_bandit", "blightback_boar", "hollow_farmer", "hedge_hermit", "moss_hood",
		"bramble_archer", "waylayer", "dusk_cutthroat", "satchel_fox", "hill_wolf",
		"thornbee_swarm", "hollow_sheep", "hollow_shepherd", "alpha_wolf", "bandit_chief",
		"wandering_mage", "druid_of_the_rot",
	],
	# stonebeds — 18
	"stonebeds": [
		"rock_golem", "stone_mimic", "iron_sentinel", "dust_wraith", "geomancer",
		"boulder_thrower", "quake_archer", "shard_master", "golem_binder", "cave_assassin",
		"stone_stalker", "deep_worm", "pebble_crab", "ironclad_golem", "mimic_mother",
		"dust_lord", "shard_princess", "tunnel_tyrant",
	],
	# crystal caverns — 17
	"crystal_caverns": [
		"prism_golem", "crystal_brute", "choral_wisp", "crystal_mage", "refraction",
		"shard_thrower", "prism_caller", "crystal_queen", "crystal_spider", "reflection",
		"crystal_larva_swarm", "prism_bat", "prismatic_reflection", "wisp_choir",
		"crystal_countess", "forgotten_king_of_crystal", "mirror_twin",
	],
	# fungal deeps — 17
	"fungal_deeps": [
		"mushroom_knight", "rot_troll", "spore_priest", "mycelium_mage", "spore_thrower",
		"cap_sniper", "rotmother_cultist", "fungal_queen", "rot_hound", "cap_crawler",
		"spore_wyrm", "poison_cloud", "rotfather", "great_sporeling", "mushroom_warlord",
		"mycelium_prophet", "rotmothers_hand",
	],
	# ash halls — 17
	"ash_halls": [
		"cinder_knight", "slag_golem", "ashen_ogre", "ember_wisp", "ash_pilgrim", "soot_stalker",
		"molten_archer", "firewhirl_adept", "ember_cultist", "smoke_shade", "magma_hound",
		"magma_worm", "molten_knight", "fire_lord", "obsidian_king", "ash_wraith_lord",
		"the_smoldering",
	],
	# the mouth — 8
	"the_mouth": [
		"pale_echo", "unmade_man", "afterimage", "smiling_sheet", "voidwarden",
		"silent_archivist", "hollow_paladin", "shattered_expeditioner",
	],
}

## Other names a biome may be reported under -> its BIOME_POOLS key.
const BIOME_ALIASES := {
	"verdant_hills": "verdant",
}

## Spawn weight per size class (EnemyInfo "size"): big brutes and bosses turn
## up less often than the rank and file. Set every value to 1.0 for a flat pick.
const SIZE_WEIGHT := {"S": 1.0, "M": 1.0, "L": 0.8, "XL": 0.5, "BOSS": 0.25}

## Chargers allowed to start hanging from a ceiling (spiders and ambushers).
## Wolves, boars and hounds always start on the ground.
const HANG_IDS := ["web_lurker", "lost_delver", "crystal_spider", "cap_crawler", "cave_assassin"]
## How far above its spawn cell a hanger looks for a ceiling (tiles).
const HANG_SEARCH_TILES := 10
const NO_CEILING := -999999

## Placeholder ids older pools used ("sentinel_id"...). Kept so a pool that
## still names one resolves.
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
		var pool: Array = pool_for(biome)
		if pool.is_empty():
			return
		var id: String = _resolve_placeholder(_pick(pool))
		var spawn_at: Vector2 = Vector2((c.x + 0.5) * Combat.TILE, (c.y + 1) * Combat.TILE)
		spawn_enemy(id, spawn_at)


## Spawn any enemy id at `at` (feet), with the script its archetype uses.
func spawn_enemy(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s' (not in EnemyInfo)" % id)
		return null
	var archetype: String = EnemyInfo.arch(id)
	match archetype:
		"slimeling", "slime":
			return spawn_slimeling(at, id)
		"brawler":
			return spawn_brawler(id, at)
		"charger":
			return spawn_charger(id, at)
		"ranged":
			return spawn_ranged(id, at)
		"sentinel":
			return spawn_sentinel(id, at)
		"summoner":
			return spawn_summoner(id, at)
		"bomber":
			return spawn_bomber(id, at)
		"brute":
			return spawn_brute(id, at)
		"flyer":
			return spawn_flyer(id, at)
		"burrower":
			return spawn_burrower(id, at)
		_:
			push_error("[EnemySpawner] unknown archetype '%s' for id '%s'" % [archetype, id])
	return null


## The pool for a biome id (aliases resolved; Topsoil if the biome has none).
func pool_for(biome: String) -> Array:
	if BIOME_POOLS.has(biome):
		return BIOME_POOLS[biome]
	var alias: String = BIOME_ALIASES.get(biome, "")
	if BIOME_POOLS.has(alias):
		return BIOME_POOLS[alias]
	return BIOME_POOLS["topsoil_caves"]


## Weighted pick by size class (one Combat.rng draw, like the old flat pick).
func _pick(pool: Array) -> String:
	var total: float = 0.0
	for id in pool:
		total += _weight(id)
	var r: float = Combat.rng.randf() * total
	for id in pool:
		r -= _weight(id)
		if r <= 0.0:
			return id
	return pool[pool.size() - 1]


func _weight(id: String) -> float:
	if not EnemyInfo.has_enemy(id):
		return 1.0
	return float(SIZE_WEIGHT.get(EnemyInfo.DATA[id]["size"], 1.0))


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
	if Combat.world == null:
		return "topsoil_caves"
	var world: WorldData = Combat.world
	var z: int = -ty
	# Task 14l: the biome's own enemy pool (data/biomes.json "enemy_pool"),
	# when it names a pool this table has. A surface biome only decides in the
	# open air above its ground; its soil underground keeps the layer's pool.
	var num: int = world.biome_at(tx, z)
	if num != WorldGenConfig.BIOME_NONE:
		var e: Dictionary = BiomeData.by_num(num)
		var surface_kind: bool = str(e.get("kind", "")) == "surface"
		if not surface_kind or world.layer_at(tx, z) == WorldGenConfig.LAYER_SKY:
			var pool_id: String = str(e.get("enemy_pool", ""))
			if pool_id != "" and BIOME_POOLS.has(pool_id):
				return pool_id
	return world.biome_id_at(tx, z)


func _cell_in_topsoil(tx: int, ty: int) -> bool:
	var world: WorldData = Combat.world
	if world == null:
		return false
	return world.layer_at(tx, -ty) == WorldGenConfig.LAYER_TOPSOIL


## Any slime-archetype id (slimeling, mother_slime, great_sporeling,
## crystal_larva_swarm): the Slimeling hop enemy wearing that id's art.
func spawn_slimeling(at: Vector2, id: String = Slimeling.ENEMY_ID) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var s: Slimeling = Slimeling.new()
	s.enemy_id = id
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_brawler(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var b: Node2D = Brawler.new()
	b.enemy_id = id
	Combat.root().add_child(b)
	b.global_position = at
	return b


func spawn_charger(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var c: Node2D = Charger.new()
	c.enemy_id = id
	var tx: int = floori(at.x / Combat.TILE)
	# `at` is the top of the floor tile, so the feet stand in the cell above it.
	# (The sheet-era code took the floor row itself and then added a tile,
	# which buried every charger one tile deep in the ground.)
	var ty: int = floori(at.y / Combat.TILE) - 1
	var ceil_ty: int = _ceiling_above(tx, ty, HANG_SEARCH_TILES)
	if HANG_IDS.has(id) and ceil_ty != NO_CEILING and at.y - float(ceil_ty + 1) * Combat.TILE >= Charger.CELL:
		# hang under that ceiling: origin CELL px below its bottom edge
		c.hang = true
		c.global_position = Vector2((tx + 0.5) * Combat.TILE, float(ceil_ty + 1) * Combat.TILE + Charger.CELL)
	else:
		c.hang = false
		c.global_position = Vector2((tx + 0.5) * Combat.TILE, (ty + 1) * Combat.TILE)
	Combat.root().add_child(c)
	return c


## Row of the nearest solid tile above cell (tx, ty), within `max_up` tiles.
func _ceiling_above(tx: int, ty: int, max_up: int) -> int:
	for up in range(1, max_up + 1):
		if Combat.is_solid_tile(tx, ty - up):
			return ty - up
	return NO_CEILING


func spawn_ranged(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var r: Node2D = Ranged.new()
	r.enemy_id = id
	Combat.root().add_child(r)
	r.global_position = at
	return r


func spawn_sentinel(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var s: Node2D = load("res://scripts/combat/sentinel.gd").new()
	s.enemy_id = id
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_summoner(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var s: Node2D = load("res://scripts/combat/summoner.gd").new()
	s.enemy_id = id
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_bomber(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var b: Node2D = load("res://scripts/combat/bomber.gd").new()
	b.enemy_id = id
	Combat.root().add_child(b)
	b.global_position = at
	return b


func spawn_brute(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var n: Node2D = (load("res://scripts/combat/brute.gd") as GDScript).new()
	n.enemy_id = id
	Combat.root().add_child(n)
	n.global_position = at
	return n


func spawn_flyer(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var n: Node2D = (load("res://scripts/combat/flyer.gd") as GDScript).new()
	n.enemy_id = id
	Combat.root().add_child(n)
	n.global_position = at
	return n


func spawn_burrower(id: String, at: Vector2) -> Node2D:
	if not EnemyInfo.has_enemy(id):
		push_error("[EnemySpawner] unknown enemy id '%s'" % id)
		return null
	var n: Node2D = (load("res://scripts/combat/burrower.gd") as GDScript).new()
	n.enemy_id = id
	Combat.root().add_child(n)
	n.global_position = at
	return n


func find_spawn_cell(around: Vector2) -> Variant:
	var ptx: float = around.x / Combat.TILE
	var pty: int = floori(around.y / Combat.TILE)
	
	# Calculate camera view bounds in tiles
	var cam_left: int = -9999
	var cam_right: int = 9999
	var cam_top: int = -9999
	var cam_bottom: int = 9999
	var pc: Node2D = Combat.player_combat
	if pc != null and pc.has_node("Camera2D"):
		var cam: Camera2D = pc.get_node("Camera2D")
		if cam != null:
			var vp: Viewport = get_viewport()
			if vp != null:
				var vs: Vector2 = vp.get_visible_rect().size
				# Account for camera zoom
				var zoom: float = cam.zoom.x
				if zoom <= 0.0:
					zoom = 1.0
				var half_w: float = (vs.x / zoom) * 0.5 / Combat.TILE
				var half_h: float = (vs.y / zoom) * 0.5 / Combat.TILE
				var cam_x: float = cam.global_position.x / Combat.TILE
				var cam_y: float = cam.global_position.y / Combat.TILE
				cam_left = floori(cam_x - half_w - camera_margin_tiles)
				cam_right = floori(cam_x + half_w + camera_margin_tiles)
				cam_top = floori(cam_y - half_h - camera_margin_tiles)
				cam_bottom = floori(cam_y + half_h + camera_margin_tiles)
	
	var best_cell: Vector2i = Vector2i(-9999, -9999)
	for attempt in 20:  # More attempts
		var side: float = -1.0 if Combat.rng.randf() < 0.5 else 1.0
		var tx: int = floori(ptx + side * Combat.rng.randf_range(min_tiles, max_tiles))
		for ty in range(pty - 14, pty + 14):
			# Skip if spawn would be inside camera view (only if we have a valid camera)
			var in_view: bool = (cam_left > -9999) and (tx >= cam_left and tx <= cam_right and ty >= cam_top and ty <= cam_bottom)
			if Combat.is_solid_tile(tx, ty + 1) and not Combat.is_solid_tile(tx, ty) and not Combat.is_solid_tile(tx, ty - 1):
				if not in_view:
					return Vector2i(tx, ty)
				# Remember as fallback if all valid spawns are in view
				if best_cell == null:
					best_cell = Vector2i(tx, ty)
	# Fallback: return best cell even if in view (better than no spawn)
	if best_cell.x != -9999:
		return best_cell
	return null


func depth_at(at: Vector2) -> int:
	var tx: int = floori(at.x / Combat.TILE)
	var z: int = -floori((at.y - 0.5) / Combat.TILE)
	if Combat.world == null:
		return 0
	return Combat.world.get_surface_z(tx, 0) - z


## The code-drawn Slime (slime.gd) — debug key and probes. Not in the pools.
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
