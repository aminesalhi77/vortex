class_name EnemySpriteFrames
extends RefCounted

# Structures pack: enemy animation frames (used by StructureGuards).
# Minimal stub: archetypes are registered by callers; nothing renders here yet.

const IDLE := "idle"
const WALK := "walk"
const ATTACK := "attack"
const HURT := "hurt"
const DIE := "die"

static var _frames: Dictionary = {}


static func has_enemy(id: String) -> bool:
	return _frames.has(id)


static func index() -> Dictionary:
	return _frames
