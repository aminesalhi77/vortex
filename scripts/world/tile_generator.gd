class_name TileGenerator
extends RefCounted

# Procedural tile art for the 2D side-view. Every tile is one flat 32x32
# square — no diamond mask, no side wall, no elevation. Textures are built
# once per session from Constants.PALETTES, so the world needs no image files.
# Every detail pixel comes from an integer hash instead of RNG state, so a tile
# type renders identically in every session.

const TILE := Constants.TILE_W
const VARIANTS := 3

# ============================================================
#	Light emission
# ============================================================
# Tile types that light their surroundings, and how. `color` is multiplied into
# the tile modulate, `radius` is in tiles, `strength` scales the peak. The
# falloff is linear (1 - dist/radius), so a source is full strength at its own
# cell and gone one radius out.
#
# The project's emissive set is lava, glow mushroom and crystal formation; a
# torch is the only one the player can place.
const EMISSION: Dictionary = {
	Constants.T_TORCH: {"color": Color(1.0, 0.65, 0.34), "radius": 8.0, "strength": 1.0},
	Constants.T_LAVA: {"color": Color(1.0, 0.45, 0.15), "radius": 6.0, "strength": 0.9},
	Constants.T_GLOW_MUSHROOM: {"color": Color(0.9, 0.55, 0.2), "radius": 5.0, "strength": 0.8},
	Constants.T_CRYSTAL_FORMATION: {"color": Color(0.4, 0.75, 0.9), "radius": 5.0, "strength": 0.7},
	# World layer blocks (task 14a). Only sparse tiles glow: the host rocks
	# ash_stone and voidstone fill whole layers, so their art carries the glow
	# instead of turning every on-screen tile into a light source.
	Constants.T_MAGMA_ROCK: {"color": Color(1.0, 0.54, 0.16), "radius": 4.0, "strength": 0.8},
	Constants.T_EMBERITE: {"color": Color(1.0, 0.54, 0.16), "radius": 3.0, "strength": 0.7},
	Constants.T_VORTEXIUM: {"color": Color(0.55, 0.36, 0.96), "radius": 3.0, "strength": 0.7},
	Constants.T_SPORE_SOIL: {"color": Color(1.0, 0.82, 0.25), "radius": 2.0, "strength": 0.4},
	Constants.T_SPORE_BLOCK: {"color": Color(1.0, 0.82, 0.25), "radius": 2.0, "strength": 0.4},
	Constants.T_GLOWING_QUARTZ: {"color": Color(0.95, 0.95, 1.0), "radius": 4.0, "strength": 1.0},
	Constants.T_AMETHYST: {"color": Color(0.77, 0.6, 1.0), "radius": 3.0, "strength": 0.6},
	Constants.T_VOID_CRYSTAL: {"color": Color(0.63, 0.4, 0.94), "radius": 4.0, "strength": 0.6},
	Constants.T_WELL_STONE: {"color": Color(0.55, 0.36, 0.96), "radius": 5.0, "strength": 0.7},
	# Ores, gems and deposits (task 14b). Only tiles with glow >= 0.25 light up.
	Constants.T_METEORITE: {"color": Color(1.00, 0.54, 0.24), "radius": 3.8, "strength": 0.60},
	Constants.T_AETHER: {"color": Color(1.00, 0.95, 0.75), "radius": 3.5, "strength": 0.50},
	Constants.T_RESONANCE_ORE: {"color": Color(0.88, 0.44, 1.00), "radius": 2.9, "strength": 0.30},
	Constants.T_GHOST_IRON: {"color": Color(0.78, 0.94, 0.94), "radius": 2.8, "strength": 0.25},
	Constants.T_SUNSTONE: {"color": Color(1.00, 0.82, 0.25), "radius": 4.4, "strength": 0.80},
	Constants.T_VOIDSTONE_SHARD: {"color": Color(0.78, 0.85, 1.00), "radius": 3.5, "strength": 0.50},
	Constants.T_TOPAZ: {"color": Color(1.00, 0.94, 0.38), "radius": 2.8, "strength": 0.25},
	Constants.T_MOONSTONE: {"color": Color(0.91, 0.94, 1.00), "radius": 3.0, "strength": 0.35},
	# Biome blocks (14c): sunglass is the sky shrines' lamp (catalog light #ffe9a0).
	Constants.T_SUNGLASS: {"color": Color(1.00, 0.91, 0.63), "radius": 6.0, "strength": 0.8},
}


static func emits(tile: int) -> bool:
	return EMISSION.has(tile)


static func emission_color(tile: int) -> Color:
	if not EMISSION.has(tile):
		return Color(0.0, 0.0, 0.0)
	var e: Dictionary = EMISSION[tile]
	return e["color"]


static func emission_radius(tile: int) -> float:
	if not EMISSION.has(tile):
		return 0.0
	var e: Dictionary = EMISSION[tile]
	return float(e["radius"])


static func emission_strength(tile: int) -> float:
	if not EMISSION.has(tile):
		return 0.0
	var e: Dictionary = EMISSION[tile]
	return float(e["strength"])


# The torch's cell, drawn procedurally because the tile PNGs are not to be
# regenerated. Everything outside the torch is left transparent so it reads as a
# prop standing in a tile square rather than a block that fills one.
static func torch_image() -> Image:
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Stick, bottom-centre. Z increases upward, so the stick is the lower half.
	var stick := Color(0.38, 0.25, 0.14, 1.0)
	var stick_hi := Color(0.52, 0.35, 0.20, 1.0)
	_fill_rect(img, 7, 8, 8, 14, stick)
	_fill_rect(img, 7, 8, 7, 14, stick_hi)
	# Wrapped head.
	_fill_rect(img, 6, 7, 9, 8, Color(0.22, 0.15, 0.10, 1.0))
	# Flame: three stacked blobs, hottest at the core.
	_blob(img, 7, 6, 2, Color(0.98, 0.55, 0.16, 1.0))
	_blob(img, 7, 4, 2, Color(1.00, 0.72, 0.28, 1.0))
	_blob(img, 7, 3, 1, Color(1.00, 0.95, 0.72, 1.0))
	return img


# ============================================================
#	Autotiling
# ============================================================
# Cardinal merge mask: one bit per side, 16 variants per tile. Z increases
# upward in this world, so the neighbour at z+1 is north and the neighbour at
# z-1 is south; the bit names match the edge each one fills.
const MASK_N := 1
const MASK_E := 2
const MASK_S := 4
const MASK_W := 8
const MASK_COUNT := 16

# How deep the edge fill reaches in from a joined side. One pixel is not enough:
# the art carries a 1px outline, and the procedural path adds a 7px lit cap on
# top and a 3px contact shadow below, all of which read as a ruled line between
# two neighbouring tiles. 4px clears the outline and the strongest part of both
# bands while staying well inside the tile.
const MERGE_EDGE := 4

# Which tile types blend with which other tile types. Two tiles connect when
# they are the same type, or when both appear here under the same family — so a
# type missing from this table still joins to its own kind, it just never
# blends across to a different material.
#
# The families follow the project tile set, not the generic names: the copper /
# iron / gold / crystal / obsidian ids are the ore tiles (their _EXPOSED forms
# are the same rock once broken open, so they share the family), and the
# gravel, rock, road, wood, leaves and water types are deliberately absent —
# each is its own material and blends only with itself.
const MERGE_FAMILY: Dictionary = {
	Constants.T_GRASS: "soil",
	Constants.T_DIRT: "soil",
	Constants.T_CLAY: "soil",
	Constants.T_MUD: "soil",
	Constants.T_SWAMP_GRASS: "soil",
	Constants.T_STONE: "stone",
	Constants.T_DARK_STONE: "stone",
	Constants.T_DEEP_STONE: "stone",
	Constants.T_MOSS_STONE: "stone",
	Constants.T_BEDROCK: "stone",
	Constants.T_GRANITE: "stone",
	Constants.T_SLATE: "stone",
	Constants.T_LIMESTONE: "stone",
	Constants.T_CRYSTAL_ROCK: "stone",
	Constants.T_MARBLE: "stone",
	Constants.T_COPPER: "stone",
	Constants.T_IRON: "stone",
	Constants.T_GOLD: "stone",
	Constants.T_CRYSTAL: "stone",
	Constants.T_OBSIDIAN: "stone",
	Constants.T_COAL: "stone",
	Constants.T_SILVER: "stone",
	Constants.T_DIAMOND: "stone",
	Constants.T_SPORESTEEL: "stone",
	Constants.T_EMBERITE: "stone",
	Constants.T_VORTEXIUM: "stone",
	Constants.T_GLOWING_QUARTZ: "stone",
	Constants.T_AMETHYST: "stone",
	Constants.T_GEODE: "stone",
	Constants.T_COPPER_EXPOSED: "stone",
	Constants.T_IRON_EXPOSED: "stone",
	Constants.T_GOLD_EXPOSED: "stone",
	Constants.T_CRYSTAL_EXPOSED: "stone",
	Constants.T_OBSIDIAN_EXPOSED: "stone",
	Constants.T_FUNGAL_ROCK: "fungal",
	Constants.T_MYCELIUM: "fungal",
	Constants.T_SPORE_SOIL: "fungal",
	Constants.T_FUNGAL_STEM: "fungal",
	Constants.T_FUNGAL_CAP: "fungal",
	Constants.T_SPORE_BLOCK: "fungal",
	Constants.T_ASH_STONE: "volcanic",
	Constants.T_BASALT: "volcanic",
	Constants.T_MAGMA_ROCK: "volcanic",
	Constants.T_ASH: "volcanic",
	Constants.T_OBSIDIAN_BLOCK: "volcanic",
	Constants.T_VOIDSTONE: "void",
	Constants.T_IMPOSSIBLE: "void",
	Constants.T_VOID_CRYSTAL: "void",
	# Ores, gems and deposits (task 14b): see table 4.1. Sunstone has no family,
	# so it only ever blends with itself.
	Constants.T_METEORITE: "stone", Constants.T_MYTHRIL: "stone",
	Constants.T_QUARTZ: "stone", Constants.T_AMBER: "stone",
	Constants.T_RESONANCE_ORE: "stone", Constants.T_GHOST_IRON: "stone",
	Constants.T_BONE_BLOCK: "stone", Constants.T_SAPPHIRE: "stone",
	Constants.T_TOPAZ: "stone", Constants.T_MOONSTONE: "stone",
	Constants.T_ADAMANTITE: "fungal", Constants.T_EMERALD: "fungal",
	Constants.T_FOSSIL: "soil", Constants.T_SALT: "soil",
	Constants.T_SULFUR: "volcanic", Constants.T_RUBY: "volcanic",
	Constants.T_AETHER: "void", Constants.T_VOIDSTONE_SHARD: "void",
	Constants.T_ONYX: "void",
	Constants.T_SAND: "sand",
	Constants.T_DUNE_SAND: "sand",
	Constants.T_HARDENED_SAND: "sand",
	Constants.T_SANDSTONE: "sand",
	Constants.T_SNOW: "cold",
	Constants.T_ICE: "cold",
	Constants.T_ICE_STONE: "cold",
	# Biome blocks (14c/14d). Same families as data/smooth_rules.json where one
	# exists; the sky set gets its own so islands do not fuse to ground rock.
	Constants.T_FLOWER_GRASS: "soil",
	Constants.T_CRACKED_STONE: "stone",
	Constants.T_COBBLESTONE: "stone",
	Constants.T_AETHER_GRASS: "aether",
	Constants.T_AETHER_SOIL: "aether",
	Constants.T_SKYSTONE: "skystone",
	Constants.T_RAIN_CLOUD: "cloud",
}

# The merge rule. Same type always joins; different types join only inside a
# shared family. Air never joins, or every tile would fuse to empty space.
static func connects(a: int, b: int) -> bool:
	if a == Constants.T_AIR or b == Constants.T_AIR:
		return false
	if a == b:
		return true
	if not MERGE_FAMILY.has(a) or not MERGE_FAMILY.has(b):
		return false
	return str(MERGE_FAMILY[a]) == str(MERGE_FAMILY[b])


# Pushes the edge of a tile out to its border on every joined side, filling it
# with the colour just inside. Called once per mask while the atlas is built.
static func merge_edges(img: Image, mask: int) -> void:
	if mask == 0:
		return
	# The fill is sourced from the tile's centre, not from a fixed offset inside.
	# The art carries its own gradient (stone is darker at the left), so an
	# offset source would paste a band of that gradient across the joint and
	# leave a step where it stops. The centre is the tile's own body colour, so
	# a filled edge lands on exactly what the interior reads as.
	var mid: int = TILE / 2
	if (mask & MASK_N) != 0:
		for y in MERGE_EDGE:
			_copy_row(img, y, mid)
	if (mask & MASK_S) != 0:
		for y in range(TILE - MERGE_EDGE, TILE):
			_copy_row(img, y, mid)
	if (mask & MASK_E) != 0:
		for x in range(TILE - MERGE_EDGE, TILE):
			_copy_col(img, x, mid)
	if (mask & MASK_W) != 0:
		for x in MERGE_EDGE:
			_copy_col(img, x, mid)


static func _copy_row(img: Image, y: int, src: int) -> void:
	for x in TILE:
		img.set_pixel(x, y, img.get_pixel(x, src))


static func _copy_col(img: Image, x: int, src: int) -> void:
	for y in TILE:
		img.set_pixel(x, y, img.get_pixel(src, y))

# Lit strip along the top edge of a tile. This is what gives a wall of one tile
# type its three-tone read: lit cap, body, shaded base.
const TOP_BAND := 7

const OUTLINE := Color(0.102, 0.102, 0.180, 1.0)

const TYPES := [
	Constants.T_GRASS, Constants.T_DIRT, Constants.T_STONE, Constants.T_SAND,
	Constants.T_SNOW, Constants.T_WOOD, Constants.T_LEAVES, Constants.T_WATER,
	Constants.T_GRAVEL, Constants.T_ROCK, Constants.T_ROAD, Constants.T_COPPER,
	Constants.T_IRON, Constants.T_GOLD, Constants.T_CRYSTAL, Constants.T_OBSIDIAN,
	Constants.T_BEDROCK, Constants.T_MOSS_STONE, Constants.T_DARK_STONE,
	Constants.T_DEEP_STONE, Constants.T_CAVE_GRAVEL, Constants.T_GLOW_MUSHROOM,
	Constants.T_CRYSTAL_FORMATION, Constants.T_LAVA,
	Constants.T_COPPER_EXPOSED, Constants.T_IRON_EXPOSED, Constants.T_GOLD_EXPOSED,
	Constants.T_CRYSTAL_EXPOSED, Constants.T_OBSIDIAN_EXPOSED,
	# Player-built blocks. World gen never places these; they exist so a crafted
	# planks / stone_brick item has a tile to turn into.
	Constants.T_PLANKS, Constants.T_STONE_BRICK,
	# World layer blocks (task 14a): ids 32-69.
	Constants.T_GRANITE, Constants.T_SLATE, Constants.T_LIMESTONE, Constants.T_CRYSTAL_ROCK,
	Constants.T_FUNGAL_ROCK, Constants.T_ASH_STONE, Constants.T_BASALT, Constants.T_MAGMA_ROCK,
	Constants.T_VOIDSTONE, Constants.T_COAL, Constants.T_SILVER, Constants.T_DIAMOND,
	Constants.T_SPORESTEEL, Constants.T_EMBERITE, Constants.T_VORTEXIUM, Constants.T_HONEY,
	Constants.T_CLAY, Constants.T_MUD, Constants.T_SWAMP_GRASS, Constants.T_DUNE_SAND,
	Constants.T_HARDENED_SAND, Constants.T_SANDSTONE, Constants.T_ICE, Constants.T_ICE_STONE,
	Constants.T_MYCELIUM, Constants.T_SPORE_SOIL, Constants.T_FUNGAL_STEM, Constants.T_FUNGAL_CAP,
	Constants.T_MARBLE, Constants.T_GLOWING_QUARTZ, Constants.T_AMETHYST, Constants.T_GEODE,
	Constants.T_ASH, Constants.T_OBSIDIAN_BLOCK, Constants.T_VOID_CRYSTAL, Constants.T_IMPOSSIBLE,
	Constants.T_WELL_STONE, Constants.T_SPORE_BLOCK,
	# Ores, gems and deposits (task 14b): ids 70-89.
	Constants.T_METEORITE, Constants.T_MYTHRIL, Constants.T_ADAMANTITE, Constants.T_AETHER,
	Constants.T_FOSSIL, Constants.T_SALT, Constants.T_QUARTZ, Constants.T_AMBER,
	Constants.T_RESONANCE_ORE, Constants.T_GHOST_IRON, Constants.T_BONE_BLOCK,
	Constants.T_SULFUR, Constants.T_SUNSTONE, Constants.T_VOIDSTONE_SHARD,
	Constants.T_RUBY, Constants.T_SAPPHIRE, Constants.T_EMERALD, Constants.T_TOPAZ,
	Constants.T_ONYX, Constants.T_MOONSTONE,
	# Background walls (task 44c): ids 90-96. Never placed in WorldGrid.tiles;
	# they live only in WorldGrid.walls and draw in the wall mesh pass.
	Constants.T_DIRT_WALL, Constants.T_STONE_WALL, Constants.T_DARK_STONE_WALL,
	Constants.T_CRYSTAL_WALL, Constants.T_FUNGAL_WALL, Constants.T_ASH_WALL,
	Constants.T_VOID_WALL,
	# Biome blocks (14c/14d): ids 97-106.
	Constants.T_FLOWER_GRASS, Constants.T_CRACKED_STONE, Constants.T_COBBLESTONE,
	Constants.T_AETHER_GRASS, Constants.T_AETHER_SOIL, Constants.T_SKYSTONE,
	Constants.T_SKYSTONE_BRICK, Constants.T_STARBRASS_PLATE, Constants.T_SUNGLASS,
	Constants.T_RAIN_CLOUD,
	# Structures pack (task 02): aged masonry, ids 107-108.
	Constants.T_MOSSY_BRICK, Constants.T_CRACKED_BRICK,
	# Biome walls (14c/14d): ids 127-146. Backdrop only, like 90-96.
	Constants.T_SANDSTONE_WALL, Constants.T_HARDENED_SAND_WALL, Constants.T_SNOW_WALL,
	Constants.T_ICE_WALL, Constants.T_ICE_STONE_WALL, Constants.T_SLATE_WALL,
	Constants.T_GRANITE_WALL, Constants.T_LIMESTONE_WALL, Constants.T_MARBLE_WALL,
	Constants.T_BASALT_WALL, Constants.T_OBSIDIAN_WALL, Constants.T_MUD_WALL,
	Constants.T_CLAY_WALL, Constants.T_CRACKED_STONE_WALL, Constants.T_COBBLESTONE_WALL,
	Constants.T_MOSS_STONE_WALL, Constants.T_AETHER_SOIL_WALL, Constants.T_SKYSTONE_WALL,
	Constants.T_SKYSTONE_BRICK_WALL, Constants.T_STARBRASS_WALL,
]

# Tiles that fill their whole square with one material, so they get no lit
# cap — banding them would read as a floor line through open water or leaves.
const UNCAPPED := [
	Constants.T_LEAVES, Constants.T_WATER, Constants.T_LAVA, Constants.T_HONEY,
	Constants.T_GLOW_MUSHROOM, Constants.T_CRYSTAL_FORMATION,
	# Built blocks are uncapped on purpose: a lit band on every tile would rule a
	# bright line across a plank wall or a brick wall every 16 px. They carry their
	# own board / course shading instead.
	Constants.T_PLANKS, Constants.T_STONE_BRICK,
]

static var _tex: Dictionary = {}
static var _built: bool = false

# Hand-made 16x16 tiles. When a file is present for a tile type it replaces the
# procedural art for that type; anything absent falls back to the generator, so
# a missing file degrades to the old look rather than to a hole in the world.
const USE_IMAGE_TILES := true
# The Vortex block set (121 blocks, 16x16, made with cline_tasks/art_tools).
# The older hand-made files in res://assets/tiles/custom/ are left untouched;
# point this back there to use them again.
const CUSTOM_TILE_DIR := "res://assets/tiles/vortex/"

# Tile id -> file name. Every tile type the engine has gets art; the exposed
# ore variants (a vein broken open to cave air) have their own brighter files.
const IMAGE_TILES := {
	Constants.T_GRASS: "grass_16x16.png",
	Constants.T_DIRT: "dirt_16x16.png",
	Constants.T_STONE: "stone_16x16.png",
	Constants.T_SAND: "sand_16x16.png",
	Constants.T_SNOW: "snow_16x16.png",
	Constants.T_WOOD: "wood_16x16.png",
	Constants.T_LEAVES: "leaf_16x16.png",
	Constants.T_COPPER: "copper_ore_16x16.png",
	Constants.T_IRON: "iron_ore_16x16.png",
	Constants.T_GOLD: "gold_ore_16x16.png",
	Constants.T_CRYSTAL: "crystal_ore_16x16.png",
	Constants.T_OBSIDIAN: "obsidian_ore_16x16.png",
	Constants.T_WATER: "water_16x16.png",
	Constants.T_GRAVEL: "gravel_16x16.png",
	Constants.T_ROCK: "rock_16x16.png",
	Constants.T_ROAD: "road_16x16.png",
	Constants.T_BEDROCK: "bedrock_16x16.png",
	Constants.T_MOSS_STONE: "moss_stone_16x16.png",
	Constants.T_DARK_STONE: "dark_stone_16x16.png",
	Constants.T_DEEP_STONE: "deep_stone_16x16.png",
	Constants.T_CAVE_GRAVEL: "cave_gravel_16x16.png",
	Constants.T_GLOW_MUSHROOM: "glow_mushroom_16x16.png",
	Constants.T_CRYSTAL_FORMATION: "crystal_formation_16x16.png",
	Constants.T_LAVA: "lava_16x16.png",
	Constants.T_COPPER_EXPOSED: "copper_ore_exposed_16x16.png",
	Constants.T_IRON_EXPOSED: "iron_ore_exposed_16x16.png",
	Constants.T_GOLD_EXPOSED: "gold_ore_exposed_16x16.png",
	Constants.T_CRYSTAL_EXPOSED: "crystal_ore_exposed_16x16.png",
	Constants.T_OBSIDIAN_EXPOSED: "obsidian_ore_exposed_16x16.png",
	# Built blocks from the Vortex block set (planks / stone_brick, each with _v1/_v2).
	Constants.T_PLANKS: "planks_16x16.png",
	Constants.T_STONE_BRICK: "stone_brick_16x16.png",
	# World layer blocks (task 14a). honey_16x16.png was made for this task with
	# cline_tasks/art_tools; everything else was already in the 121-block set.
	Constants.T_GRANITE: "granite_16x16.png",
	Constants.T_SLATE: "slate_16x16.png",
	Constants.T_LIMESTONE: "limestone_16x16.png",
	Constants.T_CRYSTAL_ROCK: "crystal_rock_16x16.png",
	Constants.T_FUNGAL_ROCK: "fungal_rock_16x16.png",
	Constants.T_ASH_STONE: "ash_stone_16x16.png",
	Constants.T_BASALT: "basalt_16x16.png",
	Constants.T_MAGMA_ROCK: "magma_rock_16x16.png",
	Constants.T_VOIDSTONE: "voidstone_16x16.png",
	Constants.T_COAL: "coal_ore_16x16.png",
	Constants.T_SILVER: "silver_ore_16x16.png",
	Constants.T_DIAMOND: "diamond_ore_16x16.png",
	Constants.T_SPORESTEEL: "sporesteel_ore_16x16.png",
	Constants.T_EMBERITE: "emberite_ore_16x16.png",
	Constants.T_VORTEXIUM: "vortexium_ore_16x16.png",
	Constants.T_HONEY: "honey_16x16.png",
	Constants.T_CLAY: "clay_16x16.png",
	Constants.T_MUD: "mud_16x16.png",
	Constants.T_SWAMP_GRASS: "swamp_grass_16x16.png",
	Constants.T_DUNE_SAND: "dune_sand_16x16.png",
	Constants.T_HARDENED_SAND: "hardened_sand_16x16.png",
	Constants.T_SANDSTONE: "sandstone_16x16.png",
	Constants.T_ICE: "ice_16x16.png",
	Constants.T_ICE_STONE: "ice_stone_16x16.png",
	Constants.T_MYCELIUM: "mycelium_16x16.png",
	Constants.T_SPORE_SOIL: "spore_soil_16x16.png",
	Constants.T_FUNGAL_STEM: "fungal_stem_16x16.png",
	Constants.T_FUNGAL_CAP: "fungal_cap_16x16.png",
	Constants.T_MARBLE: "marble_16x16.png",
	Constants.T_GLOWING_QUARTZ: "glowing_quartz_16x16.png",
	Constants.T_AMETHYST: "amethyst_cluster_16x16.png",
	Constants.T_GEODE: "geode_16x16.png",
	Constants.T_ASH: "ash_16x16.png",
	Constants.T_OBSIDIAN_BLOCK: "obsidian_16x16.png",
	Constants.T_VOID_CRYSTAL: "void_crystal_16x16.png",
	Constants.T_IMPOSSIBLE: "impossible_geometry_16x16.png",
	Constants.T_WELL_STONE: "well_stone_16x16.png",
	Constants.T_SPORE_BLOCK: "spore_block_16x16.png",
	# Ores, gems and deposits (task 14b): ids 70-89, from assets/tiles/vortex/.
	Constants.T_METEORITE: "meteorite_ore_16x16.png",
	Constants.T_MYTHRIL: "mythril_ore_16x16.png",
	Constants.T_ADAMANTITE: "adamantite_ore_16x16.png",
	Constants.T_AETHER: "aether_ore_16x16.png",
	Constants.T_FOSSIL: "fossil_deposit_16x16.png",
	Constants.T_SALT: "salt_deposit_16x16.png",
	Constants.T_QUARTZ: "quartz_ore_16x16.png",
	Constants.T_AMBER: "amber_deposit_16x16.png",
	Constants.T_RESONANCE_ORE: "resonance_ore_16x16.png",
	Constants.T_GHOST_IRON: "ghost_iron_ore_16x16.png",
	Constants.T_BONE_BLOCK: "bone_block_16x16.png",
	Constants.T_SULFUR: "sulfur_deposit_16x16.png",
	Constants.T_SUNSTONE: "sunstone_ore_16x16.png",
	Constants.T_VOIDSTONE_SHARD: "voidstone_shard_ore_16x16.png",
	Constants.T_RUBY: "ruby_gem_16x16.png",
	Constants.T_SAPPHIRE: "sapphire_gem_16x16.png",
	Constants.T_EMERALD: "emerald_gem_16x16.png",
	Constants.T_TOPAZ: "topaz_gem_16x16.png",
	Constants.T_ONYX: "onyx_gem_16x16.png",
	Constants.T_MOONSTONE: "moonstone_gem_16x16.png",
	# Background walls (task 44c): ids 90-96, art from make_wall_tiles.py.
	Constants.T_DIRT_WALL: "dirt_wall_16x16.png",
	Constants.T_STONE_WALL: "stone_wall_16x16.png",
	Constants.T_DARK_STONE_WALL: "dark_stone_wall_16x16.png",
	Constants.T_CRYSTAL_WALL: "crystal_wall_16x16.png",
	Constants.T_FUNGAL_WALL: "fungal_wall_16x16.png",
	Constants.T_ASH_WALL: "ash_wall_16x16.png",
	Constants.T_VOID_WALL: "void_wall_16x16.png",
	# Biome blocks (14c/14d): already in the 121-block set.
	Constants.T_FLOWER_GRASS: "flower_grass_16x16.png",
	Constants.T_CRACKED_STONE: "cracked_stone_16x16.png",
	Constants.T_COBBLESTONE: "cobblestone_16x16.png",
	Constants.T_AETHER_GRASS: "aether_grass_16x16.png",
	Constants.T_AETHER_SOIL: "aether_soil_16x16.png",
	Constants.T_SKYSTONE: "skystone_16x16.png",
	Constants.T_SKYSTONE_BRICK: "skystone_brick_16x16.png",
	Constants.T_STARBRASS_PLATE: "starbrass_plate_16x16.png",
	Constants.T_SUNGLASS: "sunglass_16x16.png",
	Constants.T_RAIN_CLOUD: "rain_cloud_16x16.png",
	# Structures pack: aged masonry, already in the 121-block set.
	Constants.T_MOSSY_BRICK: "mossy_brick_16x16.png",
	Constants.T_CRACKED_BRICK: "cracked_brick_16x16.png",
	# Biome walls (14c/14d): ids 127-146, art from make_biome_tiles.py.
	Constants.T_SANDSTONE_WALL: "sandstone_wall_16x16.png",
	Constants.T_HARDENED_SAND_WALL: "hardened_sand_wall_16x16.png",
	Constants.T_SNOW_WALL: "snow_wall_16x16.png",
	Constants.T_ICE_WALL: "ice_wall_16x16.png",
	Constants.T_ICE_STONE_WALL: "ice_stone_wall_16x16.png",
	Constants.T_SLATE_WALL: "slate_wall_16x16.png",
	Constants.T_GRANITE_WALL: "granite_wall_16x16.png",
	Constants.T_LIMESTONE_WALL: "limestone_wall_16x16.png",
	Constants.T_MARBLE_WALL: "marble_wall_16x16.png",
	Constants.T_BASALT_WALL: "basalt_wall_16x16.png",
	Constants.T_OBSIDIAN_WALL: "obsidian_wall_16x16.png",
	Constants.T_MUD_WALL: "mud_wall_16x16.png",
	Constants.T_CLAY_WALL: "clay_wall_16x16.png",
	Constants.T_CRACKED_STONE_WALL: "cracked_stone_wall_16x16.png",
	Constants.T_COBBLESTONE_WALL: "cobblestone_wall_16x16.png",
	Constants.T_MOSS_STONE_WALL: "moss_stone_wall_16x16.png",
	Constants.T_AETHER_SOIL_WALL: "aether_soil_wall_16x16.png",
	Constants.T_SKYSTONE_WALL: "skystone_wall_16x16.png",
	Constants.T_SKYSTONE_BRICK_WALL: "skystone_brick_wall_16x16.png",
	Constants.T_STARBRASS_WALL: "starbrass_wall_16x16.png",
}

# filename -> texture, loaded once. Absent files are simply missing from this.
# Pixel art crispness comes from project.godot's
# rendering/textures/canvas_textures/default_texture_filter=0 (NEAREST);
# texture_filter is a CanvasItem property, not a Texture2D one, so it cannot be
# set on the imported resource.
static var _image_cache: Dictionary = {}
static var _missing: Dictionary = {}
# Decoded RGBA8 copies of the hand-made tiles. The atlas asks for the same file
# once per jitter, and decoding a PNG three times over to throw two copies away
# was most of the atlas build time.
static var _image_data_cache: Dictionary = {}


# ============================================================
#	Public
# ============================================================

static func build() -> void:
	if _built:
		return
	var started := Time.get_ticks_msec()
	_load_images()
	for entry in TYPES:
		var tile: int = entry
		var list: Array = []
		# Image tiles keep their own three variant files; types with no file fall
		# through to the procedural path, where the variants still matter.
		var img: Texture2D = _image_for(tile)
		if img != null:
			for variant in VARIANTS:
				list.append(_image_variant(tile, variant))
		else:
			for variant in VARIANTS:
				list.append(ImageTexture.create_from_image(_build_tile(tile, variant)))
		_tex[tile] = list
	_built = true
	var from_png: int = 0
	var procedural: int = 0
	for entry2 in TYPES:
		var t2: int = entry2
		if _image_for(t2) != null:
			from_png += 1
		else:
			procedural += 1
	print("[Vortex] tiles: %d types (%d from PNG, %d procedural) in %d ms" % [
		TYPES.size(), from_png, procedural, Time.get_ticks_msec() - started,
	])
	for name: String in _missing.keys():
		push_warning("[Vortex] no custom tile for '%s' (%s) — using procedural art" % [
			name, _missing[name],
		])


# Resolves a tile's hand-made image, or null when it has none. Each file is
# loaded once and shared by every variant of every type that maps to it.
static func _image_for(tile: int) -> Texture2D:
	if not USE_IMAGE_TILES:
		return null
	if not IMAGE_TILES.has(tile):
		return null
	var file: String = IMAGE_TILES[tile]
	if _image_cache.has(file):
		return _image_cache[file]
	var path: String = CUSTOM_TILE_DIR + file
	if not ResourceLoader.exists(path):
		_missing[Constants.tile_name(tile)] = path
		return null
	var res: Resource = ResourceLoader.load(path)
	if res == null or not (res is Texture2D):
		_missing[Constants.tile_name(tile)] = path
		return null
	var tex: Texture2D = res
	_image_cache[file] = tex
	return tex


# The file variant `v` of a tile type actually resolves to: "<name>_16x16_v1.png"
# / "_v2.png" next to the main file when present, otherwise the main file itself.
static func _variant_file(tile: int, v: int) -> String:
	if not IMAGE_TILES.has(tile):
		return ""
	if v <= 0:
		return str(IMAGE_TILES[tile])
	var name: String = str(IMAGE_TILES[tile]).replace(".png", "_v%d.png" % v)
	if ResourceLoader.exists(CUSTOM_TILE_DIR + name):
		return name
	return str(IMAGE_TILES[tile])


# Variant `v` of an image tile. Three variants per block break up the grid
# repetition; a block without variant files uses its main picture for all three.
static func _image_variant(tile: int, v: int) -> Texture2D:
	var base: Texture2D = _image_for(tile)
	if base == null or v <= 0:
		return base
	var file: String = _variant_file(tile, v)
	if file == str(IMAGE_TILES.get(tile, "")):
		return base
	if _image_cache.has(file):
		return _image_cache[file]
	var path: String = CUSTOM_TILE_DIR + file
	var res: Resource = ResourceLoader.load(path)
	var tex: Texture2D = base
	if res != null and res is Texture2D:
		tex = res
	_image_cache[file] = tex
	return tex


static func _load_images() -> void:
	_image_cache.clear()
	_missing.clear()
	_image_data_cache.clear()
	for tile: int in IMAGE_TILES.keys():
		_image_for(tile)


# How many tile types are drawing from a hand-made file.
static func image_tile_count() -> int:
	var n := 0
	for entry in TYPES:
		var tile: int = entry
		if _image_for(tile) != null:
			n += 1
	return n


# Filenames that were asked for but are not in the project.
static func missing_images() -> Dictionary:
	return _missing


static func texture(tile: int, variant: int) -> Texture2D:
	if not _built:
		build()
	var list: Array = _tex.get(tile, [])
	if list.is_empty():
		return null
	var tex: Texture2D = list[variant % VARIANTS]
	return tex


# The unmerged art for a tile type and jitter, ready for the renderer to fit to
# a cell and then run merge_edges() over. Returns a fresh Image every call: the
# caller mutates it to build the 16 masked variants, so handing out the cached
# one would corrupt every later mask. Types with a hand-made file share the one
# file across all jitters, exactly as build() does.
static func base_image(tile: int, jitter: int) -> Image:
	if not _built:
		build()
	var variant: int = jitter % VARIANTS
	var tex: Texture2D = _image_variant(tile, variant)
	if tex != null:
		# Keyed on the variant file, not the type's main file: all three variants
		# of one block would otherwise share a single decoded image.
		var file: String = _variant_file(tile, variant)
		if not _image_data_cache.has(file):
			var decoded: Image = tex.get_image()
			if decoded.get_format() != Image.FORMAT_RGBA8:
				decoded.convert(Image.FORMAT_RGBA8)
			_image_data_cache[file] = decoded
		# A duplicate, because the caller mutates what it gets to build a mask.
		return (_image_data_cache[file] as Image).duplicate() as Image
	return _build_tile(tile, variant)


static func variant_for(a: int, b: int) -> int:
	return mini(int(_hash01(a, b, 91) * float(VARIANTS)), VARIANTS - 1)


static func has_art(tile: int) -> bool:
	return _tex.has(tile)


# True when the tile is drawn from a PNG. Those are seamless by design, so the
# atlas must use them untouched (no merge_edges smearing).
static func is_image_tile(tile: int) -> bool:
	return _image_for(tile) != null



# ============================================================
#	Tile construction
# ============================================================

static func _build_tile(tile: int, variant: int) -> Image:
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	# A small per-variant value shift keeps a large expanse of one tile type from
	# reading as a flat colour field.
	var jitter: float = (_hash01(tile, variant, 71) - 0.5) * 0.07
	img.fill(_shift(Constants.side_color(tile), jitter))
	_detail(img, tile, variant)
	_cap(img, tile, variant)
	_base_shadow(img)
	return img


# Lit strip along the top rows, plus a brighter rim on the very first row.
static func _cap(img: Image, tile: int, variant: int) -> void:
	if UNCAPPED.has(tile):
		return
	var band: Color = _shift(_cap_color(tile), (_hash01(tile, variant, 73) - 0.5) * 0.05)
	_fill_rect(img, 0, 0, TILE - 1, TOP_BAND - 1, band)
	_fill_rect(img, 0, 0, TILE - 1, 0, _shift(band, 0.10))
	# Ragged lower edge of the cap so the lit band does not read as a ruled line.
	for x in TILE:
		var dip: int = _rnd(x, variant, 74, 0, 2)
		if dip > 0:
			_fill_rect(img, x, TOP_BAND, x, TOP_BAND + dip - 1, _shift(band, -0.06))


# Ore veins are set in stone, so the lit cap is the surrounding rock rather than
# the metal — otherwise every buried ore would have a stripe of bare copper.
static func _cap_color(tile: int) -> Color:
	if _is_ore(tile):
		return Constants.top_color(Constants.T_DARK_STONE)
	return Constants.top_color(tile)


static func _base_shadow(img: Image) -> void:
	# Soft contact shadow on the bottom rows. Deliberately not a hard line: an
	# outline between adjacent same-type tiles would draw a grid over the world.
	for i in 3:
		var a: float = 0.05 * float(3 - i)
		_fill_rect(img, 0, TILE - 1 - i, TILE - 1, TILE - 1 - i, Color(0, 0, 0, a))



# ============================================================
#	Per-material detail
# ============================================================

static func _detail(img: Image, tile: int, salt: int) -> void:
	if _is_ore(tile):
		_ore(img, tile, salt)
		return
	match tile:
		Constants.T_LEAVES:
			_leaves(img, salt)
		Constants.T_WATER:
			_water(img, salt)
		Constants.T_LAVA:
			_lava(img, salt)
		Constants.T_CRYSTAL_FORMATION, Constants.T_CRYSTAL:
			_crystal(img, tile, salt)
		Constants.T_GLOW_MUSHROOM:
			_mushroom(img, salt)
		Constants.T_WOOD:
			_wood(img, salt)
		Constants.T_ROAD:
			_road(img, salt)
		Constants.T_SAND:
			_sand(img, salt)
		Constants.T_SNOW:
			_snow(img, salt)
		Constants.T_GRASS:
			_soil(img, Constants.T_DIRT, salt, 5)
		Constants.T_DIRT:
			_soil(img, Constants.T_DIRT, salt, 9)
		Constants.T_GRAVEL:
			_soil(img, Constants.T_GRAVEL, salt, 14)
		Constants.T_CAVE_GRAVEL:
			_soil(img, Constants.T_CAVE_GRAVEL, salt, 18)
		Constants.T_PLANKS:
			_planks(img, salt)
		Constants.T_STONE_BRICK:
			_bricks(img, salt)
		_:
			_rock(img, tile, salt)


# Loose granular ground: pebbles of several tones plus a few darker pits.
static func _soil(img: Image, tile: int, salt: int, count: int) -> void:
	var base: Color = Constants.side_color(tile)
	var tones: Array[Color] = [
		_shift(base, 0.14), base, _shift(base, -0.16), _shift(base, 0.26),
	]
	for i in count:
		var px: int = _rnd(i, salt, 1, 1, TILE - 2)
		var py: int = _rnd(i, salt, 2, 1, TILE - 2)
		var c: Color = tones[_rnd(i, salt, 3, 0, tones.size() - 1)]
		_blob(img, px, py, 1 + _rnd(i, salt, 4, 0, 1), c)
		_px(img, px, py - 1, _shift(c, 0.10))


# Fractured rock: hairline cracks over a flat body, then a scatter of flecks.
# Dark and deep stone run the same language, so they read as colder and older
# rather than just dimmer.
static func _rock(img: Image, tile: int, salt: int) -> void:
	var base: Color = Constants.side_color(tile)
	var crack: Color = _shift(base, -0.30)
	var fleck: Color = _shift(base, 0.18)
	var cracks: int = 2 if tile == Constants.T_BEDROCK else 4
	for i in cracks:
		_crack(img, _rnd(i, salt, 5, 3, TILE - 4), _rnd(i, salt, 6, 4, TILE - 4),
			4 + _rnd(i, salt, 7, 0, 7), salt + i, crack)
	for i in 12:
		_px(img, _rnd(i, salt, 8, 2, TILE - 3), _rnd(i, salt, 9, 3, TILE - 3), fleck)
	if tile == Constants.T_MOSS_STONE:
		_moss(img, salt)


static func _moss(img: Image, salt: int) -> void:
	var moss: Color = _shift(Constants.top_color(Constants.T_MOSS_STONE), 0.12)
	var moss_dark: Color = _shift(moss, -0.20)
	for i in 6:
		var px: int = _rnd(i, salt, 10, 4, TILE - 5)
		var py: int = _rnd(i, salt, 11, 5, TILE - 4)
		var r: int = 2 + _rnd(i, salt, 12, 0, 2)
		_blob(img, px, py, r, moss)
		_blob(img, px, py - 1, maxi(r - 1, 1), moss_dark)


# Vertical planking with a lit edge and a couple of knots.
static func _wood(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_WOOD)
	var light: Color = _shift(base, 0.18)
	var dark: Color = _shift(base, -0.24)
	for x in range(2, TILE, 6):
		_fill_rect(img, x, 0, x, TILE - 1, dark)
		_fill_rect(img, x + 1, 0, x + 1, TILE - 1, light)
	for i in 2:
		var px: int = 6 + _rnd(i, salt, 13, 0, 1) * 12
		var py: int = _rnd(i, salt, 14, 5, TILE - 6)
		_blob(img, px, py, 2, _shift(dark, -0.10))
		_px(img, px, py - 1, _shift(base, 0.10))


# Broken leaf clusters with gaps, so a tree canopy does not read as a green wall.
static func _leaves(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_LEAVES)
	var tones: Array[Color] = [
		_shift(base, 0.22), base, _shift(base, -0.18),
	]
	for i in 26:
		var px: int = _rnd(i, salt, 15, 0, TILE - 1)
		var py: int = _rnd(i, salt, 16, 0, TILE - 1)
		var c: Color = tones[_rnd(i, salt, 17, 0, tones.size() - 1)]
		_blob(img, px, py, 1 + _rnd(i, salt, 18, 0, 2), c)
	# A few holes right through, which is what sells it as foliage.
	for i in 5:
		_blob(img, _rnd(i, salt, 19, 0, TILE - 1), _rnd(i, salt, 20, 0, TILE - 1),
			1 + _rnd(i, salt, 21, 0, 1), Color(0, 0, 0, 0))


static func _water(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_WATER)
	var crest: Color = _shift(Constants.top_color(Constants.T_WATER), 0.16)
	var deep: Color = _shift(base, -0.18)
	# Two crests offset from each other give a moving surface without a shader.
	for x in TILE:
		var a: float = sin((float(x) + float(salt)) * 0.55) * 2.2
		var b: float = sin((float(x) - float(salt)) * 0.31 + 1.7) * 1.4
		_fill_rect(img, x, 0, x, int(round(3.0 + a)), crest)
		_fill_rect(img, x, TILE - 1 - int(round(2.0 + b)), x, TILE - 1, deep)
	for i in 10:
		var px: int = _rnd(i, salt, 22, 1, TILE - 2)
		var py: int = _rnd(i, salt, 23, 6, TILE - 4)
		_fill_rect(img, px, py, px + 2 + _rnd(i, salt, 24, 0, 3), py, _shift(base, 0.10))


static func _lava(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_LAVA)
	var crust: Color = _shift(base, -0.50)
	var hot: Color = _shift(Constants.top_color(Constants.T_LAVA), 0.30)
	for i in 5:
		_crack(img, _rnd(i, salt, 25, 3, TILE - 4), _rnd(i, salt, 26, 3, TILE - 4),
			6 + _rnd(i, salt, 27, 0, 6), salt + i, crust)
	for i in 7:
		_blob(img, _rnd(i, salt, 28, 2, TILE - 3), _rnd(i, salt, 29, 2, TILE - 3),
			1 + _rnd(i, salt, 30, 0, 2), hot)


static func _crystal(img: Image, tile: int, salt: int) -> void:
	var base: Color = Constants.top_color(tile)
	var deep: Color = _shift(base, -0.38)
	var hot: Color = _shift(base, 0.28)
	for i in 5:
		var px: int = _rnd(i, salt, 31, 4, TILE - 5)
		var py: int = _rnd(i, salt, 32, 8, TILE - 4)
		var h: int = 4 + _rnd(i, salt, 33, 0, 5)
		_line(img, px, py, h, 0, -1, deep)
		_line(img, px + 1, py, h, 0, -1, base)
		_px(img, px + 1, py - h + 1, hot)


static func _mushroom(img: Image, salt: int) -> void:
	var base: Color = Constants.top_color(Constants.T_GLOW_MUSHROOM)
	var gill: Color = Color(0.98, 0.86, 0.62)
	var spot: Color = _shift(base, -0.40)
	var rim: Color = _shift(base, 0.22)
	for i in 5:
		var px: int = _rnd(i, salt, 34, 4, TILE - 5)
		var py: int = _rnd(i, salt, 35, 5, TILE - 5)
		_blob(img, px, py, 1 + _rnd(i, salt, 36, 0, 2), spot)
		_px(img, px, py - 1, rim)
	_fill_rect(img, 3, TILE - 9, TILE - 4, TILE - 8, gill)


# Ore reads as the surrounding stone with metal breaking out of it, so the tile
# still looks like part of the rock wall it was cut from.
static func _ore(img: Image, tile: int, salt: int) -> void:
	_rock(img, Constants.T_DARK_STONE, salt)
	var metal: Color = Constants.top_color(_buried_ore(tile))
	var deep: Color = _shift(metal, -0.32)
	var hot: Color = _shift(metal, 0.26)
	for i in 4:
		var px: int = _rnd(i, salt, 37, 5, TILE - 6)
		var py: int = _rnd(i, salt, 38, 6, TILE - 6)
		var r: int = 2 + _rnd(i, salt, 39, 0, 2)
		_blob(img, px, py, r, metal)
		_blob(img, px, py + 1, maxi(r - 1, 1), deep)
		_px(img, px - 1, py - 1, hot)


static func _sand(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_SAND)
	for i in 22:
		var px: int = _rnd(i, salt, 40, 1, TILE - 2)
		var py: int = _rnd(i, salt, 41, 1, TILE - 2)
		_px(img, px, py, _shift(base, -0.12 + 0.24 * float(_rnd(i, salt, 42, 0, 2))))
	for i in 3:
		_fill_rect(img, _rnd(i, salt, 43, 0, TILE - 8), _rnd(i, salt, 44, 4, TILE - 4),
			TILE - 1, TILE - 1, _shift(base, -0.10))


static func _snow(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_SNOW)
	for i in 14:
		_blob(img, _rnd(i, salt, 45, 1, TILE - 2), _rnd(i, salt, 46, 1, TILE - 2),
			1 + _rnd(i, salt, 47, 0, 1), _shift(base, -0.10))
	for i in 4:
		_px(img, _rnd(i, salt, 48, 0, TILE - 1), _rnd(i, salt, 49, 0, TILE - 1), Color(1, 1, 1))


static func _road(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_ROAD)
	for i in 20:
		var px: int = _rnd(i, salt, 50, 1, TILE - 3)
		var py: int = _rnd(i, salt, 51, 1, TILE - 3)
		_blob(img, px, py, 1 + _rnd(i, salt, 52, 0, 1),
			_shift(base, -0.18 + 0.30 * float(_rnd(i, salt, 53, 0, 2))))
	# Faint wheel ruts down the middle of the slab.
	_fill_rect(img, 9, 0, 9, TILE - 1, _shift(base, 0.10))
	_fill_rect(img, 22, 0, 22, TILE - 1, _shift(base, 0.10))


# ============================================================
#	Player-built blocks
# ============================================================

# Sawn boards laid flat: four 4px courses, a 1px seam between them and two nail
# dots per course. The seam is the only horizontal line, so a stacked plank wall
# reads as boards rather than as a grid.
static func _planks(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_PLANKS)
	var seam: Color = _shift(base, -0.34)
	var lip: Color = _shift(base, 0.16)
	var nail: Color = _shift(base, -0.52)
	var tone: Array[Color] = [_shift(base, 0.06), base, _shift(base, -0.07)]
	for y in TILE:
		var course: int = y / 4
		if y % 4 == 3:
			_fill_rect(img, 0, y, TILE - 1, y, seam)
			continue
		_fill_rect(img, 0, y, TILE - 1, y, tone[course % tone.size()])
		if y % 4 == 0:
			_fill_rect(img, 0, y, TILE - 1, y, lip)
	# Grain: short dashes that follow the board, so a wall does not read as bars.
	for i in 6:
		var gy: int = _rnd(i, salt, 54, 0, 3) * 4 + 1 + _rnd(i, salt, 55, 0, 1)
		var gx: int = _rnd(i, salt, 56, 1, TILE - 5)
		_fill_rect(img, gx, gy, gx + 2 + _rnd(i, salt, 57, 0, 2), gy, _shift(base, -0.13))
	# Nails: two per course, offset so the wall does not look stamped.
	for i in 4:
		var ny: int = i * 4 + 2
		var nx: int = 2 + _rnd(i, salt, 58, 0, 2) * 12
		_px(img, nx, ny, nail)
		_px(img, nx, ny - 1, lip)


# Coursed masonry: two 8px courses of bricks, alternate rows offset by half a
# brick, mortar cut between them. Bricks are individually toned so a large wall
# does not read as one grey field.
static func _bricks(img: Image, salt: int) -> void:
	var base: Color = Constants.side_color(Constants.T_STONE_BRICK)
	var mortar: Color = _shift(base, -0.30)
	var highlight: Color = _shift(base, 0.14)
	var tone: Array[Color] = [_shift(base, 0.08), base, _shift(base, -0.09), _shift(base, 0.04)]
	const BRICK_W := 8
	for row in 2:
		var y0: int = row * 8
		# Half-brick stagger on the lower course, and i starts at -1 so the brick
		# running off the left edge is drawn as a half brick at x 0.
		var offset: int = 0 if row == 0 else BRICK_W / 2
		for i in range(-1, 3):
			var bx: int = i * BRICK_W + offset
			var c: Color = tone[_rnd(i + 1, row * 4 + salt, 59, 0, tone.size() - 1)]
			# Body, then a lit top edge and a shaded underside per course.
			for y in range(y0, y0 + 8):
				for x in range(bx, bx + BRICK_W):
					_px(img, x, y, c if y < y0 + 6 else _shift(c, -0.12))
			_fill_rect(img, bx, y0, bx + BRICK_W - 1, y0, highlight)
		# Bed joint across the whole course, then the vertical joint last so it
		# wins over the brick body where the two cross.
		_fill_rect(img, 0, y0 + 7, TILE - 1, y0 + 7, mortar)
		var joint: int = offset + BRICK_W - 1
		_fill_rect(img, joint, y0, joint, y0 + 6, mortar)
	# A little grit so the mortar is not a perfect line.
	for i in 10:
		_px(img, _rnd(i, salt, 60, 0, TILE - 1), _rnd(i, salt, 61, 0, TILE - 1),
			_shift(base, -0.18))


# ============================================================
#	Class helpers
# ============================================================

static func _is_ore(tile: int) -> bool:
	if tile >= Constants.T_COPPER and tile <= Constants.T_OBSIDIAN:
		return true
	return tile >= Constants.T_COPPER_EXPOSED and tile <= Constants.T_OBSIDIAN_EXPOSED


static func _buried_ore(tile: int) -> int:
	match tile:
		Constants.T_COPPER, Constants.T_COPPER_EXPOSED: return Constants.T_COPPER
		Constants.T_IRON, Constants.T_IRON_EXPOSED: return Constants.T_IRON
		Constants.T_GOLD, Constants.T_GOLD_EXPOSED: return Constants.T_GOLD
		Constants.T_CRYSTAL, Constants.T_CRYSTAL_EXPOSED: return Constants.T_CRYSTAL
		Constants.T_OBSIDIAN, Constants.T_OBSIDIAN_EXPOSED: return Constants.T_OBSIDIAN
	return Constants.T_DARK_STONE


# ============================================================
#	Pixel helpers
# ============================================================

static func _hash01(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393) ^ (y * 668265263) ^ (salt * 1274126177)
	h = (h ^ (h >> 13)) * 1103515245
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0


static func _rnd(a: int, b: int, salt: int, lo: int, hi: int) -> int:
	var span := hi - lo + 1
	return clampi(lo + int(_hash01(a, b, salt) * float(span)), lo, hi)


# Lighten (positive) or darken (negative) a colour by a fraction, keeping alpha.
static func _shift(c: Color, amount: float) -> Color:
	if amount >= 0.0:
		return c.lightened(amount)
	return c.darkened(-amount)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= TILE or y >= TILE:
		return
	# Blend a translucent mark over whatever is already there instead of
	# replacing it, so the holes punched in foliage stay holes.
	var under := img.get_pixel(x, y)
	if c.a < 1.0:
		c = Color(c.r, c.g, c.b, c.a * (1.0 - under.a) + under.a)
	img.set_pixel(x, y, c)


static func _fill_rect(img: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	# Opaque fill: skip the per-pixel blend and bounds check in _px; callers
	# pass valid rects inside the tile, so direct set_pixel is safe and much faster.
	if c.a >= 1.0:
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				img.set_pixel(x, y, c)
	else:
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				_px(img, x, y, c)


# Filled square blob, clamped to the tile.
static func _blob(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	_fill_rect(img, cx - r, cy - r, cx + r, cy + r, c)


static func _line(img: Image, x: int, y: int, steps: int, dx: int, dy: int, c: Color) -> void:
	for i in steps:
		_px(img, x + dx * i, y + dy * i, c)


# Random walk that thins out as it goes, so it reads as a fracture rather than
# a scribble.
static func _crack(img: Image, x: int, y: int, steps: int, salt: int, c: Color) -> void:
	var cx := x
	var cy := y
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1),
	]
	var dir: int = _rnd(x, y, salt, 0, 3)
	for i in steps:
		_px(img, cx, cy, c)
		if _rnd(cx, cy, salt + i, 0, 5) == 0:
			dir = _rnd(cx, cy, salt + i, 0, 3)
		var d: Vector2i = dirs[dir]
		cx += d.x
		cy += d.y

