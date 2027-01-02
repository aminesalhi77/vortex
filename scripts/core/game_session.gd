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

# Task 15a: the full character block (15_character_creation.md §4.1). Empty until
# the creation screen confirms one; character_draft stays for older callers.
var character: Dictionary = {}

# Set when the player picks a save from the main menu instead of making a new
# world. Empty means "generate a fresh world from world_draft"; otherwise main.gd
# regenerates the same world from the save's seed and size and then lays the saved
# overlay over it.
var load_folder: String = ""

# Where the keybind menu's Back button goes. The main menu leaves it empty and
# gets the main menu back; the in-game pause menu sets it to the gameplay scene
# so Back returns to the world instead of quitting out to the front end.
var keybind_return_scene: String = ""


func has_drafts() -> bool:
	# A save carries its own seed, size and character, so a loaded world is ready
	# to play without the player having been through the creation screens.
	if not load_folder.is_empty():
		return true
	return not world_draft.is_empty() and not character_draft.is_empty()


# Points the session at a save and fills the drafts from it, so the loading
# screen and main.gd see the same world the player left. Returns false when the
# save cannot be read, leaving the session untouched.
func begin_load(folder: String) -> bool:
	var fields: Dictionary = SaveManager.read_session_fields(folder)
	if fields.is_empty():
		push_error("[Vortex] could not open the save '%s'" % folder)
		return false
	load_folder = folder
	character = {}
	character_draft = {}
	world_draft = {
		"name": str(fields["name"]),
		"seed_text": str(fields["seed_text"]),
		"seed_value": int(fields["seed_value"]),
		"size": str(fields["size"]),
		"difficulty": str(fields["difficulty"]),
	}
	var saved_character: Variant = fields["character"]
	if saved_character is Dictionary:
		var saved_player: Dictionary = saved_character as Dictionary
		var legacy_class: String = str(saved_player.get("character_class", ""))
		var legacy_info: Dictionary = CharacterData.class_info(legacy_class)
		if legacy_info.is_empty():
			legacy_info = CharacterData.class_info(legacy_class.to_lower())
		character_draft = {
			"name": str(saved_player.get("character_name", DEFAULT_CHARACTER_NAME)),
			"class": str(legacy_info.get("name", legacy_class)),
		}
		var saved_block: Variant = saved_player.get("character", {})
		if saved_block is Dictionary and not (saved_block as Dictionary).is_empty():
			var normalized: Dictionary = CharacterData.normalize(saved_block)
			if bool(normalized.get("ok", false)):
				character = (normalized["character"] as Dictionary).duplicate(true)
				var class_info: Dictionary = CharacterData.class_info(str(character.get("class", "")))
				character_draft = {
					"name": str(character.get("name", DEFAULT_CHARACTER_NAME)),
					"class": str(class_info.get("name", character.get("class", ""))),
				}
	return true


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
	if not character.is_empty():
		return str(character.get("name", DEFAULT_CHARACTER_NAME))
	return str(character_draft.get("name", DEFAULT_CHARACTER_NAME))


# The display name ("Warrior"), not the id. Older callers passed a capitalised
# class straight into character_draft, so that path is returned untouched.
func character_class() -> String:
	if not character.is_empty():
		var info: Dictionary = CharacterData.class_info(str(character.get("class", "")))
		if not info.is_empty():
			return str(info.get("name", ""))
	return str(character_draft.get("class", ""))


# Lower-case id ("warrior"), what PlayerStats and classes.json use.
func character_class_id() -> String:
	if not character.is_empty():
		return str(character.get("class", ""))
	return str(character_draft.get("class", "")).to_lower()


func has_character() -> bool:
	return not character.is_empty()


# The confirmed character, or a default Human built from the old draft,
# so a run that skips the creation screen still has a valid block.
func character_or_default() -> Dictionary:
	if not character.is_empty():
		return character
	return CharacterData.new_character("human", "male", character_class_id(), character_name())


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
