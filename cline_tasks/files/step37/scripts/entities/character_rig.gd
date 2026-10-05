class_name CharacterRig
extends Node2D

# ============================================================
#	CharacterRig — the player as a layered, boned paper doll (task 37)
# ============================================================
# Geometry follows 15_character_creation.md: 48x72 frames on a 50x74 stride,
# origin at the FEET, bottom-centre, facing right (mirrored for left).
#
# Bones are Node2D pivots. Every visual part rides a bone, so anything attached
# to a bone — body parts, clothing, armor overlays, effects — follows all 13
# animations without per-frame art.
#
# Layer order, back to front (each a z band of 10, so parts can interleave
# inside a layer: back leg behind the torso, front leg in front of it):
#     body -> hair -> clothing -> armor -> held -> effects
#
# Task 38 fills the "armor" layer from PlayerEquipment. Task 39 drives the
# "effects" layer from ArmorEffects.visual_on().

signal anim_changed(anim: String)

const FRAME := Vector2i(48, 72)
const STRIDE := Vector2i(50, 74)
const LAYERS: Array[String] = ["body", "hair", "clothing", "armor", "held", "effects"]
const ANIMS: Array[String] = ["idle", "walk", "run", "jump", "fall", "land", "mine",
	"attack", "cast", "hurt", "die", "dash", "climb"]

# Bone rest positions, relative to the feet (the rig origin), facing right.
const BONES := {
	"torso": Vector2(0, -38), "head": Vector2(0, -52),
	"leg_back": Vector2(-2, -31), "leg_front": Vector2(1, -30),
	"foot_back": Vector2(-2, -10), "foot_front": Vector2(2, -9),
	"arm_back": Vector2(-3, -46), "arm_front": Vector2(3, -46), "hand": Vector2(7, -36),
}
# Draw order of the bones inside one layer (back to front).
const BONE_ORDER: Array[String] = ["arm_back", "leg_back", "foot_back", "torso", "leg_front",
	"foot_front", "head", "arm_front", "hand"]
const BACK_BONES: Array[String] = ["arm_back", "leg_back", "foot_back"]
const BACK_SHADE := 0.72

var anim: String = "idle"
var anim_time: float = 0.0
var facing_right: bool = true

var _bones: Dictionary = {}       # bone name -> Node2D
var _parts: Dictionary = {}       # "layer/bone" -> Sprite2D


func _init() -> void:
	name = "CharacterRig"
	for b: String in BONE_ORDER:
		var bone := Node2D.new()
		bone.name = b
		bone.position = BONES[b]
		add_child(bone)
		_bones[b] = bone


func bone(bone_name: String) -> Node2D:
	return _bones.get(bone_name, null)


func bone_names() -> Array:
	return BONE_ORDER.duplicate()


# z index for a part: layer band x 10 + the bone's place in the draw order.
static func z_for(layer: String, bone_name: String) -> int:
	return LAYERS.find(layer) * 10 + BONE_ORDER.find(bone_name)


# The Sprite2D for one layer on one bone, created on first use.
func part(layer: String, bone_name: String) -> Sprite2D:
	var key: String = "%s/%s" % [layer, bone_name]
	if _parts.has(key):
		return _parts[key]
	var b: Node2D = bone(bone_name)
	if b == null or not LAYERS.has(layer):
		return null
	var s := Sprite2D.new()
	s.name = "%s_%s" % [layer, bone_name]
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_as_relative = true
	s.z_index = z_for(layer, bone_name)
	b.add_child(s)
	_parts[key] = s
	return s


func parts_in_layer(layer: String) -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	for key: Variant in _parts.keys():
		if str(key).begins_with(layer + "/"):
			out.append(_parts[key])
	return out


func set_facing(right: bool) -> void:
	facing_right = right
	scale.x = 1.0 if right else -1.0


# ------------------------------------------------------------ animation

func play(next: String) -> void:
	if not ANIMS.has(next) or next == anim:
		return
	anim = next
	anim_time = 0.0
	anim_changed.emit(anim)


func update(delta: float) -> void:
	anim_time += delta
	apply_pose(pose(anim, anim_time))


func apply_pose(p: Dictionary) -> void:
	for b: String in BONE_ORDER:
		var node: Node2D = _bones[b]
		var d: Dictionary = p.get(b, {})
		node.position = BONES[b] + (d.get("off", Vector2.ZERO) as Vector2)
		node.rotation = float(d.get("rot", 0.0))


# Procedural poses for the 13 animations. Each returns bone -> {off, rot}.
# Hand-tuned to read at 48x72; replace with the 15 doc's keyed poses when the
# body sheet lands — the API (anim names, bones) stays the same.
static func pose(a: String, t: float) -> Dictionary:
	var p: Dictionary = {}
	match a:
		"idle":
			var br: float = sin(t * 2.4) * 0.6
			p["torso"] = {"off": Vector2(0, br)}
			p["head"] = {"off": Vector2(0, br)}
		"walk", "run":
			var speed: float = 9.0 if a == "walk" else 14.0
			var amp: float = 0.42 if a == "walk" else 0.62
			var s: float = sin(t * speed)
			var bob: float = absf(s) * (1.0 if a == "walk" else 2.0)
			p["leg_front"] = {"rot": s * amp}
			p["leg_back"] = {"rot": -s * amp}
			p["foot_front"] = {"off": Vector2(s * 4.0, -maxf(0.0, -s) * 2.0)}
			p["foot_back"] = {"off": Vector2(-s * 4.0, -maxf(0.0, s) * 2.0)}
			p["arm_front"] = {"rot": -s * amp * 0.8}
			p["arm_back"] = {"rot": s * amp * 0.8}
			p["torso"] = {"off": Vector2(1.0 if a == "run" else 0.0, -bob), "rot": 0.08 if a == "run" else 0.0}
			p["head"] = {"off": Vector2(1.0 if a == "run" else 0.0, -bob)}
		"jump":
			p["leg_front"] = {"rot": -0.5}
			p["leg_back"] = {"rot": 0.3}
			p["foot_front"] = {"off": Vector2(3, -4)}
			p["foot_back"] = {"off": Vector2(-2, -3)}
			p["arm_front"] = {"rot": -1.2}
			p["arm_back"] = {"rot": -0.9}
		"fall":
			p["leg_front"] = {"rot": 0.25}
			p["leg_back"] = {"rot": -0.2}
			p["arm_front"] = {"rot": -2.2}
			p["arm_back"] = {"rot": -2.0}
		"land":
			var k: float = clampf(1.0 - t * 5.0, 0.0, 1.0)
			p["torso"] = {"off": Vector2(0, 3.0 * k)}
			p["head"] = {"off": Vector2(0, 3.0 * k)}
			p["leg_front"] = {"rot": 0.3 * k}
			p["leg_back"] = {"rot": -0.3 * k}
		"mine", "attack":
			var sw: float = sin(t * (14.0 if a == "attack" else 10.0))
			p["arm_front"] = {"rot": -1.6 + sw * 1.4}
			p["hand"] = {"off": Vector2(sw * 3.0, -sw * 6.0)}
			p["torso"] = {"rot": sw * 0.08}
		"cast":
			p["arm_front"] = {"rot": -1.4}
			p["arm_back"] = {"rot": -1.1}
			p["head"] = {"off": Vector2(0, -0.5 * sin(t * 6.0))}
		"hurt":
			var k2: float = clampf(1.0 - t * 4.0, 0.0, 1.0)
			p["torso"] = {"off": Vector2(-2.0 * k2, 0), "rot": -0.18 * k2}
			p["head"] = {"off": Vector2(-3.0 * k2, 0), "rot": -0.25 * k2}
		"die":
			var k3: float = clampf(t * 2.0, 0.0, 1.0)
			for b: String in ["torso", "head", "arm_front", "arm_back"]:
				p[b] = {"rot": -1.45 * k3, "off": Vector2(-14.0 * k3, 26.0 * k3)}
		"dash":
			p["torso"] = {"rot": 0.3, "off": Vector2(2, 2)}
			p["head"] = {"off": Vector2(4, 3)}
			p["leg_back"] = {"rot": -0.9}
			p["leg_front"] = {"rot": 0.5}
			p["arm_back"] = {"rot": 1.2}
		"climb":
			var c: float = sin(t * 8.0)
			p["arm_front"] = {"rot": -2.6 + c * 0.4}
			p["arm_back"] = {"rot": -2.6 - c * 0.4}
			p["leg_front"] = {"rot": c * 0.4, "off": Vector2(0, -absf(c) * 2.0)}
			p["leg_back"] = {"rot": -c * 0.4}
	return p


# Maps the player's movement state to one of the 13 animations. Combat and
# mining set `action` ("attack", "cast", "mine", "hurt", "die", "dash") while it
# plays; movement fills in the rest.
static func pick_anim(on_floor: bool, velocity: Vector2, action: String = "", climbing: bool = false,
		just_landed: bool = false) -> String:
	if not action.is_empty():
		return action
	if climbing:
		return "climb"
	if not on_floor:
		return "jump" if velocity.y < 0.0 else "fall"
	if just_landed:
		return "land"
	var sp: float = absf(velocity.x)
	if sp > 150.0:
		return "run"
	if sp > 4.0:
		return "walk"
	return "idle"
