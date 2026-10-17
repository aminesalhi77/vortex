extends GenPass

# Pass 19 · Phase 4 · wells  (decision D4)
# The nine Wells of Vael: "holes in the world that went down". Each is a
# 5-wide shaft from a ruined well_stone ring on the surface down to the floor
# of the Stonebeds (~600 deep), where it opens into a small chamber. They stop
# there on purpose, so they are a way down, not a shortcut to The Mouth.

const C := preload("res://scripts/world/gen/worldgen_config.gd")


func _init() -> void:
	super("wells", 4)


func run(grid: WorldGrid) -> void:
	for w: Array in grid.plans["cave_plan"]["wells"]:
		var x0: int = w[0]
		var bottom: int = w[1]
		var wob := FastNoiseLite.new()
		wob.seed = GenRng.noise_seed(int(w[2]), 1)
		wob.frequency = 1.0 / 90.0
		
		var surf := grid.surface_at(x0)
		var hw: int = C.WELL_HALF_WIDTH
		
		# Find the highest point of the well (center and posts)
		# to prevent mountains from burying the shaft.
		var left_surf := grid.surface_at(x0 - hw - 1)
		var right_surf := grid.surface_at(x0 + hw + 1)
		var top_z := maxi(surf, maxi(left_surf, right_surf))
		
				# Carve the shaft up to the highest point
		for z in range(bottom, top_z + 2):
			var off := 0
			if surf - z > C.WELL_RING_DEPTH + 4:
				off = roundi(wob.get_noise_1d(float(z)) * C.WELL_WOBBLE)
			for x in range(x0 + off - hw, x0 + off + hw + 1):
				if grid.in_bounds(x, z):
					var i := (x + grid.half_width) * grid.height + z
					grid.tiles[i] = 0
					grid.meta[i] = Constants.CAVE_TUNNEL | WorldGrid.META_CARVED
				
		# Place the masonry and posts
		for side: int in [-1, 1]:
			var wx := x0 + side * (hw + 1)
			var wsurf := grid.surface_at(wx)
			
			# Fill down from the top to the ground
			CaveCarver.fill(grid, wx, wsurf - C.WELL_RING_DEPTH, top_z + 1, Constants.T_WELL_STONE)
			CaveCarver.fill(grid, wx, wsurf + 1, wsurf + C.WELL_PILLAR_HEIGHT, Constants.T_WELL_STONE)
			
		# Where the well breaks into the deep.
		var rim := FastNoiseLite.new()
		rim.seed = GenRng.noise_seed(int(w[2]), 2)
		rim.frequency = 1.0 / 16.0
		CaveCarver.room(grid, x0, bottom, C.WELL_BOTTOM_ROOM.x, C.WELL_BOTTOM_ROOM.y, 4, Constants.CAVE_CHAMBER, rim)
		grid.rooms.append({"kind": "well", "x": x0, "z": bottom, "top": surf})