class_name GuideTips
extends RefCounted

## Guide tips — Terraria's Guide gives progression-based advice.

static func get_tip() -> String:
	# No pickaxe?
	if not _has_pickaxe():
		return "You should craft a pickaxe. You'll need it to mine ore and go deeper."

	# No bosses defeated?
	if Bosses == null or not Bosses.is_defeated("buried_king"):
		return "Explore the caves to find the Buried King. Defeating him will wake the iron ore."

	# Buried King defeated, but not Choir?
	if not Bosses.is_defeated("choir"):
		return "The iron is awake. Delve deeper into the Stonebeds to find the Choir."

	# Choir defeated, but not Rotmother?
	if not Bosses.is_defeated("rotmother"):
		return "The Choir is silent. The Fungal Deeps await — look for Rotmother's bloom."

	# Rotmother defeated, but not Mouth's Keeper?
	if not Bosses.is_defeated("mouths_keeper"):
		return "Rotmother's threat is gone. The Ash Halls hold the Mouth's Keeper next."

	# Generic progression tip
	var depth: int = Town != null and int(Town.get_flag("max_depth", 0)) or 0
	if depth > 600:
		return "You've gone very deep. The Chronicler can translate what you find down there."
	if depth > 400:
		return "The Crystal Caverns glow with danger and treasure. Bring light."
	if depth > 200:
		return "You're getting deep. Keep your torches lit and your sword ready."

	return "Keep exploring. The Wells still hum beneath your feet."

static func _has_pickaxe() -> bool:
	if Bosses == null:
		return false
	var inv: PlayerInventory = Bosses.inventory()
	if inv == null:
		return false
	for id in ["copper_pickaxe", "iron_pickaxe", "gold_pickaxe", "sporesteel_pickaxe", "emberite_pickaxe", "vortexium_pickaxe"]:
		if inv.count_item(id) > 0:
			return true
	return false
