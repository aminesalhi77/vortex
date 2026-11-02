class_name PlayerStatusOverlay
extends Node2D

# ============================================================
#	PlayerStatusOverlay — breath, flight and lava charm over the head
# ============================================================
# A child of the player named "StatusOverlay" (accessories pack). Draws, above
# the head and only while they matter:
#   breath     bubbles (one per 2 s of breath) while the head is underwater or
#              breath is refilling (StatsRuntime.breath_left / breath_max)
#   flight     a thin bar while worn wings have used part of their climb
#              (PlayerFlight.flight_left / flight_max)
#   lava charm a thin orange bar while the charm is below full
# Code-drawn rectangles in the UITheme colours, no textures.

const ABOVE := 52.0
const BUBBLE_SECONDS := 2.0
const BAR_W := 24.0
const BAR_H := 3.0
const COL_BUBBLE := Color(0.62, 0.85, 1.0)
const COL_BUBBLE_EMPTY := Color(0.62, 0.85, 1.0, 0.25)
const COL_FLIGHT := Color(0.95, 0.92, 0.65)
const COL_LAVA := Color(1.0, 0.5, 0.15)
const COL_BACK := Color(0.05, 0.04, 0.08, 0.7)


func _init() -> void:
	name = "StatusOverlay"
	z_index = 40


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var p: Node = get_parent()
	if p == null or not (p as Node2D).visible:
		return
	var y: float = -ABOVE
	var rt: Node = p.get_node_or_null("StatsRuntime")
	if rt != null:
		var bl: float = float(rt.get("breath_left"))
		var bm: float = float(rt.get("breath_max"))
		var ctx: Variant = rt.get("ctx")
		var under: bool = ctx is Dictionary and bool((ctx as Dictionary).get("head_in_water", false))
		if bm > 0.0 and (under or bl < bm - 0.01):
			var n: int = maxi(int(ceil(bm / BUBBLE_SECONDS)), 1)
			var full: int = int(ceil(bl / BUBBLE_SECONDS))
			var x0: float = -float(n) * 3.5
			for i in range(n):
				var c: Color = COL_BUBBLE if i < full else COL_BUBBLE_EMPTY
				draw_circle(Vector2(x0 + float(i) * 7.0 + 3.0, y), 2.6, c)
			y -= 8.0
		var lm: float = float(rt.get("lava_charm_max"))
		var ll: float = float(rt.get("lava_charm_left"))
		if lm > 0.0 and ll < lm - 0.01:
			_bar(y, ll / lm, COL_LAVA)
			y -= 6.0
	var fl: Node = p.get_node_or_null("PlayerFlight")
	if fl != null:
		var fm: float = float(fl.get("flight_max"))
		var fleft: float = float(fl.get("flight_left"))
		if fm > 0.0 and fleft < fm - 0.01:
			_bar(y, fleft / fm, COL_FLIGHT)


func _bar(y: float, k: float, col: Color) -> void:
	draw_rect(Rect2(-BAR_W * 0.5 - 1.0, y - 1.0, BAR_W + 2.0, BAR_H + 2.0), COL_BACK)
	draw_rect(Rect2(-BAR_W * 0.5, y, BAR_W * clampf(k, 0.0, 1.0), BAR_H), col)
