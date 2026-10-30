class_name Trader
extends RefCounted

## Wandering Trader — visits at dawn, sells rare weapons, leaves at dusk.

const VISIT_CHANCE := 0.25
const NEEDS_HOUSED := 3
const LEAVES_HOUR := 9.0
const DAWN_HOUR := 6.0
const TRADER_PRICE_MULT := 1.25

# Boss tier unlocks by defeated bosses
const TIER_UNLOCKS: Array = [
	{ "boss": null, "tier": 2 },   # none → tier 2
	{ "boss": "buried_king", "tier": 3 },
	{ "boss": "choir", "tier": 4 },
	{ "boss": "rotmother", "tier": 5 },
	{ "boss": "mouths_keeper", "tier": 7 },
	{ "boss": "first_visitor", "tier": 9 },
]

static var _visited_today: bool = false
static var _trader_present: bool = false
static var _trader_day: int = -1
static var _trader_stock: Array = []

## Check if the trader should visit at dawn. Call once per in-game hour.
static func check_dawn_visit() -> bool:
	if Town == null or Bosses == null:
		return false
	# Only at dawn
	var hour: float = Bosses.hour()
	if hour < DAWN_HOUR or hour >= DAWN_HOUR + 1.0:
		_visited_today = false
		return false
	# Only once per day
	var day: int = int(Bosses.day) if Bosses.has_method("day") else 0
	if _visited_today and _trader_day == day:
		return false
	# Need ≥3 housed NPCs
	var housed: int = 0
	for id in Town.present.keys():
		var data: Dictionary = Town.get_npc(id)
		if data.has("house") and data["house"] != null:
			housed += 1
	if housed < NEEDS_HOUSED:
		return false
	# Roll 25% with RNG seeded by (world seed, day)
	var seed: int = 12345 ^ day
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	if rng.randf() < VISIT_CHANCE:
		_visited_today = true
		_trader_day = day
		_trader_present = true
		_roll_stock()
		return true
	return false

## Roll the trader's stock for this visit.
static func _roll_stock() -> void:
	_trader_stock = []
	# Determine unlocked tier
	var tier: int = _unlocked_tier()
	# 4 special weapons from loot/special_weapons.json
	var weapons: Array = _get_special_weapons(tier)
	for w in weapons:
		_trader_stock.append({ "item": w, "price": 0, "source": "weapon" })  # price computed later
	# 2 extras
	_trader_stock.append({ "item": "pet_egg_any", "price": 0, "source": "extra" })
	_trader_stock.append({ "item": "mount_any", "price": 0, "source": "extra" })

static func _unlocked_tier() -> int:
	var tier: int = 2
	if Bosses == null:
		return tier
	for unlock in TIER_UNLOCKS:
		var boss: String = str(unlock.get("boss", ""))
		var t: int = int(unlock.get("tier", 2))
		if boss.is_empty() or Bosses.is_defeated(boss):
			tier = t
	return tier

static func _get_special_weapons(tier: int) -> Array:
	var result: Array = []
	var path: String = "res://data/loot/special_weapons.json"
	if not FileAccess.file_exists(path):
		return result
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return result
	var weapons: Variant = parsed.get("weapons", [])
	if not (weapons is Array):
		return result
	var eligible: Array = []
	for w in weapons:
		if not (w is Dictionary):
			continue
		var source: String = str(w.get("source", ""))
		var w_tier: int = int(w.get("tier", 99))
		if (source == "chest" or source == "elite") and w_tier <= tier:
			eligible.append(w)
	# Pick 4 random weapons
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var count: int = mini(4, eligible.size())
	for i in range(count):
		var idx: int = rng.randi() % eligible.size()
		result.append(str(eligible[idx].get("id", "")))
		eligible.erase(idx)
	return result

## Get current stock items with prices (price = computed × 1.25, never happiness-affected).
static func get_stock() -> Array:
	var result: Array = []
	if not _trader_present:
		return result
	for entry in _trader_stock:
		var item_id: String = str(entry.get("item", ""))
		var base_price: int = _item_base_price(item_id)
		var price: int = maxi(1, round(base_price * TRADER_PRICE_MULT))
		result.append({ "item": item_id, "price": price })
	return result

static func _item_base_price(item_id: String) -> int:
	# Fallback prices for trader items
	var prices: Dictionary = {
		"pet_egg_any": 5000,
		"mount_any": 10000,
	}
	return prices.get(item_id, 1000)

## Check if the trader is currently present.
static func is_present() -> bool:
	return _trader_present

## The trader leaves at dusk (hour 9.0).
static func check_leave() -> void:
	if _trader_present and Bosses != null:
		var hour: float = Bosses.hour()
		if hour >= LEAVES_HOUR:
			_trader_present = false
			_trader_stock = []

## Counterfeit coin interaction: summon grinning_trader boss.
static func counterfeit_coin(trader_pos: Vector2) -> bool:
	if Bosses == null:
		return false
	Bosses.begin_summon("grinning_trader", "item", trader_pos)
	_trader_present = false
	Town.trader_ledger = true
	Town.town_changed.emit()
	return true
