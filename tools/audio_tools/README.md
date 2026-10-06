# Vortex audio pack (generated)

Every sound in `assets/audio/` is **synthesized from code**: no samples, no recordings, no AI audio
models. Same code = byte-identical files. Treat it as a complete, consistent placeholder set:
replace any file with a recorded/composed one **under the same name** and nothing else changes.

| Folder | What | Count | Format |
|---|---|---|---|
| `assets/audio/sfx/` | sound effects, 1–4 variations each (`<id>_<n>.wav`) | 98 ids / 256 files | WAV mono 44.1 kHz |
| `assets/audio/ambience/` | seamless background loops per biome / layer / weather | 24 | OGG stereo |
| `assets/audio/music/` | one track per biome + menu + boss, each with a `_combat` drum layer of the same length; 3 stingers | 15 tracks + 3 stingers / 31 files | OGG stereo |
| `data/audio_catalog.json` | every id → files, bus, volume, when it plays; music stems + bpm; **block → sound map** for all 121 catalog blocks | — | JSON |

Regenerate everything (2.5 min): `python3 cline_tasks/audio_tools/build_all.py all` (or `sfx`, `ambience`, `music`).
Needs numpy, scipy, ffmpeg. Edit a sound = edit its function in `sfx.py` / `ambience.py` / `music.py` and rebuild.

## Godot import settings
- **Music and ambience OGG: turn Loop on** (Import dock → Loop, or `stream.loop = true` when loading). Every loop point is seamless (checked: the seam step is no bigger than a normal sample step).
- WAV effects: no loop. If your import dock offers a compressed mode for WAV, use it; the 16 MB of WAVs shrink a lot.
- Size: 47 MB total (SFX 16, ambience 11, music 20). PROJECT_BRIEF targets < 100 MB install, so compress the WAVs.

## Buses (`audio_catalog.json → buses`)
`Master` → `Music` (−6 dB) · `Ambience` (−8) · `SFX` (0) · `Voice` (0) · `UI` (−4).
Suggested effects: a reverb on `SFX` + `Voice` whose size follows the area (dry on the surface, big in caverns); a low-pass on `SFX` + `Voice` + `Ambience` while the player's head is under water (with the `underwater` bed).

## Playing an effect
Pick a random file from `files`, set `volume_db` from the catalog, randomize pitch by ±`pitch_jitter` (5%), never play the same variation twice in a row. Voice ids come in pairs: use `_male` / `_female` from the character's gender (character design 15a: `appearance.gender`).

## Which game event plays what
| Event (where in code today / which task) | Sound id |
|---|---|
| Pickaxe/axe progress tick on a tile (MiningController, every ~0.25 s while mining) | `material_sets[block_material[tile]].pick` |
| Tile breaks (`WorldData.dig` succeeded) | `.break` of that tile's material |
| Tile placed (`WorldData.place` succeeded) | `.place` |
| Tree chopped down | `tree_fall` |
| Player jumps (`player.gd` `_vertical`, jump starts) | `jump_male` / `jump_female` |
| Player lands (was falling, now on floor) | material `.land` of the tile under the feet; fall > 8 tiles → `land_heavy` |
| Walking and running: on the animation frames where a foot touches down | material `.step` |
| Crawl cycle (15c) | `crawl` |
| Dodge roll (15e) | `dodge_roll` + `dodge_male` / `dodge_female` |
| Enter / leave water; swim stroke; under water | `splash_enter` / `splash_exit`; `swim_stroke`; `bubble` every 2–4 s |
| Player hurt (`Health.damaged`, 11A) | `hurt_male` / `hurt_female` (+ `hit_flesh`) |
| Player dies (`Health.died`, 11A) | `death_male` / `death_female`, then music stinger `death` |
| Weapon use by `rig.kind` (11C) | swing → `swing_light` (`swing_heavy` for hammer/axe/broadsword families) · slam → `swing_heavy` · whip → `whip_crack` · thrust → `swing_light` · throw → `throw` · shoot → `arrow_release` (bows) / `gun_shot` (guns), `bow_draw` while charging · beam → `beam` · cast/cloud/rain/radial → `magic_cast` · erupt/meteor/nova → `magic_cast` then `explosion` on impact · summon → `summon` |
| Hit lands (`Combat.hit`, 11A) | `hit_flesh`; armored/stone enemies `hit_armor`; crit → `hit_crit`; projectile into a tile → `arrow_impact` or `spell_impact` |
| Slime (11B): hop / land / hurt / death | `slime_hop` / `slime_land` / `slime_hurt` / `slime_death` |
| Other enemies by class (Brute, Caster, Beast…) hurt / death | `brute_*`, `caster_*`, `beast_*`; anything else `enemy_poof` on death |
| Boss intro or phase change / boss hit | `boss_roar` / `boss_hurt` |
| Inventory open / close | `inventory_open` / `inventory_close` |
| Item / coins picked up, item dropped | `item_pickup`, `coin`, `item_drop` |
| Craft success / fail | `craft_success` / `craft_fail` |
| Not enough mana (`PlayerCombat.mana_denied`, 11A) | `denied` |
| Menu: hover, click, back, tab/hotbar change, Create/Begin/Load | `ui_hover`, `ui_click`, `ui_back`, `ui_tab`, `menu_confirm` |
| Doors, chests, signs, torches | `door_open`/`door_close`, `chest_open`/`chest_close`, `sign_interact`, `torch_place` |
| Level up, achievement, new biome or Well discovered | `level_up`, `achievement`, music stinger `discovery` |
| Water touches lava; Hollin Grainsense glint; near a Well; lightning | `lava_hiss`, `ore_glint`, `well_hum` (+ ambience `well_hum`), `thunder` |

## Music
| Biome / place (biome design `docs/design/14_biomes.md`) | Track |
|---|---|
| Main menu, character + world creation | `menu_theme` |
| Verdant Hills / Wildwood / Sunwrack Dunes / Frostreach / Mirefen / Greyspire Crags / Saltmarch Coast | `verdant` / `wildwood` / `dunes` / `frostreach` / `mirefen` / `crag` / `ocean` |
| Sky Islands, Space | `sky` |
| Topsoil, Stonebeds regions, Granite Deeps, Old Mines, Buried Halls, Hollow Roots | `stonebeds` |
| Crystal Caverns regions, Rime Caverns | `crystal` |
| Fungal Deeps regions, Drowned Hollows | `fungal` |
| Ash Halls regions | `ash` |
| The Mouth | `mouth` |
| Any boss | `boss` (until each boss has its own) |

Rules: crossfade 2 s when the biome changes (with 1 s hysteresis, from 14l's `biome_changed`). Start the `_combat` stem **in sync** with the main stem at volume −80 dB; raise it over 1.5 s when an enemy is within ~20 tiles, lower it over 4 s when none are. Godot's synchronized stream type can play both stems locked together. Bosses override everything. Stingers (`victory`, `death`, `discovery`) duck the music by 8 dB while they play.

## Ambience
| Where | Loop |
|---|---|
| Verdant Hills (day) / any grassy surface at night | `verdant_day` / `night_crickets` (crossfade with time of day) |
| Wildwood · Dunes · Frostreach · Mirefen · Crags · Coast · Sky Islands · Space | `wildwood` · `dunes_wind` · `frost_wind` · `mirefen` · `crag_wind` · `ocean_waves` · `sky_wind` · `space` |
| Topsoil caves, Rootways, generic caves | `cave_drips` |
| Stoneworks, Granite Deeps, Echo Chasms | `stonebeds_pulse` |
| Old Mines, Hollow Roots · Silkveil Nests, Bone Pits | `old_mines` · `silkveil` |
| Crystal regions, Rime Caverns | `crystal_resonance` |
| Mycelial Wastes, Rot Marsh, Chitin Hive, Drowned Hollows · Glowcap Forest | `fungal_wet` · `glowcap` |
| Ash regions · near lava, Magma Sea | `ash_rumble` · `lava_bubbling` |
| The Mouth · inside a Hum Rift · near a Well | `mouth_note` · `hum_rift` · `well_hum` |
| Rain · head under water | `rain` · `underwater` |
Crossfade 3 s between beds; two beds may play at once (e.g. `ash_rumble` + `lava_bubbling` near lava).

## Honest limits
- The **voices** (hmph, hurt, death, creature growls) are formant-synthesized: clearly human-shaped, but not recorded actors. They are the first files worth replacing with real recordings.
- The **music** is generative: correct keys, chord progressions, motif-based melodies, combat layers, seamless loops; it is placeholder-grade next to a composer or a music model. The track/stem/loop structure is final, so real music drops in under the same names.
