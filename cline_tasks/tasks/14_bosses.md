# Task 14 — Bosses: 16 bosses that fight with their own art, light the room, talk, and have their own music

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
**Needs:** task 10A and the whole combat pack (**11A, 11B, 11C, 12**) already applied — the bosses use `Combat`, `Health`, `DamageInfo`, `PlayerCombat`, `Enemy`, `Projectile` and the weapon catalog. Task 13 (smooth blocks) may be done before or after; both orders were tested.

## What the user wants (read this before anything else)
- **All 16 bosses** of `docs/bosses/BOSS_BIBLE.md` (10 main + 6 optional) in the game, each with its own AI (a state machine with telegraphs, phases and enrage), its own summon item, warning line, loot, unlocks and music.
- **They fight with the things in their pictures.** Whatever floats around a boss in its art orbits it in the game and is thrown at you, then regrows: the Mouth's 14 rune stones, the First Visitor's 7 trophies, the Singed One's moths and pages, the Trader's coins, the Tides' wreckage, the Hive Mother's bees, the Vigil's ice shards, the Keeper's pauldron spikes, the Warden's birds and squirrel… The full list is the table "The art is the arsenal" near the top of the bible.
- **Lighting** during fights: every boss carries a moving light into the world (it flares while it telegraphs), lanterns/eyes/singers have their own lights, flashes on big hits and phase changes, darkness attacks (Burnout, Erase Light, The Quiet), sight circles (Long Night, Smoke Blind).
- **Sound**: 11 SFX per boss (roar, hurt, melee, projectile, spell, summon, aoe, phase, death, ambient, summon item) + a voice per boss, a 5 s stinger with every summon warning, a looping theme per boss, victory stinger, defeat drone.
- **They talk to the player while fighting, and they insult him**: a speech bubble over the boss (typed out, with its voice), a subtitle line above the boss bar. Intro, a taunt every 9–14 s, lines when they hit you, when you drop under 30%, on every phase change, on enrage, when they kill you, when they die.

Reference pictures (taken from the game with exactly this code): `cline_tasks/reference/bosses/` —
`bosses_1.png` (bosses 1–8) and `bosses_2.png` (9–16): for each boss, phase 1 mid-attack (left) and its last phase (right). `warning.png` is a summon warning line.

## What is in the package
Everything new is in `cline_tasks/files/step14/` and is copied byte for byte:

| Path | What |
|---|---|
| `scripts/bosses/boss.gd` | `class_name Boss`: base of every boss. State machine (`tele_<s>` / `on_<s>` / `tick_<s>` / `end_<s>` hooks), deterministic phase patterns, phases + 1.5 s roar, enrage, despawn, movement modes (ground, fly, swim, burrow, teleport, stationary), attack helpers (`shoot`, `lob`, `bouncer`, `hazard`, `zone_circle`, `zone_rect`, `pillar_at`, `drop_at`, `shockwave`, `ring`, `beam`, `melee_arc`, `summon`, `add_part`, `pull_player`, `push_player`), **orbiting debris** (`add_orbiters`, `launch_orbiter`, `lob_orbiter`), rise-from-the-ground intro, procedural animation, dissolve death |
| `scripts/bosses/ai/<id>.gd` (16) | One file per boss: only what each state does |
| `scripts/bosses/bosses.gd` | Autoload **`Bosses`**: summoning (items, altar, natural spawns), warnings, music, HUD, screen effects, speech, lights, loot, defeat flags + save file, ore gates, day clock, world edits (Bridge Break, Erase Ground, Ice Pillars) |
| `scripts/bosses/boss_data.gd` | `class_name BossData`: reads `data/bosses.json`, sprite cache, creates a boss |
| `scripts/bosses/status_effects.gd` | `class_name StatusEffects`: the 41 boss debuffs (Gravebound, Resonance, Frostbite, Unmade, Indebted…), added to the player automatically |
| `scripts/bosses/boss_health.gd` | `class_name BossHealth`: class multipliers (counter-class), shields, frontal guard/reflect, untargetable |
| `scripts/bosses/boss_hazard.gd` | `class_name BossHazard`: every telegraphed shape (rect, pillar, circle/cloud, ring with gaps, sweeping beam, floor wave, falling object) |
| `scripts/bosses/boss_part.gd`, `boss_minion.gd` | Separately hittable parts (singers, Watchers, banner, anchors, turret) and minions |
| `scripts/bosses/boss_hud.gd`, `screen_fx.gd`, `boss_audio.gd`, `speech_bubble.gd` | Boss bar, statuses, clock, warning/subtitles/toasts, Altar menu, Trader's offer dialog · full-screen effects shader · music/SFX/voice · speech bubbles |
| `data/bosses.json` | All numbers (generated from the bible; 16 bosses) |
| `data/boss_items.json` | 249 items: 16 summon items, 16 keys, 64 boss weapons, 64 armor pieces, 16 accessories, 16 pets, 16 mounts, 40 materials, the Altar of Calling |
| `assets/sprites/bosses/<id>/*.png` | The 15 boss pictures cut into body + parts (+ `_shared` particles) |
| `assets/items/*.png`, `assets/items/bosses/*.png` | 185 item icons + 64 boss weapon icons |
| `assets/audio/music/bosses/` | 16 themes + The Silence's sparse version + defeat drone, `stingers/` 16 + victory (OGG q4) |
| `assets/audio/sfx/bosses/<id>/` | 11 SFX + `voice.ogg` per boss |
| `docs/bosses/BOSS_BIBLE.md` | The design (one section per boss) |
| `tests/boss_probe.gd` | The test (165 checks, ~7 minutes) |
| `tests/boss_shots.gd` | The screenshots of `reference/bosses/` (needs a window) |

Not copied: `edits.json`, `boss_recipes.json` (read by the apply script) and `reference/` (the finished versions of the edited files, for porting by hand).

## What changes in existing files (`cline_tasks/tools/apply_step14.py` does all of it)
- `project.godot`: autoload `Bosses="*res://scripts/bosses/bosses.gd"` right after `Combat`.
- `data/recipes.json`: +17 recipes (16 summon items + Altar of Calling = 20 Stone Brick + 5 Copper Bar + 1 Skull @ Workbench).
- `scripts/combat/damage_info.gd`: `var dot` (damage over time ignores i-frames).
- `scripts/combat/health.gd`: `incoming_mult`, `defense_bonus`, `heal_mult` (set every frame by `Bosses` from the player's statuses); DoT doesn't start i-frames.
- `scripts/combat/player_combat.gd`: `cast_blocked` (Silenced / stunned = no spells).
- `scripts/entities/player.gd`: statuses in the movement — slows, roots, inverted controls, jump/fall multipliers, boss pulls and pushes (`StatusEffects.force`, added for one step only).
- `scripts/entities/mining_controller.gd`: the **ore gate** — iron sleeps until the Buried King falls, gold until the Rotmother, crystal until the Frozen Vigil, obsidian until the Mouth's Keeper ("The vein is asleep. Something below still holds it."). Carrying that boss's key item also wakes it. Switch: `Bosses.ORE_GATING`.
- `scripts/items/item_registry.gd`: loads `data/boss_items.json`; `special_weapon_ids()` keeps returning only the 208 (boss weapons carry a `boss` field).
- `scripts/main.gd`: right-click with a summon item / the Altar uses it; stuns block attacks; bones (2%) and skulls (0.5%) from stone in the Stonebeds; counters for natural spawns (mined blocks, trees, torches); 4 debug menu options (`*` key): summon next boss, kill the current boss, mark all beaten, give all summon items + altar.
- `scripts/world/world_renderer.gd`: up to 8 **dynamic lights** in the tile shader (`set_dynamic_light()`, `clear_dynamic_light()`; a light not refreshed for 0.3 s goes out by itself).
- `tests/gameplay_probe.gd`: before its tool-tier checks it marks every boss beaten (those checks mine gold, which is now gated). Nothing else in it changes.
- `cline_tasks/tools/run_tests.sh`: the `boss_probe` line (already in this pack).

## How it works (so you can fix things later without guessing)
- **Data first.** Every number (HP, damage, telegraph, duration, cooldown, next state, phase, extra parameters) is in `data/bosses.json`. An AI file only says what a state does; `S("state", "key")` reads a parameter, `dmg_of("state")` its damage.
- **State machine.** `Boss.go(s)`: telegraph (`tele` seconds, the sprite trembles and flashes, its light flares) → `on_<s>()` → `tick_<s>()` for `dur` seconds (or until `finish()`, or while `hold`) → cooldown → its `next` or the next entry of the phase pattern (never random per tick). Enraged: +50% damage, +25% speed, telegraphs 20% shorter.
- **Orbiting debris.** `add_orbiters(["stone_00", ...], radius, speed)` puts sprites from the boss's art in orbit. `launch_orbiter(i, velocity, damage, effect)` turns one into a projectile with the same picture; it regrows `orbit_regrow` seconds later.
- **Damage to the player** always goes through `Combat.hit()` (via `Boss.hurt_player()`), so defense, i-frames and the hearts HUD work as before. Status effects ride on it (`fx` argument, or the projectile's `boss_fx` meta).
- **Lights**: `Bosses.boss_light()` every frame from each boss; `Bosses.light_at(key, pos, color, radius)` for extra lights.
- **Speech**: `Boss.say(kind)` → `Bosses.say()` picks the next line of `dialogue[kind]` (cycling), shows a `SpeechBubble`, the subtitle, plays the voice. Taunts/hit lines wait for a free moment; the others interrupt.
- **Summoning**: the item works inside the boss's depth band (±10) and at its time (night/day/midnight); `Bosses.begin_summon()` shows the warning, plays the summon sound + stinger, the boss rises 2.6 s later near you. Natural spawns: `Bosses.NATURAL` (the conditions the game can track today). Altar of Calling: re-fight beaten bosses, once per in-game day.
- **Clock**: the game had none, so `Bosses` runs a 20-minute day (0–8 day, 8–10 dusk, 10–18 night, midnight 14:00, 18–20 dawn), shown at the top of the screen.
- **Save**: `user://vortex_bosses_<seed>.json` (beaten bosses, counters, clock). Probes (`-s res://tests/...`) never read or write it.
- **Missing art or sound never crashes**: a missing sprite draws as a coloured box, a missing .ogg is skipped.

## Known limits (the game doesn't have these systems yet)
- No water, NPCs, fishing, hunger, equipment slots or new ore tiles (silver, sporesteel, emberite, vortexium). So: the swimming bosses swim through air; the Trader is summoned with his coin instead of through his shop; accessories protect you when **carried** (no slot yet); natural-spawn conditions that need those systems are left out (the bible lists them all); the silver/sporesteel/emberite/vortexium gates are in the bible, ready for when the tiles exist.
- Pets, mounts and armor are items with their stats/descriptions; wearing/riding them needs the equipment system.
- Boss "frames" are procedural (squash, lean, tremble, dissolve) on the cut art; the hand-drawn frame lists in the bible are for an artist later.

## Tested
On a copy of your project with 10A + 11A–12 applied (and again with 13), Godot 4.7.2:

| Test | Before (after 12) | After 14 |
|---|---|---|
| cave_probe | 161/161 | 161/161 |
| gameplay_probe | 27/27 | 27/27 |
| ui_probe | 26/26 | 26/26 |
| tiles_probe | 7/7 | 7/7 |
| weapons_probe | 13/13 | 13/13 |
| combat_probe_a | 27/27 | 27/27 |
| combat_probe_b | 10 + **2 known FAILs** | the same 2 (they fail without task 14 too: your `*` debug menu replaced F9, and the cave-drop check) |
| combat_probe_c | 25/25 | 25/25 |
| weapon_fx_probe | 4/4 | 4/4 |
| **boss_probe** | – | **165/165** (~7 min) |
| perf_walk | PASS 6.90 ms | PASS 6.90 ms (no boss on screen) |
| boot 400 frames | clean | clean |

With task 13 applied first: `smooth_probe` 4981/4981, `gameplay_probe` 27/27, `boss_probe` (3 bosses) 61/61, boot clean — `apply_step14.py` finds all its anchors in the task-13 renderer.

## Steps
1. Copy every file under `cline_tasks/files/step14/` into the project at the same path, **except** `edits.json`, `boss_recipes.json` and the `reference/` folder. If a destination file already exists and is not identical: STOP.
2. `python3 cline_tasks/tools/apply_step14.py --check` → every line must be OK or ALREADY. If one FAILS, STOP and show it. (Then the file differs from the tested one: port that block by hand from `files/step14/reference/<same path>`, which is the finished file, and show the diff.)
3. `python3 cline_tasks/tools/apply_step14.py` → `ALL EDITS APPLIED`.
4. `GODOT --headless --path . --import`, then `GODOT=<GODOT> bash cline_tasks/tools/run_tests.sh`.
5. Visual: `GODOT --path . -s res://tests/boss_shots.gd` (NOT headless, takes ~6 minutes) and compare `screenshots_now/bosses/` with `cline_tasks/reference/bosses/`.

## Visual FAILURE list (any of these = stop)
- A boss is an invisible box, a magenta/white rectangle, or a sprite cut in half. (Allowed: The Silence can be hidden inside the stone in its phase-1 shot, only its ripple shows; a shot can be dark if Smoke Blind / Long Night / Burnout is on — that's the effect working.)
- Nothing orbits the Mouth, the First Visitor, the Singed One, the Trader, the Tides, the Hive Mother or the Vigil.
- No boss bar above the hotbar, or it covers the hotbar.
- No speech bubble in any shot, or the warning line is missing / shows the boss's name.
- The screen is black or stays dark after a boss is gone.

## Try it (F5)
`*` → "Boss: give all summon items + altar", then "Boss: summon next" (cycles all 16 in bible order) or "Boss: mark all beaten" to wake every ore. A summon item works by right-click when you're in its depth band (the toast tells you where it wants to be).
