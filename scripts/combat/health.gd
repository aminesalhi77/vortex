class_name Health
extends Node
## Hit points for anything that can be hurt. Defense works like Terraria:
## damage - defense/2, minimum 1. Crits double the result.

signal damaged(info: DamageInfo, dealt: int)
signal healed(amount: int)
signal died(info: DamageInfo)

@export var max_hp: int = 100
@export var defense: int = 0
@export var invuln_time: float = 0.0
@export var team: int = DamageInfo.Team.ENEMY

var hp: int = 0
var dead: bool = false
## Set every frame by StatusEffects (bosses): damage taken multiplier and extra defense.
var incoming_mult: float = 1.0
var defense_bonus: int = 0
## Set every frame by Bosses from StatusEffects: healing multiplier (Rot Bloom, Forgotten = 0).
var heal_mult: float = 1.0
## Mounts pack: while the player rides, its MountController. absorb_hit(info)
## returning true means the mount took the hit: no damage, normal i-frames.
## Asked before the damage math, which is unchanged. null for everything else.
var absorber: Object = null
var _invuln_left: float = 0.0


func _ready() -> void:
	hp = max_hp


func _process(delta: float) -> void:
	if _invuln_left > 0.0:
		_invuln_left = maxf(_invuln_left - delta, 0.0)


func is_invulnerable() -> bool:
	return _invuln_left > 0.0


## Task 15e: i-frames granted from outside 11A (the player's dodge roll, via
## player.health). Shares the post-hit counter, so take_damage skips while they last.
func grant_iframes(seconds: float) -> void:
	_invuln_left = maxf(_invuln_left, seconds)


## Returns the damage actually dealt (0 = ignored).
func take_damage(info: DamageInfo) -> int:
	if dead or info.team == team or (_invuln_left > 0.0 and not info.dot):
		return 0
	if absorber != null and not info.dot and bool(absorber.call("absorb_hit", info)):
		_invuln_left = invuln_time
		return 0
	var amount: int = int(roundf(info.amount * incoming_mult))
	var dmg: int = maxi(amount - int(maxi(defense + defense_bonus, 0) * 0.5), 1)
	if info.crit:
		dmg *= 2
	hp = maxi(hp - dmg, 0)
	if not info.dot:
		_invuln_left = invuln_time
	damaged.emit(info, dmg)
	if hp == 0:
		dead = true
		died.emit(info)
	return dmg


func heal(amount: int) -> void:
	if dead or amount <= 0 or heal_mult <= 0.0:
		return
	if heal_mult != 1.0:
		amount = maxi(int(roundf(amount * heal_mult)), 1)
	var before: int = hp
	hp = mini(hp + amount, max_hp)
	if hp > before:
		healed.emit(hp - before)


func revive(invuln: float = 1.5) -> void:
	dead = false
	hp = max_hp
	_invuln_left = invuln
