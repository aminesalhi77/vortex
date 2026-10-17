class_name WorldPregen
extends RefCounted

# ============================================================
#	Background world generation (task 14i)
# ============================================================
#	The creation screen asks for a world as soon as the seed or size changes.
#	It is generated on a WorkerThreadPool task, turned into a small preview
#	map, and kept: when the player presses Create, main.gd takes this grid
#	instead of generating the same world a second time.
#
#	Owned by the GameSession autoload, so it survives the scene change.
#	GameSession calls poll() every frame; everything that touches nodes or
#	textures happens there, on the main thread.
# ============================================================

signal preview_ready(image: Image, seed_value: int, size_name: String)

const PREVIEW_WIDTH := 560

var _task_id: int = -1
var _gen: WorldGenerator = null
var _running_key: String = ""

# What was asked for most recently.
var _want_seed: int = 0
var _want_size: String = ""
var _want_key: String = ""

# Written by the worker, read by poll() only after the task completed.
var _work_grid: WorldGrid = null
var _work_image: Image = null

# The last finished world.
var result_grid: WorldGrid = null
var result_image: Image = null
var result_key: String = ""


static func key_for(seed_value: int, size_name: String) -> String:
	return "%d|%s|%d" % [seed_value, size_name, WorldGenConfig.GEN_VERSION]


func request(seed_value: int, size_name: String) -> void:
	_want_seed = seed_value
	_want_size = size_name
	_want_key = key_for(seed_value, size_name)
	if _want_key == result_key or _want_key == _running_key:
		if _want_key == result_key and result_image != null:
			preview_ready.emit(result_image, seed_value, size_name)
		return
	if _task_id >= 0:
		# Stop at the next pass boundary; poll() starts the new one after.
		_gen.cancel_requested = true
		return
	_start()


func is_busy() -> bool:
	return _task_id >= 0


# 0..1 for a progress bar.
func progress() -> float:
	if _gen == null or _gen.passes_total == 0:
		return 0.0
	return float(_gen.passes_done) / float(_gen.passes_total)


# Human-readable status text from the currently running pass.
func current_status() -> String:
	if _gen == null:
		return ""
	return _gen.current_pass


# True when a world for this seed+size is already generated and cached.
func has_key(seed_value: int, size_name: String) -> bool:
	var key := key_for(seed_value, size_name)
	return result_key == key and result_grid != null


func poll() -> void:
	if _task_id < 0 or not WorkerThreadPool.is_task_completed(_task_id):
		return
	_finish_task()
	if _want_key != "" and _want_key != result_key:
		_start()


# The grid for this seed and size: the finished one, or the one still being
# generated (this waits for it). null when nothing matches; the caller then
# generates synchronously.
func take(seed_value: int, size_name: String) -> WorldGrid:
	var key := key_for(seed_value, size_name)
	if _task_id >= 0 and _running_key == key:
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_finish_task()
	if result_key == key:
		return result_grid
	return null


# Stop and wait (game exit, or before freeing memory).
func shutdown() -> void:
	if _task_id >= 0:
		_gen.cancel_requested = true
		WorkerThreadPool.wait_for_task_completion(_task_id)
		_task_id = -1
		_running_key = ""


func _start() -> void:
	_gen = WorldGenerator.new()
	_running_key = _want_key
	_work_grid = null
	_work_image = null
	var seed_value := _want_seed
	var size_name := _want_size
	_task_id = WorkerThreadPool.add_task(_work.bind(_gen, seed_value, size_name), false, "world preview")


func _work(gen: WorldGenerator, seed_value: int, size_name: String) -> void:
	var grid := gen.generate(seed_value, size_name)
	if grid == null:
		return
	_work_image = WorldgenDebug.preview(grid, PREVIEW_WIDTH)
	_work_grid = grid


func _finish_task() -> void:
	WorkerThreadPool.wait_for_task_completion(_task_id)
	_task_id = -1
	var key := _running_key
	_running_key = ""
	if _work_grid == null:
		return		# cancelled
	result_grid = _work_grid
	result_image = _work_image
	result_key = key
	_work_grid = null
	_work_image = null
	preview_ready.emit(result_image, result_grid.seed_value, result_grid.size_name)
