# Task 15 pack — Character creation, races, the HD player, voice and speech

**This page is the index. The work is in the eight task files below; each one is one Cline chat, applied in this order. Every task ends with `bash cline_tasks/tools/run_tests.sh` → ALL GREEN.**

The authority for every number, id and rule is **`15_character_creation.md`** (the design doc; its enriched copy ships as `docs/CHARACTER_CREATION.md` in 15a). Where the task-15 brief adds to the doc (voice, speech, signature moments, starting items), the brief wins. Section references like §2.2 are the doc's.

## Apply order

| # | Task file | What it does | Needs | New probe (expected PASS) |
|---|---|---|---|---|
| 1 | `15a_races_stats.md` | 6 races, 4 classes, the stats pipeline, character data + save schema (data only, no visible change) | — | `character_probe` 84 |
| 2 | `15b_character_rig.md` | `CharacterRig`, the palette shader, charsmith + 831 Route C art files, contact sheet. **Armor pack v2** when tasks 36–40 are in | 15a | `rig_probe` 47 |
| 3 | `15c_hd_player_in_game.md` | the HD player in game: 32×48 body, hitbox 14×44, auto-crawl, tier-1 anims, weapon at the hand | 15b; best after 14e | `player_rig_probe` 31 (+ `armor_rig_probe` 25 with 36–40) |
| 4 | `15d_creation_screen.md` | "Who climbs out of the dark?": the creation screen and the New → Character → World flow | 15c; after 14i | `creation_probe` 38 |
| 5 | `15e_tier2_anims_dodge.md` | run, dodge roll, hurt / die, thrust / aim / cast | 15c; uses 11A if present | `anim_probe` 36 |
| 6 | `15f_race_traits_items.md` | race traits live in gameplay, the four starting items, the six signature moments | 15a, 15c | `race_probe` 117 |
| 7 | `15g_player_voice.md` | race + gender voice: 156 sounds, voice pitch / volume sliders, the creation ambience | 15c, 15e | `voice_probe` 54 |
| 8 | `15h_player_speech.md` | V radial menu, 67 spoken lines, speech bubble, auto-speech | 15g | `speech_probe` 53 |

The minimums written into `run_tests.sh` are lower than these counts on purpose (a probe that grows never fails a minimum); the counts above are what each probe printed on the October 2 snapshot.

## How the pack is laid out

```
cline_tasks/tasks/15*.md                  the 9 task pages (this one + 8)
cline_tasks/files/step15a … step15h/      files to copy into the project, same relative paths
cline_tasks/files/step15b_armor/          only if tasks 36-40 (armor pack) are in your project
cline_tasks/files/step15c_armor/          ditto
cline_tasks/art_tools/                    charsmith (Route C), route_b/ (Route B kit), voicesmith,
                                          turnaround_prompts.md, voice_prompts.md, README_CHARACTER_TOOLS.md
```

Each task says: copy `cline_tasks/files/step15X/` into the project root (same relative paths, overwrite), then make the listed edits to existing files. There is **no apply script and no line-number patch**: every edit is described by where it goes (function, declaration) and what it must do, with the code to add. Your files may differ from the snapshot this pack was built on — keep everything tasks 07, 11A–C, 12, 13, 14, 16 (and 36–40) added, and put the new lines where the description says.

## Shared facts (all tasks)

- **Ids are strings everywhere** (races, classes, options, palette ramps, art keys, speech lines, voice sets). Never store an index.
- **Appearance never changes stats** (§5.3): `PlayerStats.compute()` reads race, class, level, gear, buffs and the situation — never the `appearance` block. `character_probe` proves it on 1,000 random looks.
- **Flags beat numbers** (§5.3): `immune_knockback` gives 0 knockback even under a +25% debuff; immunities reject a status when it is applied.
- **Frames**: 48×72 on a 50×74 stride, 1 px clean gutter, origin at the feet (24, 72). The game draws the rig at 2/3 scale: 32×48 world px.
- **Index maps**: R = slot·8 + shade, A = 255. One `ShaderMaterial` per rig turns them into colour through an 8×32 palette texture.
- **UI** uses `UITheme` frames only (no `StyleBoxFlat`).
- **No new weapons, blocks or armor** in this pack. (Four race items are new, as the brief asks.)
- **Shell**: fish. Wrap bash: `bash -c 'GODOT=godot bash cline_tasks/tools/run_tests.sh'`.

## Your other tasks

| Task | What 15 does with it |
|---|---|
| 07 (save) | 15a: save `GameSession.character` as the `character` block and load it through `CharacterData.normalize()`; 15f: save `player.starting_items_given`. Manual, 4 lines — see 15a "Saving". |
| 11A–C (combat) | 15c: `PlayerCombat.HITBOX` follows `player.body_h` (14×44, 14×28 crawling). 15e: hurt / die anims hook `Health.damaged` / `died`. 15f: max life / mana / defense / regen pushed into `PlayerCombat` + `Health`; damage, knockback and status hooks listed in 15f "Combat hooks". All duck-typed: nothing breaks if a piece is missing. |
| 12 (weapon FX) | 15e: weapons pick their pose (swing / thrust / aim / cast) from `weapons_catalog.json` `rig.kind`. |
| 13 | untouched. |
| 14 (bosses, NPCs) | 15g / 15h: bosses in the group `"boss"` trigger the boss taunt and the "Near boss" lines (add `add_to_group("boss")` in the boss base class if it isn't there). Task 14's `speech_bubble.gd` is used for the player's lines when it has `say(text, seconds)`. 15c is best after 14e, 15d after 14i (shared files). |
| 16 / 36–40 (armor) | 15b: **armor pack v2** — task 37's placeholder rig is retired, armor is drawn by the character rig through palette slots 22–29, the set ability moves from F to **G**. Only when `scripts/entities/player_armor.gd` exists. |

## Art and audio

- **Route C ships** (15b): procedural placeholders for every id, so the game works from day one. `docs/character_creation/route_c_turnarounds.png` shows the 12 default looks.
- **Route B is the final art**: `cline_tasks/art_tools/route_b/` (Blender → the same index maps; `ROUTE_B.md`; a self-test mannequin). Start with the 12 turnarounds (`turnaround_prompts.md`), then Human male + female Average tier-1 (444 frames). Drop-in: same file names, nothing in code changes.
- **Voices** (15g) are synthesised placeholders (`voicesmith.py`); `voice_prompts.md` has the prompt for every real recording.

## Expected results after all eight (October 2 snapshot, Godot 4.7.2)

| Probe | Task | Before | After 15a–15h | With 36–40 too |
|---|---|---|---|---|
| cave_probe | 01/02 | 161 | 161 | 161 |
| gameplay_probe | 02/04 | 27 | 27 | 27 |
| ui_probe | 02b | 26 | 26 | 26 |
| tiles_probe | 02c | 7 | 7 | 7 |
| weapons_probe | 10A | 13 | 13 | 13 |
| armor_probe / set_bonus_probe | 36 / 39 | — | — | 90 / 136 |
| character_probe | 15a | — | 84 | 84 |
| rig_probe | 15b | — | 47 | 47 (replaces task 37's) |
| armor_rig_probe | 15c | — | — | 25 |
| player_rig_probe | 15c | — | 31 | 31 |
| creation_probe | 15d | — | 38 | 38 |
| anim_probe | 15e | — | 36 | 36 |
| race_probe | 15f | — | 117 | 117 |
| voice_probe | 15g | — | 54 | 54 |
| speech_probe | 15h | — | 53 | 53 |
| perf_walk | 01 | 6.90 ms | 6.90 ms | 6.90 ms |
| boot 400 frames | — | 0 SCRIPT ERROR | 0 | 0 |

Your own baselines (cave 125, worldgen 29, gameplay 28, ui 26, tiles 7, weapons 13, combat_a 27, combat_b 12, combat_c 25, weapon_fx 4, renown 59, renown_hud 15, renown_screen 16, renown_combat 13, save 86, boss 165, perf_walk PASS) must stay exactly where they are after every task.
