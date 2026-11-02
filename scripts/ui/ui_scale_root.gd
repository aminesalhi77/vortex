class_name UIScaleRoot
extends Control

# ============================================================
#	UIScaleRoot — the HUD's UI scale (brief E2, accessories pack)
# ============================================================
# The one child of main.gd's "HUD" CanvasLayer; every HUD control (hotbar,
# inventory sheet, crafting screen, combat HUD, renown block, pause menu, info
# HUD) lives under it. apply_ui_scale(s) sets the layer's scale to s and sizes
# this root to viewport / s, so anchored children (right edge, bottom corner)
# still land on the real screen edges, and every slot, font and gap grows or
# shrinks together. The value is UITheme.ui_scale() (persisted through
# InputBindings under "ui_scale"); the Interface settings slider calls
# apply_ui_scale on the "ui_scale_roots" group while it is dragged.

const GROUP := "ui_scale_roots"

var scale_value: float = 1.0


func _init() -> void:
	name = "UIRoot"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(GROUP)


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	apply_ui_scale(UITheme.ui_scale())


func apply_ui_scale(s: float) -> void:
	scale_value = clampf(s, UITheme.UI_SCALE_MIN, UITheme.UI_SCALE_MAX)
	var layer: Node = get_parent()
	if layer is CanvasLayer:
		(layer as CanvasLayer).scale = Vector2(scale_value, scale_value)
	_fit()


func _fit() -> void:
	var vp: Vector2 = get_viewport_rect().size
	position = Vector2.ZERO
	size = vp / scale_value
