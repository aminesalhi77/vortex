# Task 36 pack — Class armor: 120 sets, 480 pieces, worn on the player

**This page is the index. The work is in the five task files below; each one is one Cline chat, applied in this order.**

## Apply order

| # | Chat | Task file | What it does | Needs | Cline time (est.) |
|---|---|---|---|---|---|
| 1 | Data | `36_armor_data.md` | 480 pieces, 480 recipes, 4 class sigils, voidstone, Sigil Forge, 3 stations, 486 icons | 01-13 | 10-15 min |
| 2 | Equip | `40_equip_system.md` | 4 working armor slots, set detection, HUD line, save hook | 36 | 15-20 min |
| 3 | Rig | `37_player_rig.md` | CharacterRig (48x72, 9 bones, 6 layers, 13 animations), PlayerArmor | 36, 40 | 15 min |
| 4 | Overlays | `38_armor_overlays.md` | 176 worn overlays + palette shader, armor visible on the player | 37 | 10 min |
| 5 | Bonuses | `39_set_bonuses.md` | ArmorEffects runs all 120 bonuses and 24 F-key abilities; combat hooks | 38 + your combat (11A-C) | 30-60 min |

The 16 that the brief mentions (armor equip) was not in the project zip, so task 40 is included and goes second, as the brief's order asks.

**Fast path.** Every file copy and every anchored edit is scripted:

```bash
python3 cline_tasks/tools/apply_step36.py --step all --check   # dry run: reports each anchor
python3 cline_tasks/tools/apply_step36.py --step all           # or --step 36, 40, 37, 38, 39 one at a time
GODOT=godot bash cline_tasks/tools/run_tests.sh
```

The script never guesses: if one of your files has changed since this pack was made and an anchor is missing, it prints the exact lines to add and exits non-zero. Two things stay manual by design, because they live in code this zip does not contain: **wiring ArmorEffects into your combat** (`39_set_bonuses.md`, "Hooking into combat") and **adding equipment to your save file** (`40_equip_system.md`, "Saving").

## What the pack adds

| Class | T0 | T1 | T2 | T3 | T4 | T5 | NG+ | Sets | Pieces |
|---|---|---|---|---|---|---|---|---|---|
| warrior | 4 | 5 | 5 | 5 | 5 | 5 | 1 | **30** | 120 |
| mage | 4 | 5 | 5 | 5 | 5 | 5 | 1 | **30** | 120 |
| ranger | 4 | 5 | 5 | 5 | 5 | 5 | 1 | **30** | 120 |
| summoner | 4 | 5 | 5 | 5 | 5 | 5 | 1 | **30** | 120 |
| **total** | 16 | 20 | 20 | 20 | 20 | 20 | 4 | **120** | **480** |

- **480 new armor pieces**, every one class-specific, tiered, with a lore line, a recipe and its own icon.
- **480 piece recipes** + 6 for the new items (4 class sigils, voidstone, Sigil Forge).
- **120 set bonuses**, all different, all executable: 43 stat multipliers, 39 passive triggers, 14 visible effects, 24 active abilities.
- **24 signature abilities** on F (20 at T5, 4 at NG+).
- **486 icons** (32x32) and **176 worn overlays**, drawn with the project's own `pixr` renderer.

## Baselines

Measured with Godot 4.7.2 on the project zip, after restoring `assets/` from `cline_tasks/files/*/assets` (the zip ships without it) and a stand-in for the missing `assets/shaders/blur_bg.gdshader`.

| Probe | Task | Before (zip, assets restored) | After (pack applied) |
|---|---|---|---|
| cave_probe | 01/02 | 161 | 161 |
| gameplay_probe | 02/04 | 27 | 27 |
| ui_probe | 02b | 26 | 26 |
| tiles_probe | 02c | 7 | 7 |
| weapons_probe | 10A | 13 | 13 |
| smooth_probe | 13 | 4981 | 4981 |
| perf_walk | 01 | PASS 6.93 ms | PASS 6.90 ms |
| boot 400 frames | - | 0 SCRIPT ERROR | 0 SCRIPT ERROR |
| armor_probe | 36 (+40) | - | 90 |
| rig_probe | 37 (+38, 39) | - | 53 |
| set_bonus_probe | 39 | - | 136 |

Every baseline is unchanged. Each task was also applied alone, in order, on a fresh copy: no SCRIPT ERROR after any step, and the new probes grow as the tasks land (armor 72 -> 90, rig 38 -> 51 -> 53, set bonus 136). Re-running the script is a no-op.

## The 120 set bonuses

**Warrior**

- `T0` Berserker's Harness (stat multiplier) — First Blood: +15% melee damage while below 50% HP.
- `T0` Vanguard's Bulwark (stat multiplier) — Shield Wall: -12% damage taken while standing still.
- `T0` Pit Fighter's Rig (stat multiplier) — Crowd Work: +6% melee damage per enemy within 4 tiles, cap 4 stacks (+24%).
- `T0` Battleworn Leathers (stat multiplier) — Second Wind: +20% move speed for 3 s after taking a hit (no cooldown).
- `T1` Ironclad Guard (passive trigger) — Thornheart: attackers take 4 damage for every hit they land on you.
- `T1` Warlord's Legacy (stat multiplier) — Momentum: each kill within 3 s adds +8% melee damage, cap 5 stacks (+40%).
- `T1` Forge-Scarred Plate (stat multiplier) — Quench: +18% knockback resist, and burning ground deals no damage to you.
- `T1` Throne-Bound Armor (stat multiplier) — Heavy Crown: +3 defense while at full HP.
- `T1` Blackguard's Chitin (passive trigger) — Carapace: the first hit taken every 8 s deals 0 damage.
- `T2` Silver Warden (stat multiplier) — Warden's Watch: +25% melee damage to enemies whose target is not you.
- `T2` Gladiator's Glory (stat multiplier) — Glory: +2% melee damage per 1% of HP missing, cap +30%.
- `T2` Spartan Discipline (stat multiplier) — Phalanx: -30% damage taken from in front, +15% from behind.
- `T2` Runeplate Guard (stat multiplier) — Runeplate: x1.2 total defense while below 30% HP.
- `T2` Banner-Bearer's Harness (stat multiplier) — Banner Call: +2 defense to you and to allies within 6 tiles.
- `T3` Grove-Warden Bark (passive trigger) — Grove-Warden: grass and dirt tiles within 3 tiles regenerate you 1 HP/s.
- `T3` Stonebound Colossus (passive trigger) — Stonebound: standing on stone for 2 s grants +6 defense until you move.
- `T3` Bladesinger's Coat (passive trigger) — Bladesong: every 3rd consecutive hit on the same target deals x2 damage.
- `T3` Warcaller's Mantle (passive trigger) — Warcall: on kill, enemies within 5 tiles flee for 1.5 s.
- `T3` Embered Forgeplate (passive trigger) — Forge Heat: on kill, spawn a 3 s fire aura dealing 5 damage/s within 2 tiles.
- `T4` Chained Titan (passive trigger) — Chainpull: on hit taken, chains yank the attacker 2 tiles toward you.
- `T4` Colossus Shell (visible effect) — Colossus: below 50% HP, stone plates visibly grow: +8 defense, -10% move speed.
- `T4` Siegebreaker Plate (passive trigger) — Siegebreaker: +40% melee damage to enemies above 80% HP.
- `T4` Pyre Knight Armor (visible effect) — Pyre: above 80% HP a visible flame crown burns, dealing 6 damage/s within 1.5 tiles.
- `T4` Ashen Guard Harness (visible effect) — Frontline Presence: taunt enemies within 5 tiles and take +20% damage; foes who hit you stagger 0.3 s.
- `T5` Void Chained Warlord (active ability) — Warlord's Call (F): stun every enemy within 8 tiles for 2 s. 90 s cooldown.
- `T5` Ironhold Eternal (active ability) — Unbreakable (F): 3 s invulnerability and taunt everything within 10 tiles. 90 s cooldown.
- `T5` Deep Warden's Shell (active ability) — Titan's Grasp (F): pull the nearest enemy to you and slam it for x3 melee damage. 45 s cooldown.
- `T5` Stone Pact Armor (active ability) — Bloodstorm (F): whirlwind, hitting everything within 4 tiles 5 times over 2 s. 60 s cooldown.
- `T5` Warlord's Chosen (active ability) — Berserker's Roar (F): +50% melee damage for 8 s, but you take +25% damage. 60 s cooldown.
- `NG+` The Ninth City Armor (active ability) — Ninth City Standard (F): plant a standard for 10 s. Allies within 8 tiles take -40% damage and you cannot be stunned. 30 s cooldown.

**Mage**

- `T0` Scholar's Patience (stat multiplier) — Scholar's Focus: +10% magic damage while standing still.
- `T0` Ink-Stained Robes (stat multiplier) — Marginalia: +15 max mana and +10% mana regeneration.
- `T0` Apprentice's First Set (stat multiplier) — First Lesson: spells cost 10% less mana while above 80% mana.
- `T0` Winterkin's Robes (stat multiplier) — Coldhold: +12% magic damage against slowed, chilled or frozen enemies.
- `T1` Arcanist's Vestments (stat multiplier) — Mana Siphon: 5% of all spell damage you deal returns to you as mana.
- `T1` Spellweaver's Robes (stat multiplier) — Weave: +20% cast speed for 2 s after one of your spells hits.
- `T1` Frostbound Scholar (passive trigger) — Frostbound: your spells slow what they hit by 20% for 2 s.
- `T1` Pyromancer's Mantle (stat multiplier) — Kindling: +25% magic damage against burning enemies.
- `T1` Geomancer's Coat (stat multiplier) — Ballast: -20% knockback taken and +2 defense while standing on solid ground.
- `T2` Storm-Caller's Robe (stat multiplier) — Overcharge: x1.25 magic damage, x0.85 max mana.
- `T2` Runebinder's Vestments (stat multiplier) — Runebind: +30% magic damage to enemies within 3 tiles.
- `T2` Emberweaver's Robes (stat multiplier) — Emberweave: +18% magic damage, -10% max HP.
- `T2` Prism-Sage's Robe (stat multiplier) — Refraction: your spell projectiles pierce one extra target.
- `T2` Wellkeeper's Vestments (stat multiplier) — Wellspring: +40 max mana, and +25% mana regeneration while below 50% mana.
- `T3` Bloomtender's Robe (passive trigger) — Bloomtender: your healing spells also clear one debuff from the target.
- `T3` Wildheart Vestments (passive trigger) — Wildheart: on a spell kill, drop a 4 s healing bloom — 3 HP/s within 2 tiles.
- `T3` Plaguebearer's Coat (passive trigger) — Contagion: enemies your spells kill burst into a 3-tile poison cloud, 4 damage/s for 4 s.
- `T3` Soulbound Mage (passive trigger) — Soulbind: a spell crit links the target for 6 s — 25% of further damage to it also strikes a second enemy.
- `T3` Mirror-Mage Armor (passive trigger) — Mirror Image: taking a hit has a 30% chance to spawn a decoy for 3 s that pulls enemies onto it.
- `T4` Starcaller's Mantle (visible effect) — Starcall: a constellation forms over you; every 5th spell cast drops a star at the cursor for 30 damage.
- `T4` Deep-Reader's Robe (passive trigger) — Deep Reading: +2% magic damage per 100 depth below 250, cap +30%.
- `T4` Void Scholar Vestments (passive trigger) — Glass Scholar: +50% magic damage, -25% max HP.
- `T4` Ink Sage's Robe (visible effect) — Living Marginalia: pages orbit you, one per cast; at 8 pages the next spell is free and x1.5.
- `T4` Chrono-Fracture Armor (visible effect) — Fracture: standing still for 2 s makes your next spell cast twice.
- `T5` Hymn Singer's Robe (active ability) — Well of Power (F): drop a 6-tile zone for 10 s — +50% your damage inside, +25% for allies. 75 s cooldown.
- `T5` Mouth-Touched Vestments (active ability) — Time Stop (F): freeze every enemy within 12 tiles for 2 s. 90 s cooldown.
- `T5` Star-Woven Robe (active ability) — Meteor Call (F): five meteors fall on the cursor over 2 s, 40 damage each. 75 s cooldown.
- `T5` Chronomancer's Loop (active ability) — Chronomancer's Loop (F): rewind the last 3 s of damage you have taken. 60 s cooldown.
- `T5` Voidcaller's Crown (active ability) — Arcane Singularity (F): pull every enemy within 10 tiles to one point, then detonate for 80 damage. 90 s cooldown.
- `NG+` Unmade Robes (active ability) — Unmaking (F): for 6 s your spells cost no mana and cannot be interrupted; at the end you take 10% of the mana you did not spend as damage. 30 s cooldown.

**Ranger**

- `T0` Hush-Hide Leathers (stat multiplier) — Quickdraw: +15% attack speed for 2 s after one of your shots lands.
- `T0` Trailwalker's Wrap (stat multiplier) — Trailwalker: +12% move speed while above 90% HP.
- `T0` Hunter's First Kill (stat multiplier) — First Kill: +20% crit damage against enemies still at full HP.
- `T0` Moss-Cloak Leathers (stat multiplier) — Undergrowth: +10% crit chance while standing on grass, moss or spore soil.
- `T1` Deadeye's Focus (passive trigger) — Deadeye: the first shot after 1 s of standing still always crits.
- `T1` Falconer's Harness (stat multiplier) — Falconry: +15% ranged damage to airborne enemies and +10% jump height.
- `T1` Rootbound Cloak (passive trigger) — Rootbound: while standing still, recover 1 arrow per second.
- `T1` Thorne's Wrap (passive trigger) — Thorne's Barbs: your ranged hits bleed the target for 2 damage/s for 3 s, stacking to 3.
- `T1` Longshot's Vest (stat multiplier) — Longshot: +2% ranged damage per tile the shot travelled, cap +30%.
- `T2` Marksman's Coat (stat multiplier) — Marksman: +20% crit chance against enemies more than 10 tiles away.
- `T2` Beaststalker's Hide (stat multiplier) — Big Game: +30% damage to bosses, -20% damage to everything else.
- `T2` Bramble-Archer's Vest (stat multiplier) — Bramble Shot: your shots pierce one extra target and slow what they pass through by 15% for 1.5 s.
- `T2` Windrunner's Leathers (stat multiplier) — Windrunner: +18% move speed, -10% max HP.
- `T2` Ranger-Captain's Coat (stat multiplier) — Captain's Order: +8% crit chance to you and to allies within 6 tiles.
- `T3` Packleader's Pelts (passive trigger) — Packleader: +5% ranged damage per ally or minion within 6 tiles, cap 4 (+20%).
- `T3` Silentfoot Wraps (passive trigger) — Silentfoot: 2 s after standing still you go unseen; the next shot deals x2.5 and breaks it.
- `T3` Trailblazer's Kit (visible effect) — Hunter's Trail: wounded enemies within 20 tiles are outlined, and you deal +15% damage to outlined targets.
- `T3` Warden-of-Woods Vest (passive trigger) — Warden's Snare: a crit roots the target for 1 s (6 s cooldown per target).
- `T3` Pit-Sniper's Rig (passive trigger) — Bullet Time: 1 s after standing still, your next shot deals x3 damage and pierces everything.
- `T4` Ash-Walker's Cloak (passive trigger) — Ashwalk: on kill, +25% move speed for 3 s and an ash trail that slows pursuers by 30%.
- `T4` Duskhunter's Leathers (passive trigger) — Duskhunter: +25% damage to enemies below 30% HP.
- `T4` Throat-Cutter's Wrap (visible effect) — Mark of the Throat: a red mark sits on the nearest enemy; hits on it deal x1.8 and the mark moves on.
- `T4` Windstep Coat (visible effect) — Windstep: your dash becomes a 3 s hover with -40% gravity and visible wind trails.
- `T4` Deepsight Vest (visible effect) — Deepsight: ore and enemies within 14 tiles glow through terrain; +12% crit chance against glowing targets.
- `T5` Perfect Shot Focus (active ability) — Perfect Shot (F): your next 5 shots crit, pierce everything and home on targets. 75 s cooldown.
- `T5` Ghoststep Cloak (active ability) — Ghoststep (F): dash 8 tiles invisibly over 1.5 s; your next hit deals x2. 45 s cooldown.
- `T5` Star-Hunter's Rig (active ability) — Storm of Arrows (F): fire 20 arrows across a 90 degree arc over 1 s. 60 s cooldown.
- `T5` Silent Watcher's Mantle (active ability) — Hunter's Mark (F): mark one enemy; you deal +50% damage to it for 15 s. 45 s cooldown.
- `T5` Fang Armor (active ability) — Rain of Blades (F): call down 10 falling blades over 4 s inside a 6-tile circle. 60 s cooldown.
- `NG+` Well-Forged Hunter (active ability) — Nine Shots (F): your next 9 shots are guaranteed crits that pierce and home, one per Well you closed. 30 s cooldown.

**Summoner**

- `T0` Bone-Charm Robes (stat multiplier) — Bone Charm: +1 minion slot, and all minions have -20% HP.
- `T0` Whisper-Bound Leathers (stat multiplier) — Whisperbound: +12% minion damage while you are standing still.
- `T0` Hive-Tender's Wrap (passive trigger) — Brood Warmth: your minions regenerate 2% of their max HP per second.
- `T0` Rot-Priest's Robes (passive trigger) — Rot Tithe: each kill made by one of your minions heals you 2 HP.
- `T1` Necromancer's Vestments (passive trigger) — Grave Debt: a minion's death restores 10 mana to you.
- `T1` Beastmaster's Hide (stat multiplier) — Beastmaster: +20% minion damage, -10% minion move speed.
- `T1` Sporebound Robes (passive trigger) — Sporeburst: when one of your minions dies it explodes for 5 damage within 2 tiles.
- `T1` Rootcaller's Mantle (passive trigger) — Rootcall: your minions root what they hit for 0.5 s (3 s cooldown per target).
- `T1` Bone-Whisperer's Coat (stat multiplier) — Bone Choir: +6% minion damage per living minion, cap 5 (+30%).
- `T2` Ember-Keeper's Robes (passive trigger) — Ember Brand: your minions' hits set the target burning for 3 damage/s over 2 s.
- `T2` Hive-Mind Vestments (stat multiplier) — Hive-Mind: your minions absorb 20% of all damage you take.
- `T2` Wraithcaller's Mantle (stat multiplier) — Wraithform: your minions pass through terrain and move 15% faster.
- `T2` Runeswarm Robes (passive trigger) — Runeswarm: every 8th minion hit detonates a rune for 20 damage in 2 tiles.
- `T2` Chitterlord's Mantle (stat multiplier) — Chitter: minions within 4 tiles of you attack 25% faster.
- `T3` Drowned Conductor's Robes (passive trigger) — Conductor: your minions' hits chain to a second nearby enemy for 40% damage.
- `T3` Ash Shaman Vestments (passive trigger) — Ash Rite: on a minion kill, a cinder seeks the next enemy for 12 damage.
- `T3` Wisp-Binder's Coat (passive trigger) — Wispbind: a dead minion leaves a wisp for 8 s granting +10% minion damage, stacking to 3.
- `T3` Fungal Lord Vestments (visible effect) — Fungal Lord: mushrooms grow visibly on your shoulders as you take damage; at 5 stacks, +1 minion slot.
- `T3` Throng-Lord Armor (passive trigger) — Throng: minions within 3 tiles of another minion deal +20% damage.
- `T4` Swarm-Caller's Robes (passive trigger) — Swarm-Caller: on kill, your next minion summon costs nothing (30 s cooldown).
- `T4` Gate-Keeper Vestments (passive trigger) — Gatekeep: minions summoned within 2 tiles of you spawn with +50% HP.
- `T4` Eggkeeper's Wrap (visible effect) — Eggkeeper: three eggs ride your back; every 20 s one hatches into a free minion for 30 s.
- `T4` Well-Tender's Robes (visible effect) — Well-Tender: a visible well-ring under you heals minions inside 4 tiles for 4 HP/s.
- `T4` Soulbound Summoner (visible effect) — Soulbound: visible tethers run to each minion; a minion's death grants +8% minion damage for 10 s, stacking to 4.
- `T5` Legion's Crown (active ability) — Legion (F): summon 5 extra minions instantly, at no cost and over your slot cap. 90 s cooldown.
- `T5` Titan-Caller Armor (active ability) — Titan's Command (F): all minions grow to twice size and deal +100% damage for 10 s. 90 s cooldown.
- `T5` Choir's Heir Robes (active ability) — Soul Harvest (F): for 30 s, every kill your minions make heals you 5 HP. 60 s cooldown.
- `T5` Void-Shepherd Vestments (active ability) — Bone Wall (F): raise a 6-tile wall of bone that blocks projectiles for 8 s. 60 s cooldown.
- `T5` Voidswarm Mantle (active ability) — Plague Swarm (F): all minions gain poison for 15 s, and the poison spreads on every kill. 75 s cooldown.
- `NG+` The Return Robes (active ability) — The Return (F): resummon every minion that has died this descent, up to 9, for 20 s. 30 s cooldown.

## The 24 signature abilities

| Class | Band | Set | Ability (F) | Cooldown | Effect |
|---|---|---|---|---|---|
| warrior | T5 | Void Chained Warlord | **Warlord's Call** | 90 s | `stun_area` radius 8, duration 2.0 |
| warrior | T5 | Ironhold Eternal | **Unbreakable** | 90 s | `taunt_area` radius 10 |
| warrior | T5 | Deep Warden's Shell | **Titan's Grasp** | 45 s | `grasp` range 12, mult 3.0, pull_time 0.3 |
| warrior | T5 | Stone Pact Armor | **Bloodstorm** | 60 s | `whirlwind` radius 4, hits 5, duration 2.0 |
| warrior | T5 | Warlord's Chosen | **Berserker's Roar** | 60 s | `roar`  |
| warrior | NG+ | The Ninth City Armor | **Ninth City Standard** | 30 s | `plant_standard` radius 8, duration 10.0, ally_incoming_mult 0.6 |
| mage | T5 | Hymn Singer's Robe | **Well of Power** | 75 s | `power_zone` radius 6, duration 10.0, self_mult 0.5, ally_mult 0.25 |
| mage | T5 | Mouth-Touched Vestments | **Time Stop** | 90 s | `freeze_area` radius 12, duration 2.0 |
| mage | T5 | Star-Woven Robe | **Meteor Call** | 75 s | `meteors` count 5, duration 2.0, damage 40, radius 2 |
| mage | T5 | Chronomancer's Loop | **Chronomancer's Loop** | 60 s | `rewind_damage` window 3.0 |
| mage | T5 | Voidcaller's Crown | **Arcane Singularity** | 90 s | `singularity` radius 10, gather 0.8, damage 80, blast 3 |
| mage | NG+ | Unmade Robes | **Unmaking** | 30 s | `unmaking` duration 6.0, backlash 0.1 |
| ranger | T5 | Perfect Shot Focus | **Perfect Shot** | 75 s | `charge_shots` count 5, force_crit True, pierce -1, homing True |
| ranger | T5 | Ghoststep Cloak | **Ghoststep** | 45 s | `ghost_dash` tiles 8, duration 1.5, next_hit_mult 2.0 |
| ranger | T5 | Star-Hunter's Rig | **Storm of Arrows** | 60 s | `arrow_storm` count 20, arc 90, duration 1.0 |
| ranger | T5 | Silent Watcher's Mantle | **Hunter's Mark** | 45 s | `hunters_mark` duration 15.0, mult 0.5 |
| ranger | T5 | Fang Armor | **Rain of Blades** | 60 s | `blade_rain` count 10, duration 4.0, radius 6 |
| ranger | NG+ | Well-Forged Hunter | **Nine Shots** | 30 s | `charge_shots` count 9, force_crit True, pierce -1, homing True |
| summoner | T5 | Legion's Crown | **Legion** | 90 s | `summon` count 5, ignore_slots True, free True |
| summoner | T5 | Titan-Caller Armor | **Titan's Command** | 90 s | `minion_titan` scale 2.0, duration 10.0 |
| summoner | T5 | Choir's Heir Robes | **Soul Harvest** | 60 s | `soul_harvest` duration 30.0 |
| summoner | T5 | Void-Shepherd Vestments | **Bone Wall** | 60 s | `bone_wall` width 6, duration 8.0 |
| summoner | T5 | Voidswarm Mantle | **Plague Swarm** | 75 s | `plague` duration 15.0, dps 4, status_duration 4.0, spread_radius 3 |
| summoner | NG+ | The Return Robes | **The Return** | 30 s | `return_minions` max 9, life 20.0 |

## Icons and overlays — how they were made

Option B from the brief: a Python generator, fully automatable. Both use **the project's own renderer** (`cline_tasks/art_tools/pixr.py`, the engine that drew the 415 existing items), so the new armor matches the base armor: lit 3D primitives, specular shine, 6-step ramps with cool shadows and warm highlights, the same `#1a1a2e` outline.

- **Icons:** 16 item families (4 classes x 4 slots), each with **5 designs**, so the five sets of a tier never share a silhouette (warrior: kettle helm, plumed helm, horned great helm, winged helm, spiked helm; summoner: skull, horned skull, crowned skull, plague-bird skull, veiled cyclops...). Richness grows with tier (trim at T2, gems at T4, glowing eyes and gems at T5/NG+). All 480 are verified different images.
- **Overlays:** drawn in profile (the game is side-on), as 4 parts that ride the rig's bones, in the palette-index format the shader tints. 80 shared (4 classes x 5 designs x 4 parts) + 96 custom for the 24 signature sets.
- Regenerate everything: `cline_tasks/tools/armor_art/README.md`.

## Decisions that differ from the brief

1. **Tier numbers.** The project's armor and all 208 weapons use tier 1-9. The bands are kept as a new `armor_band` field (`"T0"` ... `"NG+"`) and `tier` stays on the project scale: T0=1, T1=3, T2=4, T3=6, T4=7, T5=9, NG+=10. Agreed before Phase 2.
2. **30 sets per class, 5 at T5.** The brief's name lists have 6 T5 entries per class but its own table says 5 (and 30 per class, 480 total). One T5 name per class was dropped: Throne-Bound Ender, Aether Scholar, Bog-Stalker's Hide, Hollow-Choir Robes. Every T5 set has a signature ability — the brief asks for 5 per class.
3. **Bonus categories: 43 / 39 / 14 / 24, not 60 / 40 / 20.** The brief's own tier shape gives 56 sets at T0-T2 and 24 at T5+NG+, so 60/40/20 cannot both hold. The split follows the tier guidance instead, and uses all four categories.
4. **Fungal Lord Vestments moved T2 -> T3** and Chitterlord's Mantle T3 -> T2, so the brief's own Fungal Lord example (a T3 visible effect) fits.
5. **Overlays: 176, not 100.** One shared shape per slot cannot give a broad warrior, a robed mage, a cloaked ranger and a layered summoner as the brief also asks, so the shared set is per class and design (80) + 96 signature customs. Still nowhere near 1920.
6. **Overlays ride bones** instead of 13 animation strips: one sprite per part follows all 13 animations automatically.
7. **`15_character_creation.md` was not in the upload or the zip.** Task 37 uses the geometry the brief quotes from it (48x72 on a 50x74 stride, feet pivot, layer order) and names the bones and API so its body sheet can plug in. If the doc says otherwise, task 37 lists exactly what to adjust.
8. **Base ore armor shows on the player too**, drawn with the plain warrior design in its own colour.
9. **New stations.** `loom` already existed as an item, but `Stations` only knew hand/workbench/furnace/anvil/alchemy_table; task 36 registers loom, emberite_anvil and sigil_forge, or 240 recipes would be rejected.
10. **Combat in this zip.** The zip has no combat scripts (`scripts/combat/` is empty), so set bonuses are tested at the engine level (136 checks). Your combat calls them through 10 documented hooks.

## File map

```
cline_tasks/
  tasks/36_INDEX.md  36_armor_data.md  40_equip_system.md  37_player_rig.md  38_armor_overlays.md  39_set_bonuses.md
  tools/apply_step36.py               the scripted apply (all five tasks)
  tools/armor_art/                    generators: data, icons, overlays, docs
  files/step36/  data/armor_catalog.json  data/armor_recipes.json  data/armor_sets.json
                 assets/items/*.png (486)  scripts/items/armor_sets.gd  tests/armor_probe.gd
  files/step40/  scripts/entities/player_equipment.gd
  files/step37/  scripts/entities/character_rig.gd  scripts/entities/player_armor.gd  tests/rig_probe.gd
  files/step38/  assets/armor/overlays/*.png (176)  assets/shaders/armor_palette.gdshader  scripts/entities/armor_layer.gd
  files/step39/  scripts/combat/armor_effects.gd  scripts/entities/armor_fx.gd  tests/set_bonus_probe.gd
```
