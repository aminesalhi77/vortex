# Measurement only. Usage:
#   godot --headless --path <proj> -s res://tests/perf_probe.gd -- <scenario> [NodeToDisable ...]
# scenario: travel (1 tile per frame along the surface), dig (break one tile every 3 frames),
#           torch (place a torch every 10 frames while walking)
extends SceneTree

const WARM := 60
const N := 600

var _f := 0
var _main: Node = null
var _p: Node2D = null
var _times: Array[float] = []
var _last := 0
var _scenario := "travel"
var _off: Array[String] = []
var _x := 0.0
var _spikes: Array = []
var _build: Array[float] = []
var _light: Array[float] = []


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_scenario = args[0]
	for i in range(1, args.size()):
		_off.append(args[i])
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_d: float) -> bool:
	_f += 1
	if _f == WARM:
		_p = _main.get("player")
		for n: String in _off:
			var node: Node = _main.get_node_or_null(n)
			if node == null:
				node = root.get_node_or_null("/root/" + n)
			if node != null:
				node.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				print("no node ", n)
		_x = (_p.call("get_tile_pos") as Vector2).x
		_last = Time.get_ticks_usec()
	if _f <= WARM:
		return false
	var now := Time.get_ticks_usec()
	var ms := float(now - _last) / 1000.0
	_times.append(ms)
	if ms > 25.0:
		_spikes.append([_f - WARM, snappedf(ms, 0.1)])
	_last = now
	var rr: Node = _main.get("world_renderer")
	_build.append(float(rr.get("last_build_ms")))
	_light.append(float(rr.get("light_frame_ms")))
	rr.set("last_build_ms", 0.0)
	rr.set("light_frame_ms", 0.0)
	var w: WorldData = _main.get("world")
	match _scenario:
		"travel":
			_x += 1.0
			var tx := int(_x)
			_p.call("set_tile_pos", Vector2(_x, float(w.get_top_solid_z(tx, 0) + 1)))
		"dig":
			if _f % 3 == 0:
				var tp: Vector2 = _p.call("get_tile_pos")
				var k := (_f - WARM) / 3
				var cell := Vector3i(int(tp.x) + 1 + (k % 3), 0, int(tp.y) - 1 - (k / 3) % 40)
				var t := w.get_tile(cell.x, 0, cell.z)
				if t != Constants.T_AIR and Constants.is_breakable(t):
					_main.call("_on_tile_broken", cell, t)
		"torch":
			Input.action_press("move_right")
			if _f % 10 == 0:
				var tp2: Vector2 = _p.call("get_tile_pos")
				var c := Vector3i(int(tp2.x), 0, int(tp2.y) + 1)
				if w.place(c.x, 0, c.z, Constants.T_TORCH):
					var r: Node = _main.get("world_renderer")
					r.call("notify_tile_edited", c)
	if _times.size() >= N:
		_report()
	return false


func _report() -> void:
	var s := _times.duplicate()
	s.sort()
	var tot := 0.0
	for t: float in _times:
		tot += t
	print("PERF %s off=%s avg %.2f | p50 %.2f | p95 %.2f | p99 %.2f | worst %.2f ms | >16.7: %d | >8.3: %d | spikes %s" % [
		_scenario, str(_off), tot / s.size(), s[s.size() / 2], s[int(s.size() * 0.95)], s[int(s.size() * 0.99)],
		s[s.size() - 1], s.filter(func(v: float) -> bool: return v > 16.7).size(),
		s.filter(func(v: float) -> bool: return v > 8.33).size(), str(_spikes.slice(0, 8))])
	for pair: Array in [["block build", _build], ["light", _light]]:
		var a: Array = (pair[1] as Array).duplicate()
		a.sort()
		var t2 := 0.0
		for v: float in a:
			t2 += v
		print("PART %s avg %.2f p95 %.2f max %.2f ms" % [pair[0], t2 / a.size(), a[int(a.size() * 0.95)], a[a.size() - 1]])
	quit(0)
