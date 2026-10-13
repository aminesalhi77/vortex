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
		# Phase 1: slimelings belong to Topsoil Caves only, so the cell itself has
		# to sit inside that layer — a flat spot on the surface or a ledge in
		# Stonebeds is not a spawn. Other layers return here until Phase 3.
		if not _cell_in_topsoil(c.x, c.y):
			return
		spawn_slimeling(Vector2((c.x + 0.5) * Combat.TILE, (c.y + 1) * Combat.TILE))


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
