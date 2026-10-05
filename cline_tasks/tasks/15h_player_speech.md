# Task 15h — Player speech: the V radial menu, 67 lines, speech bubbles, auto-speech

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15g (it speaks with 15g's voice sets). Reuses task 14's `speech_bubble.gd` if it is compatible. Read the task-15 brief **§10** and `docs/CHARACTER_CREATION.md` Part IV first.

## What the user wants (read this before anything else)
The character talks:
- **V** opens a radial menu of **8 slices** — Greetings, Confidence, Taunts, Fear / Pain, Lore, *your people* (e.g. "Hollin"), *your calling* (e.g. "Warrior"), Here & Now. Hover highlights a slice; click opens up to **5 lines**; click a line and the character says it and the menu closes; **right-click or Escape** closes without speaking. Keys 1–8 / 1–5 work too; V again closes;
- the line appears in a **speech bubble** over the head, typed out, and is voiced in the character's race × gender voice (a "babble" of syllables until real recorded lines exist);
- every **3–8 minutes** the character says one line by itself, picked from what is true right now (near a boss, low life, in water, just after a kill, in a cave, on the surface) or from their people / calling — and **never during combat**.

All 55+ lines of the brief, word for word: 25 general, 18 race, 12 class, 12 situational = **67**.

## What is in the package
Copy `cline_tasks/files/step15h/` into the project root.

| File | What |
|---|---|
| `scripts/entities/player_speech.gd` | `PlayerSpeech` (child `Speech`): the V action, `say` / `say_line`, the babble plan, the bubble (inner class), lip flap, contexts, auto-speech, task-14 bubble bridge |
| `scripts/ui/speech_menu.gd` | `SpeechMenu`: the radial menu (UITheme slot / panel / button frames; the dim disc is drawn in `_draw`) |
| `data/player_speech.json` | the 8 categories, 67 lines (string ids such as `greetings.hello_there`), race and class lines, 6 contexts with how each is detected, auto-speech timings and weights, bubble and babble settings |
| `assets/sprites/speech_bubble/` | `bubble.png`, `bubble_shout.png` (lines ending in "!"), `bubble_whisper.png` (the Hushed) + their tails — 9-slice, drawn at 2× like the UITheme kit |
| `tests/speech_probe.gd` | 53 checks |

## What changes in existing files
1. **`scripts/core/input_bindings.gd`** — in `DEFAULT_BINDINGS`, after 15e's `"dodge"` entry:
   ```gdscript
   	"speech": KEY_V,             # task 15h: the radial speech menu
   ```
   (The keybind menu lists it automatically; V is free in the snapshot — if another task took V, pick another default and tell the user.)
2. **`scripts/entities/player.gd`**
   - Under 15g's `var voice`: `var speech: PlayerSpeech = null` with the comment `# Task 15h: voice lines + speech bubble + the V radial menu (child "Speech").`
   - `_build()`, after 15g's `add_child(voice)`:
     ```gdscript
     	# Task 15h: speech (after Voice: it plays on the Voice bus).
     	speech = PlayerSpeech.new()
     	add_child(speech)
     ```
3. **`scripts/main.gd`** — hold-to-mine must not dig through the open menu. In `_update_mining`, the mouse-down argument becomes:
   ```gdscript
   	# Task 15h: no mining through the open speech menu.
   	mining.update(delta, hover_cell, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not SpeechMenu.blocks_mouse())
   ```
   (Right-click placing is already safe: the menu is a full-screen control that stops mouse events.)
4. **`cline_tasks/tools/run_tests.sh`** — add `speech_probe:40:15h`.

### Task 14, if it is in
- **Bubble**: if `scripts/ui/speech_bubble.gd` exists and has `say(text: String, seconds: float)`, PlayerSpeech instantiates it under the player (once) and calls `say` for every line instead of drawing its own bubble — one bubble style for NPCs and the player. If your bubble lives at another path, set `bubble.task14_script` in `data/player_speech.json`. If its method has another name, add a two-line `say()` wrapper to it.
- **Kills**: if your combat / NPC code emits `enemy_killed` on `main` (or any ancestor of the player), the "After kill" lines switch on by themselves; otherwise call `player.speech.notify_kill()` where an enemy dies.
- **Bosses**: the "Near boss" lines need bosses in the group `"boss"` (same as 15g).

## How it works (debug reference)
- **Menu** (`SpeechMenu`): full-screen, `MOUSE_FILTER_STOP`, on its own `CanvasLayer` (layer 12) under `Speech`. Opens centred on the player (clamped to the screen). Slice by angle from the centre (0 = top, clockwise; a 44 px dead zone); hovered = `slot_hover`, open = `slot_selected`. Lines appear in a `panel` frame to the right of the ring (left if no room) as UITheme buttons. Escape / `pause`, right-click, a click outside, or V close it; Escape is consumed so the pause menu doesn't open. The game keeps running (taunt mid-fight). `SpeechMenu.blocks_mouse()` is true while open.
- **Slices**: Greetings, Confidence, Taunts, Fear / Pain, Lore → their 5 lines; *people* → the 3 lines of the player's race; *calling* → the 3 lines of the class; Here & Now → the lines of every context true right now, in priority order, up to 5.
- **Contexts** (priority order): `near_boss` (a `"boss"` node within 600 px), `low_hp` (≤ 30 % life, via 11A), `in_water` (StatsRuntime ctx), `after_kill` (`notify_kill()` in the last 20 s), `in_cave` / `on_surface` (`player.is_underground()`; one of them is always true).
- **Babble**: one syllable per 2 letters (2–16 per line; long lines squeezed), syllable chosen from the word so a line always sounds the same; gap 0.085 s × race tempo (Hollin 1.22 slowest, Cindrel 0.82 fastest); commas pause 0.12 s, sentence ends 0.18 s, "…" 0.30 s (a leading "…" waits first); pitch contour ±5 %, rising on "?", ×1.08 on "!", falling on a trailing "…"; × the `voice_pitch` setting; on the `Voice` bus. The bubble types the text out in step with the syllables and the mouth flaps open / neutral with them.
- **Bubble**: screen-space (crisp at any zoom), UITheme pixel font 16, max width 260, above the head with its tail on the head; style `whisper` for the Hushed, `shout` for lines ending in "!", else normal; holds max(1.4 s + 0.055 s per char, babble + 0.6 s), then fades in 0.3 s (driven by the game's process, so it pauses with the game).
- **Auto-speech**: a timer of 180–480 s; when it runs out: if in combat (hit, or a weapon swing, in the last 8 s), dead, already talking or in the menu → retry in 20 s; else 70 % a line of the top context, 20 % a race line, 10 % a class line, never one of the last 4 said (and never the same line twice in a row).
- `PlayerSpeech.said` / `said_total` (static) record what was said; the probe reads them.

## Known limits
- Lines are babble until real recordings exist (`voice_prompts.md`, "Spoken lines": record the base lines once per gender, derive the races with the pitch / formant / tempo table).
- "Low HP" needs 11A's life numbers; "After kill" needs a kill signal or `notify_kill()`; "Near boss" needs the `"boss"` group.
- The auto-speech volume follows the Voice volume slider (there is no master SFX slider in the snapshot; if you add one, put the `Voice` bus under it).

## Tested
| Probe | Expected |
|---|---|
| `speech_probe` (new) | **PASS=53 FAIL=0**: 67 lines with unique string ids, the brief's lines word for word, 8 categories (5 × 5 general), 3 per race and class, 6 contexts; `speech` = V; nodes on their own CanvasLayer; V opens (and blocks mining); 8 slices on a circle without overlap; slice labels follow race and class; slice by angle; hover → `slot_hover`; click → 5 lines; open slice `slot_selected`; click a line → says it, closes; right-click and Escape close without speaking (and Escape doesn't pause); V closes; keys 3 then 2; Hushed / Mage slices; surface / cave contexts; priority order and Here & Now; auto-pick near a boss ≈ 70 % boss lines; never the same line twice; the timer speaks then re-arms 3–8 min; silent in combat, speaks 8 s after; weapon swings count as combat; no speech when dead; babble size, determinism, reveal order, ?/!/… contours, Hollin slower than Cindrel, 16-syllable cap; the bubble types out, plays the Hollin syllables on the Voice bus, flaps the mouth, sits above the head, fades; shout and whisper bubbles; a task-14-style `say()` bubble is used when present; UITheme only; stats unchanged |
| every other probe | unchanged |

## Steps
1. Copy `cline_tasks/files/step15h/` into the project root.
2. Edit `input_bindings.gd`, `player.gd`, `main.gd` as above; wire task 14's bubble / kills / boss group if present.
3. `run_tests.sh`: add `speech_probe:40:15h`.
4. Import, run `speech_probe`, then `run_tests.sh` → **ALL GREEN**.
5. F5: press V, hover around the ring, open Taunts, pick a line; press V and Escape; play a Hushed and say something; stand still on the surface for a few minutes.

## Visual failure list (F5)
- Clicking a slice also digs the block under it → `main.gd` doesn't check `SpeechMenu.blocks_mouse()`.
- Escape opens the pause menu behind the speech menu → the menu must handle Escape in `_input` and mark it handled.
- The bubble is blurry or tiny when zoomed → it must live on the CanvasLayer (screen space), not under the player.
- Text jumps around while typing → the label needs `visible_characters_behavior = VC_CHARS_AFTER_SHAPING`.
- The bubble stays forever when the game is paused and resumed → the fade must run from `PlayerSpeech.step`, not a free-running tween.
- Two bubbles (task 14's and the built-in one) → when the task-14 bubble is used the built-in one must hide.
- The character chats in the middle of a fight → combat detection: a hurt restart or a weapon swing must reset the 8 s quiet timer.

## Commit message
```
Task 15h: player speech — V radial menu, 67 lines, bubbles, auto-speech

Eight slices (greetings, confidence, taunts, fear, lore, people, calling,
here & now) open up to five lines; the line shows in a typed speech bubble
(normal / shout / Hushed whisper) and is babbled in the race x gender voice
with a lip flap. Every 3-8 minutes, out of combat, the character says a line
that fits the moment. Mining is blocked while the menu is open.
```
