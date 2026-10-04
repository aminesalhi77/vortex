class_name BossHUD
extends CanvasLayer
## Boss bar (bottom centre: name, title, phase ticks, damage chip, phase name,
## ENRAGED, part bars), the summon warning line (tier colour, no name),
## subtitles of what the boss says, toasts (unlocks, "it stays cold..."),
## the player's status effects (left), the day clock, the victory banner and
## the Altar of Calling menu. Font, colours and frames come from UITheme.

const BAR_W := 520.0
const BAR_H := 14.0

var boss: Node2D = null
var _draw_node: Control
var _font: Font
var _chip: float = 1.0
var _shown: float = 0.0              # bar fade in/out
var _warn_text: String = ""
var _warn_col: Color = Color.WHITE
var _warn_t: float = 0.0
var _sub_name: String = ""
var _sub_text: String = ""
var _sub_col: Color = Color.WHITE
var _sub_t: float = 0.0
var _toasts: Array = []              # [{text, col, t, delay}]
var _victory_t: float = 0.0
var _victory_name: String = ""
var _victory_col: Color = Color.WHITE
var _status_hidden: bool = false
var _t: float = 0.0
var _altar: PanelContainer = null


func _ready() -> void:
	layer = 3
	_font = UITheme.font()
	_draw_node = Control.new()
	_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_node.draw.connect(_paint)
	add_child(_draw_node)


func start_fight(b: Node2D) -> void:
	boss = b
	_chip = 1.0
	_warn_t = minf(_warn_t, 0.6)


func end_fight() -> void:
	boss = null


func boss_dying() -> void:
	pass


func warning(text: String, col: Color) -> void:
	_warn_text = text
	_warn_col = col
	_warn_t = 4.5


func subtitle(who: String, line: String, col: Color) -> void:
	_sub_name = who
	_sub_text = line
	_sub_col = col
	_sub_t = 3.2 + line.length() * 0.04


func toast(text: String, col: Color = UITheme.GOLD_LIGHT, delay: float = 0.0) -> void:
	_toasts.append({"text": text, "col": col, "t": 4.0, "delay": delay})
	if _toasts.size() > 5:
		_toasts.pop_front()


func victory(name: String, col: Color) -> void:
	_victory_name = name
	_victory_col = col
	_victory_t = 4.5


func set_status_hidden(v: bool) -> void:
	_status_hidden = v


func _process(delta: float) -> void:
	_t += delta
	_warn_t = maxf(_warn_t - delta, 0.0)
	_sub_t = maxf(_sub_t - delta, 0.0)
	_victory_t = maxf(_victory_t - delta, 0.0)
	for i in range(_toasts.size() - 1, -1, -1):
		var e: Dictionary = _toasts[i]
		if float(e["delay"]) > 0.0:
			e["delay"] = float(e["delay"]) - delta
			continue
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0:
			_toasts.remove_at(i)
	if boss != null and not is_instance_valid(boss):
		boss = null
	_shown = move_toward(_shown, 1.0 if boss != null else 0.0, delta * 3.0)
	if choice_open():
		_choice_t -= delta
		if _choice_t <= 0.0:
			_choice_pick(-1)
	if boss != null:
		var h: Health = boss.get("health")
		var ratio: float = float(h.hp) / maxf(float(h.max_hp), 1.0)
		_chip = move_toward(_chip, ratio, delta * (0.35 if _chip - ratio < 0.2 else 0.8)) if _chip > ratio else ratio
	_draw_node.queue_redraw()


# ---------------------------------------------------------------- paint

func _text(pos: Vector2, s: String, col: Color, size: int, center: bool = false, outline: int = 4) -> void:
	var p: Vector2 = pos
	if center:
		p.x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	_draw_node.draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(UITheme.OUTLINE, col.a))
	_draw_node.draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _paint() -> void:
	var view: Vector2 = _draw_node.get_viewport_rect().size
	_paint_clock(view)
	if not _status_hidden:
		_paint_status(view)
	if _shown > 0.01 and boss != null:
		_paint_bar(view)
	if _warn_t > 0.0:
		var a: float = clampf(_warn_t / 0.8, 0.0, 1.0) * clampf((4.5 - _warn_t) / 0.4, 0.0, 1.0)
		var jit := Vector2.ZERO
		if _warn_col.r > 0.9 and _warn_col.g < 0.5:
			jit = Vector2(sin(_t * 47.0), cos(_t * 39.0)) * 1.2
		_text(Vector2(view.x * 0.5, view.y * 0.30) + jit, _warn_text, Color(_warn_col, a), 18, true, 6)
	if _sub_t > 0.0 and _sub_text != "":
		var a2: float = clampf(_sub_t / 0.6, 0.0, 1.0)
		var y: float = view.y - 168.0 if boss != null else view.y - 92.0
		var line: String = "%s:  \"%s\"" % [_sub_name, _sub_text]
		_text(Vector2(view.x * 0.5, y), line, Color(_sub_col.lerp(Color.WHITE, 0.35), a2), 12, true)
	var ty: float = view.y * 0.30 + 30.0
	for e: Dictionary in _toasts:
		if float(e["delay"]) > 0.0:
			continue
		var a3: float = clampf(float(e["t"]) / 0.6, 0.0, 1.0)
		_text(Vector2(view.x * 0.5, ty), String(e["text"]), Color(e["col"] as Color, a3), 12, true)
		ty += 18.0
	if _victory_t > 0.0:
		var a4: float = clampf(_victory_t / 0.8, 0.0, 1.0) * clampf((4.5 - _victory_t) / 0.3, 0.0, 1.0)
		_text(Vector2(view.x * 0.5, view.y * 0.24), _victory_name.to_upper(), Color(_victory_col, a4), 26, true, 6)
		_text(Vector2(view.x * 0.5, view.y * 0.24 + 26.0), "has been vanquished", Color(UITheme.GOLD_LIGHT, a4), 14, true)


func _paint_clock(view: Vector2) -> void:
	_text(Vector2(view.x * 0.5, 18.0), Bosses.clock_text(), Color(UITheme.TEXT_MUTED, 0.9), 10, true, 3)


func _paint_bar(view: Vector2) -> void:
	var a: float = _shown
	var h: Health = boss.get("health")
	var data: Dictionary = boss.get("data")
	var id: String = String(boss.get("id"))
	var col: Color = Bosses.tier_color(id)
	var ratio: float = float(h.hp) / maxf(float(h.max_hp), 1.0)
	var x0: float = (view.x - BAR_W) * 0.5
	var y0: float = view.y - 112.0
	var frame := Rect2(x0 - 4, y0 - 4, BAR_W + 8, BAR_H + 8)
	_draw_node.draw_rect(frame, Color(0.04, 0.03, 0.07, 0.85 * a))
	_draw_node.draw_rect(frame, Color(UITheme.GOLD_DARK, a), false, 2.0)
	_draw_node.draw_rect(Rect2(x0, y0, BAR_W, BAR_H), Color(0.12, 0.06, 0.08, a))
	_draw_node.draw_rect(Rect2(x0, y0, BAR_W * _chip, BAR_H), Color(1.0, 0.95, 0.8, 0.75 * a))
	var fill: Color = Color(0.86, 0.16, 0.2).lerp(col, 0.25)
	if bool(boss.get("enraged")):
		fill = Color(1.0, 0.25, 0.1).lerp(Color(1, 0.9, 0.3), 0.5 + 0.5 * sin(_t * 8.0))
	_draw_node.draw_rect(Rect2(x0, y0, BAR_W * ratio, BAR_H), Color(fill, a))
	_draw_node.draw_rect(Rect2(x0, y0, BAR_W * ratio, 3.0), Color(fill.lightened(0.4), a))
	if h.get("locked"):
		_draw_node.draw_rect(Rect2(x0, y0, BAR_W * ratio, BAR_H), Color(1, 1, 1, 0.25 * a))
	for r: Variant in data.get("phases", []):
		var lo: float = float((r as Array)[1])
		if lo > 0.0:
			var px: float = x0 + BAR_W * lo
			_draw_node.draw_rect(Rect2(px - 1, y0 - 3, 2, BAR_H + 6), Color(UITheme.GOLD_LIGHT, a))
	var title: String = "%s  —  %s" % [String(data.get("name", id)), String(data.get("title", ""))]
	_text(Vector2(view.x * 0.5, y0 - 10.0), title, Color(col.lerp(Color.WHITE, 0.3), a), 14, true)
	var ph: int = int(boss.get("phase"))
	var names: Array = data.get("phase_names", [])
	var pn: String = String(names[ph - 1]) if ph - 1 < names.size() else ""
	_text(Vector2(x0, y0 + BAR_H + 15.0), "Phase %s  %s" % [_roman(ph), pn], Color(UITheme.TEXT_MUTED, a), 10)
	var hp_txt: String = "%d / %d" % [h.hp, h.max_hp]
	var hs: float = _font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	_text(Vector2(x0 + BAR_W - hs, y0 + BAR_H + 15.0), hp_txt, Color(UITheme.TEXT, a), 10)
	if bool(boss.get("enraged")):
		_text(Vector2(view.x * 0.5, y0 + BAR_H + 15.0), "ENRAGED", Color(1.0, 0.35, 0.25, a * (0.6 + 0.4 * sin(_t * 6.0))), 11, true)
	# separately hittable parts (singers, Watchers, banner, anchors...)
	if boss.has_method("live_parts"):
		var parts: Array = boss.call("live_parts")
		var shown: int = 0
		var px0: float = x0
		for p: Variant in parts:
			var bp: BossPart = p
			if bp.max_hp < 150 or bp.max_hp > 50000 or bp.tag == "" or shown >= 4:
				continue
			var r2: float = float(bp.health.hp) / maxf(float(bp.health.max_hp), 1.0)
			var w: float = 120.0
			var py: float = y0 - 36.0
			_draw_node.draw_rect(Rect2(px0, py, w, 5), Color(0.1, 0.05, 0.08, 0.8 * a))
			_draw_node.draw_rect(Rect2(px0, py, w * r2, 5), Color(bp.tint if bp.tint != Color.WHITE else col, a))
			_text(Vector2(px0, py - 3.0), bp.tag.capitalize(), Color(UITheme.TEXT_MUTED, a), 9)
			px0 += w + 12.0
			shown += 1


func _roman(n: int) -> String:
	return ["", "I", "II", "III", "IV", "V"][clampi(n, 0, 5)]


func _paint_status(_view: Vector2) -> void:
	var st: StatusEffects = Bosses.status()
	if st == null:
		return
	var list: Array = st.hud_list()
	var x: float = 16.0
	var y: float = 96.0
	for e: Dictionary in list:
		var c: Color = e["color"]
		_draw_node.draw_rect(Rect2(x, y, 16, 16), Color(0.05, 0.04, 0.08, 0.85))
		_draw_node.draw_rect(Rect2(x + 2, y + 2, 12, 12), c)
		_draw_node.draw_rect(Rect2(x, y, 16, 16), UITheme.GOLD_DARK, false, 1.0)
		var lbl: String = String(e["label"])
		var stacks: int = int(e["stacks"])
		if int(e["max"]) > 1:
			lbl += "  %d/%d" % [stacks, int(e["max"])]
		var tl: float = float(e["t"])
		if tl < 900.0:
			lbl += "  %.0fs" % ceilf(tl)
		_text(Vector2(x + 22, y + 12), lbl, c.lerp(Color.WHITE, 0.4), 10, false, 3)
		y += 20.0


# ---------------------------------------------------------------- Altar of Calling

func open_altar() -> void:
	if _altar != null and is_instance_valid(_altar):
		_altar.queue_free()
		_altar = null
		return
	_altar = PanelContainer.new()
	_altar.add_theme_stylebox_override("panel", UITheme.box("panel"))
	_altar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_altar.add_child(v)
	v.add_child(UITheme.make_title("Altar of Calling", 18))
	var info := UITheme.make_label("Call a boss you have beaten. Once per day.", 11, UITheme.TEXT_MUTED)
	v.add_child(info)
	var list: Array = Bosses.altar_list()
	if list.is_empty():
		v.add_child(UITheme.make_label("No name answers yet. Beat a boss first.", 12, UITheme.TEXT))
	for id: String in list:
		var b := Button.new()
		UITheme.style_button(b, 12)
		b.text = "%s   (%s)" % [BossData.display_name(id), Bosses.altar_cost_text(id)]
		b.pressed.connect(_altar_pick.bind(id))
		v.add_child(b)
	var close := Button.new()
	UITheme.style_button(close, 12)
	close.text = "Close"
	close.pressed.connect(open_altar)
	v.add_child(close)
	add_child(_altar)
	_altar.position = (_draw_node.get_viewport_rect().size - _altar.get_combined_minimum_size()) * 0.5


func _altar_pick(id: String) -> void:
	var why: String = Bosses.altar_call(id)
	if why != "":
		toast(why, UITheme.BAD)
	if _altar != null:
		_altar.queue_free()
		_altar = null


func altar_open() -> bool:
	return (_altar != null and is_instance_valid(_altar)) or (_choice != null and is_instance_valid(_choice))


# ---------------------------------------------------------------- choice (the Trader's Final Offer)

var _choice: PanelContainer = null
var _choice_cb: Callable = Callable()
var _choice_t: float = 0.0


## Shows a small dialog with buttons; cb(index) is called once (-1 = timed out).
func choice(title: String, body: String, options: Array, cb: Callable, timeout: float = 10.0) -> void:
	close_choice()
	_choice_cb = cb
	_choice_t = timeout
	_choice = PanelContainer.new()
	_choice.add_theme_stylebox_override("panel", UITheme.box("panel"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_choice.add_child(v)
	v.add_child(UITheme.make_title(title, 16))
	var l := UITheme.make_label(body, 12, UITheme.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(320, 0)
	v.add_child(l)
	for i in options.size():
		var b := Button.new()
		UITheme.style_button(b, 12)
		b.text = String(options[i])
		b.pressed.connect(_choice_pick.bind(i))
		v.add_child(b)
	add_child(_choice)
	_choice.position = Vector2((_draw_node.get_viewport_rect().size.x - 340.0) * 0.5, _draw_node.get_viewport_rect().size.y * 0.36)


func _choice_pick(i: int) -> void:
	var cb: Callable = _choice_cb
	close_choice()
	if cb.is_valid():
		cb.call(i)


func close_choice() -> void:
	if _choice != null and is_instance_valid(_choice):
		_choice.queue_free()
	_choice = null
	_choice_cb = Callable()


func choice_open() -> bool:
	return _choice != null and is_instance_valid(_choice)
