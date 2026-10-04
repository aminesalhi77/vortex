class_name DamageInfo
extends RefCounted
## One hit: how much, which team dealt it, knockback, crit, element, weapon.

enum Team { PLAYER, ENEMY, NEUTRAL }

var amount: int = 0
var team: int = Team.PLAYER
var knockback: Vector2 = Vector2.ZERO
var crit: bool = false
var element: String = ""
## Id of the weapon that dealt the hit ("" for contact damage, lava...).
## WeaponFX (task 12) uses it to play the weapon's own hit animation.
var weapon_id: String = ""
var source: Node = null
## Damage over time (burn, poison...): ignores and doesn't start i-frames.
var dot: bool = false


static func make(p_amount: int, p_team: int, p_knockback: Vector2 = Vector2.ZERO, p_source: Node = null) -> DamageInfo:
	var d := DamageInfo.new()
	d.amount = p_amount
	d.team = p_team
	d.knockback = p_knockback
	d.source = p_source
	return d
