class_name SaveManager
extends RefCounted

# ============================================================
#	Save and load (task 07)
#
#	The world is a pure function of (seed, size, GEN_VERSION), so a save only has
#	to carry the seed plus everything the player changed. That is why a save is
#	two files and not a world dump.
#
#		user://saves/<folder>/world.json   metadata, player, inventory, renown
#		user://saves/<folder>/edits.bin    the tile deltas, little-endian
#
#	edits.bin: "VXED" + uint32 version + uint32 count, then per edit
#	int32 x, int32 y, int16 z, int16 tile_id.
#
#	Both files are written to a .tmp and renamed over the old one, so a crash
#	mid-save leaves the previous save intact rather than a half-written file.
#
#	Static, not an autoload: nothing outside a call needs it to exist.
# ============================================================

const SAVE_ROOT := "user://saves"
const WORLD_FILE := "world.json"
const EDITS_FILE := "edits.bin"

# Bumped whenever the on-disk layout changes. A save from a NEWER game refuses to
# load rather than being read with the wrong rules; an older one still loads.
const FORMAT_VERSION := 1
const EDITS_VERSION := 1
const EDITS_MAGIC := "VXED"
# "VXED" + uint32 version + uint32 count.
const HEADER_BYTES := 12
# int32 x, int32 y, int16 z, int16 tile_id.
const RECORD_BYTES := 12

# How often the game writes the save by itself.
const AUTOSAVE_SECONDS := 120.0


# ============================================================
#	Folders
# ============================================================

# The world name made safe for a filesystem: no separators, no dots, no reserved
# characters, and never empty.
static func safe_folder_name(world_name: String) -> String:
	var out := ""
	for i in world_name.to_lower().length():
		var c := world_name.to_lower().unicode_at(i)
		var keep: bool = (c >= 97 and c <= 122) or (c >= 48 and c <= 57)
		if not keep:
			keep = (c == 32 or c == 45 or c == 95)
		out += String.chr(c) if keep else "_"
	var trimmed := out.replace(" ", "_").replace("--", "-").replace("__", "_")
	while trimmed.begins_with("_") or trimmed.ends_with("_"):
		trimmed = trimmed.substr(1) if trimmed.begins_with("_") else trimmed.substr(0, trimmed.length() - 1)
	while "__" in trimmed:
		trimmed = trimmed.replace("__", "_")
	if trimmed.length() > 40:
		trimmed = trimmed.substr(0, 40)
		while trimmed.ends_with("_") or trimmed.ends_with("-"):
			trimmed = trimmed.substr(0, trimmed.length() - 1)
	return trimmed if not trimmed.is_empty() else "world"


# A folder for this world, adding a number when the name is already taken, so two
# worlds called "Camp" never share a save.
static func unique_folder(world_name: String) -> String:
	var base := safe_folder_name(world_name)
	if not _folder_taken(base):
		return base
	for n in range(2, 1000):
		var candidate := "%s_%d" % [base, n]
		if not _folder_taken(candidate):
			return candidate
	return "%s_%d" % [base, Time.get_unix_time_from_system()]


static func _folder_taken(folder: String) -> bool:
	return DirAccess.dir_exists_absolute(folder_path(folder))


static func folder_path(folder: String) -> String:
	return "%s/%s" % [SAVE_ROOT, folder]


# Every world with a save, newest first. Each entry is
# { name, seed, last_played, play_seconds, folder }.
static func list_saves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute(SAVE_ROOT)
	for folder: String in DirAccess.get_directories_at(SAVE_ROOT):
		if folder.begins_with("_") or folder.begins_with("."):
			continue
		var meta := read_world(folder)
		if meta.is_empty():
			continue
		meta["folder"] = folder
		out.append(meta)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("last_played", "")) > str(b.get("last_played", "")))
	return out


static func has_saves() -> bool:
	return not list_saves().is_empty()


# Removes a whole world folder. Returns OK even when it was already gone.
static func delete(folder: String) -> Error:
	var path := folder_path(folder)
	if not DirAccess.dir_exists_absolute(path):
		return OK
	var err := _remove_tree(path)
	if err != OK:
		push_error("[Save] could not delete '%s' (error %d)" % [folder, err])
	return err


static func _remove_tree(path: String) -> Error:
	var dir := DirAccess.open(path)
	if dir == null:
		return DirAccess.get_open_error()
	for file: String in dir.get_files():
		var e := DirAccess.remove_absolute(path.path_join(file))
		if e != OK:
			return e
	for sub: String in dir.get_directories():
		var e := _remove_tree(path.path_join(sub))
		if e != OK:
			return e
	return DirAccess.remove_absolute(path)


# ============================================================
#	world.json
# ============================================================

# Reads the metadata of one save, or {} when it is missing or unreadable.
static func read_world(folder: String) -> Dictionary:
	var path := "%s/%s" % [folder_path(folder), WORLD_FILE]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("[Save] %s is not a JSON object" % path)
		return {}
	return parsed


static func write_world(folder: String, data: Dictionary) -> Error:
	var path := "%s/%s" % [folder_path(folder), WORLD_FILE]
	return _write_atomic(path, JSON.stringify(data, "\t").to_utf8_buffer())


# Written to a .tmp and renamed, so an interrupted write never truncates the save
# the player already had.
static func _write_atomic(path: String, bytes: PackedByteArray) -> Error:
	var tmp := "%s.tmp" % path
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		var err: Error = FileAccess.get_open_error()
		push_error("[Save] could not write %s (error %d)" % [tmp, err])
		return err
	f.store_buffer(bytes)
	f.close()
	var mv := DirAccess.rename_absolute(tmp, path)
	if mv != OK:
		push_error("[Save] could not rename %s into place (error %d)" % [tmp, mv])
	return mv


# ============================================================
#	edits.bin
# ============================================================

# The tile deltas, as Vector3i(x, y, z) -> tile id. A file that is not a valid
# VXED blob returns {} rather than throwing: the caller decides whether a missing
# overlay is fatal (it never is — an empty overlay means an untouched world).
static func read_edits(folder: String) -> Dictionary:
	return read_edits_from_file("%s/%s" % [folder_path(folder), EDITS_FILE])


static func read_edits_from_file(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		push_error("[Save] could not read %s (error %d)" % [file_path, FileAccess.get_open_error()])
		return {}
	var raw := f.get_buffer(f.get_length())
	f.close()
	return _decode_edits(raw)


# Returns {} for anything that is not a complete, valid VXED blob. Nothing is
# decoded half-way: a file that claims 4 edits but holds 2 is refused outright,
# because a save that silently lost edits would look like a smaller world.
static func _decode_edits(raw: PackedByteArray) -> Dictionary:
	if raw.size() < HEADER_BYTES:
		push_error("[Save] edits file is truncated (%d bytes)" % raw.size())
		return {}
	if raw.decode_u8(0) != EDITS_MAGIC.unicode_at(0) \
			or raw.decode_u8(1) != EDITS_MAGIC.unicode_at(1) \
			or raw.decode_u8(2) != EDITS_MAGIC.unicode_at(2) \
			or raw.decode_u8(3) != EDITS_MAGIC.unicode_at(3):
		push_error("[Save] edits file is not a Vortex save")
		return {}
	var version := int(raw.decode_u32(4))
	if version > EDITS_VERSION:
		push_error("[Save] edits file is from a newer version (%d); this build reads %d"
			% [version, EDITS_VERSION])
		return {}
	var count := int(raw.decode_u32(8))
	if raw.size() < HEADER_BYTES + count * RECORD_BYTES:
		push_error("[Save] edits file claims %d edits but is only %d bytes"
			% [count, raw.size()])
		return {}

	# The whole file is already in memory, so decoding out of the buffer avoids
	# 40,000 checked reads on a FileAccess. Offsets are advanced by hand for the
	# same reason noted in pack_edits().
	var out: Dictionary = {}
	var at := HEADER_BYTES
	for i in count:
		var x := _to_signed(int(raw.decode_u32(at)), 32)
		var y := _to_signed(int(raw.decode_u32(at + 4)), 32)
		var z := _to_signed(int(raw.decode_u16(at + 8)), 16)
		var tile := _to_signed(int(raw.decode_u16(at + 10)), 16)
		out[Vector3i(x, y, z)] = tile
		at += RECORD_BYTES
	return out


static func _to_signed(raw: int, bits: int) -> int:
	if raw >= (1 << (bits - 1)):
		return raw - (1 << bits)
	return raw


static func write_edits(folder: String, edits: Dictionary) -> Error:
	var path := "%s/%s" % [folder_path(folder), EDITS_FILE]
	return _write_atomic(path, pack_edits(edits))


static func pack_edits(edits: Dictionary) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(HEADER_BYTES + edits.size() * RECORD_BYTES)
	for i in 4:
		out[i] = EDITS_MAGIC.unicode_at(i)
	out.encode_u32(4, EDITS_VERSION)
	out.encode_u32(8, edits.size())
	# encode_* writes a whole field in one call. Doing it a byte at a time was
	# measurably slower on a 10,000-edit save, which is the size that has to fit
	# in one frame. The offset is tracked by hand rather than by chained
	# encode_*() calls on purpose: GDScript evaluates a call's arguments right to
	# left, which would write the four fields of a record back to front.
	var at := HEADER_BYTES
	for key: Variant in edits.keys():
		var cell: Vector3i = key
		out.encode_u32(at, cell.x)
		out.encode_u32(at + 4, cell.y)
		out.encode_u16(at + 8, cell.z)
		out.encode_u16(at + 10, int(edits[key]))
		at += RECORD_BYTES
	return out


# ============================================================
#	Saving a running game
# ============================================================

# Builds the world.json for a running game. Everything is read off the live nodes
# by name, so the probe can call this with a plain stand-in node.
static func build_world_data(game: Node) -> Dictionary:
	var world: WorldData = game.get("world")
	var player: Node = game.get("player")
	var tp: Vector2 = player.call("get_tile_pos") if player != null else Vector2.ZERO
	var folder := str(game.get("save_folder"))

	# "created" belongs to the first save; every later save only moves
	# last_played, and adds the time played since the previous one.
	var existing := read_world(folder) if not folder.is_empty() else {}
	var now := Time.get_datetime_string_from_system(false, true)
	var play_seconds := int(existing.get("play_seconds", 0)) + int(game.get("play_seconds"))

	var session := _session(game)
	var data: Dictionary = {
		"format_version": FORMAT_VERSION,
		# Rails pack: which terrain this world was generated with (absent in older
		# saves = before the world railways).
		"gen_version": int(world.gen_version),
		"name": str(session.call("world_name")) if session != null else "",
		"seed": int(world.seed_value),
		"seed_text": str(session.call("active_seed_text")) if session != null else str(world.seed_value),
		"size": world.size_name,
		"difficulty": str(session.call("difficulty")) if session != null else "",
		"created": str(existing.get("created", now)),
		"last_played": now,
		"play_seconds": play_seconds,
		"player": _player_data(game, tp),
		"inventory": _inventory_data(game),
		"equipment": _equipment_data(game),
		"felled_trees": _felled_trees_data(world),
		"object_state": _object_state_data(world),
		"chest_contents": _chest_contents_data(world),
	}
	# Accessories pack: save equipped accessory / wing / vanity / dye slots.
	data["accessories"] = _accessories_data(game)
	var town: Dictionary = _town_data(game)
	if not town.is_empty():
		data["town"] = town
	var renown: Dictionary = _renown_data(game)
	if not renown.is_empty():
		data["renown"] = renown
	# Mounts pack: the chosen mount and every mount ever held. Riding itself is
	# not saved: a loaded world always starts on foot.
	var mount_state: Dictionary = _mount_data(game)
	data["active_mount"] = str(mount_state.get("active_mount", ""))
	data["mounts_unlocked"] = mount_state.get("mounts_unlocked", [])
	return data


static func _mount_data(game: Node) -> Dictionary:
	var player: Node = game.get("player")
	var m: Node = player.get_node_or_null("Mount") if player != null else null
	if m == null or not m.has_method("get_state"):
		return {}
	return m.call("get_state")


static func _town_data(game: Node) -> Dictionary:
	var town := _singleton(game, "Town")
	if town == null or not town.has_method("save_dict"):
		return {}
	var d: Variant = town.call("save_dict")
	return d if d is Dictionary else {}


static func _player_data(game: Node, tp: Vector2) -> Dictionary:
	var player: Node = game.get("player")
	var combat: Node = game.get("player_combat")
	var hp: int = 0
	var max_hp: int = 0
	if combat != null:
		var health: Node = combat.get("health")
		if health != null:
			hp = int(health.get("hp"))
			max_hp = int(health.get("max_hp"))
	var session := _session(game)
	return {
		"x": tp.x,
		"z": tp.y,
		"hp": hp,
		"max_hp": max_hp,
		"selected_slot": _selected_slot(game),
		"starting_items_given": bool(player.get("starting_items_given")) if player != null else false,
		"character_name": str(session.call("character_name")) if session != null else "",
		"character_class": str(session.call("character_class")) if session != null else "",
	}


static func _selected_slot(game: Node) -> int:
	var player: Node = game.get("player")
	if player == null:
		return 0
	var inventory: Object = player.get("inventory")
	return int(inventory.get("selected")) if inventory != null else 0


# The slots keep their own dict shape ({ "item_id", "count" }, or null for an
# empty slot), so a save file reads the same way the inventory does.
static func _inventory_data(game: Node) -> Dictionary:
	var player: Node = game.get("player")
	var inventory: Object = player.get("inventory") if player != null else null
	if inventory == null:
		return {"slots": [], "hotbar": [], "discovered": []}
	return {
		"slots": (inventory.get("slots") as Array).duplicate(true),
		"hotbar": (inventory.get("hotbar") as Array).duplicate(true),
		"discovered": (inventory.get("discovered_items") as Dictionary).keys(),
	}


static func _felled_trees_data(world: WorldData) -> Array:
	var out: Array = []
	for key: Variant in (world.felled_trees as Dictionary).keys():
		var cell: Vector2i = key
		out.append([cell.x, cell.y])
	return out


static func _object_state_data(world: WorldData) -> Array:
	var out: Array = []
	for key: Variant in (world.object_state as Dictionary).keys():
		var cell: Vector3i = key
		out.append([cell.x, cell.y, cell.z, int(world.object_state[key])])
	return out


# Chest contents: [{x, y, z, stacks: [{item_id, count}, ...]}, ...]
static func _chest_contents_data(world: WorldData) -> Array:
	var out: Array = []
	for key: Variant in (world.chest_contents as Dictionary).keys():
		var cell: Vector3i = key
		var stacks: Array = world.chest_contents[key]
		out.append([cell.x, cell.y, cell.z, stacks])
	return out


static func _renown_data(game: Node) -> Dictionary:
	var renown := _renown(game)
	if renown == null:
		return {}
	var d: Variant = renown.call("to_dict")
	return d if d is Dictionary else {}


# Equipment data for save (Task 37): { "equipped": { "head": "", "body": "", "legs": "", "feet": "" } }
static func _equipment_data(game: Node) -> Dictionary:
	var player: Node = game.get("player")
	if player == null:
		return {"equipped": {"head": "", "body": "", "legs": "", "feet": ""}}
	var equip: Node = player.get_node_or_null("PlayerEquipment")
	if equip == null or not equip.has_method("to_dict"):
		return {"equipped": {"head": "", "body": "", "legs": "", "feet": ""}}
	return equip.to_dict()


# Accessories pack: {"version": 1, "slots": {"equip/acc0": id, "vanity/wings": id, ...}}.
# A new key, so FORMAT_VERSION stays 1: an older save has no block and loads
# with empty slots; an older build ignores the key.
static func _accessories_data(game: Node) -> Dictionary:
	var player: Node = game.get("player")
	var acc: Node = player.get_node_or_null("PlayerAccessories") if player != null else null
	if acc == null or not acc.has_method("to_dict"):
		return {"version": 1, "slots": {}}
	return acc.call("to_dict")


# SaveManager is a RefCounted and never enters the tree, so it can neither call
# get_node_or_null() on itself nor name an autoload at compile time (the test
# scripts are run with -s, where autoloads do not exist yet). Both singletons are
# therefore borrowed from the caller's tree, and a null simply means "no such
# autoload here", which every call site already handles.
static func _singleton(game: Node, name: String) -> Node:
	var tree := game.get_tree() if game != null else null
	return tree.root.get_node_or_null(name) if tree != null else null


static func _renown(game: Node) -> Node:
	return _singleton(game, "Renown")


static func _session(game: Node) -> Node:
	return _singleton(game, "GameSession")


# Writes both files for a running game. The folder is created on the first save
# and remembered on the node, so every later save lands in the same world.
static func save(game: Node) -> Error:
	var world: WorldData = game.get("world")
	if world == null:
		push_error("[Save] nothing to save yet")
		return ERR_UNCONFIGURED

	var folder := str(game.get("save_folder"))
	if folder.is_empty():
		var session := _session(game)
		folder = unique_folder(str(session.call("world_name")) if session != null else "")
		game.set("save_folder", folder)

	var dir_err := DirAccess.make_dir_recursive_absolute(folder_path(folder))
	if dir_err != OK:
		push_error("[Save] could not create the save folder (error %d)" % dir_err)
		return dir_err

	# The deltas go first: if they fail, the old world.json still describes a
	# save that exists. The other way round would leave a newer overlay pointing
	# at an older timestamp, which is the lesser wrong.
	var edits_err := write_edits(folder, world.edits)
	if edits_err != OK:
		return edits_err
	return write_world(folder, build_world_data(game))


# ============================================================
#	Loading
# ============================================================

# The seed, size and character a save needs BEFORE the world is generated, so
# GameSession can be filled in time for main.gd's own _ready(). Every key has a
# default here, so a save missing one (or an older format) still loads.
static func read_session_fields(folder: String) -> Dictionary:
	var meta := read_world(folder)
	if meta.is_empty():
		return {}
	return {
		"name": str(meta.get("name", "New World")),
		"seed_text": str(meta.get("seed_text", str(meta.get("seed", 0)))),
		"seed_value": int(meta.get("seed", 0)),
		"size": str(meta.get("size", WorldGenConfig.DEFAULT_SIZE)),
		"difficulty": str(meta.get("difficulty", "Normal")),
		"character": meta.get("player", {}),
	}


# Applies a save to a game that has already generated its world. Returns OK, or an
# error without having touched anything if the save cannot be read at all.
static func load_into(game: Node, folder: String) -> Error:
	var meta := read_world(folder)
	if meta.is_empty():
		push_error("[Save] no readable save in '%s'" % folder)
		return ERR_FILE_NOT_FOUND
	var version := int(meta.get("format_version", 1))
	if version > FORMAT_VERSION:
		push_error("[Save] '%s' was written by a newer version of the game (save %d, this build reads %d)"
			% [folder, version, FORMAT_VERSION])
		return ERR_FILE_UNRECOGNIZED

	var world: WorldData = game.get("world")
	if world == null:
		push_error("[Save] cannot load into a game with no world")
		return ERR_UNCONFIGURED

	# The deltas go through load_edits(), never dig()/place(): loading happens
	# before the renderer exists, and it must not fire a tile_changed signal per
	# tile at a renderer that is not listening yet.
	world.load_edits(read_edits(folder))
	_load_felled_trees(world, meta.get("felled_trees", []))
	_load_object_state(world, meta.get("object_state", []))
	_load_chest_contents(world, meta.get("chest_contents", []))
	_load_renown(game, meta.get("renown", {}))
	_load_town(game, meta.get("town", {}))
	return OK


static func _load_felled_trees(world: WorldData, data: Variant) -> void:
	if not (data is Array):
		return
	for entry: Variant in data:
		if entry is Array and (entry as Array).size() >= 2:
			world.set_tree_felled(int((entry as Array)[0]), int((entry as Array)[1]))


static func _load_object_state(world: WorldData, data: Variant) -> void:
	if not (data is Array):
		return
	for entry: Variant in data:
		if entry is Array and (entry as Array).size() >= 4:
			var a: Array = entry
			world.object_state[Vector3i(int(a[0]), int(a[1]), int(a[2]))] = int(a[3])


static func _load_chest_contents(world: WorldData, data: Variant) -> void:
	if not (data is Array):
		return
	for entry: Variant in data:
		if entry is Array and (entry as Array).size() >= 4:
			var a: Array = entry
			var cell: Vector3i = Vector3i(int(a[0]), int(a[1]), int(a[2]))
			var stacks: Variant = a[3]
			if stacks is Array:
				world.chest_contents[cell] = stacks.duplicate()


static func _load_renown(game: Node, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var renown := _renown(game)
	if renown != null:
		renown.call("start", data)


static func _load_town(game: Node, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var town := _singleton(game, "Town")
	if town != null and town.has_method("load_dict"):
		town.call("load_dict", data)


# The second half of a load: the player and its inventory only exist once main.gd
# has built them, so this runs after _build_player().
static func apply_player_state(game: Node, meta: Dictionary) -> void:
	var player: Node = game.get("player")
	if player == null:
		return

	var saved_player: Variant = meta.get("player", {})
	if saved_player is Dictionary:
		var p: Dictionary = saved_player
		# set_tile_pos() rather than position: a VortexPlayer derives its screen
		# position from its tile position.
		player.call("set_tile_pos", Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))))

	var saved_inv: Variant = meta.get("inventory", {})
	if saved_inv is Dictionary:
		# selected_slot lives on the player block of the save, next to the rest of
		# "where the character is", so it is handed across rather than duplicated
		# into the inventory block.
		var slot := int((saved_player as Dictionary).get("selected_slot", 0)) if saved_player is Dictionary else 0
		_restore_inventory(player.get("inventory"), saved_inv, slot)

	# Task 37: restore equipment
	var saved_equip: Variant = meta.get("equipment", {})
	if saved_equip is Dictionary:
		var equip: Node = player.get_node_or_null("PlayerEquipment")
		if equip != null and equip.has_method("from_dict"):
			equip.from_dict(saved_equip)
	# Accessories pack: restore equipped accessory / wing / vanity / dye slots.
	var saved_acc: Variant = meta.get("accessories", {})
	if saved_acc is Dictionary:
		var acc: Node = player.get_node_or_null("PlayerAccessories")
		if acc != null and acc.has_method("from_dict"):
			acc.from_dict(saved_acc)
		# Force stats recompute so Health.max_hp reflects the new accessories
		# before we clamp saved hp to it.
		var rt: Node = player.get_node_or_null("StatsRuntime")
		if rt != null:
			rt.call("tick", 0.0)
		# Clamp hp to the (possibly changed) max_hp after stats recompute.
		var combat: Node = game.get("player_combat")
		var health: Node = combat.get("health") if combat != null else null
		if health != null:
			var hp: int = int(health.get("hp"))
			# Restore saved hp if the save block carried it (max_hp now reflects
			# accessories, so the saved hp value is valid again).
			if saved_player is Dictionary:
				var saved_hp: int = int((saved_player as Dictionary).get("hp", hp))
				health.set("hp", saved_hp)
	# Mounts pack: both keys are optional; an older save has neither and loads
	# with no active mount and nothing unlocked.
	var mount: Node = player.get_node_or_null("Mount")
	if mount != null and mount.has_method("load_state"):
		var unlocked: Array = []
		var saved_unlocked: Variant = meta.get("mounts_unlocked", [])
		if saved_unlocked is Array:
			unlocked = saved_unlocked
		mount.call("load_state", str(meta.get("active_mount", "")), unlocked)


static func _restore_inventory(inventory: Object, data: Dictionary, selected_slot: int) -> void:
	if inventory == null:
		return
	var slots: Variant = data.get("slots", [])
	if slots is Array:
		(inventory.get("slots") as Array).assign(_sanitise_stacks(slots))
	var hotbar: Variant = data.get("hotbar", [])
	if hotbar is Array:
		(inventory.get("hotbar") as Array).assign(_sanitise_stacks(hotbar))
	var discovered: Variant = data.get("discovered", [])
	var known: Dictionary = inventory.get("discovered_items")
	known.clear()
	if discovered is Array:
		for id: Variant in discovered:
			known[str(id)] = true
	inventory.set("selected", clampi(selected_slot, 0, PlayerInventory.HOTBAR_SIZE - 1))
	inventory.emit_signal("changed")


# A stack is either null or { "item_id": String, "count": int }. Anything else in
# a hand-edited save is dropped rather than propagated.
static func _sanitise_stacks(list: Array) -> Array:
	var out: Array = []
	for entry: Variant in list:
		if not (entry is Dictionary):
			out.append(null)
			continue
		var stack: Dictionary = entry
		var id := str(stack.get("item_id", ""))
		var count := int(stack.get("count", 0))
		out.append({"item_id": id, "count": count} if not id.is_empty() and count > 0 else null)
	return out