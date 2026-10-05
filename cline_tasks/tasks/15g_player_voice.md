# Task 15g — Player voice: race + gender, 156 sounds, voice pitch and volume

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15c and 15e (it listens to their state); 15d's creation screen uses it for the voice preview. Read the task-15 brief **§9** and `docs/CHARACTER_CREATION.md` Part IV first.

## What the user wants (read this before anything else)
Every action can voice, and every people sounds like itself:
- 12 voice sets (6 races × 2 genders) × 13 categories = **156 sounds**: hurt light / heavy, death, attack light / heavy, dodge, land, jump, mine, level up, boss taunt, idle breath (every 4–8 s standing still), idle sigh (rare);
- Human neutral; Hollin deep, gravelly, slow; Vessari light, musical, echoing; Murrow soft, wet, breathy; Cindrel hot, rough, crackling, quick; Hushed hollow, thin, delayed, whisper-adjacent. Male lower and chest-resonant, female higher and brighter;
- options: a **voice pitch** slider (0.8×–1.2×) and a **voice volume** slider, separate from the sound effects;
- clicking a race on the creation screen plays its voice; a quiet ambience (distant hum, drips, a breath) runs under that screen.

The sounds in this pack are **synthesised placeholders** (like the Route C art): the game has a voice from day one; real recordings drop in under the same file names (`cline_tasks/art_tools/voice_prompts.md` has the prompt for each).

## What is in the package
Copy `cline_tasks/files/step15g/` into the project root.

| File | What |
|---|---|
| `scripts/entities/player_voice.gd` | `PlayerVoice` (child `Voice`): watches the player, plays a category with cooldown / chance / priority, `level_up()`, `boss_taunt()`, static `preview(owner, race, gender)`, the `Voice` bus |
| `scripts/ui/voice_settings.gd` | `VoiceSettings`: the two sliders + a Test voice button, UITheme only |
| `data/player_voice.json` | 12 sets × 13 categories: file names, cooldown, chance, priority, volume, trigger and direction per category; settings keys; 8 speech syllables per set (15h) |
| `assets/audio/voice/player/<race>_<gender>_<category>.ogg` | 156 sounds |
| `assets/audio/voice/player/speech/<race>_<gender>_syl0..7.ogg` | 96 syllables (15h's babble) |
| `assets/audio/ambient/creation_dark.ogg` | 24 s seamless loop for the creation screen |
| `tests/voice_probe.gd` | 54 checks |
| `cline_tasks/art_tools/voicesmith.py`, `voice_prompts.md` (already in place) | the synthesiser and the 156 recording prompts + the per-race speech recipe |

## What changes in existing files
1. **`scripts/entities/player.gd`**
   - Under `var starting_items_given` (15f): `var voice: PlayerVoice = null` with the comment `# Task 15g: the race + gender voice (a child node named "Voice").`
   - `_build()`, after 15f's `add_child(RaceEffects.new())`:
     ```gdscript
     	# Task 15g: race + gender voice.
     	voice = PlayerVoice.new()
     	add_child(voice)
     ```
2. **`scripts/ui/keybind_menu.gd`** (the settings screen) — in `_build()`, right before the loop that adds one row per binding:
   ```gdscript
   	# Task 15g: voice pitch + voice volume sliders, above the key rows.
   	rows.add_child(VoiceSettings.new())
   ```
   If your settings live elsewhere (an options menu from another task), add `VoiceSettings.new()` there instead — it is self-contained.
3. **`cline_tasks/tools/run_tests.sh`** — add `voice_probe:40:15g`.

15d's `character_select.gd` already calls `PlayerVoice.preview` and plays the ambience when these files exist; nothing to edit there.

## How it works (debug reference)
- **Events** (every physics tick, from the player's state — no edits to physics code):

  | Category | Fires when | Cooldown / chance |
  |---|---|---|
  | jump | leaves the floor with upward speed (not walking off a ledge) | 0.25 s / 70 % |
  | land | lands after a fall of more than 3 tiles (the land-anim rule) | 0.4 s |
  | dodge | `dodging` turns on | 0.5 s |
  | hurt_light / hurt_heavy | `hurt_time` restarts; heavy if the hit took ≥ 20 % of max life or life is ≤ 25 % (needs 11A's Health; light otherwise) | 0.35 / 0.6 s |
  | death | `dead` turns on — cuts in over everything; nothing else plays while dead | — |
  | attack_light / attack_heavy | a swing starts with a **weapon**; every 4th swing of a chain (gap < 1.2 s) or half the cast starts is heavy | 0.3 s / 60 %, 0.8 s |
  | mine | a swing starts with a tool or an empty hand (placing blocks is silent) | 0.5 s / 45 % |
  | idle_breath / idle_sigh | standing still: a breath every 4–8 s; after 20 s still, 15 % of breaths become a sigh | sigh 30 s |
  | level_up | `character.progress.level` goes up, or `voice.level_up()` | — |
  | boss_taunt | a node in group `"boss"` comes within 480 px (once per boss), or `voice.boss_taunt()` | 4 s |

- **One mouth**: a sound only cuts in over the current one when its priority is the same or higher (death 100 > hurt_heavy 90 > level_up 85 > boss_taunt 80 > hurt_light 70 > attack 60/50 > dodge 45 > land 40 > jump 35 > mine 30 > sigh 10 > breath 5).
- **Pitch** = `voice_pitch` (InputBindings setting, clamped 0.8–1.2) × a ±4 % jitter. **Volume** = `voice_volume` (0–1) on the `Voice` audio bus, created at runtime if the bus layout doesn't have it, sending to Master; 0 mutes the bus. Sound effects are untouched.
- **Voice set** = `<race>_<gender>` of `player.character`, re-read twice a second (so a changed character changes voice); unknown → `human_male`.
- A missing file is skipped with one warning — record the real voices one by one.
- `PlayerVoice.history` (static) keeps the last 64 sounds; the probe reads it.
- **Placeholders** (`voicesmith.py`): a glottal pulse train or breath noise through three formant resonators, then a per-race colour — Hollin gravel + low formants + slow; Vessari shimmer + echo; Murrow breath + wet pops; Cindrel crackle + fast; Hushed whisper + delay. Deterministic audio.

## Known limits
- There is no level system or boss group yet in the snapshot: `level_up` / `boss_taunt` fire from the hooks above once those exist (task 14's bosses: add `add_to_group("boss")` if they aren't in that group).
- Heavy / light hurt needs task 11A's life numbers; without them every hit is light.
- The placeholders are recognisably synthetic — fine for testing feel and timing, not final.

## Tested
| Probe | Expected |
|---|---|
| `voice_probe` (new) | **PASS=54 FAIL=0**: 12 × 13 = 156 entries named `<race>_<gender>_<category>.ogg`; all 156 load, 0.08–2.5 s; 96 syllables load; Hollin slower than Cindrel, Hushed delayed; the Voice node, the Voice bus → Master, voice set follows the character; jump (not off a ledge), land (> 3 tiles only), dodge, hurt light / heavy (8 %, 32 %, ≤ 25 % life), death (and silence while dead), revive; attack light, every 4th heavy, mine (pickaxe, empty hand), block placing silent, mine cooldown; 2 breaths in 8.5 s, a sigh after 20 s, no breaths while walking, random gaps within 4–8 s; level up from `progress.level`; boss taunt once per boss; priority; pitch 0.8 + jitter, clamp at 1.2; volume 0.5 → −6 dB, 0 → muted, Master untouched; the settings screen's sliders save and apply; Test voice button; no StyleBoxFlat; `preview()` plays the race; the creation screen plays the clicked race's voice and loops the ambience; unknown set skipped; PlayerStats unchanged |
| every other probe | unchanged |

The probe writes `voice_pitch` / `voice_volume` while it runs and restores your values at the end.

## Steps
1. Copy `cline_tasks/files/step15g/` into the project root.
2. Edit `player.gd` and `keybind_menu.gd` (or your options menu).
3. `run_tests.sh`: add `voice_probe:40:15g`.
4. Import (252 OGG files), run `voice_probe`, then `run_tests.sh` → **ALL GREEN**.
5. F5 with headphones: jump, roll, swing, stand still for ten seconds; open Settings and move the sliders; on the creation screen click each race.

## Visual / audible failure list
- Silence everywhere → the `Voice` bus is muted (`voice_volume` 0 in `user://settings.json`) or the OGGs didn't import (check `.godot/imported`).
- A grunt on every single frame of a swing → the swing-start detection must fire on `_swinging` turning on or `_swing_t` wrapping, not every tick.
- Breathing while running → the idle test must require the floor, |vx| < 12 and no swing / dodge.
- Voices keep playing after death → death must set the priority and every other category must be refused while `dead`.
- The pitch slider changes sound effects too → voices must play on the `Voice` bus only.
- Sliders drawn as flat grey bars → a `StyleBoxFlat` slipped in; they use UITheme `inset` / `bar_frame`.

## Commit message
```
Task 15g: race + gender player voice (156 sounds), voice pitch and volume

PlayerVoice voices jump, land, dodge, hurt, death, attacks, mining, level up,
boss taunts and idle breaths with per-category cooldown, chance and priority,
on its own Voice bus. Voice pitch (0.8-1.2x) and volume sliders in Settings.
Synthesised placeholders per race (voicesmith) + prompts for the real voices;
the creation screen previews each race and gets an ambience bed.
```
