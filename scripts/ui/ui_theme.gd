class_name UITheme
extends RefCounted

# ============================================================
#	Deep Well UI kit — one place for every colour, font and frame
# ============================================================
# Pixel-art 9-slice frames live in res://assets/ui/ (drawn at 2x, so one art
# pixel = 2 screen pixels). theme() builds a Godot Theme that styles every
# default control (Button, LineEdit, Label, PanelContainer, ScrollBar...) so a
# UI only has to set `theme = UITheme.theme()` on its root. The static helpers
# return the same frames for code that styles controls by hand.

const UI_DIR := "res://assets/ui/"
const FONT_PATH := "res://assets/fonts/PixelifySans.ttf"

const GOLD := Color("d2ad62")
const GOLD_LIGHT := Color("f6e0a0")
const GOLD_DARK := Color("5e4420")
const VIOLET := Color("8b5cf6")
const VIOLET_LIGHT := Color("d6c2ff")
const TEXT := Color("ece8f6")
const TEXT_MUTED := Color("8f8aa8")
const OUTLINE := Color("07070f")
const GOOD := Color("7ee08a")
const BAD := Color("ff6a6a")

# Item rarity colours by tier (1 = wood ... 9 = vortexium). Tier 0 = plain.
const TIER_COLORS := [
	Color("ece8f6"), Color("ece8f6"), Color("9ee6a0"), Color("8ab4ff"), Color("f6d070"),
	Color("7ae8ff"), Color("b8f070"), Color("c49aff"), Color("ff9a5a"), Color("ff7ad8"),
]

# Texture margins of each frame, in SCREEN pixels (art margin x 2).
const MARGINS := {
	"panel": 16, "inset": 6, "slot": 8, "slot_hover": 8, "slot_selected": 8, "slot_empty": 8,
	"button": 6, "button_hover": 6, "button_pressed": 6, "button_disabled": 6,
	"tab": 6, "tab_active": 6, "tooltip": 8, "plate": 14, "bar_frame": 8,
	"bar_health": 8, "bar_mana": 8, "bar_stress": 8,
	"scroll_grabber": 4, "scroll_grabber_hover": 4, "scroll_track": 4,
}

static var _font: Font = null
static var _theme: Theme = null
static var _boxes: Dictionary = {}


static func font() -> Font:
	if _font != null:
		return _font
	if ResourceLoader.exists(FONT_PATH):
		var f: FontFile = load(FONT_PATH) as FontFile
		if f != null:
			# Pixel font: no smoothing, no subpixel drift, so glyphs stay crisp.
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.hinting = TextServer.HINTING_NONE
			f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			_font = f
	if _font == null:
		_font = ThemeDB.fallback_font
	return _font


# A 9-slice frame by name ("panel", "slot_selected", ...). `pad` adds content
# margin on top of the frame's own border. Falls back to a flat box if the
# texture is missing, so the game never crashes over a missing PNG.
static func box(name: String, pad: float = -1.0) -> StyleBox:
	var key := "%s|%s" % [name, pad]
	if _boxes.has(key):
		return _boxes[key]
	var path: String = UI_DIR + name + ".png"
	var m: float = float(MARGINS.get(name, 6))
	var content: float = m + 2.0 if pad < 0.0 else pad
	var sb: StyleBox
	if ResourceLoader.exists(path):
		var t := StyleBoxTexture.new()
		t.texture = load(path) as Texture2D
		t.texture_margin_left = m
		t.texture_margin_right = m
		t.texture_margin_top = m
		t.texture_margin_bottom = m
		t.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		t.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		sb = t
	else:
		var f := StyleBoxFlat.new()
		f.bg_color = Color(0.08, 0.08, 0.16, 0.95)
		f.border_color = GOLD
		f.set_border_width_all(2)
		sb = f
	sb.content_margin_left = content
	sb.content_margin_right = content
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	_boxes[key] = sb
	return sb


static func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier, 0, TIER_COLORS.size() - 1)]


static func style_label(l: Label, size: int, color: Color = TEXT, outline: int = 4) -> Label:
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", outline)
	return l


static func make_label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	return style_label(l, size, color)


# Gold-rimmed title plate with centred text, for panel headings.
static func make_title(text: String, size: int = 22) -> PanelContainer:
	var plate := PanelContainer.new()
	var sb: StyleBox = box("plate").duplicate()
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	plate.add_theme_stylebox_override("panel", sb)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := make_label(text, size, GOLD_LIGHT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(l)
	return plate


static func style_button(b: Button, size: int = 16) -> Button:
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", box("button"))
	b.add_theme_stylebox_override("hover", box("button_hover"))
	b.add_theme_stylebox_override("pressed", box("button_pressed"))
	b.add_theme_stylebox_override("hover_pressed", box("button_pressed"))
	b.add_theme_stylebox_override("disabled", box("button_disabled"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", GOLD_LIGHT)
	b.add_theme_color_override("font_pressed_color", VIOLET_LIGHT)
	b.add_theme_color_override("font_hover_pressed_color", VIOLET_LIGHT)
	b.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	b.add_theme_color_override("font_outline_color", OUTLINE)
	b.add_theme_constant_override("outline_size", 4)
	return b


# Toggle tabs (station tabs, quantity buttons): pressed = the active tab.
static func style_tab(b: Button, size: int = 14) -> Button:
	style_button(b, size)
	b.add_theme_stylebox_override("normal", box("tab"))
	b.add_theme_stylebox_override("hover", box("tab"))
	b.add_theme_stylebox_override("pressed", box("tab_active"))
	b.add_theme_stylebox_override("hover_pressed", box("tab_active"))
	return b


# Texture node for an item icon, pixel-perfect (no smoothing).
static func make_icon(item_id: String, px: float = 32.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = ItemRegistry.icon(item_id)
	r.custom_minimum_size = Vector2(px, px)
	r.size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# Theme for whole UIs: every default control gets the Deep Well look.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 16

	for type: String in ["Label", "Button", "CheckButton", "CheckBox", "LineEdit", "OptionButton", "RichTextLabel"]:
		t.set_color("font_outline_color", type, OUTLINE)
		t.set_constant("outline_size", type, 4)
	t.set_color("font_color", "Label", TEXT)

	t.set_stylebox("normal", "Button", box("button"))
	t.set_stylebox("hover", "Button", box("button_hover"))
	t.set_stylebox("pressed", "Button", box("tab_active"))
	t.set_stylebox("hover_pressed", "Button", box("tab_active"))
	t.set_stylebox("disabled", "Button", box("button_disabled"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD_LIGHT)
	t.set_color("font_pressed_color", "Button", VIOLET_LIGHT)
	t.set_color("font_hover_pressed_color", "Button", VIOLET_LIGHT)
	t.set_color("font_disabled_color", "Button", TEXT_MUTED)

	for type: String in ["CheckButton", "CheckBox"]:
		t.set_stylebox("normal", type, StyleBoxEmpty.new())
		t.set_stylebox("hover", type, StyleBoxEmpty.new())
		t.set_stylebox("pressed", type, StyleBoxEmpty.new())
		t.set_stylebox("hover_pressed", type, StyleBoxEmpty.new())
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, GOLD_LIGHT)
		t.set_color("font_pressed_color", type, GOLD_LIGHT)

	t.set_stylebox("normal", "LineEdit", box("inset", 8.0))
	t.set_stylebox("focus", "LineEdit", box("slot_hover", 8.0))
	t.set_stylebox("read_only", "LineEdit", box("inset", 8.0))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", GOLD_LIGHT)
	t.set_color("selection_color", "LineEdit", Color(VIOLET, 0.5))

	t.set_stylebox("panel", "PanelContainer", box("panel"))
	t.set_stylebox("panel", "Panel", box("panel"))
	t.set_stylebox("panel", "TooltipPanel", box("tooltip"))
	t.set_color("font_color", "TooltipLabel", TEXT)

	# ProgressBar: the recessed inset as the track, the violet mana bar art as
	# the fill. Nothing in the kit styled one, so every screen with a bar
	# hand-rolled a StyleBoxFlat (.clinerules forbids that).
	t.set_stylebox("background", "ProgressBar", box("inset", 0.0))
	t.set_stylebox("fill", "ProgressBar", box("bar_mana", 0.0))
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_color("font_outline_color", "ProgressBar", OUTLINE)
	t.set_constant("outline_size", "ProgressBar", 4)

	var line := StyleBoxLine.new()
	line.color = Color(GOLD_DARK, 0.9)
	line.thickness = 2
	line.vertical = true
	t.set_stylebox("separator", "VSeparator", line)
	var hline := StyleBoxLine.new()
	hline.color = Color(GOLD_DARK, 0.9)
	hline.thickness = 2
	t.set_stylebox("separator", "HSeparator", hline)

	for type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, box("scroll_track", 0.0))
		t.set_stylebox("grabber", type, box("scroll_grabber", 0.0))
		t.set_stylebox("grabber_highlight", type, box("scroll_grabber_hover", 0.0))
		t.set_stylebox("grabber_pressed", type, box("scroll_grabber_hover", 0.0))
	_theme = t
	return t
