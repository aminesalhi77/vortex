extends GenPass

# Pass 21 · Phase 5 · biome_strata  (COLUMN pass, task 14c)
# Gives every surface biome its own layers down to the topsoil floor
# (14_biomes_UPDATED.md section 2.2), by CONVERTING what fill_columns laid:
#   grass (the surface tile)      -> the biome's top mix (snow above a Crag's snow line)
#   dirt within soil_depth        -> soil mix
#   dirt below that               -> subsoil mix   (dirt reaches the 55-85 rock line)
#   stone above the topsoil floor -> stone mix
#   + pockets (chunky 3 x 3 cells) in one band, + a "cave skin" mix on stone
#     that touches cave air (Verdant / Wildwood moss).
# Air (caves), ores, gems, deposits and liquids are never touched, so it runs
# after every carve and after the ore passes: caves keep their shape and every
# ore 14b placed stays put (WORLDGEN_PIPELINE.md D6, "biomes are filled, not
# skinned"; this is that document's pass 21 "biome_fill").
#
# Borders: a tile's biome is the surface biome of column x - wobble[z] + d,
# with wobble from plans["biome_layout"] (shared with biome_grid) and d a
# dither offset across the BIOME_BLEND zone: a border is never a straight line
# and two biomes dither into each other. Columns farther than wobble + blend
# from any border skip all of that.
#
# Coast and Mirefen columns lower than SEA_LEVEL fill with still water up to it.
#
# Speed: one GDScript visit per topsoil tile (~1.7 M on Medium), so the loop
# reads only flat arrays and locals, never a Dictionary.

var _dither := PackedByteArray()		# 256 x 256 bytes from this pass's rng


func _init() -> void:
	super("biome_strata", 5)


func run(grid: WorldGrid) -> void:
	var layout: Dictionary = grid.plans.get("biome_layout", {})
	if layout.is_empty():
		return
	_dither.resize(65536)
	for i in 65536:
		_dither[i] = rng.randi() & 0xFF

	# Per surface biome num, flat arrays.
	var top: Array[PackedInt32Array] = []
	var soil: Array[PackedInt32Array] = []
	var sub: Array[PackedInt32Array] = []
	var stn: Array[PackedInt32Array] = []
	var pock: Array[PackedInt32Array] = []
	var skin: Array[PackedInt32Array] = []
	for arr: Array in [top, soil, sub, stn, pock, skin]:
		arr.resize(256)
	var soil_d := PackedInt32Array()
	var p_band := PackedInt32Array()		# 0 none, 1 soil, 2 subsoil, 3 stone
	var p_thr := PackedInt32Array()		# a pocket where the cell's dither byte < this
	var snow_cap := PackedInt32Array()
	var sea := PackedByteArray()
	soil_d.resize(256)
	p_band.resize(256)
	p_thr.resize(256)
	snow_cap.resize(256)
	sea.resize(256)
	for e: Dictionary in BiomeData.of_kind("surface"):
		var n := int(e["num"])
		var t := _tables(e)
		top[n] = t["top"]
		soil[n] = t["soil"]
		sub[n] = t["subsoil"]
		stn[n] = t["stone"]
		pock[n] = t["pockets"]
		skin[n] = t["skin"]
		soil_d[n] = int(t["soil_depth"])
		p_band[n] = ["", "soil", "subsoil", "stone"].find(str(t["pocket_band"]))
		p_thr[n] = roundi(float(t["pocket_share"]) * 256.0)
		snow_cap[n] = int(t["snow_cap"])
		sea[n] = 1 if bool(t["sea_fill"]) else 0

	var ctx := Ctx.new()
	ctx.top = top
	ctx.soil = soil
	ctx.sub = sub
	ctx.stn = stn
	ctx.pock = pock
	ctx.skin = skin
	ctx.soil_d = soil_d
	ctx.p_band = p_band
	ctx.p_thr = p_thr
	ctx.snow_cap = snow_cap
	ctx.sea = sea
	ctx.wob = layout["wobble"]
	ctx.dither = _dither

	# Column strips, each copied out, converted privately and joined back in
	# order (CaveCarver's pattern: no shared writes). Reads of neighbouring
	# columns (the cave-skin test) go to the untouched grid.tiles, so threaded
	# and single-threaded runs give the same world.
	var strips := CaveCarver.STRIPS
	var strip_w := int(ceil(float(grid.width) / float(strips)))
	var parts: Array[PackedByteArray] = []
	parts.resize(strips)
	var job := func(sidx: int) -> void:
		var c0 := sidx * strip_w
		var c1 := mini(c0 + strip_w, grid.width)
		if c0 >= c1:
			parts[sidx] = PackedByteArray()
			return
		var part := grid.tiles.slice(c0 * grid.height, c1 * grid.height)
		_strip(grid, ctx, part, c0, c1)
		parts[sidx] = part
	if CaveCarver.threads_enabled:
		var id := WorkerThreadPool.add_group_task(job, strips, -1, true, "biome strata strips")
		WorkerThreadPool.wait_for_group_task_completion(id)
	else:
		for sidx in strips:
			job.call(sidx)
	var out := PackedByteArray()
	for part: PackedByteArray in parts:
		out.append_array(part)
	grid.tiles = out


class Ctx:
	var top: Array[PackedInt32Array] = []
	var soil: Array[PackedInt32Array] = []
	var sub: Array[PackedInt32Array] = []
	var stn: Array[PackedInt32Array] = []
	var pock: Array[PackedInt32Array] = []
	var skin: Array[PackedInt32Array] = []
	var soil_d := PackedInt32Array()
	var p_band := PackedInt32Array()
	var p_thr := PackedInt32Array()
	var snow_cap := PackedInt32Array()
	var sea := PackedByteArray()
	var wob := PackedInt32Array()
	var dither := PackedByteArray()


# Converts columns c0..c1-1 inside `part` (their private copy; index
# (cx - c0) * height + z).
static func _strip(grid: WorldGrid, ctx: Ctx, part: PackedByteArray, c0: int, c1: int) -> void:
	var src := grid.tiles		# read-only here: neighbour columns for the skin test
	var dither := ctx.dither
	var wob := ctx.wob
	var reach := int(WorldGenConfig.BIOME_BORDER_WOBBLE) + WorldGenConfig.BIOME_BLEND / 2 + 1
	var h := grid.height
	var size := src.size()
	var grass := Constants.T_GRASS + 1
	var dirt := Constants.T_DIRT + 1
	var stone := Constants.T_STONE + 1
	var water := WorldGenConfig.SEA_FILL_TILE + 1
	var blend := WorldGenConfig.BIOME_BLEND
	var half_blend := blend / 2
	var sea_level := WorldGenConfig.SEA_LEVEL
	for cx in range(c0, c1):
		var x := cx - grid.half_width
		var surf: int = grid.surface[cx]
		var floor_z: int = grid.layer_lines[0][cx]
		var own: int = grid.biome[cx]
		var near := int(grid.biome[maxi(cx - reach, 0)]) != own \
			or int(grid.biome[mini(cx + reach, grid.width - 1)]) != own
		var gbase := cx * h
		var lbase := (cx - c0) * h
		var row := (x & 0xFF) << 8
		var xr := (x * 7) & 0xFF
		var px := (x + 30000) / 3
		var b := own
		var l_top: PackedInt32Array = ctx.top[b]
		var l_soil: PackedInt32Array = ctx.soil[b]
		var l_sub: PackedInt32Array = ctx.sub[b]
		var l_stn: PackedInt32Array = ctx.stn[b]
		var l_pock: PackedInt32Array = ctx.pock[b]
		var l_skin: PackedInt32Array = ctx.skin[b]
		var sd := ctx.soil_d[b]
		var pb := ctx.p_band[b]
		var pt := ctx.p_thr[b]
		var cap := ctx.snow_cap[b]
		for z in range(maxi(floor_z + 1, 1), mini(surf + 1, h)):
			var v: int = part[lbase + z]
			if v != dirt and v != stone and v != grass:
				continue
			if near:
				var d := int(dither[row | (z & 0xFF)]) * blend / 256 - half_blend
				var nb: int = grid.biome[clampi(cx - wob[z] + d, 0, grid.width - 1)]
				if nb != b:
					b = nb
					l_top = ctx.top[b]
					l_soil = ctx.soil[b]
					l_sub = ctx.sub[b]
					l_stn = ctx.stn[b]
					l_pock = ctx.pock[b]
					l_skin = ctx.skin[b]
					sd = ctx.soil_d[b]
					pb = ctx.p_band[b]
					pt = ctx.p_thr[b]
					cap = ctx.snow_cap[b]
			var pick := int(dither[((xr + z) & 0xFF) << 8 | ((z * 13 + x) & 0xFF)])
			var iz := z / 3
			var pocket := pt > 0 and int(dither[((px * 31 + iz * 17) & 0xFF) << 8 | ((iz * 29 + px * 11) & 0xFF)]) < pt
			var out := -1
			if v == grass:
				out = l_top[pick]
				if cap > 0 and surf - sea_level > cap:
					out = Constants.T_SNOW
			elif v == dirt:
				if surf - z <= sd:
					out = l_pock[pick] if pocket and pb == 1 else l_soil[pick]
				else:
					out = l_pock[pick] if pocket and pb == 2 else l_sub[pick]
			else:
				out = l_stn[pick]
				if pocket and pb == 3:
					out = l_pock[pick]
				elif not l_skin.is_empty():
					var gi := gbase + z
					if src[gi + 1] == 0 or src[gi - 1] == 0 or (gi >= h and src[gi - h] == 0) \
							or (gi + h < size and src[gi + h] == 0):
						var sk: int = l_skin[pick]
						if sk >= 0:
							out = sk
			if out >= 0:
				part[lbase + z] = out + 1
		# Still water over a low coast / mire floor, up to SEA_LEVEL.
		if ctx.sea[own] == 1 and surf < sea_level:
			for z2 in range(surf + 1, sea_level + 1):
				if part[lbase + z2] == 0:
					part[lbase + z2] = water


func _tables(e: Dictionary) -> Dictionary:
	var st: Dictionary = e["strata"]
	var pk: Dictionary = st.get("pockets", {})
	var skin: Array = st.get("cave_skin", [])
	var skin_lut := PackedInt32Array()
	if not skin.is_empty():
		# The skin mix's weights are its share; the rest stays the stone mix
		# (T_AIR resolves to -1 = "no change").
		var total := 0.0
		for m: Variant in skin:
			total += float((m as Array)[1])
		var padded: Array = skin.duplicate()
		if total < 1.0:
			padded.append(["T_AIR", 1.0 - total])
		skin_lut = BiomeData.mix_lut(padded)
	return {
		"top": BiomeData.mix_lut(st["top"]),
		"soil_depth": int(st["soil_depth"]),
		"soil": BiomeData.mix_lut(st["soil"]),
		"subsoil": BiomeData.mix_lut(st["subsoil"]),
		"stone": BiomeData.mix_lut(st["stone"]),
		"pocket_band": str(pk.get("band", "")),
		"pocket_share": float(pk.get("share", 0.0)),
		"pockets": BiomeData.mix_lut(pk.get("tiles", [["T_DIRT", 1.0]])),
		"skin": skin_lut,
		"snow_cap": int((e["terrain"] as Dictionary).get("snow_cap", 0)),
		"sea_fill": bool((e.get("liquids", {}) as Dictionary).get("sea_fill", false)),
	}
