extends SceneTree

# World map tool (task 14i). Not a test: run it to SEE a world before tuning.
#
#   godot --headless -s res://tests/worldgen_map.gd -- --seed vael --size small
#   godot --headless -s res://tests/worldgen_map.gd -- --seed 42 --size medium --scale 4 --snapshots
#
#   --seed TEXT      seed text, as typed on the creation screen (default 20260227)
#   --size NAME      test | small | medium | large | massive (default small)
#   --scale N        1 pixel = N x N tiles (default 2; 1 = full size)
#   --snapshots      also write one picture after every pass
#   --plain          cave air black instead of coloured by cave system
#
# Writes to user://worldgen_maps/ and prints the absolute paths.

func _initialize() -> void:
	var args := _parse(OS.get_cmdline_user_args())
	var seed_text: String = args.get("seed", "20260227")
	var size: String = args.get("size", "small")
	var scale := int(args.get("scale", "2"))
	var seed_value := WorldSeed.to_int(seed_text)
	var out_dir := ProjectSettings.globalize_path("user://worldgen_maps")
	var name := "%s_%s" % [seed_text.to_lower().replace(" ", "_"), size]

	var gen := WorldGenerator.new()
	gen.verbose = true
	if args.has("snapshots"):
		gen.snapshot_dir = out_dir.path_join(name + "_passes")
		gen.snapshot_scale = maxi(scale, 4)
	var grid := gen.generate(seed_value, size)
	var path := out_dir.path_join(name + ".png")
	var err := WorldgenDebug.export_png(grid, path, scale, not args.has("plain"))
	print("[worldgen_map] %s  (%s)" % [path, error_string(err)])
	WorldgenDebug.preview(grid, WorldPregen.PREVIEW_WIDTH).save_png(out_dir.path_join(name + "_preview.png"))
	print("[worldgen_map] %s" % out_dir.path_join(name + "_preview.png"))
	if args.has("snapshots"):
		print("[worldgen_map] per-pass pictures in %s" % gen.snapshot_dir)
	quit(0 if err == OK else 1)


func _parse(list: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < list.size():
		var a := list[i]
		if a.begins_with("--"):
			var key := a.substr(2)
			if i + 1 < list.size() and not list[i + 1].begins_with("--"):
				out[key] = list[i + 1]
				i += 1
			else:
				out[key] = "true"
		i += 1
	return out
