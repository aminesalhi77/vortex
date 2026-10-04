class_name BossHealth
extends Health
## Health for bosses and boss parts. Before the normal defense math it applies:
## the class multipliers from bosses.json (counter-class design), the player's
## Weakness (Indebted...), a guard (frontal block), a shield (takes x%), and
## invulnerability (phase roars, burrowed, untargetable). Owner may veto hits.

var owner_node: Node2D = null
var class_mult: Dictionary = {}
var damage_mult: float = 1.0     # boss-side: >1 = takes more (heart open, bareheaded...)
var shield: float = 1.0          # 0.1 = takes 10% (The Mouth while its Watchers live)
var guard_front: float = 0.0     # 0.8 = blocks 80% of frontal physical hits
var guard_reflect: float = 0.0
var locked: bool = false         # untargetable / roaring
var last_class: String = ""
## element of damage a BossPart passes on to its boss (already multiplied once).
const FORWARD := "_forward"


static func class_of(info: DamageInfo) -> String:
	if info.source != null and is_instance_valid(info.source) and info.source is Minion:
		return "summoner"
	if info.weapon_id != "":
		var w: Dictionary = WeaponCatalog.get_weapon(info.weapon_id)
		if not w.is_empty():
			return String(w.get("class", ""))
	return ""


func take_damage(info: DamageInfo) -> int:
	if dead or locked or info.team == team:
		return 0
	if info.element == FORWARD:
		return super.take_damage(info)
	if owner_node != null and owner_node.has_method("allow_hit") and not bool(owner_node.call("allow_hit", info)):
		return 0
	var cls: String = class_of(info)
	last_class = cls
	var m: float = damage_mult * shield
	if class_mult.has(cls):
		m *= float(class_mult[cls])
	if info.element == "fire" and owner_node != null and "fire_mult" in owner_node:
		m *= float(owner_node.get("fire_mult"))
	m *= Bosses.player_outgoing_mult()
	if guard_front > 0.0 and cls != "mage" and owner_node != null and _frontal(info):
		var blocked: int = int(info.amount * guard_front)
		m *= (1.0 - guard_front)
		if guard_reflect > 0.0 and cls == "warrior":
			Bosses.reflect_to_player(int(blocked * guard_reflect), owner_node)
	var scaled := DamageInfo.make(maxi(int(roundf(info.amount * m)), 1), info.team, info.knockback, info.source)
	scaled.crit = info.crit
	scaled.element = info.element
	scaled.weapon_id = info.weapon_id
	scaled.dot = info.dot
	return super.take_damage(scaled)


func _frontal(info: DamageInfo) -> bool:
	var f: int = int(owner_node.get("facing")) if "facing" in owner_node else 1
	var from_x: float = owner_node.global_position.x
	if info.source != null and is_instance_valid(info.source) and info.source is Node2D:
		from_x = (info.source as Node2D).global_position.x
	var pc: Node2D = Combat.player_combat
	if info.source is PlayerAttack and pc != null:
		from_x = pc.global_position.x
	return signf(from_x - owner_node.global_position.x) == float(f)
