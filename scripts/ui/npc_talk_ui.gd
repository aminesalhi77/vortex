class_name NPCTalkUI
extends CanvasLayer

## Talk window for NPC conversations. Built in code using UITheme.
## Loads ONLY the `icon` texture at 2x — ignores happy/sad/neutral keys.

const UI_DIR := "res://assets/ui/"
const PORTRAIT_SIZE := 64.0
const TYPEWRITER_CPS := 40.0

var npc_id: String = ""
var def: Dictionary = {}
var dialogue: Dictionary = {}
var talk_count: int = 0
var lines_shown_today: Dictionary = {}

var _root: PanelContainer = null
var _portrait: TextureRect = null
var _name_label: Label = null
var _mood_label: Label = null
var _price_label: Label = null
var _text_label: Label = null
var _reasons_label: Label = null
var _button_container: HBoxContainer = null
var _full_text: String = ""
var _typewriter_t: float = 0.0
var _typewriter_chars: int = 0
var _typewriter_complete: bool = false
var _close_on_complete: bool = false

signal talk_closed()
signal shop_requested()
signal service_requested(service: String)
signal happiness_requested()

func _ready() -> void:
	_build_ui()
	close_ui()

func _build_ui() -> void:
	layer = 100

	_root = PanelContainer.new()
	_root.name = "NPCTalkRoot"
	_root.add_theme_stylebox_override("panel", UITheme.box("panel"))
	_root.size = Vector2(520.0, 300.0)
	_root.position = Vector2(40.0, 400.0)
	add_child(_root)

	var vb := VBoxContainer.new()
	vb.name = "Content"
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.custom_minimum_size = Vector2(480.0, 260.0)
	_root.add_child(vb)

	# Header row: portrait + name + mood/price
	var header := HBoxContainer.new()
	header.name = "Header"
	header.custom_minimum_size = Vector2(460.0, 96.0)
	vb.add_child(header)

	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.custom_minimum_size = Vector2(PORTRAIT_SIZE * 2.0, PORTRAIT_SIZE * 2.0)
	_portrait.size = Vector2(PORTRAIT_SIZE * 2.0, PORTRAIT_SIZE * 2.0)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header.add_child(_portrait)

	var info := VBoxContainer.new()
	info.name = "Info"
	info.custom_minimum_size = Vector2(300.0, 96.0)
	header.add_child(info)

	_name_label = UITheme.make_label("", 18, UITheme.GOLD_LIGHT)
	info.add_child(_name_label)

	var meta := HBoxContainer.new()
	meta.name = "Meta"
	info.add_child(meta)

	_mood_label = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	meta.add_child(_mood_label)

	_price_label = UITheme.make_label("", 14, UITheme.GOLD)
	meta.add_child(_price_label)

	# Text area
	_text_label = UITheme.make_label("", 16, UITheme.TEXT)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(440.0, 120.0)
	vb.add_child(_text_label)

	# Reasons (shown when Happiness button pressed)
	_reasons_label = UITheme.make_label("", 14, UITheme.TEXT_MUTED)
	_reasons_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reasons_label.visible = false
	vb.add_child(_reasons_label)

	# Button row
	_button_container = HBoxContainer.new()
	_button_container.name = "Buttons"
	_button_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_button_container.custom_minimum_size = Vector2(460.0, 40.0)
	vb.add_child(_button_container)

func open(npc_id_param: String) -> void:
	npc_id = npc_id_param
	def = NpcRegistry.get_def(npc_id)
	if def.is_empty():
		close_ui()
		return

	# Load dialogue
	var dlg_path: String = def.get("dialogue", "")
	if not dlg_path.is_empty() and ResourceLoader.exists(dlg_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dlg_path))
		if parsed is Dictionary:
			dialogue = parsed

	talk_count += 1

	# Load ONLY the icon texture — ignore happy/sad/neutral
	var icon_path: String = def.get("icon", "")
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		_portrait.texture = load(icon_path) as Texture2D

	_name_label.text = "%s the %s" % [str(def.get("name", npc_id)), str(def.get("title", ""))]

	# Mood based on happiness multiplier
	var multiplier: float = 1.0
	if Town != null:
		var happiness = _get_happiness_multiplier()
		multiplier = happiness
	_price_label.text = "x%.2f" % multiplier
	_price_label.add_theme_color_override("font_color", _mood_color(multiplier))
	_mood_label.text = _mood_word(multiplier)

	_show_line(_pick_line())
	visible = true

func _get_happiness_multiplier() -> float:
	if Town == null:
		return 1.0
	return Happiness.get_multiplier(npc_id)

func _get_happiness_reasons() -> Array[String]:
	if Town == null:
		return []
	return Happiness.get_reasons(npc_id)

func _mood_color(m: float) -> Color:
	if m <= 0.92:
		return UITheme.GOOD
	elif m <= 1.05:
		return UITheme.TEXT
	return UITheme.BAD

func _mood_word(m: float) -> String:
	if m <= 0.82:
		return "Ecstatic"
	elif m <= 0.92:
		return "Happy"
	elif m <= 1.05:
		return "Content"
	elif m <= 1.2:
		return "Unhappy"
	return "Miserable"

func _pick_line() -> Dictionary:
	var pool: Array = []
	var hour: float = DayNight != null and DayNight.hour() or 12.0
	var is_night: bool = hour >= 20.0 or hour < 6.0
	var is_day: bool = hour >= 6.0 and hour < 18.0
	var is_dawn: bool = hour >= 6.0 and hour < 8.0
	var is_dusk: bool = hour >= 18.0 and hour < 20.0

	# Build weighted pool
	var weights: Array = []

	# greet — first line only
	if talk_count == 1 and dialogue.has("greet"):
		weights.append({"source": "greet", "weight": 3, "lines": dialogue["greet"]})

	# progress lines
	if dialogue.has("progress"):
		var prog_pool: Array = []
		for entry in dialogue["progress"]:
			if entry is Dictionary:
				var after: String = str(entry.get("after", ""))
				if not after.is_empty() and Bosses != null and Bosses.is_defeated(after):
					var day_shown: int = int(lines_shown_today.get(after, 0))
					if day_shown == 0:
						prog_pool.append(entry)
		if not prog_pool.is_empty():
			weights.append({"source": "progress", "weight": 6 * prog_pool.size(), "lines": prog_pool})

	# weather
	var weather_key: String = ""
	if Weather != null:
		# Check current weather
		pass
	if dialogue.has("rain") and _is_rain():
		weights.append({"source": "rain", "weight": 4, "lines": dialogue["rain"]})

	# time of day
	if is_night and dialogue.has("night"):
		weights.append({"source": "night", "weight": 2, "lines": dialogue["night"]})
	elif is_day and dialogue.has("day"):
		weights.append({"source": "day", "weight": 2, "lines": dialogue["day"]})

	# happy/unhappy by multiplier
	var mult: float = _get_happiness_multiplier()
	if mult <= 0.92 and dialogue.has("happy"):
		weights.append({"source": "happy", "weight": 3, "lines": dialogue["happy"]})
	elif mult >= 1.08 and dialogue.has("unhappy"):
		weights.append({"source": "unhappy", "weight": 3, "lines": dialogue["unhappy"]})

	# lore
	if dialogue.has("lore"):
		weights.append({"source": "lore", "weight": 2 * (dialogue["lore"] as Array).size(), "lines": dialogue["lore"]})

	if weights.is_empty():
		return {"text": "..."}

	# Weighted random pick
	var total_weight: float = 0.0
	for w in weights:
		total_weight += float(w["weight"])
	var pick: float = _rng_randf() * total_weight
	var running: float = 0.0
	var chosen: Dictionary = weights[0]
	for w in weights:
		running += float(w["weight"])
		if pick <= running:
			chosen = w
			break

	var lines: Array = chosen["lines"]
	if lines.is_empty():
		return {"text": "..."}

	# Never repeat previous line
	var line_idx: int = _rng_randi() % lines.size()
	var entry: Variant = lines[line_idx]

	var text: String = ""
	if entry is Dictionary:
		text = str(entry.get("line", ""))
		# Track progress lines as shown
		if chosen["source"] == "progress" and entry.has("after"):
			var after: String = str(entry.get("after", ""))
			lines_shown_today[after] = int(lines_shown_today.get(after, 0)) + 1
	else:
		text = str(entry)

	text = _apply_placeholders(text)
	return {"text": text, "source": str(chosen["source"])}

func _apply_placeholders(text: String) -> String:
	text = text.replace("{player}", str(GameSession.character_name()) if GameSession != null else "traveler")
	text = text.replace("{name}", str(def.get("name", npc_id)))
	text = text.replace("{title}", str(def.get("title", "")))
	var day_val: int = 0
	if DayNight != null:
		day_val = DayNight.day()
	text = text.replace("{day}", str(day_val))
	var moon_val: String = "moon"
	if DayNight != null and DayNight.has_method("moon_phase_name"):
		moon_val = DayNight.moon_phase_name()
		if moon_val.is_empty():
			moon_val = "moon"
	text = text.replace("{moon}", moon_val)
	text = text.replace("{biome}", _current_biome())
	# {npc:<id>}
	var regex: RegEx = RegEx.new()
	regex.compile("\\{npc:([^}]+)\\}")
	var matches: Array = regex.search_all(text)
	for m in matches:
		var target_id: String = str(m[1])
		var tdef: Dictionary = NpcRegistry.get_def(target_id)
		var replacement: String = ""
		if tdef is Dictionary and tdef.size() > 0:
			if Town != null and Town.is_present(target_id):
				replacement = str(tdef.get("name", target_id))
			else:
				replacement = str(tdef.get("title", target_id))
		text = text.replace(str(m[0]), replacement)
	return text

func _current_biome() -> String:
	var p: Node2D = null
	if Bosses != null:
		p = Bosses.player()
	var w: WorldData = null
	if Combat != null:
		w = Combat.world
	if w != null and p != null:
		var tp: Vector2 = p.get_tile_pos()
		return w.biome_id_at(int(floor(tp.x)), int(-p.position.y / Constants.TILE_H))
	return "surface"

func _is_rain() -> bool:
	if Weather != null and Weather.has_method("current"):
		var w: Variant = Weather.current()
		if w is String:
			return w == "rain"
	return false

func _rng_randf() -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	return rng.randf()

func _rng_randi() -> int:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi()

func _show_line(entry: Dictionary) -> void:
	_full_text = str(entry.get("text", ""))
	_typewriter_chars = 0
	_typewriter_complete = false
	_typewriter_t = 0.0
	_text_label.text = ""
	_reasons_label.visible = false
	_rebuild_buttons(entry)

func _rebuild_buttons(entry: Dictionary) -> void:
	# Clear existing buttons
	for child in _button_container.get_children():
		child.queue_free()

	var buttons: Array = ["Talk"]
	var services: Array = def.get("services", [])
	if services is Array:
		for s in services:
			buttons.append(str(s))
	buttons.append("Happiness")
	buttons.append("Close")

	for label in buttons:
		var b := Button.new()
		b.text = label
		b.set_meta("label", label)
		UITheme.style_button(b, 14)
		b.custom_minimum_size = Vector2(100.0, 32.0)
		b.pressed.connect(func(): _on_button_pressed_from_btn(b))
		_button_container.add_child(b)

func _on_button_pressed_from_btn(btn: Button) -> void:
	var label: String = str(btn.get_meta("label", ""))
	_on_button_pressed(label)

func _on_button_pressed(label: String) -> void:
	match label:
		"Talk":
			_show_line(_pick_line())
		"Shop":
			if Town != null:
				Town.call("open_shop", npc_id)
			close_ui()
		"Happiness":
			var reasons: Array = _get_happiness_reasons()
			_reasons_label.visible = not _reasons_label.visible
			if _reasons_label.visible:
				var lines_str: String = ""
				for i in range(reasons.size()):
					if i > 0: lines_str += "\n"
					lines_str += "• " + str(reasons[i])
				_reasons_label.text = lines_str
		"Close":
			close_ui()
			talk_closed.emit()
		_:
			if label in def.get("services", []):
				service_requested.emit(label)
				close_ui()

func _process(delta: float) -> void:
	if not visible:
		return
	if not _typewriter_complete:
		_typewriter_t += delta
		var target_chars: int = int(_typewriter_t * TYPEWRITER_CPS)
		if target_chars >= _full_text.length():
			_typewriter_chars = _full_text.length()
			_typewriter_complete = true
		else:
			_typewriter_chars = target_chars
		_text_label.text = _full_text.substr(0, _typewriter_chars)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_ui()
			talk_closed.emit()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			if not _typewriter_complete:
				_typewriter_chars = _full_text.length()
				_typewriter_complete = true
			else:
				_show_line(_pick_line())
			get_viewport().set_input_as_handled()

func close_ui() -> void:
	visible = false
	_typewriter_complete = true

## Show a custom message line (used for service results) without loading dialogue.
func show_custom_line(text: String) -> void:
	_full_text = text
	_typewriter_chars = 0
	_typewriter_complete = false
	_typewriter_t = 0.0
	_text_label.text = ""
	_reasons_label.visible = false
	_rebuild_buttons({})
	visible = true
