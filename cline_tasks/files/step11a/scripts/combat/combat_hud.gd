extends Control
## Life hearts + mana stars (top-right, Terraria layout) and the death screen.
## main.gd adds this to the "HUD" CanvasLayer. Colours and font come from UITheme.

const HEART := [
	".##...##.",
	"####.####",
	"#########",
	"#########",
	".#######.",
	"..#####..",
	"...###...",
	"....#....",
]
const STAR := [
	"...#...",
	"..###..",
	"#######",
	".#####.",
	"..###..",
	".##.##.",
	"##...##",
]
const PX: float = 2.0
const HP_PER_HEART: int = 10
const MANA_PER_STAR: int = 20
const MARGIN: float = 14.0
const LIFE := Color(0.9, 0.16, 0.22)
const LIFE_EMPTY := Color(0.25, 0.1, 0.14)
const MANA := Color(0.42, 0.55, 1.0)
const MANA_EMPTY := Color(0.12, 0.13, 0.28)
const MANA_DENIED := Color(1.0, 0.3, 0.3)

var font: Font = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = UITheme.font()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var view: Vector2 = get_viewport_rect().size
	var pc: Node2D = Combat.player_combat
	if pc == null:
		return
	var h: Health = pc.get("health")
	if h == null:
		return
	var hearts: int = ceili(float(h.max_hp) / HP_PER_HEART)
	var step: float = 10.0 * PX
	var x0: float = view.x - MARGIN - hearts * step
	var y0: float = MARGIN + 14.0
	_text(Vector2(x0, y0 - 4.0), "Life %d / %d" % [h.hp, h.max_hp], UITheme.GOLD_LIGHT)
	for i in hearts:
		var frac: float = clampf(float(h.hp - i * HP_PER_HEART) / HP_PER_HEART, 0.0, 1.0)
		_icon(HEART, Vector2(x0 + i * step, y0), LIFE, LIFE_EMPTY, frac)
	var max_mana: int = int(pc.get("max_mana"))
	var mana: float = float(pc.get("mana"))
	var stars: int = ceili(float(max_mana) / MANA_PER_STAR)
	var denied: bool = float(pc.get("mana_denied")) > 0.0
	var sy: float = y0 + 9.0 * PX + 8.0
	var sx: float = view.x - MARGIN - stars * (8.0 * PX)
	for i in stars:
		var f: float = clampf((mana - i * MANA_PER_STAR) / MANA_PER_STAR, 0.0, 1.0)
		_icon(STAR, Vector2(sx + i * 8.0 * PX, sy), MANA_DENIED if denied else MANA, MANA_EMPTY, f)
	if bool(pc.get("dead")):
		_death_screen(view, float(pc.get("respawn_left")))


func _icon(rows: Array, pos: Vector2, fill: Color, empty: Color, frac: float) -> void:
	var hgt: int = rows.size()
	for y in hgt:
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				draw_rect(Rect2(pos + Vector2(x - 1, y - 1) * PX, Vector2(3.0, 3.0) * PX), UITheme.OUTLINE)
	var cut: float = hgt * (1.0 - frac)
	for y in hgt:
		var row: String = rows[y]
		for x in row.length():
			if row[x] != "#":
				continue
			var c: Color = fill if float(y) >= cut else empty
			if float(y) >= cut and y <= 2 and x >= 1 and x <= 2:
				c = c.lightened(0.45)
			draw_rect(Rect2(pos + Vector2(x, y) * PX, Vector2(PX, PX)), c)


func _text(pos: Vector2, s: String, col: Color, fsize: int = 12) -> void:
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, UITheme.OUTLINE)
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _death_screen(view: Vector2, left: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.0, 0.06, 0.6))
	var title := "The Silence takes you..."
	var ts: Vector2 = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
	_text(Vector2((view.x - ts.x) * 0.5, view.y * 0.45), title, UITheme.VIOLET_LIGHT, 28)
	var sub := "Returning in %d" % ceili(left)
	var ss: Vector2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	_text(Vector2((view.x - ss.x) * 0.5, view.y * 0.45 + 30.0), sub, UITheme.GOLD_LIGHT, 14)
