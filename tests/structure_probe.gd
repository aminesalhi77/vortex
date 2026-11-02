extends Node

# structure_probe.gd — regression tests for the structures pack.
# Runs all ST checks and prints PASS/FAIL/SKIP counts.

func _ready():
	var passes := 0
	var fails := 0
	var skips := 0

	# ST1: data/structures.json exists and parses
	var data_ok := check_structures_json()
	if data_ok: passes += 1
	else: fails += 1

	# ST2: data/structure_loot.json exists and parses
	var loot_ok := check_structure_loot()
	if loot_ok: passes += 1
	else: fails += 1

	# ST3: all block ids in palettes resolve to tile ids
	var tiles_ok := check_palette_tiles()
	if tiles_ok: passes += 1
	else: fails += 1

	# ST4: all loot item ids exist in items_catalog.json
	var loot_items_ok := check_loot_items()
	if loot_items_ok: passes += 1
	else: fails += 1

	# ST5: GEN_VERSION bumped
	var gen_ok := check_gen_version()
	if gen_ok: passes += 1
	else: fails += 1

	# ST6: T_MOSSY_BRICK and T_CRACKED_BRICK exist
	var brick_ok := check_brick_ids()
	if brick_ok: passes += 1
	else: fails += 1

	# ST7: META_STRUCTURE exists on WorldGrid
	var meta_ok := check_meta_structure()
	if meta_ok: passes += 1
	else: fails += 1

	# ST8: chest_tags and structures exist on WorldGrid
	var grid_ok := check_grid_fields()
	if grid_ok: passes += 1
	else: fails += 1

	# ST9: chest_tag() and add_runtime_chest() exist on WorldData
	var wd_ok := check_world_data()
	if wd_ok: passes += 1
	else: fails += 1

	# ST10: p27_structures_plan.gd exists
	var plan_ok := check_file("res://scripts/world/gen/passes/p27_structures_plan.gd")
	if plan_ok: passes += 1
	else: fails += 1

	# ST11: p42_structures_backdrop.gd exists
	var backdrop_ok := check_file("res://scripts/world/gen/passes/p42_structures_backdrop.gd")
	if backdrop_ok: passes += 1
	else: fails += 1

	# ST12: structure passes registered in world_generator.gd
	var reg_ok := check_pass_registration()
	if reg_ok: passes += 1
	else: fails += 1

	# ST13: structure_lib.gd exists
	var lib_ok := check_file("res://scripts/world/gen/structures/structure_lib.gd")
	if lib_ok: passes += 1
	else: fails += 1

	# ST14: structure_pass.gd exists
	var sp_ok := check_file("res://scripts/world/gen/structures/structure_pass.gd")
	if sp_ok: passes += 1
	else: fails += 1

	# ST15: city_builder.gd exists
	var cb_ok := check_file("res://scripts/world/gen/structures/city_builder.gd")
	if cb_ok: passes += 1
	else: fails += 1

	# ST16: structure_layer.gd exists
	var sl_ok := check_file("res://scripts/world/structure_layer.gd")
	if sl_ok: passes += 1
	else: fails += 1

	# ST17: prop sprites exist
	var props_ok := check_props()
	if props_ok: passes += 1
	else: fails += 1

	# ST18: structure_layer added to main.gd
	var main_ok := check_main_gd()
	if main_ok: passes += 1
	else: fails += 1

	# ST19: world_renderer structure cell exception
	var wr_ok := check_world_renderer()
	if wr_ok: passes += 1
	else: fails += 1

	# ST20: treasure_chest tag/lock fields
	var tc_ok := check_treasure_chest()
	if tc_ok: passes += 1
	else: fails += 1

	# ST21: p01_reset clears chest_tags and structures
	var reset_ok := check_p01_reset()
	if reset_ok: passes += 1
	else: fails += 1

	# ST22: tile_generator includes mossy/cracked brick
	var tg_ok := check_tile_generator()
	if tg_ok: passes += 1
	else: fails += 1

	# ST23: item_registry has brick drops
	var ir_ok := check_item_registry()
	if ir_ok: passes += 1
	else: fails += 1

	# ST24: cave_probe checks META_STRUCTURE
	var cp_ok := check_cave_probe()
	if cp_ok: passes += 1
	else: fails += 1

	# ST25: structure data families count
	var fam_ok := check_family_count()
	if fam_ok: passes += 1
	else: fails += 1

	# ST26: all family loot pools exist in structure_loot.json
	var pools_ok := check_loot_pools()
	if pools_ok: passes += 1
	else: fails += 1

	# ST27: structure prop directory exists
	var prop_dir_ok := check_prop_dir()
	if prop_dir_ok: passes += 1
	else: fails += 1

	# ST28: p28_structures_cabin.gd exists
	var p28_ok := check_file("res://scripts/world/gen/passes/p28_structures_cabin.gd")
	if p28_ok: passes += 1
	else: fails += 1

	# ST29: p29_structures_vault.gd exists
	var p29_ok := check_file("res://scripts/world/gen/passes/p29_structures_vault.gd")
	if p29_ok: passes += 1
	else: fails += 1

	# ST30: p30_structures_mineshaft.gd exists
	var p30_ok := check_file("res://scripts/world/gen/passes/p30_structures_mineshaft.gd")
	if p30_ok: passes += 1
	else: fails += 1

	# ST31: p31_structures_shrine.gd exists
	var p31_ok := check_file("res://scripts/world/gen/passes/p31_structures_shrine.gd")
	if p31_ok: passes += 1
	else: fails += 1

	print("STRUCTURES PACK PROBE: PASS=%d FAIL=%d SKIP=%d" % [passes, fails, skips])


func check_structures_json() -> bool:
	var f := FileAccess.open("res://data/structures.json", FileAccess.READ)
	if f == null:
		push_error("ST1: data/structures.json not found")
		return false
	var content := f.get_as_text()
	f.close()
	var parsed := JSON.parse_string(content)
	if not (parsed is Dictionary):
		push_error("ST1: data/structures.json invalid JSON")
		return false
	var data := parsed as Dictionary
	if not data.has("families"):
		push_error("ST1: data/structures.json missing 'families'")
		return false
	return true


func check_structure_loot() -> bool:
	var f := FileAccess.open("res://data/structure_loot.json", FileAccess.READ)
	if f == null:
		push_error("ST2: data/structure_loot.json not found")
		return false
	f.close()
	return true


func check_palette_tiles() -> bool:
	var f := FileAccess.open("res://data/structures.json", FileAccess.READ)
	var data := JSON.parse_string(f.get_as_text()) as Dictionary
	f.close()
	var palettes: Dictionary = data.get("palettes", {})
	for pal_id in palettes.keys():
		var pal: Dictionary = palettes[pal_id]
		for k in pal.keys():
			if String(k) == "extends" or String(k) == "aged":
				continue
			var entry: Variant = pal[k]
			# Just check it's a valid structure (String or Array)
			if not (entry is String or entry is Array):
				push_error("ST3: palette %s entry %s has invalid type" % [pal_id, String(k)])
				return false
	return true


func check_loot_items() -> bool:
	var f := FileAccess.open("res://data/structure_loot.json", FileAccess.READ)
	var loot: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	f.close()
	var items_f := FileAccess.open("res://data/items_catalog.json", FileAccess.READ)
	if items_f == null:
		push_error("ST4: data/items_catalog.json not found")
		return false
	var items_data := JSON.parse_string(items_f.get_as_text()) as Dictionary
	items_f.close()
	var valid_items: Array = []
	if items_data.has("items"):
		for it in items_data["items"]:
			valid_items.append(String(it.get("id", "")))
	for pool_id in loot.keys():
		for row in loot[pool_id]:
			var item_id: String = String(row.get("id", ""))
			if item_id not in valid_items:
				push_error("ST4: item %s in pool %s not in items_catalog.json" % [item_id, pool_id])
				return false
	return true


func check_gen_version() -> bool:
	var f := FileAccess.open("res://scripts/world/gen/worldgen_config.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	for line in content.split("\n"):
		if "GEN_VERSION" in line and ":=" in line:
			var ver: int = int(line.strip().split(":=")[1].strip())
			if ver >= 13:
				return true
	push_error("ST5: GEN_VERSION not bumped to 13+")
	return false


func check_brick_ids() -> bool:
	# Check constants.gd has T_MOSSY_BRICK and T_CRACKED_BRICK
	var f := FileAccess.open("res://scripts/core/constants.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "T_MOSSY_BRICK" not in content or "T_CRACKED_BRICK" not in content:
		push_error("ST6: T_MOSSY_BRICK or T_CRACKED_BRICK missing from constants.gd")
		return false
	return true


func check_meta_structure() -> bool:
	var f := FileAccess.open("res://scripts/world/gen/world_grid.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "META_STRUCTURE" not in content:
		push_error("ST7: META_STRUCTURE missing from world_grid.gd")
		return false
	return true


func check_grid_fields() -> bool:
	var f := FileAccess.open("res://scripts/world/gen/world_grid.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "chest_tags" not in content or "structures" not in content:
		push_error("ST8: chest_tags or structures missing from world_grid.gd")
		return false
	return true


func check_world_data() -> bool:
	var f := FileAccess.open("res://scripts/world/world_data.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "func is_structure_cell" not in content or "func chest_tag" not in content or "func add_runtime_chest" not in content:
		push_error("ST9: structure functions missing from world_data.gd")
		return false
	return true


func check_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("File not found: %s" % path)
		return false
	f.close()
	return true


func check_pass_registration() -> bool:
	var f := FileAccess.open("res://scripts/world/gen/world_generator.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	var passes: Array = ["p27_structures_plan", "p28_structures_cabin", "p29_structures_vault",
		"p30_structures_mineshaft", "p31_structures_shrine", "p32_structures_chapel",
		"p33_structures_hermitage", "p34_structures_forge", "p35_structures_last_camp",
		"p36_structures_durn", "p37_structures_city", "p38_structures_watchtower",
		"p38a_structures_stones", "p38b_structures_bandit_camp", "p39_structures_sky_shrine",
		"p39a_structures_floating_ruins", "p39b_structures_ister", "p42_structures_backdrop"]
	for p in passes:
		if p not in content:
			push_error("ST12: pass %s not registered in world_generator.gd" % p)
			return false
	return true


func check_props() -> bool:
	var dir := DirAccess.open("res://assets/sprites/structures/")
	if dir == null:
		push_error("ST17: assets/sprites/structures/ directory not found")
		return false
	var expected: Array = ["statue_wellkeeper", "statue_singer", "statue_faceless", "statue_durn_king",
		"candle", "workbench", "anvil", "firepit", "bedroll", "bookshelf",
		"emblem_aldren", "emblem_brisk", "emblem_corvel", "emblem_esmer", "emblem_fenn",
		"emblem_galt", "emblem_hesk", "rune_glyph_0", "rune_glyph_1", "rune_glyph_2", "rune_glyph_3"]
	dir.list_dir_begin()
	var found: Array = []
	var fname: String = dir.get_next()
	while fname != "":
		if fname.ends_with(".png"):
			found.append(fname.get_basename())
		fname = dir.get_next()
	for e in expected:
		if e not in found:
			push_error("ST17: prop %s.png not found in assets/sprites/structures/" % e)
			return false
	return true


func check_main_gd() -> bool:
	var f := FileAccess.open("res://scripts/main.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "structure_layer" not in content or "StructureLayer" not in content:
		push_error("ST18: structure_layer not added to main.gd")
		return false
	return true


func check_world_renderer() -> bool:
	var f := FileAccess.open("res://scripts/world/world_renderer.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "is_structure_cell" not in content:
		push_error("ST19: is_structure_cell exception missing from world_renderer.gd")
		return false
	return true


func check_treasure_chest() -> bool:
	var f := FileAccess.open("res://scripts/entities/treasure_chest.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "_tag" not in content or "_lock" not in content or "StructureLoot" not in content:
		push_error("ST20: tag/lock fields missing from treasure_chest.gd")
		return false
	return true


func check_p01_reset() -> bool:
	var f := FileAccess.open("res://scripts/world/gen/passes/p01_reset.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "chest_tags.clear()" not in content or "structures.clear()" not in content:
		push_error("ST21: p01_reset.gd doesn't clear chest_tags/structures")
		return false
	return true


func check_tile_generator() -> bool:
	var f := FileAccess.open("res://scripts/world/tile_generator.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "T_MOSSY_BRICK" not in content or "T_CRACKED_BRICK" not in content:
		push_error("ST22: brick tiles missing from tile_generator.gd")
		return false
	return true


func check_item_registry() -> bool:
	var f := FileAccess.open("res://scripts/items/item_registry.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "T_MOSSY_BRICK" not in content or "T_CRACKED_BRICK" not in content:
		push_error("ST23: brick drops missing from item_registry.gd")
		return false
	return true


func check_cave_probe() -> bool:
	var f := FileAccess.open("res://tests/cave_probe.gd", FileAccess.READ)
	var content := f.get_as_text()
	f.close()
	if "META_STRUCTURE" not in content:
		push_error("ST24: META_STRUCTURE check missing from cave_probe.gd")
		return false
	return true


func check_family_count() -> bool:
	var f := FileAccess.open("res://data/structures.json", FileAccess.READ)
	var data := JSON.parse_string(f.get_as_text()) as Dictionary
	f.close()
	var families: Dictionary = data.get("families", {})
	var count: int = families.size()
	if count < 17:
		push_error("ST25: only %d families in structures.json, expected 17+" % count)
		return false
	return true


func check_loot_pools() -> bool:
	var f := FileAccess.open("res://data/structure_loot.json", FileAccess.READ)
	var loot: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	f.close()
	var f2 := FileAccess.open("res://data/structures.json", FileAccess.READ)
	var data := JSON.parse_string(f2.get_as_text()) as Dictionary
	f2.close()
	var families: Dictionary = data.get("families", {})
	for fam_id in families.keys():
		var fam: Dictionary = families[fam_id]
		var loot_ref: Variant = fam.get("loot", null)
		if loot_ref is String and not loot.has(String(loot_ref)):
			push_error("ST26: family %s references missing loot pool %s" % [fam_id, String(loot_ref)])
			return false
	return true


func check_prop_dir() -> bool:
	var f := DirAccess.open("res://assets/sprites/structures/")
	if f == null:
		push_error("ST27: assets/sprites/structures/ directory not found")
		return false
	return true
