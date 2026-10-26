extends Control

# Renown on the HUD (task 16B): rank badge + title + stars + progress bar at the
# top centre, "+N Renown" popups that merge, a level-up flash, and a rank-up
# banner in the middle of the screen. Reads the Renown autoload; draws nothing
# if it is missing. Colours, fonts and frames come from UITheme.

const BLOCK_W := 236.0
const BAR_W := 180.0
const BAR_H := 8.0
const POPUP_LIFE := 1.4
const POPUP_MERGE := 0.5
const BANNER_TIME := 4.0
const SFX_LEVEL := "res://assets/audio/sfx/level_up_1.wav"
const SFX_RANK := "res://assets/audio/sfx/achievement_1.wav"
const STINGER_RANK := "res://assets/audio/music/discovery.ogg"

var _renown: Node = null
var _block: Control
var _badge: TextureRect
var _title: Label
var _numbers: Label
var _hint: Label
var _popups: Array[Dictionary] = []
var _flash: float = 0.0
var _banner: PanelContainer
var _banner_head: Label
var _banner_badge: TextureRect
var _banner_name: Label
var _banner_sub: Label
var _banner_perks: Label
var _banner_queue: Array[int] = []
var _banner_left: float = 0.0
var _player: AudioStreamPlayer
var _bar_rect: Rect2 = Rect2()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_renown = get_node_or_null("/root/Renown")
	_build()
	if _renown == null:
		visible = false
		return
	_renown.connect("rp_gained", _on_rp_gained)
	_renown.connect("level_up", _on_level_up)
	_renown.connect("rank_up", _on_rank_up)
	_renown.connect("changed", _refresh)
	_refresh()


func _build() -> void:
	_block = Control.new()
	_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Top-left, under the hotbar (Hotbar.ORIGIN + one slot), where Terraria
	# lists buffs. main.gd hides this HUD while the inventory sheet is open.
	_block.offset_left = Hotbar.ORIGIN.x
	_block.offset_right = Hotbar.ORIGIN.x + BLOCK_W
	_block.offset_top = Hotbar.ORIGIN.y + Hotbar.SLOT_SIZE + 14.0
	_block.offset_bottom = Hotbar.ORIGIN.y + Hotbar.SLOT_SIZE + 14.0 + 76.0
	add_child(_block)

	_badge = _make_texture(32.0)
	_badge.position = Vector2(0.0, 2.0)
	_block.add_child(_badge)

	_title = UITheme.make_label("", 15, UITheme.GOLD_LIGHT)
	_title.position = Vector2(40.0, -2.0)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block.add_child(_title)

	_numbers = UITheme.make_label("", 11, UITheme.TEXT_MUTED)
	_numbers.position = Vector2(40.0, 32.0)
	_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block.add_child(_numbers)

	_hint = UITheme.make_label("", 11, UITheme.GOLD)
	_hint.position = Vector2(0.0, 50.0)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block.add_child(_hint)

	_bar_rect = Rect2(40.0, 22.0, BAR_W, BAR_H)

	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", UITheme.box("panel"))
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.anchor_top = 0.3
	_banner.anchor_bottom = 0.3
	_banner.offset_left = -190.0
	_banner.offset_right = 190.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	_banner.add_child(col)
	_banner_head = UITheme.make_label("RANK UP", 13, UITheme.GOLD)
	_banner_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_banner_head)
	_banner_badge = _make_texture(96.0)
	_banner_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_banner_badge)
	_banner_name = UITheme.make_label("", 26, UITheme.GOLD_LIGHT)
	_banner_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_banner_name)
	_banner_sub = UITheme.make_label("", 12, UITheme.TEXT_MUTED)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_sub.custom_minimum_size = Vector2(340.0, 0.0)
	col.add_child(_banner_sub)
	_banner_perks = UITheme.make_label("", 13, UITheme.GOOD)
	_banner_perks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_banner_perks)

	_player = AudioStreamPlayer.new()
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("UI") >= 0:
		_player.bus = "UI"
	add_child(_player)


func _make_texture(px: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(px, px)
	t.size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func badge_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func fmt(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ============================================================
#	Updates
# ============================================================

func _refresh() -> void:
	if _renown == null:
		return
	var lvl: int = int(_renown.get("level"))
	var maxl: int = int(_renown.call("max_level"))
	_badge.texture = badge_texture(str(_renown.call("badge_path", 32, -1)))
	_title.text = str(_renown.call("title"))
	if lvl >= maxl:
		_numbers.text = "Level %d  -  max" % lvl
	else:
		_numbers.text = "Level %d  -  %s / %s" % [
			lvl, fmt(int(floor(float(_renown.get("rp_in_level"))))), fmt(int(_renown.call("rp_needed", lvl)))]
	if bool(_renown.call("is_capped")):
		var gate: Dictionary = _renown.call("current_gate")
		_hint.text = "Defeat %s to rise further" % str(gate.get("boss_name", "the next guardian"))
	else:
		_hint.text = ""
	queue_redraw()


func _on_rp_gained(amount: float, _source: String, _detail: String) -> void:
	if not _popups.is_empty() and not (_popups[-1] as Dictionary).has("level") and float(_popups[-1]["age"]) < POPUP_MERGE:
		var last: Dictionary = _popups[-1]
		last["amount"] = float(last["amount"]) + amount
		last["age"] = 0.0
		(last["label"] as Label).text = _popup_text(float(last["amount"]))
		return
	_push_up(false)
	var l := UITheme.make_label(_popup_text(amount), 12, UITheme.GOLD_LIGHT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(_bar_rect.end.x + 8.0, _bar_rect.position.y - 10.0)
	_block.add_child(l)
	_popups.append({"label": l, "amount": amount, "age": 0.0})


# Older popups of the same kind step up so a new one never lands on top of them.
func _push_up(level_kind: bool) -> void:
	for p: Dictionary in _popups:
		if p.has("level") == level_kind:
			(p["label"] as Label).position.y -= 15.0


func _popup_text(amount: float) -> String:
	if amount < 1.0:
		return "+%.1f Renown" % amount
	return "+%s Renown" % fmt(int(round(amount)))


func _on_level_up(new_level: int) -> void:
	_flash = 0.6
	_push_up(true)
	var l := UITheme.make_label("Level %d!" % new_level, 16, UITheme.GOLD)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(_bar_rect.end.x + 8.0, _bar_rect.position.y + 10.0)
	_block.add_child(l)
	_popups.append({"label": l, "amount": 0.0, "age": 0.0, "level": true})
	# _play(SFX_LEVEL)  # Muted per user request


func _on_rank_up(new_rank: int) -> void:
	# Shown on the next frame, so every rank-up from the same gain lands in one banner.
	_banner_queue.append(new_rank)


func _show_next_banner() -> void:
	if _banner_queue.is_empty() or _renown == null:
		_banner.visible = false
		return
	# Several rank-ups in one gain (a boss kill) collapse into one banner for the
	# highest rank, listing every perk gained on the way.
	var gained: Dictionary = {}
	var idx: int = 0
	var count: int = 0
	while not _banner_queue.is_empty():
		idx = _banner_queue.pop_front()
		count += 1
		var step: Dictionary = (_renown.call("rank", idx) as Dictionary).get("perks", {})
		for key: Variant in step.keys():
			gained[key] = float(gained.get(key, 0.0)) + float(step[key])
	var r: Dictionary = _renown.call("rank", idx)
	_banner_head.text = "RANK UP" if count == 1 else "RANK UP  x%d" % count
	_banner_badge.texture = badge_texture(str(_renown.call("badge_path", 96, idx)))
	_banner_name.text = str(r.get("name", ""))
	_banner_sub.text = "%s rank  -  %s" % [str(r.get("material", "")), str(r.get("lore", ""))]
	_banner_perks.text = perk_text(gained)
	_banner.visible = true
	_banner.modulate = Color(1, 1, 1, 0)
	_banner_left = BANNER_TIME
	# _play(SFX_RANK)  # Muted per user request
	_play_stinger()


static func perk_text(perks: Dictionary) -> String:
	var parts: Array[String] = []
	for key: Variant in perks.keys():
		var v: float = float(perks[key])
		match str(key):
			"mining_speed": parts.append("+%d%% mining speed" % roundi(v * 100.0))
			"move_speed": parts.append("+%d%% move speed" % roundi(v * 100.0))
			"damage": parts.append("+%d%% damage" % roundi(v * 100.0))
			"max_life": parts.append("+%d max life" % roundi(v))
			"max_mana": parts.append("+%d max mana" % roundi(v))
			"defense": parts.append("+%d defense" % roundi(v))
			"reach": parts.append("+%d tile reach" % roundi(v))
			_: parts.append("+%s %s" % [str(v), str(key)])
	return ", ".join(parts)


func _play(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	_player.stream = stream
	_player.play()


func _play_stinger() -> void:
	if not ResourceLoader.exists(STINGER_RANK):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(STINGER_RANK) as AudioStream
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("Music") >= 0:
		p.bus = "Music"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _process(delta: float) -> void:
	if _renown == null:
		return
	var i: int = _popups.size() - 1
	while i >= 0:
		var pop: Dictionary = _popups[i]
		pop["age"] = float(pop["age"]) + delta
		var l: Label = pop["label"]
		var t: float = float(pop["age"]) / POPUP_LIFE
		l.position.y -= delta * 14.0
		l.modulate.a = clampf(1.6 - t * 1.6, 0.0, 1.0)
		if t >= 1.0:
			l.queue_free()
			_popups.remove_at(i)
		i -= 1
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		queue_redraw()
	if _banner.visible:
		_banner_left -= delta
		var shown: float = BANNER_TIME - _banner_left
		_banner.modulate.a = clampf(minf(shown * 4.0, _banner_left * 2.0), 0.0, 1.0)
		if _banner_left <= 0.0:
			_banner.visible = false
			_show_next_banner()
	elif not _banner_queue.is_empty():
		_show_next_banner()


func _draw() -> void:
	if _renown == null:
		return
	var origin: Vector2 = _block.position
	var bar := Rect2(origin + _bar_rect.position, _bar_rect.size)
	draw_rect(bar.grow(2.0), UITheme.OUTLINE)
	draw_rect(bar, Color(UITheme.GOLD_DARK, 0.6))
	var fill := Rect2(bar.position, Vector2(bar.size.x * float(_renown.call("progress_ratio")), bar.size.y))
	var col: Color = Color(str(_renown.call("rank").get("color", "#d2ad62")))
	if bool(_renown.call("is_capped")):
		col = UITheme.TEXT_MUTED
	draw_rect(fill, col.lerp(Color.WHITE, _flash / 0.6 * 0.8))
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, 2.0)), Color(1, 1, 1, 0.25))
	var stars: int = int(_renown.call("stars"))
	var per: int = int(_renown.call("levels_per_rank"))
	var title_w: float = _title.get_minimum_size().x
	for s in per:
		var c: Vector2 = origin + Vector2(40.0 + title_w + 10.0 + float(s) * 13.0, 9.0)
		_draw_star(c, 5.5, UITheme.GOLD if s < stars else Color(UITheme.TEXT_MUTED, 0.45))


func _draw_star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a: float = -PI * 0.5 + float(k) * PI / 5.0
		var rr: float = r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, UITheme.OUTLINE, 1.0)
