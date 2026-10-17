extends Node
## Task 14l: which biome the player is in, with hysteresis.
##
## Added by player.gd as a child named "BiomeTracker". Every physics step it
## reads WorldData.biome_at() at the player's body; a new biome must hold for
## HOLD seconds before `biome_changed` fires, so walking along a wobbling
## border never flickers music or backgrounds. `current` is the biome num
## (WorldGenConfig.BIOME_NONE until the first one settles).
##
## Listeners (hooks, all optional): music and background crossfades (SkyLayer
## and the audio bus, when they read it), the Renown "discover biome" award,
## the enemy spawner (it asks WorldData directly). Nothing here changes the
## world; it only reports.

signal biome_changed(old_id: String, new_id: String)

const HOLD := 1.0

var current: int = WorldGenConfig.BIOME_NONE
var _candidate: int = WorldGenConfig.BIOME_NONE
var _held: float = 0.0


func current_id() -> String:
	return BiomeData.id_of(current) if current != WorldGenConfig.BIOME_NONE else ""


# Called by the player each physics step with the biome at its body.
func observe(num: int, delta: float) -> void:
	if num == current:
		_candidate = current
		_held = 0.0
		return
	if num != _candidate:
		_candidate = num
		_held = 0.0
	_held += delta
	# The first biome of a session settles at once: there is nothing to fade from.
	if _held >= HOLD or current == WorldGenConfig.BIOME_NONE:
		var old := current_id()
		current = num
		_held = 0.0
		biome_changed.emit(old, current_id())
