class_name WorldgenDebug
extends RefCounted

# ============================================================
#	World maps: the generated grid as a picture (task 14i)
# ============================================================
#	Skill rule: "See before you tune." Every pass can be looked at as a PNG,
#	1 pixel = 1 tile (or shrunk by `scale`), one colour per tile type.
#	  - render()   any scale, for files and per-pass snapshots
#	  - preview()  a small map for the world creation screen
#	Pure data: safe to call from a worker thread.
# ============================================================

const SKY := Color8(122, 165, 235)
const CAVE_AIR := Color8(14, 14, 22)
const SPAWN_MARK := Color8(255, 214, 64)
# Debug colours per cave system, so a map shows which pass carved what.
const CAVE_COLORS := {
	Constants.CAVE_POCKET: Color8(40, 34, 30),
	Constants.CAVE_TUNNEL: Color8(26, 22, 30),
	Constants.CAVE_CHAMBER: Color8(48, 20, 44),
	Constants.CAVE_CAVERN: Color8(20, 34, 52),
}


# 256 x 3 bytes: tile byte (id + 1) -> RGB. Index 0 (air) is filled per pixel.
static func palette() -> PackedByteArray:
	var lut := PackedByteArray()
	lut.resize(256 * 3)
	lut.fill(255)		# unknown ids show white
	for t: Variant in Constants.PALETTES.keys():
		var id: int = int(t) + 1
		if id <= 0 or id > 255:
			continue
		var c: Color = Constants.top_color(int(t))
		lut[id * 3] = c.r8
		lut[id * 3 + 1] = c.g8
		lut[id * 3 + 2] = c.b8
	return lut


# The whole world at 1/scale. Row 0 is the top of the sky.
# cave_colors: tint cave air by the cave system that carved it.
static func render(grid: WorldGrid, scale: int = 1, cave_colors: bool = true) -> Image:
	scale = maxi(scale, 1)
	var w := int(ceil(float(grid.width) / float(scale)))
	var h := int(ceil(float(grid.height) / float(scale)))
	var lut := palette()
	var rgb := PackedByteArray()
	rgb.resize(w * h * 3)
	var sky := [SKY.r8, SKY.g8, SKY.b8]
	var cave := [CAVE_AIR.r8, CAVE_AIR.g8, CAVE_AIR.b8]
	var cave_lut := {}
	for k: Variant in CAVE_COLORS.keys():
		var c: Color = CAVE_COLORS[k]
		cave_lut[int(k)] = [c.r8, c.g8, c.b8]
	for px in w:
		var cx := mini(px * scale, grid.width - 1)
		var base := cx * grid.height
		var surf: int = grid.surface[cx]
		for py in h:
			var z := grid.height - 1 - mini(py * scale, grid.height - 1)
			var v: int = grid.tiles[base + z]
			var o := (py * w + px) * 3
			if v == 0:
				var col: Array = sky
				if z <= surf:
					col = cave
					if cave_colors:
						var cat: int = grid.meta[base + z] & WorldGrid.META_CAVE_MASK
						if cave_lut.has(cat):
							col = cave_lut[cat]
				rgb[o] = col[0]
				rgb[o + 1] = col[1]
				rgb[o + 2] = col[2]
			else:
				rgb[o] = lut[v * 3]
				rgb[o + 1] = lut[v * 3 + 1]
				rgb[o + 2] = lut[v * 3 + 2]
	return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, rgb)


# A small whole-world map for the creation screen, `width_px` wide. Each pixel
# looks at a 3 x 3 spread of tiles in its block, so caves narrower than one
# pixel still show up instead of vanishing between samples.
static func preview(grid: WorldGrid, width_px: int = 560) -> Image:
	var scale := maxi(int(ceil(float(grid.width) / float(width_px))), 1)
	var w := int(ceil(float(grid.width) / float(scale)))
	var h := int(ceil(float(grid.height) / float(scale)))
	var lut := palette()
	var rgb := PackedByteArray()
	rgb.resize(w * h * 3)
	var step := maxi(scale / 3, 1)
	for px in w:
		var cx0 := px * scale
		for py in h:
			var z0 := grid.height - 1 - py * scale
			var caves := 0
			var center := 0
			var center_z := z0
			var center_x := mini(cx0 + scale / 2, grid.width - 1)
			for sx in 3:
				var cx := mini(cx0 + sx * step, grid.width - 1)
				var base := cx * grid.height
				var surf: int = grid.surface[cx]
				for sz in 3:
					var z := maxi(z0 - sz * step, 0)
					if grid.tiles[base + z] == 0 and z <= surf:
						caves += 1
			center_z = maxi(z0 - scale / 2, 0)
			center = grid.tiles[center_x * grid.height + center_z]
			var o := (py * w + px) * 3
			if caves >= 3:
				rgb[o] = CAVE_AIR.r8
				rgb[o + 1] = CAVE_AIR.g8
				rgb[o + 2] = CAVE_AIR.b8
			elif center == 0:
				var under := center_z <= grid.surface[center_x]
				var c: Color = CAVE_AIR if under else SKY
				rgb[o] = c.r8
				rgb[o + 1] = c.g8
				rgb[o + 2] = c.b8
			else:
				rgb[o] = lut[center * 3]
				rgb[o + 1] = lut[center * 3 + 1]
				rgb[o + 2] = lut[center * 3 + 2]
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, rgb)
	# Spawn marker: a short yellow post standing on the surface at x = 0.
	var spx := (grid.half_width) / scale
	var spy := (grid.height - 1 - grid.surface[grid.half_width]) / scale
	for dy in range(1, 6):
		for dx in range(-1, 2):
			var mx := spx + dx
			var my := spy - dy
			if mx >= 0 and mx < w and my >= 0 and my < h:
				img.set_pixel(mx, my, SPAWN_MARK)
	return img


static func export_png(grid: WorldGrid, path: String, scale: int = 1, cave_colors: bool = true) -> Error:
	var img := render(grid, scale, cave_colors)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return img.save_png(path)
