extends SceneTree

# Walk benchmark: boots the real game scene, holds "move right" and jumps, and reports real (wall-clock) frame times.
# Run headless: godot --headless -s res://tests/perf_walk.gd
# PASS when 99% of frames stay under 16.7 ms (the 60 FPS budget). A rare
# single spike (OS scheduling, garbage) is reported but does not fail it.

const WARMUP_FRAMES := 30
const WALK_FRAMES := 600
const BUDGET_MS := 16.7

var _frame: int = 0
var _times: Array[float] = []
var _main: Node = null
var _start_x: float = 0.0
var _last_usec: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == WARMUP_FRAMES:
		Input.action_press("move_right")
		_start_x = (_main.get("player") as Node2D).position.x
		_last_usec = Time.get_ticks_usec()
	if _frame > WARMUP_FRAMES:
		# Real wall-clock time between frames: everything the engine did.
		var now: int = Time.get_ticks_usec()
		_times.append(float(now - _last_usec) / 1000.0)
		_last_usec = now
		# Keep jumping so ledges never stop the walk.
		if _frame % 40 == 0:
			Input.action_press("jump")
		elif _frame % 40 == 10:
			Input.action_release("jump")
	if _frame >= WARMUP_FRAMES + WALK_FRAMES:
		_report()
	return false


func _report() -> void:
	Input.action_release("move_right")
	var sorted: Array[float] = _times.duplicate()
	sorted.sort()
	var total: float = 0.0
	var over: int = 0
	for t in _times:
		total += t
		if t > BUDGET_MS:
			over += 1
	var player: Node2D = _main.get("player")
	var walked: float = (player.position.x - _start_x) / float(Constants.TILE_W)
	print("walked %.0f tiles over %d frames" % [walked, _times.size()])
	var p99: float = sorted[int(sorted.size() * 0.99)]
	print("avg %.2f ms | p95 %.2f ms | p99 %.2f ms | worst %.2f ms | frames over %.1f ms: %d" % [
		total / float(_times.size()),
		sorted[int(sorted.size() * 0.95)],
		p99,
		sorted[sorted.size() - 1],
		BUDGET_MS, over,
	])
	print("PERF %s" % ("PASS" if p99 < BUDGET_MS else "FAIL"))
	quit(0 if p99 < BUDGET_MS else 1)
