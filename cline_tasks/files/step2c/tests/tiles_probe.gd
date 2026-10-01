extends SceneTree

# Tile art suite: every engine tile type draws from a real 16x16 PNG, the
# 3 variants exist, and data/blocks_catalog.json matches the files on disk.
# Run headless: godot --headless -s res://tests/tiles_probe.gd

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	TileGenerator.build()
	_check(TileGenerator.image_tile_count() == TileGenerator.TYPES.size(),
		"every tile type uses PNG art (%d / %d)" % [TileGenerator.image_tile_count(), TileGenerator.TYPES.size()])
	_check(TileGenerator.missing_images().is_empty(), "no missing tile files %s" % str(TileGenerator.missing_images()))

	var bad_size: Array = []
	var same_variant: Array = []
	for t: Variant in TileGenerator.TYPES:
		var tile: int = int(t)
		var v0: Image = TileGenerator.base_image(tile, 0)
		if v0.get_width() != 16 or v0.get_height() != 16:
			bad_size.append(Constants.tile_name(tile))
		var v1: Image = TileGenerator.base_image(tile, 1)
		if v1.get_data() == v0.get_data():
			same_variant.append(Constants.tile_name(tile))
	_check(bad_size.is_empty(), "every tile image is 16x16 (bad: %s)" % str(bad_size))
	_check(same_variant.is_empty(), "every tile has a distinct second variant (same: %s)" % str(same_variant))

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/blocks_catalog.json"))
	_check(parsed is Dictionary, "blocks_catalog.json parses")
	if parsed is Dictionary:
		var blocks: Array = (parsed as Dictionary).get("blocks", [])
		_check(blocks.size() >= 120, "catalog lists %d blocks (>= 120)" % blocks.size())
		var missing: Array = []
		for b: Variant in blocks:
			for f: Variant in (b as Dictionary).get("variants16", []):
				if not ResourceLoader.exists(TileGenerator.CUSTOM_TILE_DIR + str(f)):
					missing.append(str(f))
		_check(missing.is_empty(), "every catalog block has its 3 variant files (missing: %s)" % str(missing.slice(0, 6)))

	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)
