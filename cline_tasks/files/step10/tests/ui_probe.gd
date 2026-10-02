extends SceneTree

# UI / art regression suite: every item has a real 32x32 icon, every Deep Well
# frame loads as a texture, the pixel font is in use, recipes show real art.
# Run headless: godot --headless -s res://tests/ui_probe.gd

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	var ids: Array = ItemRegistry.all_ids()
	_check(ids.size() >= 415, "catalog + items.json load %d items (>= 415)" % ids.size())

	var missing: Array = []
	var wrong_size: Array = []
	for id_v: Variant in ids:
		var id: String = str(id_v)
		var path: String = ItemRegistry.ICON_DIR + id + ".png"
		var def: ItemDef = ItemRegistry.get_item(id)
		if def != null and not def.icon_path.is_empty():
			path = def.icon_path
		if not ResourceLoader.exists(path):
			missing.append(id)
			continue
		var tex: Texture2D = ItemRegistry.icon(id)
		if tex.get_width() != 32 or tex.get_height() != 32:
			wrong_size.append(id)
	_check(missing.is_empty(), "every item has an icon file (missing: %s)" % str(missing.slice(0, 8)))
	_check(wrong_size.is_empty(), "every icon is 32x32 (wrong: %s)" % str(wrong_size.slice(0, 8)))

	var fallback: Texture2D = ItemRegistry.icon("__no_such_item__")
	_check(fallback != null and fallback.get_width() == 32, "an unknown item still gets a 32x32 fallback icon")

	for recipe: Recipe in RecipeRegistry.get_all():
		if not ResourceLoader.exists(ItemRegistry.ICON_DIR + recipe.output_item_id + ".png"):
			missing.append(recipe.output_item_id)
	_check(missing.is_empty(), "every recipe output has real art")

	for frame: String in UITheme.MARGINS.keys():
		var sb: StyleBox = UITheme.box(frame)
		if not (sb is StyleBoxTexture):
			_check(false, "UI frame '%s' loads as a texture" % frame)
			continue
		_pass += 1
	print("  ok   %d UI frames load as textures" % UITheme.MARGINS.size())

	var f: Font = UITheme.font()
	_check(f != null and f.resource_path.ends_with("PixelifySans.ttf"), "pixel font is loaded (%s)" % (f.resource_path if f != null else "null"))
	var th: Theme = UITheme.theme()
	_check(th.default_font == f, "the shared Theme uses the pixel font")

	var catalog_text: String = FileAccess.get_file_as_string(ItemRegistry.CATALOG_PATH)
	_check(not catalog_text.is_empty(), "items_catalog.json is present")

	print("PASS=%d FAIL=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  ok   ", label)
	else:
		_fail += 1
		print("  FAIL ", label)
