class_name Wallet
extends RefCounted

## Wallet — copper/silver/gold coin math. All integer, no floats.
## 100 copper = 1 silver, 100 silver = 1 gold.

const COPPER_PER_SILVER := 100
const SILVER_PER_GOLD := 100
const COPPER_PER_GOLD := 10000

# Coin item ids
const COPPER_COIN := "copper_coin"
const SILVER_COIN := "silver_coin"
const GOLD_COIN := "gold_coin"

## Total copper value of all coin items in an inventory.
static func total(inventory: PlayerInventory) -> int:
	if inventory == null:
		return 0
	var c: int = inventory.count_item(COPPER_COIN)
	var s: int = inventory.count_item(SILVER_COIN)
	var g: int = inventory.count_item(GOLD_COIN)
	return c + s * COPPER_PER_SILVER + g * COPPER_PER_GOLD

## Format a copper amount as "Xg Ys Zc".
static func format(copper: int) -> String:
	var g: int = copper / COPPER_PER_GOLD
	var rem: int = copper % COPPER_PER_GOLD
	var s: int = rem / COPPER_PER_SILVER
	var c: int = rem % COPPER_PER_SILVER
	var parts: Array = []
	if g > 0:
		parts.append("%dg" % g)
	if s > 0 or g > 0:
		parts.append("%ds" % s)
	parts.append("%dc" % c)
	return " ".join(parts)

## Pay `copper` from inventory, making change. Returns true if paid.
## Removes fewest coins; gives change back as coin items.
static func pay(inventory: PlayerInventory, copper: int) -> bool:
	if inventory == null:
		return copper <= 0
	if copper <= 0:
		return true
	var have: int = total(inventory)
	if have < copper:
		return false
	var owed: int = copper
	var g: int = inventory.count_item(GOLD_COIN)
	var s: int = inventory.count_item(SILVER_COIN)
	var c: int = inventory.count_item(COPPER_COIN)
	# Pay largest coins first
	var pay_g: int = mini(g, owed / COPPER_PER_GOLD)
	owed -= pay_g * COPPER_PER_GOLD
	var pay_s: int = mini(s, owed / COPPER_PER_SILVER)
	owed -= pay_s * COPPER_PER_SILVER
	var pay_c: int = mini(c, owed)
	owed -= pay_c
	# If we can't cover the remainder exactly, break the next larger coin
	if owed > 0:
		if pay_c < c:
			pay_c += 1
			owed = COPPER_PER_SILVER - owed  # change due in copper
		elif pay_s < s:
			pay_s += 1
			owed = COPPER_PER_SILVER - owed  # change due in copper
			pay_c = 0
		elif pay_g < g:
			pay_g += 1
			owed = COPPER_PER_GOLD - owed  # change due in copper
			pay_s = 0
			pay_c = 0
		else:
			return false
	# Remove paid coins
	inventory.remove_item(GOLD_COIN, pay_g)
	inventory.remove_item(SILVER_COIN, pay_s)
	inventory.remove_item(COPPER_COIN, pay_c)
	# Give change
	if owed > 0:
		give(inventory, owed)
	return true

## Give `copper` to inventory, using largest coins first.
static func give(inventory: PlayerInventory, copper: int) -> void:
	if inventory == null or copper <= 0:
		return
	var g: int = copper / COPPER_PER_GOLD
	var rem: int = copper % COPPER_PER_GOLD
	var s: int = rem / COPPER_PER_SILVER
	var c: int = rem % COPPER_PER_SILVER
	if g > 0:
		inventory.add_item(GOLD_COIN, g)
	if s > 0:
		inventory.add_item(SILVER_COIN, s)
	if c > 0:
		inventory.add_item(COPPER_COIN, c)
