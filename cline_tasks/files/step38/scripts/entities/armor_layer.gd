class_name ArmorLayer
extends RefCounted

# ============================================================
#	ArmorLayer — dresses the rig's "armor" layer (task 38)
# ============================================================
# For each worn piece: pick its overlay (signature sets have their own, the rest
# share one per class+design), put it on the right bone(s), and give it a
# ShaderMaterial with armor_palette.gdshader tinted by the piece's icon_color
# and icon_accent. Legs and feet go on both the back and the front bone; the
# back one is shaded darker.
#
# The 45 base ore armor pieces have no class set. They are drawn with the plain
# warrior design (warrior_0_*) in their own icon_color, so ore armor shows on
# the player too.

const SHADER_PATH := "res://assets/shaders/armor_palette.gdshader"
const OVERLAY_DIR := "res://assets/armor/overlays/"
const DEFAULT_ACCENT := Color("#d6a42a")
const BACK_SHADE := 0.72

# slot -> [[bone, top-left offset of the part relative to the bone]]
const PARTS := {
	"head": [["head", Vector2(-11, -17)]],
	"body": [["torso", Vector2(-11, -13)]],
	"legs": [["leg_back", Vector2(-6, 0)], ["leg_front", Vector2(-6, 0)]],
	"feet": [["foot_back", Vector2(-6, -3)], ["foot_front", Vector2(-6, -3)]],
}
const PART_FILE := {"head": "head", "body": "body", "legs": "leg", "feet": "foot"}

static var _shader: Shader = null
static var _tex_cache: Dictionary = {}


static func shader() -> Shader:
	if _shader == null and ResourceLoader.exists(SHADER_PATH):
		_shader = load(SHADER_PATH)
	return _shader


static func refresh(rig: CharacterRig, equipment: RefCounted) -> void:
	for slot: String in PARTS.keys():
		show_piece(rig, slot, str(equipment.call("get_item", slot)))


# The overlay texture path for a worn piece in a slot.
static func overlay_for(item_id: String, slot: String) -> String:
	if item_id.is_empty():
		return ""
	var set_id: String = ArmorSets.set_of_piece(item_id)
	if not set_id.is_empty():
		return ArmorSets.overlay_path(set_id, slot)
	return OVERLAY_DIR + "warrior_0_%s.png" % PART_FILE[slot]


static func show_piece(rig: CharacterRig, slot: String, item_id: String) -> void:
	var path: String = overlay_for(item_id, slot)
	var def: ItemDef = ItemRegistry.get_item(item_id) if not item_id.is_empty() else null
	for entry: Array in PARTS[slot]:
		var bone_name: String = entry[0]
		var spr: Sprite2D = rig.part("armor", bone_name)
		if spr == null:
			continue
		if path.is_empty() or def == null or not ResourceLoader.exists(path):
			spr.visible = false
			spr.texture = null
			continue
		spr.texture = _tex(path)
		spr.position = entry[1]
		spr.visible = true
		var mat := ShaderMaterial.new()
		mat.shader = shader()
		mat.set_shader_parameter("base_color", def.icon_color)
		var acc: String = str(def.raw.get("icon_accent", ""))
		mat.set_shader_parameter("accent_color", Color(acc) if not acc.is_empty() else DEFAULT_ACCENT)
		mat.set_shader_parameter("shade", BACK_SHADE if CharacterRig.BACK_BONES.has(bone_name) else 1.0)
		mat.set_shader_parameter("glow", 0.0)
		spr.material = mat


# 0..1 pulse on every worn overlay (signature abilities, Colossus, Pyre...).
static func set_glow(rig: CharacterRig, value: float) -> void:
	for spr: Sprite2D in rig.parts_in_layer("armor"):
		var mat: ShaderMaterial = spr.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("glow", value)


static func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]
