class_name AccessorySpirit
extends Minion

# ============================================================
#	AccessorySpirit — a short-lived summon from an accessory trigger
# ============================================================
# The "summon" trigger action (bees from a hive pack, wisps, spirits, embers).
# A dash-mode Minion that lives LIFETIME seconds. It is NOT in the "minions"
# group, so it never counts against the weapon minion cap and PlayerAttack's
# summon never replaces it; it joins "accessory_summons" instead.
# Its hits carry weapon_id "acc:summon" (never proc accessories again).

const LIFETIME := 8.0
const KIND_COLORS := {"bee": Color(1.0, 0.82, 0.2), "wisp": Color(0.5, 0.95, 1.0),
	"spirit": Color(0.9, 0.9, 1.0), "ember": Color(1.0, 0.45, 0.15)}
const KIND_ELEMENTS := {"bee": "honey", "wisp": "light", "spirit": "void", "ember": "fire"}

var life: float = LIFETIME
var kind: String = "spirit"


func setup(p_kind: String, p_damage: int, p_owner: Node2D, p_slot: int) -> void:
	kind = p_kind
	damage = p_damage
	owner_pc = p_owner
	slot = p_slot
	mode = "dash"
	color = KIND_COLORS.get(p_kind, Color.WHITE)
	element = str(KIND_ELEMENTS.get(p_kind, ""))
	weapon_id = "acc:summon"
	attack_rate = 0.6


func _ready() -> void:
	z_index = 15
	z_as_relative = false
	add_to_group("accessory_summons")


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	super._physics_process(delta)
