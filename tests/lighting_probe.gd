extends SceneTree

# Task 44 probe: real light propagation (sky + torches, Terraria-style).
# The grid is seeded from sky (air at/above top_solid) and emitters, then
# swept twice with per-tile falloff. Sky is full bright, deep dark is black,
# rebuild stays under budget.

const SEED := 20260227
const SIZE := "test"

var _pass := 0
var _fail := 0
var _main: Node = null
var _checked := false


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func _initialize() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_main = main


func _physics_process(_d: float) -> bool:
	if _checked:
		return false
	
	var world = _main.get("world")
	# Untyped: WorldRenderer in a -s script cannot be referenced by class_name
	# at compile time (same rule as VortexPlayer/DroppedItem in .clinerules).
	var wr: Node2D = _main.get("world_renderer")
	
	# Wait for renderer to be set up and light map to exist
	if wr.get("_material") == null or not bool(wr.get("_light_valid")):
		return false
	
	_checked = true
	
	# Force a rebuild around the surface column: the boot camera rect does
	# not reliably cover the surface, so the sky assertions read a region
	# built explicitly for them. Larger z = higher on screen (sky).
	var px: int = int(wr.get("player_x"))
	var top: int = int(world.call("get_top_solid_z", px, 0))
	var region := Rect2i(px - 30, top - 35, 60, 46)
	wr.call("rebuild_light", region)
	
	# 1. Buffer sizes line up: one mask byte per tile, three floats per tile.
	var reg: Vector2i = wr.get("_region_size")
	var mask: PackedByteArray = wr.get("_solid_mask")
	var mbuf: PackedFloat32Array = wr.get("_light_buf")
	_check(mask.size() == reg.x * reg.y,
		"solid mask covers region (%d == %dx%d)" % [mask.size(), reg.x, reg.y])
	_check(mbuf.size() == mask.size() * 3,
		"light buf is 3x mask (%d)" % mbuf.size())
	
	# 2. Sky is full bright: the top_solid tile itself, and 5 rows above it.
	# rebuild_light stores the region verbatim, so local rows are exact.
	var rr: Rect2i = wr.get("_light_region")
	var col: int = px - rr.position.x
	var i_top: int = ((top - rr.position.y) * rr.size.x + col) * 3
	var i_sky: int = i_top + 5 * rr.size.x * 3
	var i_deep: int = i_top - 30 * rr.size.x * 3
	_check(mbuf[i_top] > 0.95 and mbuf[i_top + 1] > 0.95 and mbuf[i_top + 2] > 0.95,
		"top_solid row lit (%.2f, %.2f, %.2f)" % [mbuf[i_top], mbuf[i_top + 1], mbuf[i_top + 2]])
	_check(mbuf[i_sky] > 0.95 and mbuf[i_sky + 1] > 0.95 and mbuf[i_sky + 2] > 0.95,
		"5 above surface lit (%.2f, %.2f, %.2f)" % [mbuf[i_sky], mbuf[i_sky + 1], mbuf[i_sky + 2]])
	_check(mbuf[i_deep] < 0.05 and mbuf[i_deep + 1] < 0.05 and mbuf[i_deep + 2] < 0.05,
		"30 below surface dark (%.3f, %.3f, %.3f)" % [mbuf[i_deep], mbuf[i_deep + 1], mbuf[i_deep + 2]])
	# 3. Rebuild time under budget; scrolling rebuilds throttle to ~10 Hz.
	_check(float(wr.get("light_rebuild_ms")) < 40.0,
		"rebuild %.2f ms < 40.0 (throttled to 10Hz)" % float(wr.get("light_rebuild_ms")))
	
	_main.queue_free()
	_report()
	quit(0 if _fail == 0 else 1)
	return true


func _report() -> void:
	print("\n===== lighting probe (task 44) =====")
	print("PASS=%d FAIL=%d" % [_pass, _fail])
	print("================================\n")