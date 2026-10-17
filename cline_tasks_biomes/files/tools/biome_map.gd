extends SceneTree

# Biome debug map (task 14c, "see before you tune").
#
#	godot --headless -s res://tools/biome_map.gd -- --seed vael --size medium
#	godot --headless -s res://tools/biome_map.gd -- --seed 12345 --size small --tiles
#
# Writes into .test_logs/ (res://.test_logs, git-ignored):
#	biomes_<seed>_<size>.png       whole world, 1 px = one 4 x 4 biome cell,
#	                               colours from biomes.json map_color; unpainted
#	                               cells show their layer in grey; cave air is
#	                               darkened so the caves read through the biomes;
#	                               a yellow post marks spawn
#	biomes_<seed>_<size>_top.png   the top 1,300 tiles (Z 2,700-4,000), same scale
#	tiles_<seed>_<size>_top.png    (--tiles) the real tiles of that band, 1 px = 4 tiles
# and prints the surface span list and the time of every biome pass.
#
# The walls pass (p41) is switched off here: it does not change any biome and
# is most of the generation time on big worlds.

const OUT_DIR := "res://.test_logs"
const TOP_Z := 2700
const LAYER_GREY := [
	Color8(150, 190, 235), Color8(96, 80, 64), Color8(84, 84, 92), Color8(52, 56, 92),
	Color8(48, 64, 48), Color8(92, 48, 40), Color8(40, 24, 64),
]
const SPAWN_MARK := Color8(255, 214, 64)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_text := "vael"
	var size := "medium"
	var tiles := false
	var i := 0
	while i < args.size():
		match args[i]:
			"--seed":
				seed_text = args[i + 1]
				i += 1
			"--size":
				size = args[i + 1]
				i += 1
			"--tiles":
				tiles = true
		i += 1
	var gen := WorldGenerator.new()
	gen.disabled = {"walls": true}
	var grid := gen.generate(GenRng.seed_from_text(seed_text), size)
	print("[BiomeMap] %s %s: %d ms" % [seed_text, size, grid.gen_ms])
	for p: String in grid.pass_order:
		if p.begins_with("biome") or p in ["heightmap", "sky_islands", "underground_regions", "layer_pockets", "set_pieces", "hum_rifts"]:
			print("[BiomeMap]   %-22s %5d ms" % [p, int(grid.pass_times_ms.get(p, 0))])
	var parts: Array[String] = []
	for s: Array in grid.plans.get("biome_layout", {}).get("spans", []):
		parts.append("%s %d" % [BiomeData.id_of(int(s[0])), int(s[2]) - int(s[1]) + 1])
	print("[BiomeMap] surface: %s" % " · ".join(parts))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var tag := "%s_%s" % [seed_text, size]
	var img := render(grid)
	var path := OUT_DIR.path_join("biomes_%s.png" % tag)
	img.save_png(path)
	print("[BiomeMap] wrote %s (%d x %d)" % [ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])
	var top_rows := (grid.height - TOP_Z) / WorldGenConfig.BIOME_CELL
	var top := img.get_region(Rect2i(0, 0, img.get_width(), top_rows))
	var tpath := OUT_DIR.path_join("biomes_%s_top.png" % tag)
	top.save_png(tpath)
	print("[BiomeMap] wrote %s" % ProjectSettings.globalize_path(tpath))
	if tiles:
		var t := WorldgenDebug.render(grid, WorldGenConfig.BIOME_CELL, true)
		var tt := t.get_region(Rect2i(0, 0, t.get_width(), top_rows))
		var p2 := OUT_DIR.path_join("tiles_%s_top.png" % tag)
		tt.save_png(p2)
		print("[BiomeMap] wrote %s" % ProjectSettings.globalize_path(p2))
	quit(0)


# 1 px per biome cell. Row 0 is the top of the sky.
static func render(grid: WorldGrid) -> Image:
	var cell := WorldGenConfig.BIOME_CELL
	var w := grid.cell_w
	var h := grid.cell_h
	var lut := PackedByteArray()
	lut.resize(256 * 3)
	for n in 256:
		var c: Color = BiomeData.map_color(n) if not BiomeData.by_num(n).is_empty() else Color(1, 0, 1)
		lut[n * 3] = c.r8
		lut[n * 3 + 1] = c.g8
		lut[n * 3 + 2] = c.b8
	var rgb := PackedByteArray()
	rgb.resize(w * h * 3)
	for ccx in w:
		var cx := mini(ccx * cell + cell / 2, grid.width - 1)
		var x := cx - grid.half_width
		var base := cx * grid.height
		for ccz in h:
			var z := mini(ccz * cell + cell / 2, grid.height - 1)
			var py := h - 1 - ccz
			var o := (py * w + ccx) * 3
			var num := 255
			if not grid.biome_cells.is_empty():
				num = grid.biome_cells[ccx * grid.cell_h + ccz]
			var c := Color8(lut[num * 3], lut[num * 3 + 1], lut[num * 3 + 2])
			if num == WorldGenConfig.BIOME_NONE:
				c = LAYER_GREY[grid.layer_at(x, z)]
			# Cave air under the ground reads through as a darker shade.
			if grid.tiles[base + z] == 0 and z <= grid.surface[cx]:
				c = c.darkened(0.55)
			elif grid.tiles[base + z] - 1 == Constants.T_WATER:
				c = c.lerp(Color8(40, 90, 200), 0.6)
			rgb[o] = c.r8
			rgb[o + 1] = c.g8
			rgb[o + 2] = c.b8
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, rgb)
	var sx := grid.half_width / cell
	var sy := h - 1 - grid.surface[grid.half_width] / cell
	for dy in range(1, 8):
		for dx in range(-1, 2):
			if sx + dx >= 0 and sx + dx < w and sy - dy >= 0:
				img.set_pixel(sx + dx, sy - dy, SPAWN_MARK)
	return img
