class_name ArmorLayer
extends RefCounted

# ============================================================
#	ArmorLayer v2 — armor drawn by the CharacterRig (task 15b, armor pack v2)
# ============================================================
# Replaces task 38's overlay version. Task 38 hung one 2D overlay per bone on
# task 37's placeholder rig; task 15's CharacterRig draws armor itself, as six
# index-map layers (ArmorHelmet, ArmorChest + both arm pieces, ArmorLegs,
# ArmorBoots) recoloured through palette slots 22-29, in every frame of every
# animation, fitted to every body (gender x build) and height.
#
# For each worn piece:
#   style   the set's class -> character_rig.json armor.class_style
#           (warrior plate, mage robe, ranger leather, summoner wraps).
#           The 45 base ore pieces have no set: plate.
#   art     armor/<style>_<chest|legs|boots>_<gender>_<build>, armor/helmet_<helm|hood|cowl|circlet>
#   colour  two 6-shade ramps (hue-shifted, dark -> light) from the item's
#           icon_color (main) and icon_accent (trim), so every one of the 120
#           sets keeps the colours of its icon.
#   hair    helm hides the hair, hood and cowl keep the back hair, circlet keeps all.
#
# Public API kept from task 38: refresh(rig, equipment), show_piece(rig, slot, id),
# set_glow(rig, value), overlay_for(id, slot) (the old overlay path, still used
# by the armor preview page).

const OVERLAY_DIR := "res://assets/armor/overlays/"
const DEFAULT_ACCENT := Color("#d6a42a")
const PIECE_OF_SLOT := {"head": "helmet", "body": "chest", "legs": "legs", "feet": "boots"}
const PART_FILE := {"head": "head", "body": "body", "legs": "leg", "feet": "foot"}
const GLOW_NODES: Array[String] = ["ArmorHelmet", "ArmorChest", "ArmorArmFront", "ArmorArmBack", "ArmorLegs", "ArmorBoots"]


static func refresh(rig: CharacterRig, equipment: RefCounted) -> void:
	if rig == null or equipment == null:
		return
	for slot: String in PIECE_OF_SLOT:
		show_piece(rig, slot, str(equipment.call("get_item", slot)))


# The class whose armour style a piece is drawn in.
static func class_of(item_id: String) -> String:
	var set_id: String = ArmorSets.set_of_piece(item_id)
	if not set_id.is_empty():
		return str(ArmorSets.get_set(set_id).get("class", "warrior"))
	var def: ItemDef = ItemRegistry.get_item(item_id)
	if def != null:
		for k: String in ["armor_class", "class"]:
			if def.raw.has(k):
				return str(def.raw[k])
	return "warrior"


static func style_for(item_id: String) -> String:
	var a: Dictionary = CharacterRig.rig_data().get("armor", {})
	return str((a.get("class_style", {}) as Dictionary).get(class_of(item_id), "plate"))


static func art_key(rig: CharacterRig, slot: String, style: String) -> String:
	var piece: String = PIECE_OF_SLOT.get(slot, "")
	if piece == "helmet":
		var a: Dictionary = CharacterRig.rig_data().get("armor", {})
		return "armor/helmet_%s" % str((a.get("helmets", {}) as Dictionary).get(style, "helm"))
	return "armor/%s_%s_%s" % [style, piece, rig.fit]


static func hair_mode_for(style: String) -> String:
	var a: Dictionary = CharacterRig.rig_data().get("armor", {})
	var helm: String = str((a.get("helmets", {}) as Dictionary).get(style, "helm"))
	return str((a.get("hair_mode", {}) as Dictionary).get(helm, "full"))


# [main ramp, accent ramp] for a piece (6 hex strings each, darkest first).
static func ramps_for(item_id: String) -> Array:
	var def: ItemDef = ItemRegistry.get_item(item_id)
	var main: Color = def.icon_color if def != null else Color("#8c8c9c")
	var acc_s: String = str(def.raw.get("icon_accent", "")) if def != null else ""
	var acc: Color = Color(acc_s) if not acc_s.is_empty() else DEFAULT_ACCENT
	return [ramp(main), ramp(acc)]


# The hue-shift ramp of docs/skills/character-customization.md: shadows lean
# blue, highlights lean yellow. Same rule as charsmith's cs_palette.ramp().
static func ramp(c: Color, n: int = 6) -> Array:
	var out: Array = []
	var mid: float = float(n - 1) * 0.5
	for i: int in n:
		var k: float = (float(i) - mid) / mid
		var target: float = 0.66 if k < 0.0 else 0.16
		var dh: float = target - c.h
		if dh > 0.5:
			dh -= 1.0
		elif dh < -0.5:
			dh += 1.0
		var h: float = fposmod(c.h + signf(dh) * minf(absf(dh), absf(k) * 11.0 / 360.0), 1.0)
		var s: float = clampf(c.s * (1.0 - absf(k) * 0.15), 0.0, 1.0)
		var v: float = clampf(c.v + k * 0.26, 0.06, 0.98)
		out.append("#" + Color.from_hsv(h, s, v).to_html(false))
	return out


static func show_piece(rig: CharacterRig, slot: String, item_id: String) -> void:
	if rig == null or not PIECE_OF_SLOT.has(slot):
		return
	var piece: String = PIECE_OF_SLOT[slot]
	var def: ItemDef = ItemRegistry.get_item(item_id) if not item_id.is_empty() else null
	if def == null:
		rig.set_armor_piece(piece, "", [], [])
		return
	var style: String = style_for(item_id)
	var r: Array = ramps_for(item_id)
	rig.set_armor_piece(piece, art_key(rig, slot, style), r[0], r[1],
		hair_mode_for(style) if piece == "helmet" else "full")


# 0..1 brightening of every worn armour layer (signature abilities, Colossus...).
static func set_glow(rig: CharacterRig, value: float) -> void:
	if rig == null:
		return
	var k: float = clampf(value, 0.0, 1.0)
	for n: String in GLOW_NODES:
		var s: Sprite2D = rig.layer_sprite(n)
		if s != null:
			s.self_modulate = Color(1, 1, 1).lerp(Color(1.6, 1.5, 1.25), k)


# Task 38's overlay path for a piece (kept for the HTML preview and old callers).
static func overlay_for(item_id: String, slot: String) -> String:
	if item_id.is_empty():
		return ""
	var set_id: String = ArmorSets.set_of_piece(item_id)
	if not set_id.is_empty():
		return ArmorSets.overlay_path(set_id, slot)
	return OVERLAY_DIR + "warrior_0_%s.png" % PART_FILE.get(slot, "body")
