# FIX 11 — the loading screen and the keybind menu also ignore the UI kit

Self-contained. You do not need to read any other file in this pack.

**Depends on one thing:** STEP 2 uses a `ProgressBar` style in
`UITheme.theme()`. If `06_world_creation_restyle.md` has already landed, its
STEP 3 added it and you skip STEP 2 here. Step 0 checks.

---

## CONTEXT

`06_world_creation_restyle.md` fixes the world-creation screen, which is what
the brief asked about. While reading every UI screen to find how it deviated, two
more turned up with the identical defect — and they are on the same path the
player walks in the first thirty seconds:

```
main menu  →  character creation  →  world creation  →  LOADING SCREEN  →  game
                                          ↕
                                   KEYBIND MENU (from Settings)
```

Who sets the kit on its root:

```
theme = UITheme.theme()      main_menu.gd:80   character_select.gd:107
                             inventory_ui.gd:314   crafting_ui.gd:387
                             pause_menu.gd:56   renown_screen.gd:93
no theme, own StyleBoxFlat   world_create.gd   loading_screen.gd   keybind_menu.gd
```

`.clinerules:151`:

> Every UI uses `UITheme` (`scripts/ui/ui_theme.gd`): `theme = UITheme.theme()`
> on the root, `UITheme.box(...)` for frames, `UITheme.make_icon(id)` for items.
> **No `StyleBoxFlat`, no hard-coded colors.**

Both files violate every clause of that.

### `scripts/ui/loading_screen.gd`

- No `theme` on the root → Godot's default system font, not `PixelifySans`.
- `_stylebox()` (line 205) builds `StyleBoxFlat`s; `_make_button()` (line 194)
  and the `ProgressBar` at line 157 use them.
- Background `ColorRect` is `Constants.SKY_COLOR` (line 129) — a mid blue-grey
  `(0.16, 0.22, 0.34)`, the same mismatch world creation has, and it sits
  **between** world creation and the game.
- Hand-rolled `ProgressBar` styling (line 157) because nothing in `UITheme`
  styles one.
- Own `_accent` / `_outline` colour fields and its own `_make_label()` with four
  manual theme overrides.

This is the screen the player stares at for several seconds while a 13,000 ×
4,000 world generates, so it gets more attention than almost any other.

### `scripts/ui/keybind_menu.gd`

- No `theme` on the root (line 26 onward builds the tree without one).
- Background `ColorRect` `Constants.SKY_COLOR` (line 27).
- Panel frame `_stylebox(Constants.SKY_COLOR.darkened(0.30), _accent)` (line 37)
  — a `StyleBoxFlat` with a 2 px border, exactly the pattern world creation had.
- `_stylebox()` at line 162, `_make_button()` at line 130 with its own
  hover/pressed/focus flat boxes, its own `_make_label()` at line 146.
- Reached from the main menu's **Settings** button
  (`main_menu.gd` `_on_settings_pressed`), so it opens directly from a fully
  themed screen.

### What must NOT change

Every behaviour. For the loading screen: the `WorldPregen` polling, the progress
value, the pass-name readout, the scene transition into `main.tscn`, and the
timing. For the keybind menu: `InputBindings`, the rebind capture flow, the
reset-to-defaults action, the save, and the escape handling. These are restyles.

---

## STEP 0 — INVESTIGATE (no code yet)

Paste the raw output of all of it.

### 0.1 — The two files and the kit

```bash
cat scripts/ui/ui_theme.gd
cat scripts/ui/loading_screen.gd
cat scripts/ui/keybind_menu.gd
ls -la assets/ui/
grep -rn "theme = UITheme.theme()" scripts/ui/
grep -rln "StyleBoxFlat" scripts/ui/
grep -n "UITheme" scripts/ui/loading_screen.gd || echo "loading_screen.gd: NO UITheme USAGE"
grep -n "UITheme" scripts/ui/keybind_menu.gd   || echo "keybind_menu.gd: NO UITheme USAGE"
sed -n '145,160p' .clinerules
```

### 0.2 — Is the `ProgressBar` style already in the kit?

```bash
grep -n "ProgressBar" scripts/ui/ui_theme.gd && echo "ALREADY THERE — SKIP STEP 2" || echo "NOT THERE — DO STEP 2"
grep -n "bar_mana\|bar_frame\|bar_health" scripts/ui/ui_theme.gd
ls assets/ui/ | grep bar
```

### 0.3 — Which scenes do these screens live in?

```bash
cat scenes/ui/loading_screen.tscn
cat scenes/ui/keybind_menu.tscn
grep -rn "LOADING_SCENE\|loading_screen\|keybind" scripts/core/game_session.gd scripts/ui/main_menu.gd | head
```

Expect bare `Control` roots with a script, as every screen in this project has.
**Do not edit either `.tscn`.**

### 0.4 — Before screenshots

Capture, in order: main menu, character creation, world creation, **loading
screen** (take it during generation — a large world size gives you time),
Settings → **keybind menu**. Paste all five. The loading screen next to world
creation, and the keybind menu next to the main menu, are the two mismatches.

### 0.5 — Baseline

```bash
ls tests/ 2>/dev/null || echo "NO tests/ DIRECTORY"
godot --headless -s res://tests/ui_probe.gd       2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/creation_probe.gd 2>&1 | tail -8 || echo "probe missing"
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8 || echo "probe missing"
```

---

## STEP 1 — IMPLEMENT: `loading_screen.gd` adopts the kit

**File:** `scripts/ui/loading_screen.gd`.

Six changes. The pattern is the same for both files, so read it once.

### 1.1 — Set the theme, darken the background

In `_build()` (the function containing line 128), make the theme the first
statement and change the background colour:

```gdscript
	# .clinerules: every UI sets the kit on its root.
	theme = UITheme.theme()

	var bg := ColorRect.new()
	bg.name = "Background"
	# The same flat near-black as character creation and world creation, so the
	# three screens the player sees back to back do not shift colour.
	bg.color = Color("0b0b18")
```

Everything else about the `ColorRect` — `mouse_filter`, the anchors preset —
stays.

### 1.2 — `_make_button()` (line 194)

Replace the whole function:

```gdscript
func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	UITheme.style_button(b, FONT_BODY)
	b.add_theme_stylebox_override("focus", UITheme.box("button_hover"))
	return b
```

If `FONT_BODY` is larger than `18`, set it to `18` to match the other screens'
button size. Do not change `BUTTON_SIZE` or any `custom_minimum_size`.

### 1.3 — `_make_label()` (the function containing line 222)

Replace its body with the kit call, keeping the signature the caller uses:

```gdscript
func _make_label(text: String, size: int, color: Color = UITheme.TEXT, centered: bool = true) -> Label:
	var l := UITheme.make_label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l
```

`UITheme.make_label()` applies the font, size, colour, `OUTLINE` and
`outline_size 4` in one call (`ui_theme.gd:101-113`) — which is exactly the
overrides being replaced.

### 1.4 — The `ProgressBar` (line 157)

Delete both `add_theme_stylebox_override` calls on it. After STEP 2 (or after
`06`'s STEP 3) `UITheme.theme()` styles `ProgressBar`, and the root theme
cascades to it. The bar keeps its `min_value`, `max_value`,
`show_percentage` and `custom_minimum_size`.

### 1.5 — Panel frames

Every `_stylebox(...)` used as a `PanelContainer` panel becomes
`UITheme.box("panel")`; any used as a recessed field or well becomes
`UITheme.box("inset", 4.0)`. Grep the file for `_stylebox` and convert each call
site by which of the two it is.

If the screen has a heading, replace the plain title `Label` with
`UITheme.make_title(text, 24)`, matching character creation.

### 1.6 — Delete `_stylebox()` and the colour fields

Delete `_stylebox()` (line 205) and the `_accent` / `_outline` / `_muted` fields.
Replace their uses with `UITheme.GOLD`, `UITheme.OUTLINE` and
`UITheme.TEXT_MUTED`.

**Confirm before committing:**

```bash
grep -n "StyleBoxFlat\|_stylebox\|corner_radius\|_accent\|_outline\|Constants.SKY_COLOR\|Constants.top_color\|Constants.AMBIENT_TINT" scripts/ui/loading_screen.gd || echo "CLEAN"
```

---

## STEP 2 — IMPLEMENT: the kit gains a `ProgressBar` style

Skip if Step 0.2 said `ALREADY THERE`.

**File:** `scripts/ui/ui_theme.gd`, inside `theme()`.

Nothing in the kit styles a `ProgressBar`, which is why the loading screen
hand-rolls one. Insert after the `PanelContainer` / `Panel` / `TooltipPanel`
block (line 218-221), before the separator block:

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

and add the three bar frames to `MARGINS` (line 34-39) so their 9-slices stretch
correctly instead of falling back to the `6` default:

```gdscript
	"tab": 6, "tab_active": 6, "tooltip": 8, "plate": 14, "bar_frame": 8,
	"bar_health": 8, "bar_mana": 8, "bar_stress": 8,
	"scroll_grabber": 4, "scroll_grabber_hover": 4, "scroll_track": 4,
```

`assets/ui/inset.png`, `bar_mana.png`, `bar_health.png`, `bar_frame.png` and
`bar_stress.png` all exist. `_theme` and `_boxes` are static caches keyed by
name, so no existing screen's appearance changes — they gain a style where they
had none.

**If `ui_probe` counts theme entries**, this moves that count. V3 tells you. Do
**not** bump its baseline — report the number and ask; the legitimate fallback
is to style the bar locally in `loading_screen.gd` with `UITheme.box()` calls and
drop STEP 2.

---

## STEP 3 — IMPLEMENT: `keybind_menu.gd` adopts the kit

**File:** `scripts/ui/keybind_menu.gd`.

Exactly the same six changes as STEP 1, against this file's own line numbers:

| Change | Here |
|---|---|
| `theme = UITheme.theme()` as the first statement of `_build()` | before line 26 |
| Background `ColorRect` `Constants.SKY_COLOR` → `Color("0b0b18")` | line 27 |
| Panel `_stylebox(Constants.SKY_COLOR.darkened(0.30), _accent)` → `UITheme.box("panel")` | line 37 |
| `_make_button()` → `UITheme.style_button(b, FONT_BUTTON)` + `focus = box("button_hover")` | line 130 |
| `_make_label()` → wrap `UITheme.make_label()` | line 146 |
| Delete `_stylebox()` and the `_accent` / `_outline` fields | line 162 |

Two extras specific to this screen:

**3.1 — A title plate.** The menu has a heading; make it
`UITheme.make_title("Controls", 24)` (use the screen's existing heading text) so
it matches `Who climbs out of the dark?`, `Inventory`, `Crafting`, `Paused` and
`Renown`.

**3.2 — The rebind rows.** Each row has a key-name button that the player clicks
to capture a new binding. That is a **toggle-like** control with an active state,
not an action button: while it is waiting for a keypress it must look pressed.
Style those with `UITheme.style_tab(b, 14)` — `tab.png` normal and hovered,
`tab_active.png` pressed — exactly as `character_select.gd:195` does for its
pickers, and set `button_pressed = true` on the row that is capturing. The
`Reset to defaults`, `Save` and `Back` buttons stay `style_button`.

Keep the `MarginContainer` already at line 40-45 — it is correct and the other
themed screens do the same — and keep every `separation`, `custom_minimum_size`
and row layout value.

**Confirm:**

```bash
grep -n "StyleBoxFlat\|_stylebox\|corner_radius\|_accent\|_outline\|Constants.SKY_COLOR\|Constants.top_color\|Constants.AMBIENT_TINT" scripts/ui/keybind_menu.gd || echo "CLEAN"
```

---

## CONSTRAINTS

- **No `StyleBoxFlat` left in either file.** That is `.clinerules:151`.
- **No hard-coded colours** in either file except the one background
  `Color("0b0b18")`, copied verbatim from `character_select.gd:220`.
- **Change no behaviour.** `loading_screen.gd`: the `WorldPregen` poll, the
  progress value, the pass-name text, `GameSession.go_to()` and the transition
  timing are untouched. `keybind_menu.gd`: `InputBindings`, the capture flow,
  reset-to-defaults, the save and the `ui_cancel` handling are untouched.
- **Change no layout.** Keep every container, every `separation`, every
  `custom_minimum_size`, every anchor preset and every `alignment`.
- **Do not edit `scenes/ui/loading_screen.tscn` or
  `scenes/ui/keybind_menu.tscn`.** Both are bare `Control` roots with a script,
  which is correct — every screen in this project is built in code.
- **Do not edit `world_create.gd`.** `06_world_creation_restyle.md` owns it. If
  both land in one session, `ui_theme.gd` is the only file they share — apply
  one, verify, then the other, and whichever runs second skips the `ProgressBar`
  step.
- **Do not edit `pause_menu.gd`.** Its dead `_button_style()` /
  `_panel_style()` leftovers belong to `10_dead_code_cleanup.md`.
- **Do not edit any other UI script**, the HUD, the hotbar, or
  `renown_hud.gd` / `combat_hud.gd`.
- **Do not add a new frame PNG, font or icon.** Everything used here is already
  in `assets/ui/` and `assets/fonts/`. Never hand-edit a UI PNG;
  `.clinerules:151` says art comes from `cline_tasks/art_tools/`.
- **Do not touch** generation, the light engine, the shader, `SkyLayer`, the
  wall layer, combat, armor, bosses, renown, movement or audio. No generated
  output changes; `GEN_VERSION` stays as it is.
- **TABS, not spaces.** Type every variable. `absf()` / `absi()`, never `abs()`.
- Do not lower any probe's `PASS=` baseline.

---

## VERIFY

### V1 — the violations are gone

```bash
for f in scripts/ui/loading_screen.gd scripts/ui/keybind_menu.gd; do
  echo "== $f"
  grep -n "StyleBoxFlat\|_stylebox\|corner_radius" "$f" || echo "   CLEAN frames"
  grep -n "Constants.SKY_COLOR\|Constants.top_color\|Constants.AMBIENT_TINT" "$f" || echo "   CLEAN colours"
  grep -n "_accent\|_outline\|_muted" "$f" || echo "   CLEAN fields"
  grep -n "theme = UITheme.theme()" "$f"
  printf "   UITheme refs: "; grep -c "UITheme\." "$f"
done
grep -rln "StyleBoxFlat" scripts/ui/
```

Required: both files clean, both set the theme, both with a double-digit
`UITheme.` count. The last command should list only `pause_menu.gd` (dead
helpers, `10_dead_code_cleanup.md`'s job) and, if `06` has not landed yet,
`world_create.gd`.

### V2 — behaviour is untouched

```bash
git diff -U0 scripts/ui/loading_screen.gd | grep "^[-+].*\(GameSession\|pregen\|WorldPregen\|go_to\|progress\|pass_started\|take_pregenerated\)"
git diff -U0 scripts/ui/keybind_menu.gd   | grep "^[-+].*\(InputBindings\|InputMap\|save\|reset\|action\|event\)"
```

Both must print **nothing**.

### V3 — the real probes, if they exist

```bash
godot --headless --import
godot --headless -s res://tests/ui_probe.gd       2>&1 | tail -10
godot --headless -s res://tests/creation_probe.gd 2>&1 | tail -10
godot --headless -s res://tests/gameplay_probe.gd 2>&1 | tail -8
GODOT=godot bash cline_tasks/tools/run_tests.sh   2>&1 | tail -30
```

All at their Step 0.5 baselines, `FAIL=0`. If `ui_probe` moved because of
STEP 2, **stop and report the number** — do not bump the baseline. If `tests/`
is absent, say so.

### V4 — both screens boot clean

```bash
godot --headless --path . res://scenes/ui/loading_screen.tscn --quit-after 150 2>&1 | grep -i "error\|warning" | head
godot --headless --path . res://scenes/ui/keybind_menu.tscn   --quit-after 150 2>&1 | grep -i "error\|warning" | head
```

No `SCRIPT ERROR`, no missing-resource warning.

### V5 — manual, side by side. This is the check that matters.

Capture the same five screens as Step 0.4 and compare each new shot against both
its old self and its neighbour in the flow.

**Loading screen** (pick the largest world size so it stays up long enough):

1. `PixelifySans` throughout, crisp, no antialiasing.
2. Background is the same `#0b0b18` as world creation — alt-tab between the two,
   nothing shifts.
3. The progress bar sits in the recessed `inset.png` track with a violet fill,
   not a default grey Godot bar.
4. Any panel is the 9-slice `panel.png` with **square corners**.
5. The pass-name readout still updates as generation proceeds, and the screen
   still hands over to the game.

**Keybind menu** (main menu → Settings):

6. `PixelifySans`, `#0b0b18` background, `panel.png` frame, square corners.
7. A gold `plate.png` title, matching the main menu you just came from.
8. Click a binding row: it shows `tab_active.png` while it waits for a key, so
   "press a key now" is unmistakable. This is the biggest usability change here.
9. Press a key → the binding updates. `Reset to defaults` → defaults.
   `Save` → persists. Reopen the menu and the new binding is still there.
10. `Esc` → back to the main menu.
11. Play the game and confirm the rebound key actually works.

Paste: loading-screen before/after, keybind before/after, and the keybind menu
next to the main menu.

---

## COMMIT

One commit, after V1-V5 are clean:

```
Loading screen and keybind menu adopt the Deep Well UI kit

Both were, with world creation, among the three screens that never adopted
UITheme. Neither set theme = UITheme.theme(), so both rendered in Godot's
default system font instead of PixelifySans; both built their own StyleBoxFlats
from Constants.SKY_COLOR and Constants.top_color(T_GOLD) instead of the 9-slice
frames in assets/ui/ — which .clinerules:151 forbids in as many words. The
loading screen sits between world creation and the game, and the keybind menu
opens straight from the main menu, so both were seen next to fully themed
screens.

Now: the kit on both roots; box("panel") / box("inset") for frames;
make_title for the headings; style_button for actions; style_tab for the
keybind capture rows, which had no visible "press a key now" state; GOLD /
TEXT / TEXT_MUTED / OUTLINE for colours; the #0b0b18 background character
creation uses. _stylebox() is deleted from both.

UITheme.theme() gains a ProgressBar style, and the three bar frames gain
MARGINS entries — a hole in the kit that was the reason the loading screen
hand-rolled its bar.

Layout and behaviour are unchanged in both: same containers, same spacing, same
WorldPregen polling and scene transition, same InputBindings capture, reset and
save.

GEN_VERSION unchanged.
```

If `06_world_creation_restyle.md` already added the `ProgressBar` style, drop
that paragraph.

---

## REPORT BACK

1. Step 0.1 output, raw — in particular the two `NO UITheme USAGE` lines and the
   `StyleBoxFlat` file list.
2. **Step 0.2's answer**: was the `ProgressBar` style already in the kit?
3. Step 0.4's five before screenshots.
4. V1's output for both files, and the final `StyleBoxFlat` file list.
5. V2's two commands' output — both must be empty.
6. V3's probe table, baseline → final. **If `ui_probe` moved, the number and
   why, before you commit.** Or an explicit statement that `tests/` is absent.
7. V4's two clean boots.
8. V5's three screenshot pairs, and a yes/no against its eleven points.
9. `git diff --stat`. Expect at most three files:
   `scripts/ui/loading_screen.gd`, `scripts/ui/keybind_menu.gd`,
   `scripts/ui/ui_theme.gd`.
   **No `.tscn`, no `world_create.gd`, no `pause_menu.gd`, nothing outside
   `scripts/ui/`.**
10. Anything you could not do, and the exact blocker.
