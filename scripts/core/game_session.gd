extends Node

# Session state carried across screen changes. Data only — no scene nodes,
# so it survives get_tree().change_scene_to_file().
# No class_name: it would hide the autoload singleton.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const WORLD_CREATE_SCENE := "res://scenes/ui/world_create.tscn"
const CHARACTER_SELECT_SCENE := "res://scenes/ui/character_select.tscn"
const KEYBIND_MENU_SCENE := "res://scenes/ui/keybind_menu.tscn"
const LOADING_SCENE := "res://scenes/ui/loading_screen.tscn"
const GAMEPLAY_SCENE := "res://scenes/main.tscn"

const DEFAULT_DIFFICULTY := "Normal"
const DEFAULT_WORLD_NAME := "New World"
const DEFAULT_CHARACTER_NAME := "Wanderer"

var world_draft: Dictionary = {}
var character_draft: Dictionary = {}

# Where the keybind menu's Back button goes. The main menu leaves it empty and
# gets the main menu back; the in-game pause menu sets it to the gameplay scene
# so Back returns to the world instead of quitting out to the front end.
var keybind_return_scene: String = ""


func has_drafts() -> bool:
	return not world_draft.is_empty() and not character_draft.is_empty()


func world_name() -> String:
	return str(world_draft.get("name", DEFAULT_WORLD_NAME))


func seed_text() -> String:
	return str(world_draft.get("seed_text", ""))


func seed_value() -> int:
	return int(world_draft.get("seed_value", 0))


# Small / Medium / Large / Massive (WorldGenConfig.SIZES). Same seed + same size
# = same world.
func world_size() -> String:
	var size := str(world_draft.get("size", WorldGenConfig.DEFAULT_SIZE))
	return size if WorldGenConfig.is_valid_size(size) else WorldGenConfig.DEFAULT_SIZE


# The world being played, as the player should see it: the seed text to share
# (never empty: a blank seed was replaced by the number drawn for it) and the
# size. main.gd fills this at boot; the pause menu shows it.
var active_world: Dictionary = {}


func active_seed_text() -> String:
	return str(active_world.get("seed_text", ""))


func active_size_label() -> String:
	return str(active_world.get("size", WorldGenConfig.DEFAULT_SIZE)).capitalize()


# ============================================================
#	Background world generation (task 14i)
# ============================================================
# The creation screen asks for the world as soon as the seed or size changes,
# shows its map, and main.gd takes the finished grid instead of generating the
# same world again.
var pregen: WorldPregen = WorldPregen.new()


func _process(_delta: float) -> void:
	pregen.poll()


func request_world_preview(seed_value: int, size_name: String) -> void:
	pregen.request(seed_value, size_name)


# The pre-generated grid for this seed and size, waiting for it if it is still
# being made, or null when there is none.
func take_pregenerated(seed_value: int, size_name: String) -> WorldGrid:
	return pregen.take(seed_value, size_name)


func _exit_tree() -> void:
	pregen.shutdown()


func difficulty() -> String:
	return str(world_draft.get("difficulty", DEFAULT_DIFFICULTY))


func character_name() -> String:
	return str(character_draft.get("name", DEFAULT_CHARACTER_NAME))


func character_class() -> String:
	return str(character_draft.get("class", ""))


func go_to(scene_path: String) -> void:
	_change_scene_deferred.call_deferred(scene_path)


func go_to_packed(scene: PackedScene) -> void:
	_change_to_packed_deferred.call_deferred(scene)


# Deferred because callers can run from _ready(), when the tree is busy
# adding children and change_scene_to_file() would fail to remove the old scene.
func _change_scene_deferred(scene_path: String) -> void:
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("[Vortex] scene change failed: %s (error %d)" % [scene_path, err])


func _change_to_packed_deferred(scene: PackedScene) -> void:
	var err: Error = get_tree().change_scene_to_packed(scene)
	if err != OK:
		push_error("[Vortex] scene change to packed scene failed (error %d)" % err)
