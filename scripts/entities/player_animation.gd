class_name PlayerAnimation
extends RefCounted

const SpriteGen := preload("res://scripts/entities/player_sprite.gd")

const IDLE_CYCLE := 0.7
const WALK_CYCLE := 0.6

var _time: float = 0.0
var _dir: int = 0
var _frame: int = 0
var flipped: bool = false

func update(delta: float, facing: Vector2, moving: bool) -> void:
	SpriteGen.build()
	_dir = SpriteGen.dir_from_facing(facing)
	# A side-view character can only face left or right, so the node mirrors the
	# single right-facing set of frames instead of picking from eight.
	flipped = SpriteGen.is_flipped(facing)
	_time += delta
	if moving:
		var step: float = WALK_CYCLE / float(SpriteGen.WALK_FRAMES)
		_frame = SpriteGen.IDLE_FRAMES + (int(_time / step) % SpriteGen.WALK_FRAMES)
	else:
		_frame = int(_time / (IDLE_CYCLE * 0.5)) % SpriteGen.IDLE_FRAMES

func texture() -> Texture2D:
	return SpriteGen.frame(_dir, _frame)
