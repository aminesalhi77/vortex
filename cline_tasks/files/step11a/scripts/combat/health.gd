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
var _invuln_left: float = 0.0


func _ready() -> void:
	hp = max_hp


func _process(delta: float) -> void:
	if _invuln_left > 0.0:
		_invuln_left = maxf(_invuln_left - delta, 0.0)


func is_invulnerable() -> bool:
	return _invuln_left > 0.0


## Returns the damage actually dealt (0 = ignored).
func take_damage(info: DamageInfo) -> int:
	if dead or info.team == team or _invuln_left > 0.0:
		return 0
	var dmg: int = maxi(info.amount - int(defense * 0.5), 1)
	if info.crit:
		dmg *= 2
	hp = maxi(hp - dmg, 0)
	_invuln_left = invuln_time
	damaged.emit(info, dmg)
	if hp == 0:
		dead = true
		died.emit(info)
	return dmg


func heal(amount: int) -> void:
	if dead or amount <= 0:
		return
	var before: int = hp
	hp = mini(hp + amount, max_hp)
	if hp > before:
		healed.emit(hp - before)


func revive(invuln: float = 1.5) -> void:
	dead = false
	hp = max_hp
	_invuln_left = invuln
