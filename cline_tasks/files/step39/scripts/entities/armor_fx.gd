class_name ArmorFx
extends Node2D

# ============================================================
#	ArmorFx — the visible part of visible-effect and NG+ sets (task 39)
# ============================================================
# Rides the rig's torso bone in the "effects" layer. PlayerArmor calls
# show_effect(visual_id, on) every frame with ArmorEffects.visual_id() and
# visual_on(ctx). Everything is drawn with _draw(), so no extra art is needed;
# swap any kind for a real particle scene later without touching the bonus logic.

const KINDS := {
	"nine_sigils": "orbit9", "nine_motes": "orbit9", "orbiting_pages": "orbit8",
	"constellation": "orbit5", "lost_minion_echoes": "echoes", "unspooling_letters": "trail",
	"back_eggs": "eggs", "ash_ring": "ring", "well_ring": "ring", "flame_crown": "crown",
	"colossus_plates": "plates", "shoulder_mushrooms": "mushrooms", "clock_face": "clock",
	"wind_trails": "trail", "minion_tethers": "tethers", "unseen": "none",
	"see_through": "none", "throat_mark": "none", "wounded_outline": "none",
}

var effect_id: String = ""
var on: bool = false
var color: Color = Color(1.0, 0.85, 0.35)
var _t: float = 0.0


func _ready() -> void:
	name = "ArmorFx"
	z_as_relative = true
	z_index = CharacterRig.z_for("effects", "torso")


func show_effect(id: String, active: bool) -> void:
	if id != effect_id or active != on:
		effect_id = id
		on = active
		queue_redraw()


func kind() -> String:
	return str(KINDS.get(effect_id, "none"))


func _process(delta: float) -> void:
	if on and kind() != "none":
		_t += delta
		queue_redraw()


func _draw() -> void:
	if not on:
		return
	var k: String = kind()
	match k:
		"orbit9", "orbit8", "orbit5":
			var n: int = int(k.substr(5))
			for i in n:
				var a: float = _t * 1.4 + TAU * float(i) / float(n)
				var p := Vector2(cos(a) * 15.0, sin(a) * 5.0 - 2.0)
				draw_circle(p, 1.4 if sin(a) > 0.0 else 1.0, color)
		"echoes":
			for i in 3:
				draw_rect(Rect2(Vector2(-18 - i * 5, -8), Vector2(6, 14)), Color(color, 0.18 - i * 0.05))
		"trail":
			for i in 5:
				draw_circle(Vector2(-10 - i * 4, 8 + sin(_t * 6.0 + i) * 2.0), 1.0, Color(color, 0.6 - i * 0.1))
		"eggs":
			for i in 3:
				draw_circle(Vector2(-9, -6 + i * 5), 2.2, Color(0.92, 0.88, 0.74))
		"ring":
			draw_arc(Vector2(0, 38), 22.0, 0.0, TAU, 32, Color(color, 0.5), 1.0)
		"crown":
			for i in 5:
				var x: float = -6.0 + i * 3.0
				draw_line(Vector2(x, -22), Vector2(x, -26 - 2.0 * sin(_t * 9.0 + i)), Color(1.0, 0.55, 0.15), 1.5)
		"plates":
			draw_rect(Rect2(Vector2(-12, -10), Vector2(24, 4)), Color(color, 0.35))
		"mushrooms":
			for x in [-9.0, 9.0]:
				draw_circle(Vector2(x, -12), 2.0, Color(0.85, 0.55, 0.3))
		"clock":
			draw_arc(Vector2(0, -32), 7.0, 0.0, TAU, 24, Color(color, 0.6), 1.0)
			draw_line(Vector2(0, -32), Vector2(0, -32) + Vector2.UP.rotated(_t * 3.0) * 5.0, color, 1.0)
		"tethers":
			draw_line(Vector2.ZERO, Vector2(24, 10), Color(color, 0.4), 1.0)
