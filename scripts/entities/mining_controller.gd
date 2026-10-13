class_name MiningController
extends Node2D

# ============================================================
#	Mining — hold to break
# ============================================================
# A tile takes as long as its hardness in Constants.HARDNESS. Progress is tied
# to a single cell: letting go, or moving the cursor to another tile, drops it
# back to zero. Emits tile_broken when a tile gives way so main.gd can clear it
# and drop the item.

signal tile_broken(cell: Vector3i, tile: int)
# A wall was knocked down with a hammer. `wall` is the wall id that was there.
signal wall_broken(cell: Vector3i, wall: int)
# A tree was chopped down. `cell` is any cell of the tree that was targeted.
signal tree_felled(cell: Vector3i)

# Seconds to fell a tree by hand; an axe divides this by its power.
const TREE_HARDNESS := 2.0

const BAR_W := 26.0
const BAR_H := 4.0
const BAR_MARGIN := 5.0
const BAR_BG := Color(0.06, 0.06, 0.12, 0.75)
const BAR_FILL := Color(0.98, 0.86, 0.35, 0.95)

# How far the player can reach from their feet, in pixels. Five tiles is far
# enough to mine a shaft ahead without letting them clear the screen.
const MAX_MINING_REACH := 5.0 * 16.0
# The reach origin. The player's node origin is at their feet, which is the top
# edge of the tile they stand on, and at the LEFT edge of their column. A radius
# measured from that corner reads short in both axes — a tile four levels below
# sits four and a half tiles away. Offsetting by half a tile on each axis puts
# the origin at the middle of the tile the player occupies, so "five tiles" means
# five tiles in either direction.
const REACH_ORIGIN_OFFSET := Vector2(8.0, -8.0)

# Where the player can reach from, in world space.
var player_position: Vector2 = Vector2.ZERO

var world: WorldData = null
var particles: ParticleBurst = null
var sfx: OreSfx = null
# Optional: lets the cursor target trees standing in air cells.
var tree_layer: TreeLayer = null

# The tool in the selected hotbar slot, pushed in by main.gd every frame.
# Hand = no kind, power 1, tier 0. Hammers carry wall_power for walls.
var tool_kind: String = ""
var tool_power: float = 1.0
var tool_tier: int = 0
var wall_power: float = 1.0
# Task 15f: from PlayerStats every tick (Grainsense +30%: break time / 1.3; reach in tiles).
var mining_speed: float = 1.0
var reach_tiles: float = 5.0

# Why the hovered cell cannot be mined (empty when it can). Shown on the HUD.
var blocked_reason: String = ""

# The cell currently being mined, and how far through it we are (0..1).
var mining_cell: Vector3i = Vector3i(-9999, -9999, -9999)
var progress: float = 0.0
var holding: bool = false

var _elapsed: float = 0.0
var _hardness: float = 0.0
var _hit_timer: float = 0.0


func setup(world_ref: WorldData, particles_ref: ParticleBurst, sfx_ref: OreSfx = null) -> void:
	world = world_ref
	particles = particles_ref
	sfx = sfx_ref


# Called every frame with the cell under the cursor and whether the button is
# down. Returns true when this frame completed a tile.
func update(delta: float, cell: Vector3i, mouse_down: bool) -> bool:
	var valid: bool = _is_valid_target(cell)
	# Progress is per-tile: moving off the tile or releasing resets it, so
	# mining can never be cheesed by swapping between two blocks.
	if not valid or not mouse_down or cell != mining_cell:
		mining_cell = cell if valid else Vector3i(-9999, -9999, -9999)
		progress = 0.0
		_elapsed = 0.0
		_hardness = 0.0
		_hit_timer = 0.0
		holding = valid and mouse_down
		queue_redraw()
		return false

	holding = true
	var wall_target: bool = _is_wall_target(cell)
	var t: int = _tile_at(cell)
	var is_tree: bool = _is_tree_target(cell, t) if not wall_target else false
	var kind: String = "hammer" if wall_target else ("axe" if is_tree else Constants.tool_kind_for(t))
	_hardness = break_time(cell)
	_elapsed += delta
	progress = 1.0 if _hardness <= 0.0 else clampf(_elapsed / _hardness, 0.0, 1.0)

	if particles != null:
		var dust: Color = Color(0.45, 0.32, 0.20) if is_tree else _dominant_color(t)
		particles.tick_dust(delta, cell, dust, true)

	# Hit sound while mining ore/gem (not trees)
	if sfx != null and not is_tree:
		_hit_timer += delta
		if _hit_timer >= OreSfx.HIT_INTERVAL:
			_hit_timer = 0.0
			var center: Vector2 = Constants.tile_rect(cell.x, cell.z).get_center()
			sfx.play_hit(t, center)

	if progress >= 1.0:
		# The tile is captured as it was before the reset clears the target, and
		# the signal is emitted here — main.gd owns the actual world edit.
		if is_tree:
			tree_felled.emit(cell)
		elif wall_target:
			wall_broken.emit(cell, world.get_wall(cell.x, 0, cell.z))
		else:
			tile_broken.emit(cell, t)
		_reset()
		queue_redraw()
		return true
	queue_redraw()
	return false


func _is_valid_target(cell: Vector3i) -> bool:
	blocked_reason = ""
	if world == null or cell.x < -1000:
		return false
	var t: int = _tile_at(cell)
	if _is_tree_target(cell, t):
		return is_in_reach(cell, player_position)
	# A hammer mines walls; a pickaxe mines blocks. Second-class tool kind.
	# A hammer cannot mine blocks. A pickaxe cannot mine walls.
	# A wall target is valid only for a hammer on an air cell with a wall. A
	# bare hand cannot knock a wall down: it has no wall_power.
	if tool_kind == "hammer":
		if t != Constants.T_AIR or world.get_wall(cell.x, 0, cell.z) == Constants.WALL_NONE:
			return false
		if not is_in_reach(cell, player_position):
			blocked_reason = "Too far away"
			return false
		return true
	if _is_wall_target(cell):
		return false
	# Air cannot be mined, and bedrock/lava/water report unbreakable.
	if not Constants.is_breakable(t):
		return false
	if not is_in_reach(cell, player_position):
		return false
	# Boss ore gate (task 14): an ore stays asleep until its boss falls.
	# The autoload is looked up by path: tests compile this file before autoloads exist.
	var bosses: Node = get_node_or_null("/root/Bosses")
	var gate: String = String(bosses.call("ore_blocked_reason", t)) if bosses != null else ""
	if gate != "":
		blocked_reason = gate
		return false
	if tool_kind == "pickaxe":
		var need: int = Constants.min_tier(t)
		if tool_tier < need or (need > 0 and tool_kind != "pickaxe"):
			blocked_reason = "Needs a %s pickaxe" % Constants.TIER_NAMES[need]
			return false
		return true
	# Any other tool: current behaviour (hand/axe/other).
	var need: int = Constants.min_tier(t)
	if tool_tier < need:
		blocked_reason = "Needs a %s tier tool" % Constants.TIER_NAMES[need]
		return false
	return true


# True when the cell is air backed by a wall, the hammer's target.
func _is_wall_target(cell: Vector3i) -> bool:
	return world != null and _tile_at(cell) == Constants.T_AIR \
		and world.get_wall(cell.x, 0, cell.z) != Constants.WALL_NONE


# True when the cell is air but a tree stands in it.
func _is_tree_target(cell: Vector3i, tile: int) -> bool:
	return tile == Constants.T_AIR and tree_layer != null and tree_layer.has_tree_at(cell.x, cell.z)


# Seconds the current tool needs to break this cell. A matching tool kind
# divides the time by its power; anything else mines at hand speed. Walls
# break on wall_power only: a hammer divides WALL_HARDNESS by it, anything
# else reports -1 (unbreakable).
func break_time(cell: Vector3i) -> float:
	if _is_wall_target(cell):
		if tool_kind != "hammer":
			return -1.0
		var speed: float = (1.0 + _renown_bonus("mining_speed")) * maxf(mining_speed, 0.1)
		return Constants.WALL_HARDNESS / maxf(wall_power, 0.01) / speed
	var t: int = _tile_at(cell)
	var base: float = TREE_HARDNESS if _is_tree_target(cell, t) else Constants.hardness(t)
	var kind: String = "axe" if _is_tree_target(cell, t) else Constants.tool_kind_for(t)
	if base <= 0.0:
		return base
	var speed: float = (1.0 + _renown_bonus("mining_speed")) * maxf(mining_speed, 0.1)
	if tool_kind == kind:
		return base / maxf(tool_power, 0.01) / speed
	return base / speed


func set_tool(def: ItemDef) -> void:
	if def == null:
		tool_kind = ""
		tool_power = 1.0
		tool_tier = 0
		wall_power = 1.0
		return
	tool_kind = def.tool_kind
	tool_power = def.tool_power
	tool_tier = def.tool_tier
	wall_power = def.wall_power


# Whether a tile is close enough to the player to mine. Measured as a square
# around the player rather than a circle: the spec is "about five tiles", and a
# circle would reject a tile only four tiles directly overhead, purely because
# the body-centre offset tipped the distance over the radius.
func is_in_reach(cell: Vector3i, from: Vector2) -> bool:
	var origin: Vector2 = from + REACH_ORIGIN_OFFSET
	var center: Vector2 = Constants.tile_rect(cell.x, cell.z).get_center()
	var dx: float = absf(center.x - origin.x)
	var dy: float = absf(center.y - origin.y)
	var reach: float = (reach_tiles + _renown_bonus("reach")) * float(Constants.TILE_W)
	return dx <= reach and dy <= reach


# Renown rank perks (task 16A). Task 15a's stats pipeline takes these over later.
func _renown_bonus(stat: String) -> float:
	var renown: Node = get_node_or_null("/root/Renown")
	if renown == null:
		return 0.0
	return float(renown.call("stat_bonus", stat))


func _tile_at(cell: Vector3i) -> int:
	return world.get_tile(cell.x, 0, cell.z)


# The tile's side colour reads as its body at a glance and is already the
# dominant tone in the palette, so it is what the debris is tinted with.
func _dominant_color(tile: int) -> Color:
	return Constants.side_color(tile)


func progress_ratio() -> float:
	return progress


func _reset() -> void:
	mining_cell = Vector3i(-9999, -9999, -9999)
	progress = 0.0
	_elapsed = 0.0
	_hardness = 0.0
	_hit_timer = 0.0
	holding = false


func _draw() -> void:
	if progress <= 0.0 or mining_cell.x < -1000:
		return
	# Bar sits just above the tile being mined, in screen space.
	var rect: Rect2 = Constants.tile_rect(mining_cell.x, mining_cell.z)
	var bar := Rect2(
		Vector2(rect.get_center().x - BAR_W * 0.5, rect.position.y - BAR_MARGIN - BAR_H),
		Vector2(BAR_W, BAR_H),
	)
	draw_rect(bar, BAR_BG, true)
	var fill := Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y))
	draw_rect(fill, BAR_FILL, true)
	draw_rect(bar, Color(0, 0, 0, 0.5), false, 1.0)
