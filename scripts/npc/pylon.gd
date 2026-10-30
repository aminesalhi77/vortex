class_name Pylon
extends RefCounted

## Pylon system — selling, placement, working condition, teleport.
## Pylon tile IDs: 163-171 (9 pylons), T_PYLON_WELL = 171.

# Biome → pylon tile id mapping
const BIOME_PYLON_TILE: Dictionary = {
	"verdant_hills": Constants.T_PYLON_VERDANT,
	"forest": Constants.T_PYLON_FOREST,
	"desert": Constants.T_PYLON_DESERT,
	"tundra": Constants.T_PYLON_TUNDRA,
	"caverns": Constants.T_PYLON_CAVERNS,
	"crystal": Constants.T_PYLON_CRYSTAL,
	"fungal": Constants.T_PYLON_FUNGAL,
	"ash": Constants.T_PYLON_ASH,
}

# Pylon tile id → biome name
const PYLON_TILE_BIOME: Dictionary = {
	Constants.T_PYLON_VERDANT: "verdant_hills",
	Constants.T_PYLON_FOREST: "forest",
	Constants.T_PYLON_DESERT: "desert",
	Constants.T_PYLON_TUNDRA: "tundra",
	Constants.T_PYLON_CAVERNS: "caverns",
	Constants.T_PYLON_CRYSTAL: "crystal",
	Constants.T_PYLON_FUNGAL: "fungal",
	Constants.T_PYLON_ASH: "ash",
	Constants.T_PYLON_WELL: "well",
}

const PYLON_PRICE := 1000  # 10 gold in copper
const CROWD_RADIUS_TILES := 60
const MIN_NPCS_FOR_PYLON := 2
const PYLON_MAX_MULT := 0.90

# Pylon price multiplier (never affected by happiness)
const TRADER_PRICE_MULT := 1.25

## Get the list of pylons an NPC should sell based on their happiness.
## Returns array of {item_id, price} entries, or empty array if none.
static func shop_entries_for_npc(npc_id: String) -> Array:
	if Town == null:
		return []
	var data: Dictionary = Town.get_npc(npc_id)
	var house: Variant = data.get("house", null)
	if not house or house == null:
		return []
	var mult: float = Happiness.get_multiplier(npc_id)
	if mult > PYLON_MAX_MULT:
		return []
	var house_x: int = int(house.x)
	var house_z: int = int(house.y)
	var world: WorldData = Combat.world if Combat != null else null
	if world == null:
		return []
	var biome: String = Happiness.biome_at(world, house_x, house_z)
	var tile_id: Variant = BIOME_PYLON_TILE.get(biome, null)
	if tile_id == null:
		return []
	var item_id: String = ItemRegistry.tile_to_item(int(tile_id))
	if item_id.is_empty():
		return []
	return [{ "item": item_id, "price": PYLON_PRICE }]

## Check if a biome pylon at the given position is working (≥2 housed NPCs within CROWD_RADIUS_TILES).
static func pylon_is_working(tile_id: int, px: int, pz: int) -> bool:
	if tile_id == Constants.T_PYLON_WELL:
		return true  # Well Pylon always works
	if Town == null:
		return false
	var nearby: int = 0
	for npc_id in Town.present.keys():
		var data: Dictionary = Town.get_npc(npc_id)
		var house: Variant = data.get("house", null)
		if not house or house == null:
			continue
		var hx: int = int(house.x)
		var hz: int = int(house.y)
		var dist: float = Vector2(float(px), float(pz)).distance_to(Vector2(float(hx), float(hz))) * float(Constants.TILE_W)
		if dist <= float(CROWD_RADIUS_TILES):
			nearby += 1
	return nearby >= MIN_NPCS_FOR_PYLON

## Check if a pylon can be placed at (x, z) in the given biome.
## Returns {ok: bool, reason: String}.
static func can_place_pylon(tile_id: int, x: int, z: int, world: WorldData) -> Dictionary:
	if Town == null:
		return { "ok": false, "reason": "No town data." }
	# Check biome match (non-Well pylons only)
	if tile_id != Constants.T_PYLON_WELL:
		var biome: String = Happiness.biome_at(world, x, z)
		var expected_tile: Variant = BIOME_PYLON_TILE.get(biome, null)
		if expected_tile != tile_id:
			return { "ok": false, "reason": "Wrong biome for this pylon." }
	# Check one of each kind per world
	for p in Town.pylons:
		if int(p.get("tile", -1)) == tile_id:
			return { "ok": false, "reason": "There is already a %s Pylon." % _pylon_name(tile_id) }
	return { "ok": true, "reason": "" }

## Place a pylon at (x, z). Returns {ok: bool, reason: String}.
static func place_pylon(tile_id: int, x: int, z: int, world: WorldData) -> Dictionary:
	var check: Dictionary = can_place_pylon(tile_id, x, z, world)
	if not bool(check.get("ok", false)):
		return check
	Town.pylons.append({ "id": tile_id, "tile": Vector2i(x, z), "biome": PYLON_TILE_BIOME.get(tile_id, "") })
	Town.town_changed.emit()
	return { "ok": true, "reason": "" }

## Get all placed pylons with working status.
static func get_pylons() -> Array:
	var result: Array = []
	if Town == null:
		return result
	for p in Town.pylons:
		var tile_id: int = int(p.get("id", 0))
		var tile: Variant = p.get("tile", null)
		if not (tile is Vector2i):
			continue
		var working: bool = pylon_is_working(tile_id, int(tile.x), int(tile.y))
		var biome: String = str(p.get("biome", ""))
		result.append({
			"id": tile_id,
			"tile": tile,
			"biome": biome,
			"working": working,
		})
	return result

## Get the pylon at a tile position, or null.
static func pylon_at(x: int, z: int) -> Variant:
	if Town == null:
		return null
	for p in Town.pylons:
		var tile: Variant = p.get("tile", null)
		if (tile is Vector2i) and int(tile.x) == x and int(tile.y) == z:
			return p
	return null

static func _pylon_name(tile_id: int) -> String:
	var names: Dictionary = {
		Constants.T_PYLON_VERDANT: "Verdant",
		Constants.T_PYLON_FOREST: "Forest",
		Constants.T_PYLON_DESERT: "Desert",
		Constants.T_PYLON_TUNDRA: "Tundra",
		Constants.T_PYLON_CAVERNS: "Caverns",
		Constants.T_PYLON_CRYSTAL: "Crystal",
		Constants.T_PYLON_FUNGAL: "Fungal",
		Constants.T_PYLON_ASH: "Ash",
		Constants.T_PYLON_WELL: "Well",
	}
	return names.get(tile_id, "Pylon")
