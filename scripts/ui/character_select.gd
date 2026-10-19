extends Control

# ============================================================
#	Character creation — "Who climbs out of the dark?" (SB-09, v4)
# ============================================================
# v4 (SB-08) data: race, gender, outfit, hair, beard and every colour.
# The preview is the real HD character (CharacterSprite), the options come from
# the installed art, and the outer flow (Back / Create / name / class cards /
# undo / redo / randomize) and the GameSession contract stay as they were.
#
# Layout on the 1280x720 virtual canvas, recomputed on resize:
#
#   Title   | "Who climbs out of the dark?"
#   Race    | 6 race cards with a portrait, Male / Female, lore + traits
#   Preview | backdrop toggles, the character, anim buttons, turn, true-size inset
#   Look    | tabs Outfit / Hair / Face / Colours: thumbnails and colour swatches
#   Name    | LineEdit (20) + a race-flavoured dice
#   Class   | 4 class cards (gameplay only; the weapon is the only class visual)
#   Actions | Create > , Back
#
# Every state comes from UITheme frames (slot / slot_hover / slot_selected,
# tab / tab_active, button*). No StyleBoxFlat (.clinerules).
# Confirm builds the v4 character block, stores it in GameSession.character and
# goes to world creation; world creation's Back returns here with every choice
# intact (the block is read back on _ready).

const PREVIEW_FACTORS: Array[int] = [5, 4, 3]
const WORLD_HEIGHT := 48.0
const HISTORY := 50
const BOTTOM_H := 148.0
const TOP_Y := 60.0
const PAD := 16.0
const GAP := 8.0
const MIN_PREVIEW_W := 384.0
const THUMB := 44
const SWATCH := Vector2(22, 22)
const FLASH_TIME := 0.15
const CYCLE_STEP := 0.06
const ANIM_BUTTONS: Array = [["Idle", "idle"], ["Walk", "walk"], ["Run", "run"], ["Jump", "jump"], ["Attack", "attack"]]
const BACKDROPS: Array = [["Surface", "surface"], ["Cave", "cave"], ["Dark", "dark"]]
const BACKDROP_COLORS := {"surface": [Color("5d8fc9"), Color("4a8c3a"), Color("6b4a2e")],
	"cave": [Color("2a2430"), Color("4a4450"), Color("2e2a32")], "dark": [Color("07070d"), Color("121220"), Color("0b0b14")]}
const CLASS_ICONS := {"warrior": "copper_sword", "mage": "storm_staff", "ranger": "royal_shortbow", "summoner": "solar_slime_staff"}
# The set palette key the "original" swatch shows.
const NATIVE_KEY := {"skin": "skin", "hair_color": "hair", "top_color": "cloth_main",
	"trim_color": "cloth_trim", "bottom_color": "cloth_bottom", "leather": "leather", "metal": "metal"}
const VOICE_SCRIPT := "res://scripts/entities/player_voice.gd"
const TICK_SOUND := "res://assets/audio/sfx/ui_hover_1.wav"
const CLICK_SOUND := "res://assets/audio/sfx/ui_click_1.wav"
# The bed under the screen (brief §14: breathing, a distant hum, dripping).
const AMBIENCE := "res://assets/audio/ambient/creation_dark.ogg"
const AMBIENCE_DB := -12.0

var race_id: String = "human"
var class_id: String = "warrior"
var app: Dictionary = {}
var char_name: String = ""
var locks: Dictionary = {}
var tab: String = "outfit"
var backdrop: String = "surface"
var preview_anim: String = "idle"
var facing_right: bool = true
var seed_value: int = 0
var rng := RandomNumberGenerator.new()

var regions: Dictionary = {}
var _sprite: CharacterSprite
var _preview_root: Node2D
var _true_sprite: CharacterSprite
var _thumb_sprite: CharacterSprite
var _stage: Control
var _stage_bg: ColorRect
var _stage_ground: ColorRect
var _inset: Control
var _race_cards: Dictionary = {}
var _class_cards: Dictionary = {}
var _gender_buttons: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _anim_buttons: Dictionary = {}
var _backdrop_buttons: Dictionary = {}
var _details: VBoxContainer
var _cust_scroll: ScrollContainer
var _cust_list: VBoxContainer
var _tab_dice: Button
var _tab_lock: Button
var _race_lock: Button
var _name_edit: LineEdit
var _name_hint: Label
var _create: Button
var _back: Button
var _randomize: Button
var _undo_btn: Button
var _redo_btn: Button
var _undo: Array = []
var _redo: Array = []
var _t: float = 0.0
var _flash: float = 0.0
var _type_buttons: Dictionary = {}     # category -> Array[Button] (current tab, for probes)
var _color_buttons: Dictionary = {}
var _thumb_cache: Dictionary = {}
var _dirty_tab: bool = true
var _cycle_left: int = 0
var _cycle_next: float = 0.0
var _cycle_app: Dictionary = {}
var _ui_sound: AudioStreamPlayer


# ------------------------------------------------------------ lifecycle
func _ready() -> void:
	theme = UITheme.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	rng.seed = Time.get_ticks_usec()
	_load_from_session()
	_build()
	_layout()
	resized.connect(_layout)
	_refresh_all()
	(_race_cards[race_id] as Button).grab_focus()
	_start_ambience()
	_ui_sound = AudioStreamPlayer.new()
	_ui_sound.name = "UiSound"
	add_child(_ui_sound)


func _start_ambience() -> void:
	if not ResourceLoader.exists(AMBIENCE):
		return
	var s: AudioStream = load(AMBIENCE) as AudioStream
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var p := AudioStreamPlayer.new()
	p.name = "Ambience"
	p.stream = s
	p.volume_db = AMBIENCE_DB
	add_child(p)
	p.play()


func _load_from_session() -> void:
	var c: Dictionary = GameSession.get("character") if GameSession.get("character") is Dictionary else {}
	if not c.is_empty():
		var n: Dictionary = CharacterData.normalize(c)
		if n["ok"]:
			var ch: Dictionary = n["character"]
			race_id = str(ch["race"])
			class_id = str(ch["class"])
			app = ch["appearance"]
			char_name = str(ch["name"])
			return
	var draft: Dictionary = GameSession.character_draft
	app = CharacterData.default_appearance("human", "male")
	char_name = str(draft.get("name", GameSession.DEFAULT_CHARACTER_NAME))
	var cls: String = str(draft.get("class", "warrior")).to_lower()
	class_id = cls if not CharacterData.class_info(cls).is_empty() else "warrior"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	_animate_preview(delta)
	_cycle_preview()
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		_sprite.material_main.set_shader_parameter("flash", _flash / FLASH_TIME * 0.8)
	if _dirty_tab:
		_dirty_tab = false
		_build_tab()


# ------------------------------------------------------------ building
func _panel(region: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = region.capitalize()
	p.add_theme_stylebox_override("panel", UITheme.box("panel"))
	add_child(p)
	regions[region] = p
	return p


func _card_styles(b: Button) -> void:
	b.toggle_mode = true
	b.add_theme_stylebox_override("normal", UITheme.box("slot"))
	b.add_theme_stylebox_override("hover", UITheme.box("slot_hover"))
	b.add_theme_stylebox_override("pressed", UITheme.box("slot_selected"))
	b.add_theme_stylebox_override("hover_pressed", UITheme.box("slot_selected"))
	b.add_theme_stylebox_override("disabled", UITheme.box("slot_empty"))
	b.add_theme_stylebox_override("focus", UITheme.box("slot_hover"))
	b.focus_mode = Control.FOCUS_ALL


func _tab_button(text: String, size: int = 14) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	UITheme.style_tab(b, size)
	b.add_theme_stylebox_override("focus", UITheme.box("tab"))
	b.focus_mode = Control.FOCUS_ALL
	return b


func _button(text: String, size: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UITheme.style_button(b, size)
	b.add_theme_stylebox_override("focus", UITheme.box("button_hover"))
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	return b


func _label(text: String, size: int, color: Color = UITheme.TEXT) -> Label:
	var l := UITheme.make_label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build() -> void:
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color("0b0b18")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := UITheme.make_title("Who climbs out of the dark?", 24)
	title.name = "Title"
	add_child(title)
	regions["title"] = title
	_build_race()
	_build_preview()
	_build_customize()
	_build_name()
	_build_class()
	_build_actions()
	_focus_chain()


func _build_race() -> void:
	var p := _panel("race")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var head := HBoxContainer.new()
	var t := _label("Race", 18, UITheme.GOLD_LIGHT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(t)
	_race_lock = _tab_button("lock", 11)
	_race_lock.tooltip_text = "Randomize keeps race and gender"
	_race_lock.toggled.connect(func(on: bool) -> void: locks["race"] = on)
	head.add_child(_race_lock)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var group := ButtonGroup.new()
	for r: Variant in CharacterData.race_ids():
		var rd: Dictionary = CharacterData.race(str(r))
		var b := Button.new()
		b.name = "Race_" + str(r)
		_card_styles(b)
		b.button_group = group
		b.custom_minimum_size = Vector2(118, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = str(rd.get("lore_short", ""))
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 6
		hb.offset_top = 6
		hb.offset_right = -4
		var portrait := TextureRect.new()
		portrait.name = "Portrait"
		portrait.custom_minimum_size = Vector2(36, 36)
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(portrait)
		var tv := VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(_label(str(rd.get("name", r)), 15))
		var tag := _label(str(rd.get("tagline", "")), 9, UITheme.TEXT_MUTED)
		tag.name = "Tagline"
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(tag)
		hb.add_child(tv)
		b.add_child(hb)
		b.pressed.connect(select_race.bind(str(r), true))
		b.mouse_entered.connect(func() -> void: (tag as Label).add_theme_color_override("font_color", UITheme.GOLD_LIGHT))
		b.mouse_exited.connect(func() -> void: (tag as Label).add_theme_color_override("font_color", UITheme.TEXT_MUTED))
		grid.add_child(b)
		_race_cards[str(r)] = b
	var gh := HBoxContainer.new()
	var gg := ButtonGroup.new()
	for g: String in ["male", "female"]:
		var b := _tab_button(g.capitalize(), 14)
		b.button_group = gg
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(set_gender.bind(g))
		gh.add_child(b)
		_gender_buttons[g] = b
	v.add_child(gh)
	var dpanel := PanelContainer.new()
	dpanel.add_theme_stylebox_override("panel", UITheme.box("inset"))
	dpanel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(dpanel)
	var ds := ScrollContainer.new()
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dpanel.add_child(ds)
	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_details)


func _build_preview() -> void:
	var p := _panel("preview")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var bd := HBoxContainer.new()
	var g := ButtonGroup.new()
	for b2: Array in BACKDROPS:
		var b := _tab_button(b2[0], 13)
		b.button_group = g
		b.pressed.connect(_set_backdrop.bind(b2[1]))
		bd.add_child(b)
		_backdrop_buttons[b2[1]] = b
	v.add_child(bd)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	_stage = Control.new()
	_stage.name = "PreviewStage"
	_stage.custom_minimum_size = Vector2(192, 288)
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	row.add_child(_stage)
	_stage_bg = ColorRect.new()
	_stage_bg.name = "Backdrop"
	_stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_stage_bg)
	_stage_ground = ColorRect.new()
	_stage_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_stage_ground)
	# the character: a Node2D carries the integer preview scale, the sprite keeps
	# its own (the art's own scale makes the body 48 world px tall).
	_preview_root = Node2D.new()
	_preview_root.name = "PreviewRoot"
	_stage.add_child(_preview_root)
	_sprite = CharacterSprite.new()
	_sprite.name = "PreviewSprite"
	_preview_root.add_child(_sprite)
	_stage.resized.connect(_place_preview)
	# true-size inset: the in-game size (48 px tall) on a strip of tiles
	var inset_box := PanelContainer.new()
	inset_box.add_theme_stylebox_override("panel", UITheme.box("inset"))
	inset_box.custom_minimum_size = Vector2(104, 104)
	row.add_child(inset_box)
	var iv := VBoxContainer.new()
	inset_box.add_child(iv)
	iv.add_child(_label("true size", 11, UITheme.TEXT_MUTED))
	_inset = Control.new()
	_inset.custom_minimum_size = Vector2(96, 96)
	_inset.clip_contents = true
	iv.add_child(_inset)
	var strip := ColorRect.new()
	strip.name = "Tiles"
	strip.color = Color("4a8c3a")
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset.add_child(strip)
	var dirt := ColorRect.new()
	dirt.name = "Dirt"
	dirt.color = Color("6b4a2e")
	dirt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset.add_child(dirt)
	_true_sprite = CharacterSprite.new()
	_true_sprite.name = "TrueSizeSprite"
	_inset.add_child(_true_sprite)
	_thumb_sprite = CharacterSprite.new()      # in a hidden layer: renders thumbnails on the CPU
	_thumb_sprite.name = "ThumbSprite"
	var thumb_layer := CanvasLayer.new()
	thumb_layer.name = "ThumbLayer"
	thumb_layer.visible = false
	add_child(thumb_layer)
	thumb_layer.add_child(_thumb_sprite)
	var anims := HBoxContainer.new()
	var ag := ButtonGroup.new()
	for a: Array in ANIM_BUTTONS:
		var b := _tab_button(a[0], 13)
		b.button_group = ag
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_preview_anim.bind(a[1]))
		anims.add_child(b)
		_anim_buttons[a[1]] = b
	v.add_child(anims)
	var ctl := HBoxContainer.new()
	ctl.add_theme_constant_override("separation", 6)
	ctl.add_child(_button("<", 16, _turn.bind(false)))
	ctl.add_child(_button(">", 16, _turn.bind(true)))
	_randomize = _button("Randomize", 16, randomize_all)
	_randomize.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctl.add_child(_randomize)
	_undo_btn = _button("Undo", 13, undo)
	_redo_btn = _button("Redo", 13, redo)
	ctl.add_child(_undo_btn)
	ctl.add_child(_redo_btn)
	v.add_child(ctl)


func _build_customize() -> void:
	var p := _panel("customize")
	var v := VBoxContainer.new()
	p.add_child(v)
	var tabs := HBoxContainer.new()
	var tg := ButtonGroup.new()
	for t: Variant in CharacterData.options()["tabs"]:
		var td: Dictionary = t
		var b := _tab_button(str(td["name"]), 14)
		b.button_group = tg
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(set_tab.bind(str(td["id"])))
		tabs.add_child(b)
		_tab_buttons[str(td["id"])] = b
	v.add_child(tabs)
	var bar := HBoxContainer.new()
	var hint := _label("Pick a look: thumbnails and colour swatches", 11, UITheme.TEXT_MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(hint)
	_tab_dice = _button("dice", 12, func() -> void: randomize_tab(tab))
	_tab_dice.tooltip_text = "Randomize this tab"
	bar.add_child(_tab_dice)
	_tab_lock = _tab_button("lock", 12)
	_tab_lock.tooltip_text = "Randomize skips this tab"
	_tab_lock.toggled.connect(func(on: bool) -> void:
		locks[tab] = on
		_dirty_tab = true)
	bar.add_child(_tab_lock)
	v.add_child(bar)
	_cust_scroll = ScrollContainer.new()
	_cust_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cust_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_cust_scroll)
	_cust_list = VBoxContainer.new()
	_cust_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cust_list.add_theme_constant_override("separation", 4)
	_cust_scroll.add_child(_cust_list)


func _build_name() -> void:
	var p := _panel("name")
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_label("Name", 16, UITheme.GOLD_LIGHT))
	var h := HBoxContainer.new()
	_name_edit = LineEdit.new()
	_name_edit.max_length = CharacterData.NAME_MAX
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.placeholder_text = GameSession.DEFAULT_CHARACTER_NAME
	_name_edit.text = char_name
	_name_edit.text_changed.connect(_on_name_changed)
	_name_edit.text_submitted.connect(func(_t2: String) -> void: confirm())
	h.add_child(_name_edit)
	var dice := _button("dice", 13, _roll_name)
	dice.tooltip_text = "A name in the manner of your people"
	h.add_child(dice)
	v.add_child(h)
	_name_hint = _label("1-20 characters: letters, digits, space, ' and -", 11, UITheme.TEXT_MUTED)
	_name_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_name_hint)


func _build_class() -> void:
	var p := _panel("class")
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_label("Class  (gameplay only - the weapon is the only visual)", 14, UITheme.GOLD_LIGHT))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var g := ButtonGroup.new()
	for c: Variant in CharacterData.class_ids():
		var info: Dictionary = CharacterData.class_info(str(c))
		var b := Button.new()
		b.name = "Class_" + str(c)
		_card_styles(b)
		b.button_group = g
		b.custom_minimum_size = Vector2(120, 86)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "%s\n%s\n%s" % [info.get("style", ""), info.get("weapon", ""), info.get("bonuses", "")]
		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_id: String = str(CLASS_ICONS.get(str(c), ""))
		if ItemRegistry.get_item(icon_id) != null:
			var ic := UITheme.make_icon(icon_id, 28)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cv.add_child(ic)
		var nl := _label(str(info.get("name", c)), 15)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nl)
		var bl := _label(str(info.get("bonuses", "")), 10, UITheme.TEXT_MUTED)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(bl)
		b.add_child(cv)
		b.pressed.connect(select_class.bind(str(c)))
		h.add_child(b)
		_class_cards[str(c)] = b


func _build_actions() -> void:
	var p := _panel("actions")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	_create = _button("Create  >", 24, confirm)
	_create.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_create)
	_back = _button("Back", 16, _on_back)
	v.add_child(_back)


# Focus order Race -> Preview -> Look -> Name -> Class -> Create.
func _focus_chain() -> void:
	var tabs: Array = CharacterData.options()["tabs"]
	var first_tab: String = str((tabs[0] as Dictionary)["id"])
	var chain: Array = [_race_cards[CharacterData.race_ids()[0]], _randomize,
		_tab_buttons[first_tab], _name_edit,
		_class_cards[CharacterData.class_ids()[0]], _create, _back]
	for i: int in chain.size():
		var a: Control = chain[i]
		var b: Control = chain[(i + 1) % chain.size()]
		a.focus_next = a.get_path_to(b)
		b.focus_previous = b.get_path_to(a)


# ------------------------------------------------------------ layout
func layout_for(sz: Vector2) -> Dictionary:
	var W: float = maxf(sz.x, 1280.0)
	var H: float = maxf(sz.y, 720.0)
	var mid_h: float = H - TOP_Y - BOTTOM_H - PAD - GAP
	var inner: float = W - PAD * 2.0 - GAP * 2.0
	var rw: float = maxf(248.0, inner * 0.22)
	var pw: float = maxf(MIN_PREVIEW_W, inner * 0.42)
	if rw + pw > inner:
		pw = maxf(320.0, inner - rw)
		rw = maxf(220.0, inner - pw)
	var cw: float = maxf(300.0, inner - rw - pw)
	var r := {}
	r["title"] = Rect2((W - 400.0) * 0.5, 8.0, 400.0, 44.0)
	r["race"] = Rect2(PAD, TOP_Y, rw, mid_h)
	r["preview"] = Rect2(PAD + rw + GAP, TOP_Y, pw, mid_h)
	r["customize"] = Rect2(PAD + rw + GAP + pw + GAP, TOP_Y, cw, mid_h)
	var by: float = TOP_Y + mid_h + GAP
	var aw: float = 256.0
	r["name"] = Rect2(PAD, by, rw, BOTTOM_H)
	r["actions"] = Rect2(W - PAD - aw, by, aw, BOTTOM_H)
	r["class"] = Rect2(PAD + rw + GAP, by, W - PAD - aw - GAP - (PAD + rw + GAP), BOTTOM_H)
	return r


func _layout() -> void:
	var rects: Dictionary = layout_for(size)
	for k: Variant in rects:
		var c: Control = regions.get(k, null)
		if c == null:
			continue
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
		c.position = (rects[k] as Rect2).position
		c.size = (rects[k] as Rect2).size
	_place_preview()


func layout_rects() -> Dictionary:
	var out := {}
	for k: Variant in regions:
		out[k] = (regions[k] as Control).get_rect()
	return out


# The largest of 5, 4, 3 that fits the stage.
func preview_factor() -> int:
	var h: float = WORLD_HEIGHT
	if _stage != null and _stage.size.y > 0.0:
		h = _stage.size.y
	for f: int in PREVIEW_FACTORS:
		if WORLD_HEIGHT * float(f) <= h:
			return f
	return PREVIEW_FACTORS[PREVIEW_FACTORS.size() - 1]


func _place_preview() -> void:
	if _stage == null:
		return
	var s: Vector2 = _stage.size if _stage.size.x > 0.0 else _stage.custom_minimum_size
	_stage_bg.position = Vector2.ZERO
	_stage_bg.size = s
	_stage_ground.position = Vector2(0, s.y - 6)
	_stage_ground.size = Vector2(s.x, 6)
	var f: float = float(preview_factor())
	_preview_root.scale = Vector2(f, f)
	_preview_root.position = Vector2(floorf(s.x * 0.5), s.y - 6)
	var ins: Vector2 = _inset.custom_minimum_size
	(_inset.get_node("Tiles") as ColorRect).position = Vector2(0, ins.y - 22)
	(_inset.get_node("Tiles") as ColorRect).size = Vector2(ins.x, 5)
	(_inset.get_node("Dirt") as ColorRect).position = Vector2(0, ins.y - 17)
	(_inset.get_node("Dirt") as ColorRect).size = Vector2(ins.x, 17)
	_true_sprite.position = Vector2(ins.x * 0.5, ins.y - 22)


# ------------------------------------------------------------ state changes
func _snapshot() -> Dictionary:
	return {"race": race_id, "class": class_id, "app": app.duplicate(), "name": char_name}


func _push_undo() -> void:
	_undo.append(_snapshot())
	if _undo.size() > HISTORY:
		_undo.pop_front()
	_redo.clear()


func _restore(s: Dictionary) -> void:
	race_id = str(s["race"])
	class_id = str(s["class"])
	app = (s["app"] as Dictionary).duplicate()
	char_name = str(s["name"])
	_name_edit.text = char_name
	_refresh_all()


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(_snapshot())
	_restore(_undo.pop_back())


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(_snapshot())
	_restore(_redo.pop_back())


func select_race(r: String, preview_voice: bool = false) -> void:
	if r == race_id:
		if preview_voice:
			_voice_preview()
		return
	_push_undo()
	race_id = r
	app = CharacterData.switch_race(app, r)           # race-bound ids -> the new race's
	_flash = FLASH_TIME
	_refresh_all()
	if preview_voice:
		_voice_preview()


func set_gender(g: String) -> void:
	if str(app.get("gender", "male")) == g:
		return
	_push_undo()
	app = CharacterData.switch_gender(app, race_id, g)
	_flash = FLASH_TIME
	_refresh_all()


func select_class(c: String) -> void:
	if c == class_id:
		return
	_push_undo()
	class_id = c
	_refresh_all()


func set_field(field: String, value: String) -> void:
	if str(app.get(field, "")) == value:
		return
	if not CharacterData.allowed(field, race_id, str(app.get("gender", "male"))).has(value):
		return
	_push_undo()
	app[field] = value
	_flash = FLASH_TIME
	_refresh_all()


func set_tab(t: String) -> void:
	tab = t
	_tab_lock.set_pressed_no_signal(bool(locks.get(t, false)))
	_dirty_tab = true
	_refresh_tabs()


# Randomize: everything not locked (race, gender, outfit, hair, beard, every
# colour; never the name or the class). Seeded; the seed shows in a tooltip.
func randomize_all() -> void:
	_push_undo()
	seed_value = rng.randi()
	var r2 := RandomNumberGenerator.new()
	r2.seed = seed_value
	if not bool(locks.get("race", false)):
		var ids: Array = CharacterData.race_ids()
		var nr: String = str(ids[r2.randi() % ids.size()])
		var ng: String = "male" if r2.randf() < 0.5 else "female"
		app = CharacterData.switch_gender(CharacterData.switch_race(app, nr), nr, ng)
		race_id = nr
	app = CharacterData.randomize(r2, app, race_id, locks)
	_randomize.tooltip_text = "seed %d" % seed_value
	_flash = FLASH_TIME
	_cycle_app = app.duplicate()
	_cycle_left = 4
	_cycle_next = _t + CYCLE_STEP
	_refresh_all()


func randomize_tab(t: String) -> void:
	if bool(locks.get(t, false)):
		return
	_push_undo()
	seed_value = rng.randi()
	var r2 := RandomNumberGenerator.new()
	r2.seed = seed_value
	app = CharacterData.randomize(r2, app, race_id, {}, t)
	_refresh_all()


# The preview cycles through four random looks before it lands on the result.
func _cycle_preview() -> void:
	if _cycle_left <= 0 or _t < _cycle_next:
		return
	_cycle_next = _t + CYCLE_STEP
	_cycle_left -= 1
	if _cycle_left <= 0:
		app = _cycle_app.duplicate()
	else:
		var r3 := RandomNumberGenerator.new()
		r3.randomize()
		app = CharacterData.randomize(r3, app, race_id, locks)
	_refresh_all()


func _turn(right: bool) -> void:
	facing_right = right
	_sprite.set_facing(right)
	_true_sprite.set_facing(right)


func _set_backdrop(b: String) -> void:
	backdrop = b
	var c: Array = BACKDROP_COLORS[b]
	_stage_bg.color = c[0]
	_stage_ground.color = c[1]


func _set_preview_anim(a: String) -> void:
	preview_anim = a
	_t = 0.0


func _on_name_changed(t: String) -> void:
	char_name = t
	var ok: bool = CharacterData.is_valid_name(t) or t.strip_edges().is_empty()
	_create.disabled = not ok
	_name_hint.add_theme_color_override("font_color", UITheme.TEXT_MUTED if ok else UITheme.BAD)


func _roll_name() -> void:
	_push_undo()
	char_name = CharacterData.random_name(rng, race_id)
	_name_edit.text = char_name
	_on_name_changed(char_name)


func _voice_preview() -> void:
	if not ResourceLoader.exists(VOICE_SCRIPT):
		return
	var s: Variant = load(VOICE_SCRIPT)
	if not (s is Script):
		return
	for m: Dictionary in (s as Script).get_script_method_list():
		if str(m.get("name", "")) == "preview":
			(s as Object).call("preview", self, race_id, str(app.get("gender", "male")))
			return


# ------------------------------------------------------------ refresh
func _refresh_all() -> void:
	var gender: String = str(app.get("gender", "male"))
	_sprite.set_look(race_id, gender, app)
	_sprite.set_facing(facing_right)
	_true_sprite.set_look(race_id, gender, app)
	_true_sprite.set_facing(facing_right)
	for r: Variant in _race_cards:
		var b: Button = _race_cards[r]
		b.set_pressed_no_signal(r == race_id)
		var port: TextureRect = b.find_child("Portrait", true, false)
		port.texture = _race_portrait(str(r), gender)
	for g: Variant in _gender_buttons:
		(_gender_buttons[g] as Button).set_pressed_no_signal(g == gender)
	for k: Variant in _class_cards:
		(_class_cards[k] as Button).set_pressed_no_signal(k == class_id)
	_backdrop_buttons[backdrop].set_pressed_no_signal(true)
	_set_backdrop(backdrop)
	(_anim_buttons[preview_anim] as Button).set_pressed_no_signal(true)
	_undo_btn.disabled = _undo.is_empty()
	_redo_btn.disabled = _redo.is_empty()
	_refresh_details()
	_refresh_tabs()
	_thumb_cache.clear()
	_dirty_tab = true


# The portrait of a race: its idle frame 0, head crop, at 2x the card size.
func _race_portrait(r: String, gender: String) -> Texture2D:
	var key: String = "portrait|%s|%s" % [r, gender]
	if _thumb_cache.has(key):
		return _thumb_cache[key]
	var a: Dictionary = CharacterData.default_appearance(r, gender)
	_thumb_sprite.set_look(r, gender, a)
	var tex: Texture2D = _thumb_sprite.thumbnail("head", 40)
	_thumb_cache[key] = tex
	return tex


func _refresh_tabs() -> void:
	for t: Variant in _tab_buttons:
		(_tab_buttons[t] as Button).set_pressed_no_signal(t == tab)


func _stat_chip(text: String, color: Color) -> Label:
	var l := _label(text, 11, color)
	return l


func _refresh_details() -> void:
	for ch: Node in _details.get_children():
		ch.queue_free()
	var rd: Dictionary = CharacterData.race(race_id)
	var lore := _label(str(rd.get("lore_short", "")), 12)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.custom_minimum_size = Vector2(160, 0)
	_details.add_child(lore)
	for t: Variant in rd.get("traits", []):
		var td: Dictionary = t
		var good: bool = str(td["kind"]) == "positive"
		var l := _label("%s %s: %s" % ["+" if good else "-", td["name"], td["effect"]], 12, UITheme.GOOD if good else UITheme.BAD)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.clip_text = true
		l.tooltip_text = str(td.get("text", ""))
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		_details.add_child(l)
	if (rd.get("traits", []) as Array).is_empty():
		var none := _label("No traits: every number is balanced against you.", 12, UITheme.TEXT_MUTED)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.clip_text = true
		_details.add_child(none)
	# stat chips vs a Human of the same class
	var mine: Dictionary = PlayerStats.compute({"race": race_id, "class": class_id})["values"]
	var human: Dictionary = PlayerStats.compute({"race": "human", "class": class_id})["values"]
	var flow := HFlowContainer.new()
	for s: Array in [["max_life", "Life", 1.0, ""], ["max_mana", "Mana", 1.0, ""], ["defense", "Def", 1.0, ""],
			["damage", "Dmg", 100.0, "%"], ["move_speed", "Move", 100.0, "%"], ["jump", "Jump", 100.0, "%"],
			["mining_speed", "Mine", 100.0, "%"], ["crit", "Crit", 100.0, "%"], ["light_radius", "Light", 100.0, "%"]]:
		var a: float = float(mine.get(s[0], 0.0)) * float(s[2])
		var b2: float = float(human.get(s[0], 0.0)) * float(s[2])
		if absf(a - b2) < 0.01:
			continue
		var col: Color = UITheme.GOOD if a > b2 else UITheme.BAD
		flow.add_child(_stat_chip("%s %d%s (%+d)" % [s[1], roundi(a), s[3], roundi(a - b2)], col))
	_details.add_child(flow)
	var flags: Dictionary = {}
	for f: Variant in PlayerStats.compute({"race": race_id, "class": class_id})["flags"]:
		flags[f] = true
	if not flags.is_empty():
		var fl := _label(", ".join(PackedStringArray(flags.keys())).replace("_", " "), 11, UITheme.VIOLET_LIGHT)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.clip_text = true
		_details.add_child(fl)
	var si: Variant = rd.get("starting_item", null)
	if si is Dictionary:
		var item: Variant = ItemRegistry.get_item(str((si as Dictionary)["id"]))
		var nm: String = str((item as Object).get("name")) if item != null and (item as Object).get("name") != null else str((si as Dictionary)["id"]).replace("_", " ").capitalize()
		var st := _label("Starts with: %d x %s" % [int((si as Dictionary)["count"]), nm], 11, UITheme.GOLD_LIGHT)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.clip_text = true
		_details.add_child(st)


# The current tab: a thumbnail row for every type category and a swatch row for
# every colour category.
func _build_tab() -> void:
	for ch: Node in _cust_list.get_children():
		ch.queue_free()
	_type_buttons.clear()
	_color_buttons.clear()
	var cats: Array = []
	for t: Variant in CharacterData.options()["tabs"]:
		if str((t as Dictionary)["id"]) == tab:
			cats = (t as Dictionary)["categories"]
	var locked: bool = bool(locks.get(tab, false))
	var gender: String = str(app.get("gender", "male"))
	for cat: Variant in cats:
		var c: Dictionary = CharacterData.category(str(cat))
		var field: String = _field_of(str(cat))
		if field == "facial_hair" and not CharacterData.has_beards(race_id):
			continue
		var ids: Array = CharacterData.allowed(field, race_id, gender)
		if field == "outfit":
			ids = CharacterData.outfit_options(race_id, gender)
		# a row with nothing to choose (a race without a feature material) is
		# not shown at all
		var per_race: Dictionary = c.get("per_race", {})
		if per_race.has(race_id) and (per_race[race_id] as Array).is_empty():
			continue
		var is_type: bool = _is_type_category(str(cat))
		var head := HBoxContainer.new()
		var nl := _label(str(c.get("name", cat)), 13, UITheme.GOLD_LIGHT)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(nl)
		head.add_child(_label("LOOK" if is_type else "COLOR", 10, UITheme.TEXT_MUTED))
		_cust_list.add_child(head)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		_cust_list.add_child(row)
		var group := ButtonGroup.new()
		var list: Array = []
		for id: Variant in ids:
			var b: Button = _type_button(field, str(id), c) if is_type else _swatch(field, str(id))
			b.button_group = group
			b.set_pressed_no_signal(str(app.get(field, "")) == str(id))
			b.disabled = locked
			row.add_child(b)
			list.append(b)
		if is_type:
			_type_buttons[field] = list
		else:
			_color_buttons[field] = list


func _is_type_category(cat: String) -> bool:
	for c: Variant in CharacterData.options()["type_categories"]:
		if str((c as Dictionary).get("id", "")) == cat:
			return true
	return false


func _field_of(cat: String) -> String:
	var f: Dictionary = CharacterData.options()["fields"]
	for k: Variant in f:
		if str(f[k]) == cat:
			return str(k)
	return cat


func _option_name(c: Dictionary, id: String) -> String:
	var names: Dictionary = c.get("names", {})
	if names.has(id):
		return str(names[id])
	for o: Variant in c.get("options", []):
		if str((o as Dictionary)["id"]) == id:
			return str((o as Dictionary)["name"])
	return id.replace("_", " ").capitalize()


func _type_button(field: String, id: String, c: Dictionary) -> Button:
	var b := Button.new()
	b.name = "T_" + id
	_card_styles(b)
	b.custom_minimum_size = Vector2(THUMB + 12, THUMB + 26)
	b.tooltip_text = _option_name(c, id)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 4
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(THUMB, THUMB)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.texture = _thumb(field, id)
	v.add_child(tr)
	var l := _label(_option_name(c, id), 9, UITheme.TEXT_MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.custom_minimum_size = Vector2(THUMB + 6, 0)
	v.add_child(l)
	b.add_child(v)
	_hover_fx(b, v)
	b.pressed.connect(_on_pick.bind(v, field, id))
	return b


# The hover lift and the select pop (SB-09 "Feel").
func _hover_fx(b: Button, v: Control, base_offset: float = 4.0) -> void:
	b.mouse_entered.connect(func() -> void:
		v.offset_top = base_offset - 1.0
		_tick())
	b.mouse_exited.connect(func() -> void:
		v.offset_top = base_offset)


func _on_pick(v: Control, field: String, id: String) -> void:
	_pop(v)
	_click()
	set_field(field, id)


# easeOutBack pop on the picked thumbnail.
func _pop(v: Control) -> void:
	v.pivot_offset = v.size * 0.5
	v.scale = Vector2(0.86, 0.86)
	var tw := create_tween()
	tw.tween_property(v, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tick() -> void:
	_play_ui(TICK_SOUND, -16.0)


func _click() -> void:
	_play_ui(CLICK_SOUND, -12.0)


func _play_ui(path: String, db: float) -> void:
	if _ui_sound == null or not ResourceLoader.exists(path):
		return
	_ui_sound.stream = load(path)
	_ui_sound.volume_db = db
	_ui_sound.play()


# The thumbnail of a look, rendered on the CPU from the real art.
func _thumb(field: String, id: String) -> Texture2D:
	var key: String = "%s=%s|%s|%s" % [field, id, race_id, str(app.get("gender", "male"))]
	if _thumb_cache.has(key):
		return _thumb_cache[key]
	var a: Dictionary = app.duplicate()
	a[field] = id
	_thumb_sprite.set_look(race_id, str(app.get("gender", "male")), a)
	var crop: String = "torso" if field == "outfit" else "head"
	var tex: Texture2D = _thumb_sprite.thumbnail(crop, THUMB)
	_thumb_cache[key] = tex
	return tex


# The colour a swatch shows: the ramp's middle shade, or the art's own colour
# for "original".
func _swatch_color(field: String, id: String) -> Color:
	if id == "original":
		return _native_color(field)
	var r: Array = CharacterData.ramp(id)
	return Color(str(r[r.size() / 2])) if not r.is_empty() else Color.MAGENTA


func _native_color(field: String) -> Color:
	var key: String = str(NATIVE_KEY.get(field, ""))
	if key.is_empty():
		return Color("8a8a99")
	var pal: Dictionary = _sprite.set_data.get("palette", {})
	var arr: Array = pal.get(key, [])
	if arr.is_empty():
		return Color("8a8a99")
	return Color(str(arr[mini(3, arr.size() - 1)]))


func _swatch(field: String, id: String) -> Button:
	var b := Button.new()
	b.name = "C_" + id
	_card_styles(b)
	b.custom_minimum_size = SWATCH + Vector2(8, 8)
	b.tooltip_text = ("Original (the art's own colour)" if id == "original" else id.replace("_", " "))
	var cr := ColorRect.new()
	cr.color = _swatch_color(field, id)
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.offset_left = 5
	cr.offset_top = 5
	cr.offset_right = -5
	cr.offset_bottom = -5
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cr)
	if id == "original":
		var l := _label("O", 9, UITheme.OUTLINE)
		l.set_anchors_preset(Control.PRESET_CENTER)
		b.add_child(l)
	var cr_v := VBoxContainer.new()
	cr_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr_v.offset_top = 0
	cr_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_fx(b, cr_v, 0.0)
	b.pressed.connect(_on_pick.bind(cr_v, field, id))
	return b


# ------------------------------------------------------------ preview animation
func _animate_preview(_delta: float) -> void:
	if _sprite == null or _sprite.set_data.is_empty():
		return
	var a: String = preview_anim
	if a == "attack":
		a = _attack_anim()
	if not _sprite.has_anim(a):
		a = "idle"
	var n: int = _sprite.frame_count(a)
	if n <= 0:
		return
	var fps: float = float(_sprite.anim_info(a).get("fps", 6.0))
	var f: int = int(_t * fps) % n
	_sprite.set_frame(a, f)


# The class's own weapon animation, when the set has it.
func _attack_anim() -> String:
	var fam: String = str(CharacterData.class_info(class_id).get("weapon_family", "swing"))
	if _sprite.has_anim(fam):
		return fam
	if _sprite.has_anim("row3"):
		return "row3"
	return "idle"


# ------------------------------------------------------------ confirm
func current_character(new_id: bool = true) -> Dictionary:
	var block: Dictionary = {"format": CharacterData.FORMAT, "version": CharacterData.VERSION,
		"name": char_name if not char_name.strip_edges().is_empty() else GameSession.DEFAULT_CHARACTER_NAME,
		"race": race_id, "class": class_id, "appearance": app.duplicate(),
		"progress": {"level": 0, "xp": 0, "xp_overflow": 0, "talents": {}}}
	var old: Dictionary = GameSession.get("character") if GameSession.get("character") is Dictionary else {}
	if not new_id and old.has("id"):
		block["id"] = old["id"]
	return CharacterData.normalize(block)["character"]


func confirm() -> Dictionary:
	var t: String = _name_edit.text
	if not t.strip_edges().is_empty() and not CharacterData.is_valid_name(t):
		_name_hint.add_theme_color_override("font_color", UITheme.BAD)
		return {}
	char_name = CharacterData.clean_name(t)
	var c: Dictionary = current_character(false)
	GameSession.set("character", c)
	GameSession.character_draft = {"name": c["name"], "class": str(CharacterData.class_info(class_id).get("name", class_id))}
	GameSession.go_to(GameSession.WORLD_CREATE_SCENE)
	return c


func _on_back() -> void:
	GameSession.go_to(GameSession.MAIN_MENU_SCENE)


# ------------------------------------------------------------ probes
func type_counts() -> Dictionary:
	var out := {}
	for k: Variant in _type_buttons:
		out[k] = (_type_buttons[k] as Array).size()
	for k: Variant in _color_buttons:
		out[k] = (_color_buttons[k] as Array).size()
	return out


func preview_sprite() -> CharacterSprite:
	return _sprite


func preview_rig() -> CharacterSprite:
	return _sprite


func build_tab_now() -> void:
	_dirty_tab = false
	_build_tab()
