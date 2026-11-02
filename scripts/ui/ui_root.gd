extends Control

# ui_root: the HUD root Control. apply_ui_scale scales the parent CanvasLayer
# and resizes this node inversely so the UI keeps its screen size.
func apply_ui_scale(scale: float) -> void:
	var layer: CanvasLayer = get_parent() as CanvasLayer
	if layer == null:
		return
	layer.scale = Vector2(scale, scale)
	var vp: Vector2 = get_viewport_rect().size
	size = vp / scale
