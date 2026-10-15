# FIX 06 — the world creation screen does not match the other UI screens (B6)

Self-contained. You do not need to read any other file in this pack.

---

## CONTEXT

**The report.** The world creation UI does not visually match the other UI
screens. Read the other screens and identify how it deviates — colours, layout,
fonts, button style, sizing, spacing, theme usage — then bring it in line.

**The finding.** Both scenes are empty shells —
`scenes/ui/world_create.tscn` and `scenes/ui/main_menu.tscn` each declare a
single `Control` root with a script and nothing else — so every pixel of every
screen is built in code. The deviation is therefore entirely in
`scripts/ui/world_create.gd`, and it has one cause:

**`world_create.gd` never adopted the Deep Well UI kit.** It is one of three
screens that still predate it. It sets no `theme`, so it renders in Godot's
default system font instead of `PixelifySans`; it builds its own
`StyleBoxFlat`es from `Constants` palette colours instead of using the 9-slice
frames in `assets/ui/`; and `.clinerules:151` forbids exactly that:

> Every UI uses `UITheme` (`scripts/ui/ui_theme.gd`): `theme = UITheme.theme()`
> on the root, `UITheme.box(...)` for frames, `UITheme.make_icon(id)` for items.
> **No `StyleBoxFlat`, no hard-coded colors.**

`character_select.gd:23-24` even states it in a comment: *"Every state comes from
UITheme frames (slot / slot_hover / slot_selected, tab / tab_active, button*).
No StyleBoxFlat (.clinerules)."* And world creation sits **directly after**
character creation in the flow (`world_create.gd:355` goes back to
`CHARACTER_SELECT_SCENE`), so the two are seen back to back.

### Who uses the kit and who does not

```
theme = UITheme.theme()      main_menu.gd:80   character_select.gd:107
                             inventory_ui.gd:314   crafting_ui.gd:387
                             pause_menu.gd:56   renown_screen.gd:93
no theme, own StyleBoxFlat   world_create.gd      loading_screen.gd   keybind_menu.gd
```

This file fixes `world_create.gd`, which is what was asked. The other two have
the identical defect; `11_unthemed_ui_screens.md` in this pack covers them.

### Every deviation, with the exact property values that change

| # | Aspect | Themed screens | `world_create.gd` today | Becomes |
|---|---|---|---|---|
| 1 | Theme on root | `theme = UITheme.theme()` | **never set** | `theme = UITheme.theme()` as the first line of `_build()` |
| 2 | Font family | `PixelifySans.ttf`, `FONT_ANTIALIASING_NONE`, `HINTING_NONE`, `SUBPIXEL_POSITIONING_DISABLED` (`ui_theme.gd:46-59`) | Godot default sans, antialiased | inherited from the theme |
| 3 | Panel frame | `UITheme.box("panel")` — `StyleBoxTexture` over `assets/ui/panel.png`, texture margin 16, content margin 18 | `_stylebox(SKY_COLOR.darkened(0.30), _accent)` — `StyleBoxFlat`, `bg_color (0.112,0.154,0.238)`, 2 px border, **`corner_radius 4`**, content 14/14/8/8 | `UITheme.box("panel")` |
| 4 | Corner radius | none anywhere — the frames are pixel-art 9-slices | `set_corner_radius_all(4)` on every box | removed |
| 5 | Title | `UITheme.make_title(text, 22-24)` — gold `plate.png` `PanelContainer`, `GOLD_LIGHT` centred label | plain `Label`, size **44**, `Color(1,1,1)` | `UITheme.make_title("World Creation", 24)` |
| 6 | Action buttons | `UITheme.style_button(b, size)` — `button.png` / `button_hover.png` / `button_pressed.png` / `button_disabled.png`, `focus = StyleBoxEmpty`, `font_color TEXT`, `hover GOLD_LIGHT`, `pressed VIOLET_LIGHT`, outline 4 `OUTLINE` | own `StyleBoxFlat`s: normal `SKY_COLOR.lightened(0.12)`, **hover = solid gold fill with near-black text**, pressed gold darkened, focus a third flat box | `UITheme.style_button(b, FONT_BUTTON)` |
| 7 | Toggle buttons (world size, difficulty) | `UITheme.style_tab(b, size)` — `tab.png` normal **and** hover, `tab_active.png` pressed, so the selected one reads as selected | the **same** `_make_button()` as the action buttons, so a selected size looks identical to an unselected one except while hovered | `UITheme.style_tab(b, FONT_TAB)` |
| 8 | `LineEdit` | theme: normal `box("inset", 8.0)`, focus `box("slot_hover", 8.0)`, `font_color TEXT`, placeholder `TEXT_MUTED`, caret `GOLD_LIGHT`, selection `Color(VIOLET, 0.5)` (`ui_theme.gd:210-216`) | default Godot `LineEdit` — grey flat box, blue selection | inherited from the theme |
| 9 | Accent colour | `GOLD #d2ad62`, `GOLD_LIGHT #f6e0a0`, `GOLD_DARK #5e4420` | `Constants.top_color(T_GOLD)` = `(0.92,0.76,0.32)` — a brighter, greener gold | `UITheme.GOLD` / `GOLD_LIGHT` |
| 10 | Body text colour | `TEXT #ece8f6` | `Color(0.97,0.97,1.0)` on buttons | `UITheme.TEXT` |
| 11 | Muted text colour | `TEXT_MUTED #8f8aa8` | `Constants.AMBIENT_TINT` = `(0.72,0.78,0.92)` — a pale blue, far brighter than muted | `UITheme.TEXT_MUTED` |
| 12 | Label outline | `OUTLINE #07070f`, `outline_size 4` | `Color(0.06,0.06,0.12)`, `outline_size 4` | `UITheme.OUTLINE` via `make_label` |
| 13 | Background | `character_select.gd:218-221`: `ColorRect` `Color("0b0b18")`. `main_menu.gd` : animated `MenuBackdrop` `#1b1838 → #06060c` | `ColorRect` `Constants.SKY_COLOR` = `(0.16,0.22,0.34)` — a mid blue-grey, much lighter than either neighbour | `Color("0b0b18")`, matching the screen it is entered from |
| 14 | Inner margin | `MarginContainer` inside the panel (`inventory_ui.gd:747-752`, `crafting_ui.gd:392-397`, `keybind_menu.gd:40-45`) | none; only the stylebox's content margin | `MarginContainer`, 18 px all round |
| 15 | Font sizes | `main_menu`: title 76 / subtitle 20 / button 22 / small 14. `character_select`: title plate 24, labels 13. `inventory_ui` / `crafting_ui`: title plate 22 | title 44, label 18, body 20 | title plate 24, label 14, body 16, buttons 18, tabs 14 |
| 16 | `ProgressBar` | **nothing in the kit styles one** — `loading_screen.gd:157` hand-rolls it with `StyleBoxFlat` | default Godot `ProgressBar` | styled in `UITheme.theme()` (STEP 3) so every screen gets it |
| 17 | Separators | theme styles `HSeparator` / `VSeparator` with a 2 px `GOLD_DARK` `StyleBoxLine` (`ui_theme.gd:223-231`) and nothing uses one on this screen | `_make_spacer(N)` — an empty `Control` | keep the spacers, add an `HSeparator` under the title |

### What must NOT change

The layout and every behaviour. Two columns — form on the left, map preview on
the right — the `PREVIEW_DELAY` debounce, `_random_text`, the seed-to-int
display, the `ButtonGroup`s, `GameSession.world_draft`, the `pregen`
`preview_ready` connection and its `_exit_tree()` disconnect, the `ui_cancel`
handler, `_thousands()`, and `seed_to_int()` delegating to `WorldSeed`. This is
a restyle, not a redesign.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The kit, and who uses it

```bash
cat scripts/ui/ui_theme.gd
ls -la assets/ui/
ls -la assets/fonts/
grep -rn "theme = UITheme.theme()" scripts/ui/
grep -rln "StyleBoxFlat" scripts/ui/
grep -n "UITheme" scripts/ui/world_create.gd || echo "world_create.gd: NO UITheme USAGE AT ALL"
sed -n '145,160p' .clinerules
```

### 0.2 — The screen as it is, and its neighbours

```bash
cat scenes/ui/world_create.tscn
cat scenes/ui/main_menu.tscn
cat scripts/ui/world_create.gd
sed -n '78,125p'  scripts/ui/main_menu.gd
sed -n '300,350p' scripts/ui/main_menu.gd
sed -n '100,215p' scripts/ui/character_select.gd
sed -n '730,800p' scripts/ui/inventory_ui.gd
sed -n '375,440p' scripts/ui/crafting_ui.gd
```

### 0.3 — The before screenshots

Launch the game and capture, in this order, so the mismatch is on record:

1. Main menu.
2. Character creation.
3. **World creation** (New World → character → world).

Paste all three. (3) next to (2) is the whole bug.

### 0.4 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/ui_probe.gd       2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/creation_probe.gd 2>&1 | tail -8 || echo "probe missing"
```

`ui_probe` is the gate for this fix. Write down its `PASS=`.

---

## STEP 1 — IMPLEMENT: the build helpers become the kit

**File:** `scripts/ui/world_create.gd`.

Work top to bottom. Nothing below the "Seed" banner comment (line 246) changes
except `_build_preview_column()`.

### 1.1 — Constants (lines 10-14)

Replace:

```gdscript
const FONT_TITLE := 44
const FONT_LABEL := 18
const FONT_BODY := 20
const FIELD_SIZE := Vector2(440.0, 40.0)
const BUTTON_SIZE := Vector2(190.0, 44.0)
```

with sizes that match the themed screens (deviation 15):

```gdscript
# Sizes match the other screens: a UITheme.make_title plate at 24 like
# character_creation's, body text at 16 (the theme's default_font_size), muted
# field labels at 14 like main_menu's FONT_SMALL, buttons at 18 like
# main_menu's load-panel buttons, toggle tabs at 14 like character_creation's.
const FONT_TITLE := 24
const FONT_LABEL := 14
const FONT_BODY := 16
const FONT_BUTTON := 18
const FONT_TAB := 14
const FIELD_SIZE := Vector2(440.0, 40.0)
const BUTTON_SIZE := Vector2(190.0, 44.0)
const PANEL_MARGIN := 18
```

### 1.2 — Delete the three colour fields (lines 18-20)

```gdscript
var _accent: Color = Constants.top_color(Constants.T_GOLD)
var _muted: Color = Constants.AMBIENT_TINT
var _outline: Color = Color(0.06, 0.06, 0.12)
```

Delete all three. Every use is replaced by `UITheme.GOLD`, `UITheme.TEXT_MUTED`
and `UITheme.OUTLINE` below. Leave every other `var` in that block alone.

### 1.3 — `_make_button()` (line 164)

Replace the whole function:

```gdscript
func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	UITheme.style_button(b, FONT_BUTTON)
	# Every other screen kills the focus ring in favour of the hover frame, so a
	# keyboard-focused button reads the same as a hovered one.
	b.add_theme_stylebox_override("focus", UITheme.box("button_hover"))
	return b
```

### 1.4 — A tab-styled toggle, and the two callers (lines 178-195)

The size and difficulty rows are **toggles in a `ButtonGroup`**, not actions.
They need `tab` / `tab_active`, which is how `character_select.gd:195` does its
race and class pickers — otherwise the selected size is invisible.

Add:

```gdscript
# A toggle in a ButtonGroup: tab.png normal and hovered, tab_active.png pressed,
# so the chosen size / difficulty reads as chosen. character_creation's race and
# class pickers use the same frames.
func _make_toggle(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	UITheme.style_tab(b, FONT_TAB)
	b.add_theme_stylebox_override("focus", UITheme.box("tab"))
	return b
```

and change the two makers to call it. `_make_difficulty_button()`:

```gdscript
func _make_difficulty_button(value: String) -> Button:
	var b := _make_toggle(value)
	b.button_group = _difficulty_group
	b.button_pressed = value == _difficulty
	b.custom_minimum_size = Vector2(160.0, 42.0)
	b.pressed.connect(_on_difficulty_pressed.bind(value))
	return b
```

`_make_size_button()`:

```gdscript
func _make_size_button(value: String) -> Button:
	var b := _make_toggle("%s\n%s wide" % [value.capitalize(), _thousands(WorldGenConfig.width_for(value))])
	b.button_group = _size_group
	b.button_pressed = value == _size
	b.custom_minimum_size = Vector2(120.0, 58.0)
	b.pressed.connect(_on_size_pressed.bind(value))
	return b
```

Both lose their own `toggle_mode = true` line (now in `_make_toggle`). Keep the
`custom_minimum_size` values and the two-line label text exactly as they are.

### 1.5 — Delete `_stylebox()` (lines 213-223)

Delete the whole function. It is the `.clinerules:151` violation, and after
STEP 1 and STEP 2 it has no callers. **Confirm with
`grep -n "_stylebox" scripts/ui/world_create.gd` before you commit — it must
return nothing.**

### 1.6 — `_make_label()` (line 226)

Replace the whole function. `UITheme.make_label()` applies the font, the size,
the colour, `OUTLINE` and `outline_size 4` in one call (`ui_theme.gd:101-113`),
which is precisely the five overrides this function was doing by hand.

```gdscript
func _make_label(text: String, size: int, color: Color = UITheme.TEXT, centered: bool = true) -> Label:
	var l := UITheme.make_label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l
```

Note the signature change: `color` now has a default, so it matches
`main_menu.gd:333`'s helper exactly. Every call site passes a colour anyway.

### 1.7 — `_make_field()` (line 205)

The theme styles `LineEdit` (deviation 8), so the hand-set font size is the only
thing left and `FONT_BODY` now matches the theme default:

```gdscript
func _make_field(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size = FIELD_SIZE
	e.add_theme_font_size_override("font_size", FONT_BODY)
	return e
```

Only the constant's value changed (20 → 16, in 1.1). Leave `_make_spacer()`
(line 239) exactly as it is — `main_menu.gd:341` has the identical helper.

---

## STEP 2 — IMPLEMENT: `_build()` and the preview column

### 2.1 — `_build()` (lines 70-157)

Four changes: set the theme, darken the background, swap the panel frame for the
9-slice, and add the `MarginContainer`. Replace lines 70-98 — from `func _build()`
down to and including `columns.add_child(_build_preview_column())` — with:

```gdscript
func _build() -> void:
	# .clinerules: every UI sets the kit on its root. This is what gives the
	# screen PixelifySans and the themed LineEdit, Button and PanelContainer.
	theme = UITheme.theme()

	var bg := ColorRect.new()
	bg.name = "Background"
	# The same flat near-black as character_creation, which is the screen this
	# one is entered from. SKY_COLOR is a mid blue-grey and read as a different
	# game next to it.
	bg.color = Color("0b0b18")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UITheme.box("panel"))
	center.add_child(panel)

	# Inner margin, as inventory, crafting and the keybind menu all do: the
	# 9-slice frame's own border is art, not padding.
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", PANEL_MARGIN)
	margin.add_theme_constant_override("margin_right", PANEL_MARGIN)
	margin.add_theme_constant_override("margin_top", PANEL_MARGIN)
	margin.add_theme_constant_override("margin_bottom", PANEL_MARGIN)
	panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)
	outer.add_child(UITheme.make_title("World Creation", FONT_TITLE))
	outer.add_child(HSeparator.new())
	outer.add_child(_make_spacer(6))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	outer.add_child(columns)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	columns.add_child(column)
	columns.add_child(_build_preview_column())
```

`UITheme.make_title()` returns a `PanelContainer` with
`size_flags_horizontal = SIZE_SHRINK_CENTER` and
`mouse_filter = MOUSE_FILTER_IGNORE` already set (`ui_theme.gd:117-130`), so the
old `_make_label("World Creation", 44, Color(1,1,1))` and the `_make_spacer(14)`
after it both go. The `HSeparator` is styled by the theme (deviation 17).

### 2.2 — The six `_muted` labels (lines 100-141)

Six `_make_label(..., _muted, false)` calls become
`_make_label(..., UITheme.TEXT_MUTED, false)`, and the two long explanatory
lines are the ones the muted colour exists for. The six, in order:

| Line | Text |
|---|---|
| 100 | `"World name"` |
| 105 | `"Seed"` |
| 124 | `"World size"` |
| 131 | `"Every size is 4,000 tiles deep. Same seed + same size = same world."` |
| 134 | `"Difficulty"` |
| 141 | `"Difficulty tuning lands with the combat and survival systems."` |

and the `_seed_value_label` at line 120. Each keeps its `FONT_LABEL` size and
its `false` for `centered`; only `_muted` → `UITheme.TEXT_MUTED`.

Leave the body of lines 101-157 otherwise untouched: `_name_edit`, `_seed_edit`,
the `Randomize` button and its `Vector2(140.0, 40.0)`, the three rows, the
`actions` `HBoxContainer` with `ALIGNMENT_CENTER`, `Back`, `Create World` and
both `BUTTON_SIZE`s all stay.

### 2.3 — `_build_preview_column()` (lines 271-304)

Two changes: the frame around the map, and the four muted labels.

```gdscript
func _build_preview_column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.add_child(_make_label("World map  (yellow mark = where you start)", FONT_LABEL, UITheme.TEXT_MUTED, false))

	# The inset frame the kit uses for a recessed field — the same one the theme
	# puts behind a LineEdit — instead of a hand-made flat box.
	var frame := PanelContainer.new()
	frame.name = "PreviewFrame"
	frame.add_theme_stylebox_override("panel", UITheme.box("inset", 4.0))
	col.add_child(frame)
	_preview_rect = TextureRect.new()
	_preview_rect.custom_minimum_size = PREVIEW_SIZE
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(_preview_rect)

	_preview_bar = ProgressBar.new()
	_preview_bar.min_value = 0.0
	_preview_bar.max_value = 1.0
	_preview_bar.show_percentage = false
	_preview_bar.custom_minimum_size = Vector2(PREVIEW_SIZE.x, 8.0)
	col.add_child(_preview_bar)

	_preview_status = _make_label("", FONT_LABEL, UITheme.TEXT_MUTED, false)
	_preview_status.custom_minimum_size = Vector2(PREVIEW_SIZE.x, 0.0)
	_preview_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_preview_status)
	col.add_child(_make_label("The whole world, sky to bedrock. Create uses this exact world.", FONT_LABEL, UITheme.TEXT_MUTED, false))

	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = PREVIEW_DELAY
	_preview_timer.timeout.connect(_request_preview)
	add_child(_preview_timer)
	return col
```

`PREVIEW_SIZE`, `PREVIEW_DELAY`, the texture filter, the stretch mode, the
autowrap and the timer are all unchanged.

---

## STEP 3 — IMPLEMENT: the kit gains a `ProgressBar` style

**File:** `scripts/ui/ui_theme.gd`, inside `theme()`.

Deviation 16 is a genuine hole in the kit, not a `world_create` mistake: nothing
in `UITheme` styles a `ProgressBar`, which is why `loading_screen.gd:157`
hand-rolls one with `StyleBoxFlat`. Fill the hole once, in the kit, and both
screens get it.

Insert after the `PanelContainer` / `Panel` / `TooltipPanel` block
(`ui_theme.gd:218-221`) and before the separator block:

```gdscript
	# ProgressBar: the recessed inset as the track, the violet mana bar art as
	# the fill. Nothing in the kit styled one, so every screen with a bar
	# hand-rolled a StyleBoxFlat (.clinerules forbids that).
	t.set_stylebox("background", "ProgressBar", box("inset", 0.0))
	t.set_stylebox("fill", "ProgressBar", box("bar_mana", 0.0))
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_color("font_outline_color", "ProgressBar", OUTLINE)
	t.set_constant("outline_size", "ProgressBar", 4)
```

`assets/ui/bar_mana.png` and `assets/ui/inset.png` both exist. `bar_mana` has no
`MARGINS` entry, so `box()` uses its `6` default texture margin — add it to
`MARGINS` (line 34-39) so the 9-slice stretches correctly rather than relying on
the fallback:

```gdscript
	"tab": 6, "tab_active": 6, "tooltip": 8, "plate": 14, "bar_frame": 8,
	"bar_health": 8, "bar_mana": 8, "bar_stress": 8,
	"scroll_grabber": 4, "scroll_grabber_hover": 4, "scroll_track": 4,
```

`_theme` and `_boxes` are static caches keyed by name, so no other screen's
appearance changes — they just gain a style where they had none.

**If `ui_probe` has an assertion that counts theme entries**, this adds some.
V3 is where you find out; if it moves, do **not** bump its baseline — report the
count and ask. A theme-entry count assertion would be the one legitimate reason
to drop STEP 3 and style the bar locally instead, and if you do, say so.

---

## CONSTRAINTS

- **No `StyleBoxFlat` anywhere in `world_create.gd` when you are done.**
  `grep -n "StyleBoxFlat\|_stylebox\|corner_radius" scripts/ui/world_create.gd`
  must return nothing. That is `.clinerules:151`.
- **No hard-coded colours in `world_create.gd`** except the one background
  `Color("0b0b18")`, which is copied verbatim from `character_select.gd:220` so
  the two screens match. Everything else comes from `UITheme.*`.
- **Do not change any behaviour.** `_ready()`, `_exit_tree()`, `_process()`,
  `_unhandled_input()`, `seed_to_int()`, `_refresh_seed_label()`,
  `_effective_seed_text()`, `_schedule_preview()`, `_request_preview()`,
  `_on_preview_ready()`, `_thousands()`, `_on_randomize_pressed()`,
  `_on_size_pressed()`, `_on_difficulty_pressed()`, `_on_back_pressed()` and
  `_on_create_pressed()` are **untouched**. The `GameSession.world_draft`
  dictionary keeps exactly its five keys.
- **Do not change the layout.** Two columns, form left, preview right. Keep
  `PREVIEW_SIZE`, `PREVIEW_DELAY`, `FIELD_SIZE`, `BUTTON_SIZE`,
  `Vector2(140, 40)` for Randomize, `Vector2(160, 42)` for difficulty,
  `Vector2(120, 58)` for size, and every `separation` value.
- **Do not edit `scenes/ui/world_create.tscn`.** It is a bare `Control` with a
  script and that is correct — every screen in this project is built in code.
- **Do not edit any other UI script.** `loading_screen.gd` and `keybind_menu.gd`
  have the same defect and belong to `11_unthemed_ui_screens.md`;
  `pause_menu.gd`'s dead `StyleBoxFlat` helpers belong to
  `10_dead_code_cleanup.md`. The only non-`world_create` file this fix touches is
  `ui_theme.gd`, and only for STEP 3.
- **Do not add a new frame PNG, font or icon.** Everything used here is already
  in `assets/ui/` and `assets/fonts/`. Never hand-edit a UI PNG.
- **Do not touch** generation, the light engine, the shader, `SkyLayer`, the
  wall layer, combat, armor, bosses, renown, movement, audio, inventory or
  crafting. This fix changes no generated output; `GEN_VERSION` stays at `4`.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the violations are gone

```bash
grep -n "StyleBoxFlat\|_stylebox\|corner_radius"      scripts/ui/world_create.gd || echo "CLEAN"
grep -n "Constants.top_color\|Constants.AMBIENT_TINT\|Constants.SKY_COLOR" scripts/ui/world_create.gd || echo "CLEAN"
grep -n "_accent\|_muted\|_outline"                    scripts/ui/world_create.gd || echo "CLEAN"
grep -n "theme = UITheme.theme()"                      scripts/ui/world_create.gd
grep -c "UITheme\."                                    scripts/ui/world_create.gd
```

Required: the first three print `CLEAN`, the fourth prints one match, the fifth
prints a double-digit count.

### V2 — behaviour is untouched

```bash
git diff scripts/ui/world_create.gd | grep "^[-+]" | grep -v "^[-+][-+]" | wc -l
git diff -U0 scripts/ui/world_create.gd | grep "^[-+].*\(GameSession\|WorldSeed\|pregen\|preview_ready\|world_draft\|seed_to_int\)"
```

The second command must print **nothing** — no line touching the session, the
seed helper or the preview plumbing changed.

### V3 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/ui_probe.gd       2>&1 | tail -10
godot --headless -s res://tests/creation_probe.gd 2>&1 | tail -10
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0.4 baselines, `FAIL=0`. If `ui_probe`'s count moves because
of STEP 3, stop and report the number — do not bump the baseline. If `tests/` is
absent on your machine, say so explicitly.

### V4 — boots clean

```bash
godot --headless --path . res://scenes/ui/world_create.tscn --quit-after 120 2>&1 | grep -i "error\|warning" | head
```

No `SCRIPT ERROR`, no missing-resource warning.

### V5 — manual, side by side. This is the check that matters.

Capture the same three screens as Step 0.3 and put the new world-creation shot
next to the old one **and** next to character creation. Confirm each:

1. **Font.** Every word on the screen is `PixelifySans`, crisp, no
   antialiasing. Hold the new and old shots side by side — the old one is a
   smooth system sans.
2. **Frames.** The outer panel and the map frame are the pixel-art 9-slices from
   `assets/ui/`, with **square corners**. No rounded 4 px radius anywhere.
3. **Title.** A gold `plate.png` with `World Creation` centred on it, the same
   plate as `Who climbs out of the dark?` on character creation and `Inventory`
   in the inventory.
4. **Background.** The same near-black `#0b0b18` as character creation. Alt-tab
   between the two screens; the background does not shift.
5. **Buttons.** `Back` and `Create World` use `button.png`; hovering lightens the
   **text** to `GOLD_LIGHT` rather than flooding the button with solid gold.
   Compare against the main menu's buttons.
6. **Toggles.** Click through the four world sizes and the three difficulties:
   the selected one shows `tab_active.png` and is unmistakable at a glance. This
   is the single biggest usability win here — before the fix the selected size
   was indistinguishable.
7. **Fields.** Both `LineEdit`s sit in the recessed `inset.png` frame with a
   gold caret, muted placeholder text and a violet selection highlight, matching
   the name field on character creation.
8. **Progress bar.** Type in the seed field to kick off a preview: the bar
   appears in the recessed track with a violet fill, not as a default grey
   Godot bar.
9. **Spacing.** The panel has real breathing room at its edges; nothing is
   jammed against the frame art.
10. **Behaviour.** Type a seed → the preview regenerates after the debounce;
    blank the field → the random-seed line appears; `Randomize` → a new seed;
    pick a size → the preview regenerates; `Esc` and `Back` → character
    creation with every choice intact; `Create World` → the loading screen.

Paste the before/after pair and the world-creation-next-to-character-creation
pair.

---

## COMMIT

One commit, after V1-V5 are clean:

```
Fix B6: world creation adopts the Deep Well UI kit

world_create.gd was one of three screens that never adopted UITheme. It set no
theme, so it rendered in Godot's default system font instead of PixelifySans,
and it built its own StyleBoxFlats with 4px corner radii from Constants palette
colours instead of the 9-slice frames in assets/ui/ — which .clinerules:151
forbids in as many words. Entered straight from character creation, it read as
a different game.

Now: theme = UITheme.theme() on the root; UITheme.box("panel") and
box("inset") for frames; UITheme.make_title for the heading; style_button for
the actions; style_tab for the world-size and difficulty toggles, which were
using the action-button style and so gave no visible selected state; GOLD /
TEXT / TEXT_MUTED / OUTLINE for every colour; the #0b0b18 background
character creation uses; a MarginContainer inside the panel; and font sizes
matched to the other screens. _stylebox() is deleted.

UITheme.theme() gains a ProgressBar style — a hole in the kit that made every
screen with a bar hand-roll a StyleBoxFlat.

Layout and behaviour are unchanged: two columns, the same debounced preview, the
same ButtonGroups, the same world_draft keys.

GEN_VERSION unchanged (4).
```

---

## REPORT BACK

1. Step 0.1 output, raw — in particular `world_create.gd: NO UITheme USAGE AT
   ALL` and the `StyleBoxFlat` file list.
2. Step 0.3's three before screenshots.
3. V1's five lines.
4. V2's second command's output (must be empty) and the diff line count.
5. V3's probe table, baseline → final. **If `ui_probe` moved, the number and
   why, before you commit.** Or an explicit statement that `tests/` is absent.
6. V4's clean boot.
7. V5's two screenshot pairs, and a line-by-line yes/no against its ten points.
8. `git diff --stat`. Expect exactly two files:
   `scripts/ui/world_create.gd` and `scripts/ui/ui_theme.gd`.
   **`scenes/ui/world_create.tscn` and every other `scripts/ui/*.gd` must not
   appear.**
9. Anything you could not do, and the exact blocker.
