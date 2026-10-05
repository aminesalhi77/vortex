# Task 15d — "Who climbs out of the dark?": the creation screen and the new menu flow

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15c. Apply **after task 14i** (both touch the menu flow). Read **`15_character_creation.md` §3 and §2.4**, and the task-15 brief §14, first.

## What the user wants (read this before anything else)
The first thing a player sees. It should feel like meeting a stranger they will spend forty hours with, not filling in a form:
- New → **Character** → World → game. World creation's Back returns to the character with every choice intact;
- a live preview at **exactly 4×** (the in-game look), Surface / Cave / Dark backdrops, Idle / Walk / Run / Attack / Dodge, turn left / right, a true-size inset showing the real in-game size;
- six race cards with portraits, Male / Female, the people's lore and trait cards (green ＋ / red −) with stat chips vs Human;
- six tabs (Body, Head, Face, Hair, Clothes, Marks): every category has a **Type** row (thumbnails) and, if it has one, a **Color** row (swatches); per-tab 🎲 and 🔒;
- 🎲 Randomize (usually harmonious, sometimes wild; it rolls the race too unless the race is locked), Undo / Redo (50 steps);
- a name field (20 chars) with a race-flavoured 🎲; four class cards with their bonuses;
- clicking a race plays a sample of its voice (once 15g is in), and a low ambience runs under the screen;
- Create writes the character block and moves on; fully keyboard and controller navigable; every state from `UITheme`.

## What is in the package
Copy `cline_tasks/files/step15d/` into the project root.

| File | What |
|---|---|
| `scripts/ui/character_select.gd` | the whole screen (rewrite; the scene `scenes/ui/character_select.tscn` and `GameSession.CHARACTER_SELECT_SCENE` stay) |
| `tests/creation_probe.gd` | 38 checks |

## What changes in existing files
1. **`scripts/ui/main_menu.gd`** — New World goes to the character first:
   ```gdscript
   func _on_new_world_pressed() -> void:
   	# Task 15d: New -> Character -> World -> Loading (doc §0 contradictions table).
   	GameSession.go_to(GameSession.CHARACTER_SELECT_SCENE)
   ```
   (If 14i changed this handler, keep its other lines and change only the destination.)
2. **`scripts/ui/world_create.gd`**
   - Back → `GameSession.go_to(GameSession.CHARACTER_SELECT_SCENE)` (comment: back to the character, every choice intact).
   - Create, after `GameSession.world_draft` is filled → `GameSession.go_to(GameSession.LOADING_SCENE)` (the character was made first; world creation is the last step).
3. **`project.godot`** — under `[display]`, after `window/stretch/mode="canvas_items"`, add `window/stretch/aspect="expand"` (§3.1: the layout uses the extra width on wide screens instead of letterboxing).
4. **`cline_tasks/tools/run_tests.sh`** — add `creation_probe:25:15d`.

If your character screen scene has extra nodes from another task, the script builds its whole tree in code; keep the scene as a bare `Control` with this script.

## How it works (debug reference)
- **Layout** (§3.1, virtual 1280×720, recomputed on resize by `layout_for(size)`): title row; middle row = Preview (≥ 384 px) | Race | Customize, the extra width shared 352 : 496; bottom bar 148 px = Name | Class | Create / Back. No region overlaps at 1280×720, 1680×720 or 1280×800.
- **Preview** — a `CharacterRig` at scale 4 with nearest filtering (never a fractional scale), on a backdrop drawn from the three backdrop colour sets; a second rig at true size in the corner inset; a third one renders thumbnails (`rig.thumbnail(kind, size)`: head / torso / legs / feet / body crops, only the crop is colourised).
- **Race cards** show a portrait of each race's default look. Switching race resets only the race-specific fields (skin, pattern, head, ears, feature and their colours); switching gender swaps to that gender's heads and keeps everything else.
- **Tabs** come from `character_options.json` (`tabs`, per-race / per-gender lists): the Type row shows exactly `allowed(field, race, gender)`, the Color row the field's colour category. Each tab has 🎲 (randomize just this tab) and 🔒 (exclude it from the big 🎲).
- **Randomize** uses `CharacterData.randomize` (seeded, harmonious scheme, contrast check; a 4 % "wild" roll).
- **Undo / Redo**: 50 snapshots of the appearance + race + class + name.
- **Voice preview**: clicking a race calls `PlayerVoice.preview(self, race, gender)` if `scripts/entities/player_voice.gd` exists (15g) — loaded by path, so this task works alone. **Ambience**: `assets/audio/ambient/creation_dark.ogg` loops at −12 dB if it exists (15g ships it).
- **Confirm**: builds the §4.1 block with `CharacterData.new_character` + the appearance, runs it through `normalize`, stores it in `GameSession.character` (and `character_draft` for old callers), goes to world creation. Reopening the screen reads `GameSession.character` back.
- Probe API (used by `creation_probe`): `layout_rects()`, `type_counts()`, `build_tab_now()`, `select_race()`, `set_gender()`, `set_field()`, `set_tab()`, `randomize_all()`, `randomize_tab()`, `undo()`, `redo()`, `current_character()`, `preview_rig()`.

## Known limits
- Class cards are gameplay only; the weapon in hand (15e) is the only class visual (§6.3).
- Voice preview and the ambience are silent until 15g.
- Controller: focus moves with the ui_* actions; there is no on-screen keyboard for the name.

## Tested
| Probe | Expected |
|---|---|
| `creation_probe` (new) | **PASS=38 FAIL=0**: no overlap at 1280×720, 1680×720, 1280×800; preview scale exactly 4 (192×288 area); true-size inset; title plate; UITheme frames only; 6 race cards with portraits from the real art; 4 class cards; 6 tabs; focus chain Preview › Race › Customize › Name › Class › Create; every tab's type and colour counts equal the data for every race; thumbnails rendered on this character; race switch keeps shared ids and resets race-specific ones; undo / redo / 50-step history; Male ↔ Female keeps the head shape; 1,000 randomizes valid with top/bottom lightness ≥ 0.15 apart; Randomize rolls the race (all 6 seen), shows its seed, respects tab and race locks, never touches name or class; Create disabled for an invalid name; Confirm writes a schema-valid block (level 0, derived stats); `character_name()` / `character_class()` still work; the whole New › Character › World › Loading flow and both Back buttons; `aspect = expand` |
| every other probe | unchanged |

## Steps
1. Copy `cline_tasks/files/step15d/` into the project root.
2. Edit `main_menu.gd`, `world_create.gd` and `project.godot` as above.
3. `run_tests.sh`: add `creation_probe:25:15d`.
4. Import, run `creation_probe`, then `run_tests.sh` → **ALL GREEN**.
5. F5: New → make a character → World → game; the hero in game looks like the preview.

## Visual failure list (F5)
- Grey screen or the old class picker → the scene still has the old script, or `main_menu` still goes to world creation first.
- Panels overlap or run off the screen on a wide window → `aspect="expand"` missing, or the layout isn't recomputed on `resized`.
- The preview is blurry or a slightly wrong size → a fractional scale; the preview must be exactly 4× with nearest filtering.
- Thumbnails are empty squares → the thumbnail rig isn't inside the tree or `has_art()` is false (15b art missing).
- A flat box style somewhere → a `StyleBoxFlat` slipped in; use `UITheme.box()` frames.
- Back from world creation loses the character → `_ready` must read `GameSession.character` back.
- In game the character looks different from the preview → `main.gd` (15c) must pass `GameSession.character_or_default()`.

## Commit message
```
Task 15d: creation screen "Who climbs out of the dark?" + New -> Character -> World

4x live preview with backdrops, anim buttons, turn and true-size inset; race
cards with portraits, lore and trait cards; six tabs of type + colour rows
with per-tab dice and locks; seeded randomize, 50-step undo/redo, name dice,
class cards. Confirm stores the character block in GameSession. All states
from UITheme; keyboard / controller navigable.
```
