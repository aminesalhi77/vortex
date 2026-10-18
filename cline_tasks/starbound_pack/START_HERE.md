# SB pack: HD characters, races, Starbound-style movement and per-weapon combat

**Agent: read this file first, then do ONE task per chat, in order.** Every task file says what to read, what to change, how to test and when it is done. The copy-paste prompt for each chat is in `PROMPTS.md`. Works the same in Cline and Kilo Code.

## What this pack changes

| Area | Before | After |
|---|---|---|
| Character look | procedural 48×72 paper-doll (`CharacterRig`), stiff and plain | full-body HD pixel art per race × gender × outfit (generated sheets cleaned by `tools/sbclean.py`), recoloured by the existing palette shader |
| Customisation | many shape options that all looked alike | outfit, hairstyle, beard, headwear as swappable parts; every colour (skin, hair, eyes, clothes, leather, metal, race feature) |
| Races | Hollin, Vessari, Murrow, Cindrel, Hushed: same body and face for all | **Human, Dwarf, Elf, Orc, Demon, Alien**: each its own art, silhouette and face (`ART_PROMPTS.md` §3, `data/races_v2.json`) |
| Movement | walk 150 / Shift sprint 262, fixed jump | Starbound-like: run by default, hold Walk to walk; acceleration, air control, variable-height jump, hard landings, dust |
| Dodge roll | always available (Ctrl / double tap) | **removed from the base game**; only granted by equipped gear (`stats.dash_distance > 0` or `grants_dodge`) |
| Combat animation | one generic swing; weapon drawn from a fixed point | per weapon FAMILY (52 families → 8 character animations): combos, thrusts, slams, aimed guns, bow draws, casts, whips, throws; the real weapon in the hand at every frame |
| Feel | none | hitstop, camera trauma shake, recoil, lunges, landing squash, dust |
| Armor | old paper-doll overlays (can't fit the new art) | 20 armor looks generated like outfits, every set recoloured in its own colours, helmets as parts; stats untouched |
| Player menu | grid + armor column | adds a live animated character panel with equipment and stats |

**Weapons are NOT changed:** the 208 catalog weapons and the 72 basic weapons keep every stat, sprite and effect. Only how the character holds and swings them changes. Do not add or rename weapons.

## Already in the project (made by the planner, tested in Godot 4.7.2)

| File | What it is |
|---|---|
| `scripts/entities/character_sprite.gd` | `CharacterSprite`: draws a set + hair/beard/headwear parts, palette recolour, head and weapon anchors per frame. Renders correctly in Godot (checked with `tools/sprite_capture.gd`). |
| `data/character_art.json` | manifest of installed sets and parts (written by `sbclean.py install`) |
| `assets/sprites/character_hd/sets/placeholder_hero_male/` | a **placeholder** set (the style reference hero, idle/run/jump/attack) so the game works before the real art exists |
| `data/weapon_handling.json` | the 52 weapon families → animation, combo, timing, hitstop, shake, recoil, aim |
| `data/armor_looks.json` | the 20 armor looks (4 classes × 5 styles), the 120 sets mapped to them, recolour rules |
| `data/movement_feel.json` | every movement number (jump simulated: 72.6 px held, 25.9 px tapped) |
| `cline_tasks/starbound_pack/tools/sbclean.py` | art pipeline: `clean`, `materials`, `anchors`, `parts`, `install`, `install-parts`, `recolor` |
| `cline_tasks/starbound_pack/tools/sprite_capture.gd` | renders CharacterSprite looks/anims (+ weapon at the grip) to a PNG contact sheet |
| `cline_tasks/starbound_pack/ART_PROMPTS.md` | for the human: race designs, faces + image prompts |
| `cline_tasks/starbound_pack/data/races_v2.json` + `tools/rename_races.py` | the new race identities and the tested rename tool (task SB-01b) |
| `docs/skills/character-art-hd.md` | the skill doc for this system (add it to `.clinerules`, task SB-00) |

## Order

| Task | Purpose | Needs |
|---|---|---|
| SB-00 | Environment, rules, baseline captures | — |
| SB-01 | Remove the base dodge; dodge only from gear | SB-00 |
| SB-01b | Rename the races: Dwarf, Elf, Orc, Demon, Alien (ids, files, texts, saves) | SB-00, before any art |
| SB-02 | The art pipeline procedure + `character_art_probe` | SB-00 |
| SB-03 | `CharacterSprite` replaces the rig in game (armor, headwear, facing, hurt flash) | SB-02 |
| SB-03b | Armor looks: chest armor switches to its set's look (4 classes × 5 styles), set colours, helmets | SB-03 |
| SB-04 | Animation controller v3 (states, speed-scaled frames, squash, secondary motion) | SB-03 |
| SB-05 | Movement feel (run default, walk key, accel, variable jump, landings, dust) | SB-04 |
| SB-06 | Weapon handling per family (anims, combos, real grip, hit windows, aim, release timing) | SB-04 |
| SB-07 | Combat juice (hitstop, trauma shake, recoil, flashes) + settings toggles | SB-06 |
| SB-08 | Races and customisation data v4 (outfits, hair, beards, colours, race defaults, save migration) | SB-03 |
| SB-09 | Character creator v4 | SB-08 |
| SB-10 | Player menu: character panel | SB-08 |
| SB-11 | Art drops: process new images whenever the human adds them | SB-02 (repeat any time) |
| SB-12 | Final verification + feel checklist | all |

**Every task ends with** `GODOT=godot bash cline_tasks/tools/run_tests.sh` → **ALL GREEN** (plus its own probe), and the boot check `godot --headless --path . res://scenes/main.tscn --quit-after 400` with no `SCRIPT ERROR`.

## Rules that override older docs

- `docs/CHARACTER_CREATION.md` §2, §6, §7 (48×72 paper-doll, 25,000-frame art plan, Route B/C) are **superseded** by this pack for the look, layers and animation. Its races, lore, traits, stats, voices and speech stay valid. When the two disagree on visuals, this pack wins.
- Keep `CharacterRig` and the `assets/sprites/character/` art in the project until SB-12 passes. `PlayerBody` falls back to it when `CharacterSprite.has_art()` is false.
- All `.clinerules` invariants still hold, above all: ONE damage path `Combat.hit()`, stats recompute from base every tick, never renumber tile ids, tabs, typed GDScript, no `StyleBoxFlat` (use `UITheme`).
- Never hand-edit files under `assets/sprites/character_hd/` or `data/character_art.json`; they are written by `sbclean.py install`.
