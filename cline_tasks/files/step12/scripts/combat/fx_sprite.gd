class_name FxSprite
extends Node2D
## Plays one horizontal sprite-sheet strip (the weapon animation sheets from
## the Vortex Armory). One-shot by default: frees itself after the last frame.

var tex: Texture2D = null
var frames: int = 1
var fps: float = 14.0
var loop: bool = false
var life: float = -1.0            # looping sheets: seconds before freeing (-1 = forever)
## Where the node's origin sits on the frame: "center", "left" (middle of the
## left edge: thrusts, muzzle flashes, beams) or "bottom" (ground slams).
var anchor: String = "center"
var stretch_x: float = 1.0        # beams: frame width -> beam length
var follow: Node2D = null         # keep the origin on this node (+ follow_offset)
var follow_offset: Vector2 = Vector2.ZERO
var follow_call: Callable         # or on whatever this returns (e.g. PlayerAttack.hand)

var _t: float = 0.0


static func make(p_tex: Texture2D, p_frames: int, p_fps: float, p_loop: bool = false) -> FxSprite:
	var f := FxSprite.new()
	f.tex = p_tex
	f.frames = maxi(p_frames, 1)
	f.fps = maxf(p_fps, 1.0)
	f.loop = p_loop
	return f


func duration() -> float:
	return float(frames) / fps


func _ready() -> void:
	if z_index == 0:
		z_index = 22
	z_as_relative = false
	_follow()


func _process(delta: float) -> void:
	_t += delta
	if loop:
		if life >= 0.0 and _t >= life:
			queue_free()
			return
	elif _t >= duration():
		queue_free()
		return
	_follow()
	queue_redraw()


func _follow() -> void:
	if follow_call.is_valid():
		global_position = follow_call.call()
	elif follow != null:
		if not is_instance_valid(follow):
			queue_free()
			return
		global_position = follow.global_position + follow_offset


func _draw() -> void:
	if tex == null:
		return
	var fw: float = float(tex.get_width()) / frames
	var fh: float = float(tex.get_height())
	var f: int = int(_t * fps)
	f = f % frames if loop else mini(f, frames - 1)
	var w: float = fw * stretch_x
	var pos: Vector2
	match anchor:
		"left":
			pos = Vector2(0.0, -fh * 0.5)
		"bottom":
			pos = Vector2(-w * 0.5, -fh)
		_:
			pos = Vector2(-w * 0.5, -fh * 0.5)
	draw_texture_rect_region(tex, Rect2(pos, Vector2(w, fh)), Rect2(f * fw, 0.0, fw, fh))
