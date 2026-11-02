extends SceneTree

# Loads every script under res://scripts so parse / type errors show up
# without booting the world. Run with
#   godot --headless --path . -s res://tests/compile_check.gd

var _bad: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _walk(dir: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), out)


func _run() -> void:
	var files: Array[String] = []
	_walk("res://scripts", files)
	for f: String in files:
		var s: Script = load(f) as Script
		if s == null or not s.can_instantiate() and not s.is_abstract():
			print("  BAD  ", f)
			_bad += 1
	print("compile_check: %d scripts, %d bad" % [files.size(), _bad])
	quit(1 if _bad > 0 else 0)
