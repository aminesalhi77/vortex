extends GenPass

# Pass 26 · Phase 6 · exposed_ore
# An ore cell that borders cave air shows its EXPOSED art: the stone body with
# the vein breaking through, tinted to the metal so the two read apart at a
# glance in a dark tunnel (Constants, "Exposed ore"). Constants.exposed_variant()
# and the five T_*_EXPOSED ids existed from the start with art, palettes,
# hardness, pickaxe tiers and item mappings, and nothing ever called it — so ore
# in a cave wall drew its dark buried art and was easy to walk straight past.
#
# Runs AFTER every cave pass (a cell's exposure depends on the final carve) and
# BEFORE p40_finalize (so the validation pass sees these ids). Mining an exposed
# cell still yields the buried ore's item — ItemRegistry.TILE_ITEMS already maps
# every T_*_EXPOSED id to the same item as its buried form.
#
# Deterministic by construction: a pure function of grid.tiles. No rng, no
# GenRng.hash3(). super() still seeds rng for free; we never read it. Do not
# "fix" the missing rng usage.

const NEIGHBORS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _init() -> void:
	super("exposed_ore", 6)


func run(grid: WorldGrid) -> void:
	var h := grid.height
	# Which buried id becomes which exposed id, resolved once.
	var swap: Dictionary = {}
	for ore: Variant in Constants.EXPOSED_FOR_ORE.keys():
		swap[int(ore)] = Constants.exposed_variant(int(ore))
	# Written into a copy so a freshly exposed cell never makes its neighbour
	# count as exposed in the same pass.
	var out := grid.tiles.duplicate()
	# Iterate the ore passes' own layout (every ore/gem cell they placed) rather
	# than scanning all width*height cells: the five mappable ores exist only
	# where growth_stamp put them, and it records each one in ore_layout as an
	# (x, z, tile) triple. A cell a later cave carved to air reads as air here and
	# is skipped, so exposure still reflects the final carve. Same result as a
	# full-grid walk, ~800x cheaper — a full 13000x4000 scan blows the pass budget.
	var layout := grid.ore_layout
	var n := layout.size()
	var half_w := grid.half_width
	for i in range(0, n, 3):
		var z: int = layout[i + 1]
		if z <= 0 or z >= h - 1:
			continue
		var x: int = layout[i]
		var base := (x + half_w) * h
		var cur: int = grid.tiles[base + z] - 1
		if not swap.has(cur):
			continue
		var open := false
		for d: Vector2i in NEIGHBORS:
			if grid.get_tile(x + d.x, z + d.y) == Constants.T_AIR:
				open = true
				break
		if open:
			out[base + z] = int(swap[cur]) + 1
	grid.tiles = out
