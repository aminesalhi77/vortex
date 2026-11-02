class_name OreSense
extends Node2D

# ============================================================
#	OreSense — ore glints through walls
# ============================================================
# A child of the player named "OreSense", top_level (draws in world space).
# Radius in tiles = BASE_RADIUS when the "ore_sense" flag is on (a race trait
# and some accessories) + the "ore_sense_radius" stat (accessories). 0 = off.
# Every SCAN seconds it lists the ore / gem tiles (OreConfig.is_ore_gem) in
# that square; each gets a small four-point glint in the ore's top colour
# (Constants.top_color), pulsing. Code-drawn, no texture, no shader.

const BASE_RADIUS := 3
const MAX_RADIUS := 24
const SCAN := 0.5

var _cells: Array[Vector2i] = []
var _tiles: Array[int] = []
var _acc: float = SCAN
var _t: float = 0.0


func _init() -> void:
	name = "OreSense"
	top_level = true
	z_index = 45


func radius() -> int:
	var p: Node = get_parent()
	var st: Variant = p.get("stats") if p != null else null
	if not (st is PlayerStats):
		return 0
	var r: float = float((st as PlayerStats).value("ore_sense_radius", 0.0))
	if (st as PlayerStats).has_flag("ore_sense"):
		r += float(BASE_RADIUS)
	return clampi(int(round(r)), 0, MAX_RADIUS)


func _process(delta: float) -> void:
	_t += delta
	_acc += delta
	if _acc >= SCAN:
		_acc = 0.0
		scan()
	queue_redraw()


func scan() -> void:
	_cells.clear()
	_tiles.clear()
	var p: Node2D = get_parent() as Node2D
	var w: Variant = p.get("world") if p != null else null
	var r: int = radius()
	if w == null or r <= 0:
		return
	var cx: int = int(floor(p.position.x / float(Constants.TILE_W)))
	var cz: int = int(p.get("current_z"))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t: int = int((w as Object).call("get_tile", cx + dx, 0, cz + dz))
			if OreConfig.is_ore_gem(t):
				_cells.append(Vector2i(cx + dx, cz + dz))
				_tiles.append(t)


func count() -> int:
	return _cells.size()


func _draw() -> void:
	var pulse: float = 0.55 + 0.45 * sin(_t * 4.0)
	for i in range(_cells.size()):
		var c: Vector2i = _cells[i]
		var at: Vector2 = Constants.tile_to_screen(c.x, c.y) + Vector2(float(Constants.TILE_W) * 0.5, -float(Constants.TILE_H) * 0.5)
		var col: Color = Constants.top_color(_tiles[i]).lightened(0.35)
		col.a = pulse
		draw_rect(Rect2(at - Vector2(0.5, 2.5), Vector2(1.0, 5.0)), col)
		draw_rect(Rect2(at - Vector2(2.5, 0.5), Vector2(5.0, 1.0)), col)
