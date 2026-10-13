extends Node
## Spawns enemies just off-screen around the player. main.gd adds it as "EnemySpawner".
## Phase 1: sprite-backed Slimelings, in the Topsoil layer only — the surface
## spawns nothing, so you have to dig down into the caves to meet one. Slime
## (code-drawn, banded by depth) stays reachable through spawn_slime(), which the
## probes and the F9 debug key call directly with a position of their choosing.

@export var max_enemies: int = 6
@export var interval: float = 3.5
@export var min_tiles: float = 26.0
@export var max_tiles: float = 40.0

const SLIME_COLORS := [Color(0.45, 0.85, 0.35), Color(0.3, 0.62, 1.0), Color(0.72, 0.4, 1.0), Color(1.0, 0.45, 0.25)]
## Depth in tiles below the local surface where each slime band starts.
const BANDS := [-9999, 25, 140, 320]
const BRAWLER_IDS := ["fungal_grunt", "burrow_rat"]
const CHARGER_IDS := ["web_lurker", "lost_delver"]
const RANGED_IDS := ["bone_thrower"]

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
		if not _cell_in_topsoil(c.x, c.y):
			return
		var r: float = Combat.rng.randf()
		var spawn_at: Vector2 = Vector2((c.x + 0.5) * Combat.TILE, (c.y + 1) * Combat.TILE)
		if r < 0.25:
			spawn_slimeling(spawn_at)
		elif r < 0.5:
			spawn_brawler(spawn_at)
		elif r < 0.75:
			spawn_charger(spawn_at)
		else:
			spawn_ranged(spawn_at)


## True when a screen-tile cell (tx, ty) sits inside the Topsoil layer, the band
## between the local surface and the topsoil floor line ~120 tiles below it.
## Standing on grass reports sky, so an enemy never appears next to an undug
## player: you have to go down into the caves first.
func _cell_in_topsoil(tx: int, ty: int) -> bool:
	var world: WorldData = Combat.world
	if world == null:
		return false
	return world.layer_at(tx, -ty) == WorldGenConfig.LAYER_TOPSOIL


## The real Topsoil enemy: a sprite-backed Slimeling built from the installed
## EnemySpriteFrames sheet. Returns null on a missing pack, which pushes an error
## and leaves the slot empty rather than silently spawning nothing.
func spawn_slimeling(at: Vector2) -> Node2D:
	if not EnemySpriteFrames.has_enemy(Slimeling.ENEMY_ID):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % Slimeling.ENEMY_ID)
		return null
	var s: Node2D = Slimeling.new()
	Combat.root().add_child(s)
	s.global_position = at
	return s


func spawn_brawler(at: Vector2) -> Node2D:
	var idx: int = Combat.rng.randi_range(0, BRAWLER_IDS.size() - 1)
	var id: String = BRAWLER_IDS[idx]
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var b: Node2D = Brawler.new()
	b.enemy_id = id
	Combat.root().add_child(b)
	b.global_position = at
	return b


func spawn_charger(at: Vector2) -> Node2D:
	var idx: int = Combat.rng.randi_range(0, CHARGER_IDS.size() - 1)
	var id: String = CHARGER_IDS[idx]
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var c: Node2D = Charger.new()
	c.enemy_id = id
	var tx: int = floori(at.x / Combat.TILE)
	var ty: int = floori(at.y / Combat.TILE)
	if Combat.is_solid_tile(tx, ty - 1):
		c.hang = true
		# Position the origin CELL pixels below the ceiling's bottom edge.
		c.global_position = Vector2((tx + 0.5) * Combat.TILE, ty * Combat.TILE + Combat.CELL)
	else:
		c.hang = false
		# Place on ground: same as slimeling.
		c.global_position = Vector2((tx + 0.5) * Combat.TILE, (ty + 1) * Combat.TILE)
	Combat.root().add_child(c)
	return c


func spawn_ranged(at: Vector2) -> Node2D:
	var idx: int = Combat.rng.randi_range(0, RANGED_IDS.size() - 1)
	var id: String = RANGED_IDS[idx]
	if not EnemySpriteFrames.has_enemy(id):
		push_error("[EnemySpawner] no sheet for '%s' — is the enemy pack installed?" % id)
		return null
	var r: Node2D = Ranged.new()
	r.enemy_id = id
	Combat.root().add_child(r)
	r.global_position = at
	return r


## A screen-tile cell (tx, ty) that is open, has open air above and solid ground
## below, 26-40 tiles left or right of `around`. null if none was found.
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


## Depth of a feet position below the surface of its column, in tiles.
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