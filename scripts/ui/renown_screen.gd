extends CanvasLayer

# Renown screen (task 16C): the current rank in large, the ladder of all 15
# ranks with their perks and boss seals, and where the Renown came from.
# [N] toggles it (InputBindings action "renown"), [Esc] closes it. It pauses the
# game while open and never opens on top of another paused screen.

const PANEL_W := 960.0
const PANEL_H := 590.0

var _renown: Node = null
var is_open: bool = false
var _root: Control
var _big_badge: TextureRect
var _name: Label
var _sub: Label
var _level: Label
var _bar: Bar
var _numbers: Label
var _hint: Label
var _total: Label
var _talents: Label
var _perks: Label
var _ladder: VBoxContainer
var _scroll: ScrollContainer
var _rows: Array[PanelContainer] = []
var _gate_rows: Array[Label] = []
var _sources: VBoxContainer


class Bar extends Control:
	var ratio: float = 0.0
	var fill: Color = Color.WHITE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(2.0), UITheme.OUTLINE)
		draw_rect(r, Color(UITheme.GOLD_DARK, 0.6))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), fill)
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), 2.0)), Color(1, 1, 1, 0.25))


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	_renown = get_node_or_null("/root/Renown")
	_build()
	_root.visible = false
	if _renown != null:
		_renown.connect("changed", _on_changed)


func _input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("renown")):
		close()
		get_viewport().set_input_as_handled()
	elif not is_open and event.is_action_pressed("renown"):
		if open():
			get_viewport().set_input_as_handled()


func open() -> bool:
	if _renown == null or get_tree().paused:
		return false
	is_open = true
	_root.visible = true
	get_tree().paused = true
	_refresh()
	_scroll_to_current.call_deferred()
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	get_tree().paused = false


func _on_changed() -> void:
	if is_open:
		_refresh()


# ============================================================
#	Build
# ============================================================

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(UITheme.OUTLINE, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.box("panel"))
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -PANEL_W * 0.5
	panel.offset_right = PANEL_W * 0.5
	panel.offset_top = -PANEL_H * 0.5
	panel.offset_bottom = PANEL_H * 0.5
	panel.name = "Panel"
	_root.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(UITheme.make_title("Renown", 22))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	body.add_child(_build_left())
	body.add_child(_build_ladder())

	column.add_child(HSeparator.new())
	column.add_child(UITheme.make_label("Where your Renown came from", 13, UITheme.GOLD))
	_sources = VBoxContainer.new()
	_sources.add_theme_constant_override("separation", 2)
	column.add_child(_sources)

	var footer := UITheme.make_label("[N] or [Esc] to close", 11, UITheme.TEXT_MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(footer)


func _build_left() -> Control:
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300.0, 0.0)
	left.add_theme_constant_override("separation", 4)
	_big_badge = _texture(96.0)
	_big_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(_big_badge)
	_name = _centered(UITheme.make_label("", 26, UITheme.GOLD_LIGHT))
	left.add_child(_name)
	_sub = _centered(UITheme.make_label("", 13, UITheme.TEXT_MUTED))
	left.add_child(_sub)
	_level = _centered(UITheme.make_label("", 15, UITheme.TEXT))
	left.add_child(_level)
	_bar = Bar.new()
	_bar.custom_minimum_size = Vector2(280.0, 12.0)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(_bar)
	_numbers = _centered(UITheme.make_label("", 12, UITheme.TEXT_MUTED))
	left.add_child(_numbers)
	_hint = _centered(UITheme.make_label("", 12, UITheme.GOLD))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(290.0, 0.0)
	left.add_child(_hint)
	left.add_child(HSeparator.new())
	_total = UITheme.make_label("", 13, UITheme.TEXT)
	left.add_child(_total)
	_talents = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	_talents.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_talents.custom_minimum_size = Vector2(290.0, 0.0)
	left.add_child(_talents)
	left.add_child(UITheme.make_label("Rank perks so far", 12, UITheme.GOLD))
	_perks = UITheme.make_label("", 12, UITheme.GOOD)
	_perks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_perks.custom_minimum_size = Vector2(290.0, 0.0)
	left.add_child(_perks)
	return left


func _build_ladder() -> Control:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(UITheme.make_label("The fifteen ranks", 13, UITheme.GOLD))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0.0, 330.0)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_scroll)
	_ladder = VBoxContainer.new()
	_ladder.add_theme_constant_override("separation", 3)
	_ladder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_ladder)
	if _renown == null:
		return right
	var ranks: Array = _renown.call("ranks")
	var caps: Array = (_renown.get("data") as Dictionary).get("caps", [])
	var per: int = int(_renown.call("levels_per_rank"))
	for i in ranks.size():
		_ladder.add_child(_make_row(i))
		var last_level: int = (i + 1) * per
		for g: Variant in caps:
			if int((g as Dictionary)["level"]) == last_level:
				var gl := UITheme.make_label("", 12, UITheme.BAD)
				gl.set_meta("gate", g)
				gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_ladder.add_child(gl)
				_gate_rows.append(gl)
	return right


func _make_row(i: int) -> PanelContainer:
	var r: Dictionary = _renown.call("rank", i)
	var per: int = int(_renown.call("levels_per_rank"))
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UITheme.box("slot", 4.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	row.add_child(h)
	var b := _texture(32.0)
	b.texture = _load_tex(str(_renown.call("badge_path", 32, i)))
	h.add_child(b)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var name_l := UITheme.make_label("%d. %s" % [i + 1, str(r.get("name", ""))], 14, UITheme.TEXT)
	v.add_child(name_l)
	var perk: String = _perk_text(r.get("perks", {}))
	var detail := UITheme.make_label("%s  -  levels %d-%d%s" % [
		str(r.get("material", "")), i * per + 1, (i + 1) * per, ("  -  " + perk) if not perk.is_empty() else ""], 11, UITheme.TEXT_MUTED)
	v.add_child(detail)
	var state := UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	h.add_child(state)
	row.set_meta("parts", {"badge": b, "name": name_l, "state": state})
	_rows.append(row)
	return row


func _texture(px: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return t


func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _load_tex(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _perk_text(perks: Dictionary) -> String:
	var hud: GDScript = load("res://scripts/ui/renown_hud.gd") as GDScript
	return str(hud.call("perk_text", perks))


func _fmt(n: int) -> String:
	var hud: GDScript = load("res://scripts/ui/renown_hud.gd") as GDScript
	return str(hud.call("fmt", n))


# ============================================================
#	Refresh
# ============================================================

func _refresh() -> void:
	if _renown == null:
		return
	var idx: int = int(_renown.call("rank_index"))
	var r: Dictionary = _renown.call("rank")
	var lvl: int = int(_renown.get("level"))
	var maxl: int = int(_renown.call("max_level"))
	var per: int = int(_renown.call("levels_per_rank"))
	_big_badge.texture = _load_tex(str(_renown.call("badge_path", 96, -1)))
	_name.text = str(r.get("name", ""))
	_sub.text = "%s rank  -  star %d of %d" % [str(r.get("material", "")), int(_renown.call("stars")), per]
	_level.text = "Level %d of %d" % [lvl, maxl]
	_bar.ratio = float(_renown.call("progress_ratio"))
	_bar.fill = Color(str(r.get("color", "#d2ad62")))
	_bar.queue_redraw()
	if lvl >= maxl:
		_numbers.text = "Highest rank reached"
	else:
		_numbers.text = "%s / %s to level %d" % [_fmt(int(floor(float(_renown.get("rp_in_level"))))), _fmt(int(_renown.call("rp_needed", lvl))), lvl + 1]
	var gate: Dictionary = _renown.call("current_gate")
	_hint.text = ("Your Renown is sealed: defeat %s to rise further." % str(gate.get("boss_name", ""))) if bool(_renown.call("is_capped")) else ""
	_total.text = "Total Renown: %s" % _fmt(int(floor(float(_renown.get("total_rp")))))
	_talents.text = "Talent points: %d  (spent in the class talent trees, coming later)" % int(_renown.get("talent_points"))
	var totals: Dictionary = {}
	for i in range(idx + 1):
		var p: Dictionary = (_renown.call("rank", i) as Dictionary).get("perks", {})
		for k: Variant in p.keys():
			totals[k] = float(totals.get(k, 0.0)) + float(p[k])
	_perks.text = _perk_text(totals) if not totals.is_empty() else "None yet: rank up to Bronze for your first perk."

	for i in _rows.size():
		var parts: Dictionary = _rows[i].get_meta("parts")
		var state: Label = parts["state"]
		var name_l: Label = parts["name"]
		var b: TextureRect = parts["badge"]
		if i == idx:
			_rows[i].add_theme_stylebox_override("panel", UITheme.box("slot_selected", 4.0))
			state.text = "Current"
			name_l.add_theme_color_override("font_color", UITheme.GOLD_LIGHT)
			b.modulate = Color.WHITE
		elif i < idx:
			_rows[i].add_theme_stylebox_override("panel", UITheme.box("slot", 4.0))
			state.text = "Reached"
			name_l.add_theme_color_override("font_color", UITheme.TEXT)
			b.modulate = Color.WHITE
		else:
			_rows[i].add_theme_stylebox_override("panel", UITheme.box("slot_empty", 4.0))
			state.text = "Locked"
			name_l.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			b.modulate = Color(1, 1, 1, 0.35)
	var bosses: Dictionary = _renown.get("bosses")
	for gl: Label in _gate_rows:
		var g: Dictionary = gl.get_meta("gate")
		if bosses.has(str(g["boss"])):
			gl.text = "Seal broken: %s defeated" % str(g["boss_name"])
			gl.add_theme_color_override("font_color", UITheme.GOOD)
		else:
			gl.text = "Sealed above level %d until %s falls" % [int(g["level"]), str(g["boss_name"])]
			gl.add_theme_color_override("font_color", UITheme.BAD)

	for c: Node in _sources.get_children():
		c.queue_free()
	var bd: Dictionary = _renown.call("source_breakdown")
	var top: float = 1.0
	for k: Variant in bd.keys():
		top = maxf(top, float(bd[k]))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 3)
	_sources.add_child(grid)
	for k: Variant in bd.keys():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var l := UITheme.make_label(str(k), 12, UITheme.TEXT)
		l.custom_minimum_size = Vector2(110.0, 0.0)
		h.add_child(l)
		var bar := Bar.new()
		bar.custom_minimum_size = Vector2(220.0, 8.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.ratio = float(bd[k]) / top
		bar.fill = UITheme.GOLD
		h.add_child(bar)
		var val := UITheme.make_label(_fmt(int(floor(float(bd[k])))), 12, UITheme.TEXT_MUTED)
		val.custom_minimum_size = Vector2(70.0, 0.0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(val)
		grid.add_child(h)


func _scroll_to_current() -> void:
	if _renown == null or _rows.is_empty():
		return
	var idx: int = clampi(int(_renown.call("rank_index")), 0, _rows.size() - 1)
	_scroll.ensure_control_visible(_rows[idx])
