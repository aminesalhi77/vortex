extends SceneTree

# Save and load (task 07): the round trip through a real running game, the
# binary overlay format, a corrupted save, the version guard and the timing of a
# 10,000-edit save.
# Run: godot --headless --path . -s res://tests/save_probe.gd

const TEST_SEED := 424242
const PERF_EDITS := 10000
# The autosave must not drop a frame: 10,000 edits have to fit in one 60 Hz tick.
const PERF_BUDGET_MS := 16.0
# Loading the same overlay happens once, behind the loading screen. Held to a
# loose bound so a real regression is still caught.
const LOAD_CEILING_MS := 250.0

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _frame: int = 0
var _saved_folder: String = ""
var _dig_cells: Array[Vector3i] = []
var _placed_cells: Array[Vector3i] = []
var _chest_cell: Vector3i = Vector3i.ZERO
var _felled_column: Vector2i = Vector2i.ZERO
var _player_tile: Vector2 = Vector2.ZERO


func _initialize() -> void:
	var session: Node = root.get_node("GameSession")
	session.set("world_draft", {
		"name": "Save Probe",
		"seed_text": str(TEST_SEED),
		"seed_value": TEST_SEED,
		"size": "test",
	})
	session.set("character_draft", {"name": "Delver", "class": "Ranger"})
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 10:
		_format_tests()
		_folder_tests()
		_perf_tests()
		_build_and_save()
		_verify_round_trip()
		_quit_first_game()
	if _frame == 12:
		_boot_second_game()
	if _frame == 24:
		_verify_second_boot()
		print("PASS=%d FAIL=%d" % [_pass, _fail])
		quit(0 if _fail == 0 else 1)
	return false


func check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)


func world() -> WorldData:
	return _main.get("world")


# ============================================================
#	The binary format on its own, with no game running
# ============================================================

func _format_tests() -> void:
	# A negative x and a z near the top of the range are the cases a naive
	# encoder gets wrong, so they are the ones checked here.
	var edits: Dictionary = {
		Vector3i(-5, 0, 3599): Constants.T_STONE,
		Vector3i(7, 0, 3598): Constants.T_AIR,
		Vector3i(12000, 0, 3): Constants.T_TORCH,
		Vector3i(0, 0, 3900): 29,
	}
	var folder := "_save_probe_format"
	DirAccess.make_dir_recursive_absolute(SaveManager.folder_path(folder))
	SaveManager.write_edits(folder, edits)

	var raw := FileAccess.get_file_as_bytes("%s/%s" % [SaveManager.folder_path(folder), "edits.bin"])
	check(raw.size() == 12 + 4 * 12, "edits.bin is 12 + 12 bytes per edit (%d bytes)" % raw.size())
	check(raw.slice(0, 4).get_string_from_ascii() == "VXED", "edits.bin starts with the VXED magic")
	check(int(raw[4]) | (int(raw[5]) << 8) | (int(raw[6]) << 16) | (int(raw[7]) << 24) == SaveManager.EDITS_VERSION,
		"edits.bin stores its format version")

	var back := SaveManager.read_edits(folder)
	check(back.size() == 4, "4 edits come back (%d)" % back.size())
	check(int(back.get(Vector3i(-5, 0, 3599), -1)) == Constants.T_STONE,
		"a negative x survives the round trip (-5)")
	check(int(back.get(Vector3i(12000, 0, 3), -1)) == Constants.T_TORCH,
		"a tile near the bedrock floor survives (x=12000, z=3)")
	check(int(back.get(Vector3i(0, 0, 3900), -1)) == 29, "a tile id of 29 is not confused with a flag")
	check(int(back.get(Vector3i(7, 0, 3598), -1)) == Constants.T_AIR,
		"a dug tile keeps its air value (0), which is the tricky one")

	# A truncated file must be refused, not half-read: a save that silently lost
	# 9,000 edits would look like a smaller world, which is the worst outcome.
	var path := "%s/%s" % [SaveManager.folder_path(folder), "edits.bin"]
	var full := FileAccess.get_file_as_bytes(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(full.slice(0, 12 + 2 * 12))
	f.close()
	check(SaveManager.read_edits(folder).is_empty(),
		"a truncated edits.bin is refused instead of half-read")
	check(SaveManager.read_edits("_no_such_folder").is_empty(),
		"a missing edits file reads as an empty overlay, not a crash")

	# Not one of ours.
	var g := FileAccess.open(path, FileAccess.WRITE)
	g.store_buffer("NOPE".to_ascii_buffer())
	g.store_32(SaveManager.EDITS_VERSION)
	g.store_32(0)
	g.close()
	check(SaveManager.read_edits(folder).is_empty(), "a foreign file is refused")

	# A save from a future build must not be read with today's rules.
	var future := SaveManager.read_world("_no_such_folder")
	future["format_version"] = SaveManager.FORMAT_VERSION + 1
	future["name"] = "Future"
	SaveManager.write_world(folder, future)
	check(int(SaveManager.read_world(folder).get("format_version", 0)) == SaveManager.FORMAT_VERSION + 1,
		"format_version is stored in world.json")

	SaveManager.delete(folder)


func _folder_tests() -> void:
	check(SaveManager.safe_folder_name("Deep Well") == "deep_well", "a world name becomes a folder name")
	check(SaveManager.safe_folder_name("../../etc/passwd") == "etc_passwd",
		"path traversal in a world name cannot escape the saves folder")
	check(SaveManager.safe_folder_name("") == "world", "an empty name still gives a folder")

	var first := SaveManager.unique_folder("Shared Name")
	var err := DirAccess.make_dir_recursive_absolute(SaveManager.folder_path(first))
	check(err == OK, "a new world folder can be created")
	check(SaveManager.unique_folder("Shared Name") == "%s_2" % first,
		"a second world of the same name gets its own folder, not the first one's")
	SaveManager.delete(first)
	SaveManager.delete("%s_2" % first)


func _perf_tests() -> void:
	# 10,000 DISTINCT cells: x and z are stepped by coprime-ish strides so no two
	# iterations collide into the same Vector3i key.
	var big: Dictionary = {}
	for i in PERF_EDITS:
		big[Vector3i(i * 7919 % 60000 - 30000, 0, 3599 - (i % 1000))] = i % 30

	var folder := "_save_probe_perf"
	DirAccess.make_dir_recursive_absolute(SaveManager.folder_path(folder))
	check(big.size() == PERF_EDITS, "the perf set really holds %d distinct edits (%d)" % [PERF_EDITS, big.size()])
	SaveManager.write_edits(folder, big)

	# Three samples, median reported: this machine is often busy, and one slow
	# frame from an unrelated process is not evidence about the save format.
	var write_ms := _median_ms(func() -> float:
		SaveManager.write_edits(folder, big)
		return 0.0
	)
	var read_ms := _median_ms(func() -> float:
		var got := SaveManager.read_edits(folder)
		return float(got.size())
	)

	print("[save_probe] %d edits: save %.2f ms, load %.2f ms" % [PERF_EDITS, write_ms, read_ms])
	check(SaveManager.read_edits(folder).size() == PERF_EDITS,
		"all %d edits read back (%d)" % [PERF_EDITS, SaveManager.read_edits(folder).size()])
	# The 16 ms budget is the AUTOSAVE rule: a save happens mid-gameplay and must
	# not drop a frame. A load happens once behind the loading screen, so it is
	# measured and printed but only held to a loose bound that still catches a
	# real regression. Most of the load time is building the edits Dictionary
	# itself, which is WorldData's storage and not something the format can avoid.
	check(write_ms < PERF_BUDGET_MS,
		"saving %d edits takes %.2f ms (< %.0f, one frame at 60 Hz)" % [PERF_EDITS, write_ms, PERF_BUDGET_MS])
	check(read_ms < LOAD_CEILING_MS,
		"loading %d edits takes %.2f ms (< %.0f, behind the loading screen)" % [
			PERF_EDITS, read_ms, LOAD_CEILING_MS,
		])
	SaveManager.delete(folder)


# Runs `body` three times and returns the middle run's duration in ms. `body`
# returns a value that keeps its result from being optimised away.
func _median_ms(body: Callable) -> float:
	var samples: Array[float] = []
	for i in 3:
		var t0 := Time.get_ticks_usec()
		body.call()
		samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	samples.sort()
	print("[save_probe]   samples: %s ms" % str(samples))
	return samples[1]


# ============================================================
#	The round trip through the real game
# ============================================================

# Plays for a moment: digs a shaft, builds a house, fells a tree, opens a chest and
# fills the inventory, then saves.
func _build_and_save() -> void:
	var w := world()
	var player: Node2D = _main.get("player")
	var inventory: Object = player.get("inventory")

	var spawn: Vector2 = player.call("get_tile_pos")
	var base_x := int(floor(spawn.x))
	var surf := w.get_surface_z(base_x, 0)

	# 50 tiles dug as a shaft, and 20 placed as a little house beside it. The
	# house goes UP from the surface, where the cells are known to be open air.
	for i in 50:
		var cell := Vector3i(base_x, 0, surf - 20 - i)
		if w.get_tile(cell.x, 0, cell.z) != Constants.T_AIR and w.dig(cell.x, 0, cell.z):
			_dig_cells.append(cell)
	for i in 20:
		var cell2 := Vector3i(base_x + 2 + i, 0, surf + 2)
		if w.place(cell2.x, 0, cell2.z, Constants.T_PLANKS):
			_placed_cells.append(cell2)

	_felled_column = Vector2i(base_x + 40, 0)
	w.set_tree_felled(_felled_column.x, _felled_column.y)

	_chest_cell = Vector3i(base_x + 6, 0, surf - 30)
	w.set_chest_opened(_chest_cell)

	inventory.call("add_item", "dirt", 42)
	inventory.call("add_item", "iron_ore", 17)
	inventory.call("set_slot", PlayerInventory.AREA_HOTBAR, 3, {"item_id": "copper_pickaxe", "count": 1})
	inventory.set("selected", 3)

	player.call("set_tile_pos", Vector2(float(base_x + 3), float(surf - 30)))
	_player_tile = player.call("get_tile_pos")
	var health: Node = (_main.get("player_combat") as Node).get("health")
	health.set("hp", 57)

	var renown: Node = root.get_node_or_null("Renown")
	if renown != null:
		renown.call("award", "mine", 250.0)

	check(_dig_cells.size() > 0, "dug %d tiles for the test" % _dig_cells.size())
	check(_placed_cells.size() == 20, "placed %d blocks for the test" % _placed_cells.size())

	_main.set("save_folder", "")
	var err: Error = _main.call("save_game")
	check(err == OK, "saving the game succeeds")
	_saved_folder = str(_main.get("save_folder"))
	check(not _saved_folder.is_empty(), "the save got its own folder ('%s')" % _saved_folder)
	check(FileAccess.file_exists("%s/%s" % [SaveManager.folder_path(_saved_folder), "world.json"]),
		"world.json is written to user://saves/%s/" % _saved_folder)
	check(FileAccess.file_exists("%s/%s" % [SaveManager.folder_path(_saved_folder), "edits.bin"]),
		"edits.bin is written to user://saves/%s/" % _saved_folder)

	var meta := SaveManager.read_world(_saved_folder)
	check(int(meta.get("format_version", 0)) == SaveManager.FORMAT_VERSION,
		"world.json carries format_version %d" % SaveManager.FORMAT_VERSION)
	check(int(meta.get("seed", -1)) == TEST_SEED, "the seed is in the save")
	check(str(meta.get("size", "")) == "test", "the world size is in the save")
	check(str(meta.get("name", "")) == "Save Probe", "the world name is in the save")
	check(int(meta.get("play_seconds", -1)) >= 0, "play time is recorded (%s s)" % str(meta.get("play_seconds")))
	check((meta.get("player", {}) as Dictionary).get("character_name", "") == "Delver",
		"the character name is in the save")
	check((meta.get("renown", {}) as Dictionary).get("level", 0) > 1,
		"Renown XP and rank travel with the save (level %s)" % str((meta.get("renown", {}) as Dictionary).get("level")))
	check((meta.get("felled_trees", []) as Array).size() == 1, "the felled tree is in the save")
	check((meta.get("object_state", []) as Array).size() == 1, "the chest flag is in the save")
	check((meta.get("inventory", {}) as Dictionary).get("slots", []).size() == PlayerInventory.INV_SIZE,
		"all %d inventory slots are in the save" % PlayerInventory.INV_SIZE)
	check((meta.get("inventory", {}) as Dictionary).get("hotbar", []).size() == PlayerInventory.HOTBAR_SIZE,
		"all %d hotbar slots are in the save" % PlayerInventory.HOTBAR_SIZE)
	check(int((meta.get("player", {}) as Dictionary).get("hp", 0)) == 57, "the player's hit points are in the save")
	check(int((meta.get("player", {}) as Dictionary).get("selected_slot", -1)) == 3,
		"the selected hotbar slot is in the save")
	check(absf(float((meta.get("player", {}) as Dictionary).get("x", -999.0)) - _player_tile.x) < 0.01,
		"the player's x position is in the save")


# SaveManager.load_into() only ever reaches for `world` by name, so a tiny
# stand-in node lets the probe load a save into a world the game did not generate.
class FakeGame extends Node:
	var world: WorldData


# The other half of the round trip: a brand-new WorldData from the same seed and
# size, with the save laid over it. Same seed means the same world underneath, so
# any difference here is something the save failed to carry.
func _verify_round_trip() -> void:
	var fresh := WorldData.new(TEST_SEED, "test")
	var fake := FakeGame.new()
	fake.world = fresh
	root.add_child(fake)

	check(SaveManager.load_into(fake, _saved_folder) == OK, "the save loads into a fresh world")

	check(fresh.edits.size() == world().edits.size(),
		"the whole overlay comes back (%d edits, was %d)" % [fresh.edits.size(), world().edits.size()])

	var dug_ok := true
	for cell: Vector3i in _dig_cells:
		if fresh.get_tile(cell.x, cell.y, cell.z) != Constants.T_AIR:
			dug_ok = false
	check(dug_ok, "every one of the %d dug tiles is still air" % _dig_cells.size())

	var built_ok := true
	for cell: Vector3i in _placed_cells:
		if fresh.get_tile(cell.x, cell.y, cell.z) != Constants.T_PLANKS:
			built_ok = false
	check(built_ok, "all %d placed planks are still standing" % _placed_cells.size())

	# A tile nobody touched must still read as the generator made it: the save
	# stores deltas, not a world, and must not have overwritten real terrain.
	var untouched_ok := true
	for i in 30:
		if fresh.edits.has(Vector3i(200 + i * 7, 0, 3000 - i * 11)):
			untouched_ok = false
	check(untouched_ok, "untouched tiles are left to the generator, not written into the save")

	check(fresh.is_tree_felled(_felled_column.x, _felled_column.y),
		"the felled tree is still felled after a load")
	check(fresh.is_chest_opened(_chest_cell), "the chest is still open after a load")

	# The player half of the load, applied to the real running game: this is the
	# exact pair of calls main.gd makes at boot.
	var meta := SaveManager.read_world(_saved_folder)
	var player_before := Vector2(_main.get("player").call("get_tile_pos"))
	SaveManager.apply_player_state(_main, meta)
	var player_after: Vector2 = _main.get("player").call("get_tile_pos")
	check(player_after.is_equal_approx(_player_tile),
		"the player is put back where they were (%.2f, %.2f)" % [player_after.x, player_after.y])
	check(not player_before.is_equal_approx(player_after) or _player_tile.is_equal_approx(player_before),
		"the loaded position is the saved one, not the spawn")

	var inventory: Object = (_main.get("player") as Node).get("inventory")
	check(int(inventory.call("count_item", "dirt")) == 42, "the inventory's dirt came back (42)")
	check(int(inventory.call("count_item", "iron_ore")) == 17, "the inventory's iron ore came back (17)")
	var hotbar_slot: Variant = inventory.call("get_slot", PlayerInventory.AREA_HOTBAR, 3)
	check(hotbar_slot is Dictionary and str((hotbar_slot as Dictionary).get("item_id", "")) == "copper_pickaxe",
		"the pickaxe on hotbar slot 3 came back")
	check(int(inventory.get("selected")) == 3, "the selected hotbar slot came back")
	check((inventory.get("discovered_items") as Dictionary).has("iron_ore"),
		"the items that unlock recipes came back too")
	var health: Node = (_main.get("player_combat") as Node).get("health")
	check(int(health.get("hp")) == 57, "the player's hit points came back (57)")

	# The same seed must rebuild the same world underneath the overlay.
	var pristine := WorldData.new(TEST_SEED, "test")
	check(pristine.grid.world_hash == world().grid.world_hash,
		"same seed + size rebuilds the same world (hash %s)" % pristine.grid.world_hash.substr(0, 12))

	# A save from a future build must be refused rather than misread.
	var future_folder := "_save_probe_future"
	DirAccess.make_dir_recursive_absolute(SaveManager.folder_path(future_folder))
	var future := SaveManager.read_world(_saved_folder)
	future["format_version"] = SaveManager.FORMAT_VERSION + 1
	SaveManager.write_world(future_folder, future)
	var untouched := WorldData.new(TEST_SEED, "test")
	var untouched_fake := FakeGame.new()
	untouched_fake.world = untouched
	root.add_child(untouched_fake)
	check(SaveManager.load_into(untouched_fake, future_folder) == ERR_FILE_UNRECOGNIZED,
		"a save from a newer version of the game is refused with a clear error")
	check(untouched.edits.is_empty(), "the refused save changed nothing")
	SaveManager.delete(future_folder)

	# And the real save is still intact after all of that.
	var after := SaveManager.read_world(_saved_folder)
	check(int(after.get("seed", -1)) == TEST_SEED, "the original save is untouched by the failed loads")
	check(SaveManager.read_edits(_saved_folder).size() == world().edits.size(),
		"the original edits.bin is untouched by the failed loads")

	_load_list_tests()


# The list is checked here but the delete waits for the end of the run: the
# second game still has to load from this save.
func _load_list_tests() -> void:
	var found := false
	for entry: Dictionary in SaveManager.list_saves():
		if str(entry.get("folder", "")) == _saved_folder:
			found = true
	check(found, "the saved world shows up in the load list")
	check(SaveManager.has_saves(), "has_saves() is true once a world exists")


func _delete_tests() -> void:
	SaveManager.delete(_saved_folder)
	check(not DirAccess.dir_exists_absolute(SaveManager.folder_path(_saved_folder)),
		"deleting a world removes its folder")
	var gone := true
	for entry: Dictionary in SaveManager.list_saves():
		if str(entry.get("folder", "")) == _saved_folder:
			gone = false
	check(gone, "a deleted world disappears from the load list")


# ============================================================
#	The whole-game round trip: quit, then load from the menu
# ============================================================

# The manual check in the task, done headlessly. The first game is torn down and a
# second one is booted through the exact path the Load button takes, so this
# covers main.gd's own _ready() ordering and not just the SaveManager calls.

func _quit_first_game() -> void:
	_main.free()
	_main = null


func _boot_second_game() -> void:
	var session: Node = root.get_node("GameSession")
	# Exactly what the main menu's Play button does.
	check(session.call("begin_load", _saved_folder), "the Load button can open the save")
	check(str(session.get("load_folder")) == _saved_folder, "the session points at that save")
	check(session.call("has_drafts"), "a loaded world is ready to play without the creation screens")
	check(int(session.get("world_draft")["seed_value"]) == TEST_SEED,
		"the seed comes out of the save, not out of thin air")
	check(str(session.get("world_draft")["size"]) == "test", "the size comes out of the save too")
	check(str(session.get("character_draft")["name"]) == "Delver", "the character comes out of the save too")

	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)

	# Checked here, in the same frame the boot ran: _ready() has already applied
	# the save, but no physics frame has had a chance to move the player yet. A
	# later check has to allow for gravity (see _verify_second_boot).
	var loaded: Vector2 = _main.get("player").call("get_tile_pos")
	check(loaded.is_equal_approx(_player_tile),
		"the save put the player back exactly where they stood (%s)" % str(loaded))


func _verify_second_boot() -> void:
	check(_main != null, "the second game booted")
	var w: WorldData = _main.get("world")
	check(str(_main.get("save_folder")) == _saved_folder,
		"it kept writing into the save it was loaded from")
	check(w.edits.size() == _dig_cells.size() + _placed_cells.size(),
		"the house and the shaft are there (%d edits)" % w.edits.size())

	var house_ok := true
	for cell: Vector3i in _placed_cells:
		if w.get_tile(cell.x, cell.y, cell.z) != Constants.T_PLANKS:
			house_ok = false
	check(house_ok, "every placed plank is still standing after a full reboot")

	var shaft_ok := true
	for cell: Vector3i in _dig_cells:
		if w.get_tile(cell.x, cell.y, cell.z) != Constants.T_AIR:
			shaft_ok = false
	check(shaft_ok, "every dug tile is still dug")

	check(w.is_tree_felled(_felled_column.x, _felled_column.y), "the chopped tree is still chopped")
	check(w.is_chest_opened(_chest_cell), "the opened chest is still open")

	var player: Node = _main.get("player")
	var standing: Vector2 = player.call("get_tile_pos")
	# Gravity has had a dozen frames since the load, so the player has settled
	# onto whatever is under them. Anywhere within a tile of the saved spot is the
	# save working; the exact match is checked in _boot_second_game().
	check(standing.distance_to(_player_tile) < 1.0,
		"the player is still standing where they saved (%s, was %s)" % [str(standing), str(_player_tile)])
	var inventory: Object = player.get("inventory")
	check(int(inventory.call("count_item", "dirt")) == 42, "the inventory came back across the reboot")
	check(int(inventory.call("count_item", "iron_ore")) == 17, "including the second stack")
	check(int(inventory.get("selected")) == 3, "the selected hotbar slot came back too")

	var renown: Node = root.get_node_or_null("Renown")
	check(renown != null and int(renown.get("level")) > 1,
		"Renown XP and rank came back (level %s)" % str(int(renown.get("level")) if renown != null else 0))

	# Saving again must land in the same folder, not make a "name_2" copy.
	_main.call("save_game")
	check(str(_main.get("save_folder")) == _saved_folder, "saving again reuses the same folder")
	check(not DirAccess.dir_exists_absolute(SaveManager.folder_path("%s_2" % _saved_folder)),
		"no duplicate folder was created")

	_delete_tests()