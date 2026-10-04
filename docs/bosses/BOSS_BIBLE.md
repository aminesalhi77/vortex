# Vortex — Complete Boss Design Bible

16 bosses for Vael: 10 on the main path, 6 optional. Every number in this file is also in `data/bosses.json` (generated from the same source), so the game and the doc can't drift apart.

**Read with:** `VISION.md` (lore, biomes, art), `PROJECT_BRIEF.md` (tiers, depths), `docs/skills/sandbox-combat-items.md` (damage: `Combat.hit()`, defense = −def/2, i-frames 0.66 s), `docs/skills/sandbox-progression-npcs-events.md` (world flags, bosses as phase state machines), `docs/skills/terraria-style-design.md` (tiers gate ore).

## Contents
- [1. The Buried King](#boss-buried-king) — Stonebeds, Ground melee
- [2. The Choir](#boss-choir) — Crystal Caverns, Flying mage
- [3. The Rotmother](#boss-rotmother) — Fungal Deeps, Ground mage
- [4. The Mouth's Keeper](#boss-mouths-keeper) — Ash Halls, Ground melee
- [5. Warden of the Deep Verdant](#boss-warden) — Verdant Hills (surface altar), Burrowing
- [6. The Iron Congregation](#boss-iron-congregation) — Stonebeds forge, Ground melee
- [7. The Frozen Vigil](#boss-frozen-vigil) — Tundra (surface), Flying melee
- [8. The Drowned Choir-Below](#boss-drowned-choir) — Deep water (flooded cathedral), Swimming
- [9. The First Visitor](#boss-first-visitor) — The Hollow (deepest optional), Hybrid — flying
- [10. The Mouth](#boss-the-mouth) — The Mouth, Stationary
- [O1. The Grinning Trader](#boss-grinning-trader) — Roams (disguised NPC), Ground summoner
- [O2. Hive Mother](#boss-hive-mother) — Fungal side area (the Hive), Ground summoner
- [O3. The Singed One](#boss-singed-one) — Ash Halls magma chamber, Ground mage
- [O4. The Silence](#boss-the-silence) — Any (it follows you), Burrowing
- [O5. The Tides of Vael](#boss-tides-of-vael) — World-edge ocean, Swimming
- [O6. The Forgotten King of Crystal](#boss-forgotten-king) — Crystal Caverns secret chamber, Teleporting

## Notes before the tables
- **Image → boss mapping.** The 15 reference pictures arrived without names; they were matched by their art. The two that could go either way: the starry void figure with the ring of trophies is **The First Visitor** (it wears a piece of every boss it passed), and the pale glowing figure with handwriting on its body is **The Silence** (it is made of the words nobody wrote down). Swap the two image files if you meant the opposite; nothing else changes.
- **Depths.** Depth = tiles below the local surface (the brief's convention). `PROJECT_BRIEF.md` bands are used: Stonebeds 10–60, Crystal 60–200, Fungal 200–500, Ash 500–900, Mouth 900+. Note: `scripts/world/sky_layer.gd` `DEPTH_BANDS` currently names those bands one step lower (topsoil 10–60, stonebeds 60–200, ...); bosses use their own depth ranges from `bosses.json`, so they don't depend on it. The surface is at z ≈ 890–940, so 'depth 1024' for The Mouth means the bedrock floor of the world.
- **Time of day.** The brief's 20-minute day: Day 0:00–8:00, Dusk 8:00–10:00, Night 10:00–18:00, Dawn 18:00–20:00. 'Midnight' = 14:00. The game has no clock yet, so the boss director runs this clock until a day/night system replaces it.
- **Coins.** 100 copper = 1 silver, 100 silver = 1 gold (the catalog's `copper_coin`, `silver_coin`, `gold_coin`).
- **Damage pipeline.** Every boss hit goes through `Combat.hit()`; defense works as `damage − defense/2` (min 1). The 'max 50%' rule is met because no boss defense exceeds half the damage of the weapons of its tier. Class multipliers are applied by `BossHealth` before defense.

## Global tables
### Overview
| # | Boss | Id | Biome | Depth | Tier | Fight method | HP | Theme |
|---|---|---|---|---|---|---|---|---|
| 1 | The Buried King | `buried_king` | Stonebeds | ~50 below the surface | 1 (gear tier 1) | Ground melee | 800 | Throne of Dust |
| 2 | The Choir | `choir` | Crystal Caverns | ~150 below the surface | 2 (gear tier 2) | Flying mage | 2,000 | Three Voices, One Throat |
| 3 | The Rotmother | `rotmother` | Fungal Deeps | ~350 below the surface | 3 (gear tier 3) | Ground mage | 4,000 | Sweet Rot Lullaby |
| 4 | The Mouth's Keeper | `mouths_keeper` | Ash Halls | ~700 below the surface | 4 (gear tier 4) | Ground melee | 9,000 | The Last Bridge Burns |
| 5 | Warden of the Deep Verdant | `warden` | Verdant Hills (surface altar) | Surface | 2.5 (gear tier 2) — optional on the ore chain | Burrowing | 1,500 | Heartwood |
| 6 | The Iron Congregation | `iron_congregation` | Stonebeds forge | ~200 below the surface | 3 (gear tier 3) — optional on the ore chain | Ground melee | 5,500 | Hymn of Pistons |
| 7 | The Frozen Vigil | `frozen_vigil` | Tundra (surface) | Surface | 3.5 (gear tier 3) | Flying melee | 7,000 | Vigil Without Dawn |
| 8 | The Drowned Choir-Below | `drowned_choir` | Deep water (flooded cathedral) | ~600 below the surface | 4 (gear tier 4) | Swimming | 11,000 | Hymns Under Pressure |
| 9 | The First Visitor | `first_visitor` | The Hollow (deepest optional) | ~880 below the surface | 5 (gear tier 5) | Hybrid — flying | 13,000 | Someone Was Here Before You |
| 10 | The Mouth | `the_mouth` | The Mouth | The floor of the world | Final (gear tier 6) | Stationary | 20,000 | The Quiet Ends |
| O1 | The Grinning Trader | `grinning_trader` | Roams (disguised NPC) | Anywhere he walks — he appears as a travelling merchant | O1 (fights at gear tier 4) | Ground summoner | 6,000 | A Fair Price |
| O2 | Hive Mother | `hive_mother` | Fungal side area (the Hive) | ~400 below the surface | O2 (fights at gear tier 3) | Ground summoner | 4,500 | Royal Jelly |
| O3 | The Singed One | `singed_one` | Ash Halls magma chamber | ~800 below the surface | O3 (fights at gear tier 4–5) | Ground mage | 8,000 | Lamplighter's Pyre |
| O4 | The Silence | `the_silence` | Any (it follows you) | Any depth — it comes to wherever you are standing in darkness | O4 (fights at gear tier 5) | Burrowing | 6,666 | Unwritten |
| O5 | The Tides of Vael | `tides_of_vael` | World-edge ocean | Surface, at the world-edge ocean | O5 (fights at gear tier 5) | Swimming | 12,000 | Mother of Wrecks |
| O6 | The Forgotten King of Crystal | `forgotten_king` | Crystal Caverns secret chamber | ~180 below the surface | O6 (fights at gear tier 4) | Teleporting | 10,000 | Coronation in Ice |

### Summon warnings (exact text — never names the boss)
Bottom of the screen, fades in 0.25 s, holds, fades out — 3.5 s total. Color by tier: tiers 1–3 white, 4–6 yellow, 7–10 red. Tier = the boss's slot on the main path (1–10); optional bosses use the slot of the boss they're balanced against.
| # | Boss | Warning text | Chars | Tier | Color |
|---|---|---|---|---|---|
| 1 | The Buried King | `The stone beneath you begins to grind, like old teeth...` | 56 | 1 | white `#FFFFFF` |
| 2 | The Choir | `A low hum grows in your teeth. It has three voices...` | 53 | 2 | white `#FFFFFF` |
| 3 | The Rotmother | `The air turns sweet and heavy. Something rotten coos nearby...` | 62 | 4 | yellow `#FFD84A` |
| 4 | The Mouth's Keeper | `The heat rises. Somewhere ahead, a bridge groans under weight...` | 64 | 7 | red `#FF4A3D` |
| 5 | Warden of the Deep Verdant | `The trees behind you go silent. The roots are listening...` | 58 | 3 | white `#FFFFFF` |
| 6 | The Iron Congregation | `Metal scrapes against metal, deep below. A hymn begins...` | 57 | 5 | yellow `#FFD84A` |
| 7 | The Frozen Vigil | `The wind stops. The snow holds still. Something is watching...` | 62 | 6 | yellow `#FFD84A` |
| 8 | The Drowned Choir-Below | `The water pressure drops. Something is singing up from below...` | 63 | 8 | red `#FF4A3D` |
| 9 | The First Visitor | `Reality folds at the edges. Someone was here before you...` | 58 | 9 | red `#FF4A3D` |
| 10 | The Mouth | `The world has been very quiet. It is about to stop being quiet.` | 63 | 10 | red `#FF4A3D` |
| O1 | The Grinning Trader | `Somewhere close, coins are being counted. Very slowly...` | 56 | 5 | yellow `#FFD84A` |
| O2 | Hive Mother | `The walls are humming. Honey drips from the ceiling...` | 54 | 4 | yellow `#FFD84A` |
| O3 | The Singed One | `Your torch flickers, then leans toward the dark...` | 50 | 7 | red `#FF4A3D` |
| O4 | The Silence | `Your footsteps stop making a sound. So does everything else.` | 60 | 8 | red `#FF4A3D` |
| O5 | The Tides of Vael | `The tide pulls back too far. A bell rings under the waves...` | 60 | 8 | red `#FF4A3D` |
| O6 | The Forgotten King of Crystal | `The crystals turn to face you. A throne creaks in the dark...` | 61 | 6 | yellow `#FFD84A` |

### Fight method distribution
| Boss | Method | Note |
|---|---|---|
| The Buried King | Ground melee | Walks, charges, swings. Never leaves the floor. |
| The Choir | Flying mage | Three crystal singers hover and orbit one point, casting from the air. Each has its own HP. |
| The Rotmother | Ground mage | Squats on her mushroom bed and casts; 'teleports' by sinking into the mycelium and rising from another bed. |
| The Mouth's Keeper | Ground melee | Fights on a 40-tile obsidian bridge over lava; walks, charges, cleaves and breaks the bridge. |
| Warden of the Deep Verdant | Burrowing | Dives into the soil, travels underground as a ripple of roots, erupts under you, fights rooted, then dives again. |
| The Iron Congregation | Ground melee | A treaded furnace-machine: rolls, slams, grabs. Never jumps; climbs 1-tile steps. |
| The Frozen Vigil | Flying melee | Hovers high and dives spear-first; the crater of shattered ice at its feet in the art is where it lands. Changed from 'ground' reading: the shatter-crater shows it attacks by falling. |
| The Drowned Choir-Below | Swimming | Water-bound: it drifts and swims inside a flooded chamber (only spawns in a water arena; the summon floods one if needed). |
| The First Visitor | Hybrid — flying | Hovers and blinks around the Hollow; its combat style copies the counter to YOUR class each phase (melee → ranged → magic → summon), then cycles. |
| The Mouth | Stationary | Rooted: a spiral maw between two Watcher pillars. It never moves; its rune stones, tendrils, Watchers and spawn do. |
| The Grinning Trader | Ground summoner | Stays back and keeps 8 tiles away; his shadow and his 'past customers' do the fighting. |
| Hive Mother | Ground summoner | Crawls slowly on six legs, spits and throws from range; in phase 2 parks on her comb and spawns; phase 3 she takes flight. |
| The Singed One | Ground mage | Floats a hand's width over the floor, casts from range and teleports through fire pillars. |
| The Silence | Burrowing | Phases through stone like water: it 'burrows' through any tile, surfaces from walls/floors for short windows, then sinks again. It never attacks. |
| The Tides of Vael | Swimming | Lives in the open sea next to the last pier; rises, swims under the surface and throws wreckage. Water arena only. |
| The Forgotten King of Crystal | Teleporting | Blinks between the 5 anchor crystals floating in a slow ring around his throne; seated in phase 1, standing in phase 2, splits into mirror images in phase 3. |

Distribution kept as requested: 3 ground melee (Buried King, Iron Congregation, Mouth's Keeper) · 2 ground mage (Rotmother, Singed One) · 2 ground summoner (Hive Mother, Grinning Trader) · 3 flying (Choir, Frozen Vigil, First Visitor) · 2 burrowing (Warden, Silence) · 2 swimming (Tides of Vael, Drowned Choir-Below) · 1 teleporting (Forgotten King) · 1 stationary (The Mouth).
Two notes rather than changes: **The Frozen Vigil** is drawn standing, but the ring of shattered ice at its feet is read as a dive-landing crater, so 'flying melee' fits the art. **The Silence** is drawn floating; its 'burrowing' is phasing through stone, which matches a ghost made of text.

### Combat style distribution
| Style | Bosses |
|---|---|
| Melee (4) | Buried King, Iron Congregation, Mouth's Keeper, Frozen Vigil |
| Mage (4) | Choir, Rotmother, Forgotten King, Drowned Choir-Below |
| Ranged (3) | Hive Mother (phase 1), Tides of Vael, Singed One |
| Summoner (3) | Choir (phase 2), Hive Mother (phase 2), The Mouth |
| Hybrid (2) | First Visitor (mirrors your class), Warden (melee + nature magic) |
| Special | Grinning Trader is a ground summoner; The Silence never attacks (trapper) |

### Counter-class map
| Boss | Counters | Weak to | Class multipliers |
|---|---|---|---|
| The Buried King | Warrior, Ranger | Mage, Summoner | W ×0.85 · R ×0.85 · M ×1.15 · S ×1.15 |
| The Choir | Mage, Summoner | Warrior, Ranger | W ×1.2 · R ×1.2 · M ×0.7 · S ×0.7 |
| The Rotmother | Ranger, Summoner | Warrior, Mage | W ×1.25 · R ×0.8 · M ×1.15 · S ×0.8 |
| The Mouth's Keeper | Warrior, Mage | Ranger, Summoner | W ×0.8 · R ×1.2 · M ×0.75 · S ×1.2 |
| Warden of the Deep Verdant | Ranger, Summoner | Warrior, Mage | W ×1.3 · R ×0.75 · M ×1.1 · S ×0.8 |
| The Iron Congregation | Ranger, Mage | Warrior, Summoner | W ×1.2 · R ×0.7 · M ×0.75 · S ×1.2 |
| The Frozen Vigil | Mage, Ranger | Warrior, Summoner | W ×1.25 · R ×0.8 · M ×0.75 · S ×1.15 |
| The Drowned Choir-Below | Warrior, Ranger | Mage, Summoner | W ×0.8 · R ×0.8 · M ×1.2 · S ×1.2 |
| The First Visitor | Warrior, Ranger, Mage, Summoner | — | W ×1 · R ×1 · M ×1 · S ×1 |
| The Mouth | Warrior, Ranger, Mage, Summoner | — | W ×1 · R ×1 · M ×1 · S ×1 |
| The Grinning Trader | Summoner | Warrior, Mage | W ×1.15 · R ×1 · M ×1.15 · S ×0.7 |
| Hive Mother | Ranger, Warrior | Mage, Summoner | W ×0.9 · R ×0.75 · M ×1.2 · S ×1.1 |
| The Singed One | Mage, Warrior | Ranger, Summoner | W ×0.85 · R ×1.2 · M ×0.6 · S ×1.2 |
| The Silence | Summoner, Mage | Warrior, Ranger | W ×1.1 · R ×1.1 · M ×0.8 · S ×0.6 |
| The Tides of Vael | Ranger, Warrior | Mage, Summoner | W ×0.85 · R ×0.6 · M ×1.25 · S ×1.15 |
| The Forgotten King of Crystal | Ranger, Summoner | Warrior, Mage | W ×1.2 · R ×0.7 · M ×1.15 · S ×0.75 |

### Difficulty curve
| Slot | Tier | Boss | HP | Defense | Contact | Target fight time |
|---|---|---|---|---|---|---|
| 1 | 1 | The Buried King | 800 | 6 | 18 | 1–2 min |
| 2 | 2 | The Choir | 2,000 | 8 | 22 | 2–3 min |
| 3 | 2.5 | Warden of the Deep Verdant | 1,500 | 5 | 20 | 2 min |
| 4 | 3 | The Rotmother | 4,000 | 12 | 30 | 3–4 min |
| 5 | 3 | The Iron Congregation | 5,500 | 22 | 36 | 3–4 min |
| 6 | 3.5 | The Frozen Vigil | 7,000 | 18 | 34 | 4 min |
| 7 | 4 | The Mouth's Keeper | 9,000 | 24 | 40 | 5 min |
| 8 | 4 | The Drowned Choir-Below | 11,000 | 26 | 44 | 5 min |
| 9 | 5 | The First Visitor | 13,000 | 30 | 50 | 6 min |
| 10 | Final | The Mouth | 20,000 | 34 | 60 | 8–10 min |
| O1 | O1 | The Grinning Trader | 6,000 | 14 | 26 | 3–4 min |
| O2 | O2 | Hive Mother | 4,500 | 10 | 28 | 3 min |
| O3 | O3 | The Singed One | 8,000 | 20 | 38 | 4–5 min |
| O4 | O4 | The Silence | 6,666 | 0 | 0 | ≤ 3 min (timer) |
| O5 | O5 | The Tides of Vael | 12,000 | 24 | 42 | 5 min |
| O6 | O6 | The Forgotten King of Crystal | 10,000 | 20 | 32 | 4–5 min |

### Progression chain (each main boss gates the next ore)
| Step | Boss | Unlocks ore | Also unlocks |
|---|---|---|---|
| 1 | The Buried King | Iron | Anvil · Blacksmith · Dash |
| 2 | The Choir | Silver | Prism Bench · Chronicler · Double jump |
| 3 | Warden of the Deep Verdant (side) | — nature loot | Living Loom · Vine Grapple |
| 4 | The Rotmother | Gold + sporesteel | Alchemy Table · Alchemist · Spore Glide |
| 5 | The Iron Congregation (side) | — mech loot | Steam Forge · forge lift · Steam Jetpack |
| 6 | The Frozen Vigil | Crystal | Frost Kiln · Frozen Well shortcut · Wall jump |
| 7 | The Mouth's Keeper | Obsidian (tier 5) | Cinder Forge · far side of the bridge · Ember Walk |
| 8 | The Drowned Choir-Below | Emberite + deep water access | Abyssal Anvil · Gills |
| 9 | The First Visitor | Voidstone / vortexium (tier-6 weapons) | Void Anvil · Blink |
| 10 | The Mouth | NG+ well-forged tier | Ending choice · New Game+ · Vortex Wings |

Ore gating works like this in the game: ore still generates from the seed (the world stays a pure function), but `Constants.ORE_GATE` maps each ore tile to the boss flag that 'wakes' it. A sleeping vein can't be mined (it shows the message 'The vein is asleep. Something below still holds it.'). The pickaxe tier rule (`MIN_TIER`) still applies on top.

### Music — every theme is distinct
| Boss | Track | Key | BPM | Meter | Lead instruments | Loop |
|---|---|---|---|---|---|---|
| The Buried King | Throne of Dust | D Phrygian | 92 | 4/4 | Low brass (tuba + 3 trombones), Taiko & timpani, Cello/contrabass ostinato… | 2:05 |
| The Choir | Three Voices, One Throat | F♯ Lydian | 132 | 3/4 | Three-part wordless choir (Voice Oohs), Celesta, Glockenspiel… | 2:10 |
| The Rotmother | Sweet Rot Lullaby | B♭ harmonic minor | 72 | 6/8 | Detuned music box, Bassoon, Pizzicato strings… | 2:00 |
| The Mouth's Keeper | The Last Bridge Burns | C minor | 168 | 7/8 | Brass section, Distortion guitar (chugs), Timpani… | 2:10 |
| Warden of the Deep Verdant | Heartwood | A Dorian | 112 | 5/4 | Pan flute, Nylon guitar, Kalimba… | 2:08 |
| The Iron Congregation | Hymn of Pistons | E♭ minor | 126 | 4/4 | Pipe organ, Synth bass, Anvil & metal percussion… | 2:01 |
| The Frozen Vigil | Vigil Without Dawn | B minor | 146 | 4/4 | Tremolo strings, Solo violin, French horns… | 2:11 |
| The Drowned Choir-Below | Hymns Under Pressure | C♯ Phrygian | 60 | 9/8 | Drowned reed organ (low-passed), Choir oohs bent downward, Bottle-blow flutes… | 2:00 |
| The First Visitor | Someone Was Here Before You | A♭ Lydian ↔ F minor | 116 | 4/4 | Grand piano, Synth strings, Space-voice pad… | 2:12 |
| The Mouth | The Quiet Ends | F Locrian (F pedal) | 76 | 4/4 (3+3+2 accents) | Full choir, Brass section, Pipe organ… | 3:22 |
| The Grinning Trader | A Fair Price | G harmonic minor | 118 | 4/4 (habanera) | Bandoneon, Pizzicato strings, Harpsichord… | 2:10 |
| Hive Mother | Royal Jelly | E Phrygian dominant | 138 | 4/4 | Spiccato strings (buzzing ostinato), Shenai, Oboe… | 2:05 |
| The Singed One | Lamplighter's Pyre | A Phrygian dominant | 156 | 3/4 ↔ 6/8 (bulería hemiola) | Flamenco guitar (rasgueado), Solo trumpet, Palmas (hand claps)… | 2:00 |
| The Silence | Unwritten | E Lydian | 48 | 4/4 (very free) | Vibraphone (motor off), Halo pad, Breath noise… | 2:00 |
| The Tides of Vael | Mother of Wrecks | D Dorian | 124 | 6/8 | Tin whistle, Trombones, Contrabass ostinato… | 2:03 |
| The Forgotten King of Crystal | Coronation in Ice | F♯ minor | 104 | 3/4 (minuet) | Hammered dulcimer, Solo cello, Tinker bell… | 1:50 |

No two themes share a key, a tempo or a lead instrument. Files: the separate zip `vortex_boss_soundtrack.zip` (`music/<file>.ogg` seamless loops at OGG q8 + `stingers/<file>_stinger.ogg` + `victory_stinger.ogg` + `defeat_drone.ogg`, plus a 16-bit FLAC master of everything in `vortex_boss_soundtrack_lossless.zip`). The game ships smaller OGG q4 copies in `assets/audio/music/bosses/`.

### Status effects index
| Effect | Id | Boss | Duration | Effect |
|---|---|---|---|---|
| Gravebound | `gravebound` | The Buried King | 1.2 s | Rooted: can't walk or jump, can still attack and turn. |
| Crown's Tithe | `crowns_tithe` | The Buried King | instant | Steals 2% of carried coins (min 1). He drops them all back on death. |
| Resonance | `resonance` | The Choir | 8 s (refreshes) | +6% damage taken per stack. At 5 stacks you SHATTER: 30 damage + stunned 0.8 s, stacks clear. |
| Dissonance | `dissonance` | The Choir | 3 s | Confusion: left/right are inverted. |
| Rot Bloom | `rot_bloom` | The Rotmother | 6 s | At 3 stacks mushrooms sprout on you: 3 damage/s and −25% healing received. |
| Spore Sleep | `spore_sleep` | The Rotmother | 4 s | Drowsy: jump height −40%, attack speed −25%. |
| Cinderbrand | `cinderbrand` | The Mouth's Keeper | 5 s (refreshes) | Burn: 6 damage/s and healing −50%. Your light radius shrinks to 60% (reduced vision). |
| Molten Weight | `molten_weight` | The Mouth's Keeper | while inside + 1 s | Slow −35%, 8 damage/s. |
| Entangled | `entangled` | Warden of the Deep Verdant | 2.5 s (mash jump: −0.3 s per press) | Move speed −60%; while grabbed you're pulled 1 t/s toward it and lose 6 HP/s (it heals that). |
| Hay Fever | `hay_fever` | Warden of the Deep Verdant | 6 s | Every 2 s, 30% chance to sneeze: 0.4 s stun + a tiny hop backward. |
| Magnetized | `magnetized` | The Iron Congregation | 3 s | You're dragged toward the machine at 1.5 t/s and can't dash. |
| Scalded | `scalded` | The Iron Congregation | 4 s | Steam burn: 5 damage/s, white steam fogs the screen. |
| Corroded | `corroded` | The Iron Congregation | 8 s (stacks ×2) | Vulnerability: −6 defense per stack. |
| Frostbite | `frostbite` | The Frozen Vigil | 6 s (refreshes) | −15% move speed per stack (max 4). At 4 stacks: FROZEN SOLID 1.5 s (can't move, CAN attack), then stacks clear. |
| Long Night | `long_night` | The Frozen Vigil | while the storm lasts | Visibility: the screen frosts inward from the edges (view radius ~12 tiles). |
| Pressure | `pressure` | The Drowned Choir-Below | 10 s (stacks to 5) | Each stack: −8% jump/swim height and +5% damage taken. |
| Waterlogged | `waterlogged` | The Drowned Choir-Below | 5 s | Breath drains 2× faster; out of breath = 10% max HP per second. |
| Forgotten Slot | `forgotten_slot` | The First Visitor | 8 s | The hotbar slot you used most this fight is sealed — you can't select it. |
| Hollowing | `hollowing` | The First Visitor | rest of the fight | −10 max HP per hit (max −60); restored when the fight ends. |
| Mirror Mark | `mirror_mark` | The First Visitor | until its next hit (max 6 s) | Its next attack deals +25% to you. |
| Unmade | `unmade` | The Mouth | 12 s countdown | Doom: when the countdown ends you die — unless you heal 30% of max HP or shatter a rune stone first. |
| The Pull | `the_pull` | The Mouth | while in the arena | Gravity toward the maw: 1 t/s (phase 1) → 1.5 → 2 → 2.5. |
| Indebted | `indebted` | The Grinning Trader | until paid | Weakness: you deal −4% damage per Debt. Every coin you pick up pays 1 Debt instead of going to your purse. |
| Price Tag | `price_tag` | The Grinning Trader | 6 s | Mark: +25% damage taken. |
| Honeyed | `honeyed` | Hive Mother | 3 s (re-applied while standing in honey) | Jump height −50% and move speed −30%. |
| Venom | `venom` | Hive Mother | 6 s | Poison: 4 damage/s per stack. |
| Ignited | `ignited` | The Singed One | 4 s (refreshes) | Burn 8 damage/s AND every light source within 12 tiles of you goes out (torches can be relit). |
| Smoke Blind | `smoke_blind` | The Singed One | 2 s | Blind: the screen goes dark except a 4-tile circle around you. |
| Silenced | `silenced` | The Silence | 6 s | You can't cast (mana use blocked) and all game sound is muted. |
| Unremembered | `unremembered` | The Silence | 8 s | Your HUD disappears: hearts, mana, hotbar, boss bar. You keep playing blind. |
| Erased Step | `erased_step` | The Silence | 6 s | The 3×3 tiles under you become nothing; you fall. They come back after 6 s (and push you out if you're inside). |
| Undertow | `undertow` | The Tides of Vael | 3 s | Pulled down/toward her at 2 t/s and you can't jump out of the water. |
| Seasick | `seasick` | The Tides of Vael | 2 s | Confusion: left and right are inverted. |
| Brine-Soaked | `brine_soaked` | The Tides of Vael | 6 s | Heavy: fall speed ×1.4, dash disabled. |
| Crystallized | `crystallized` | The Forgotten King of Crystal | builds to 100%, decays 10%/s after 3 s | At 100% you're ENCASED for 2 s (can't act), then take 20 when it breaks. |
| Forgotten | `forgotten` | The Forgotten King of Crystal | 6 s | Curse: you can't heal. |

### Altar of Calling (Method C for every boss)
A craftable item: `altar_of_calling` = 20 Stone Brick + 5 Copper Bar + 1 Skull @ Workbench. Hold it and right-click: a list of every boss you have already beaten opens, each with its price. Choosing one pays the price (a share of your CURRENT life — never lethal, at least 1 HP is left — plus the items in the table of `Bosses.ALTAR_ITEMS`), then the boss's normal warning plays and it rises 2.6 s later. Once per in-game day.

### Fight presentation (all bosses)
- **Warning line**: the summon warning (never the boss's name) appears at 30% screen height in the tier colour (white / yellow / red, red ones tremble), with the summon sound and the boss's own 5 s stinger; the ground shakes; the boss rises 2.6 s later (1.4 s dissolve-in, untouchable, then a roar).
- **Boss bar** at the bottom, above the hotbar: name — title, HP with phase ticks, a pale damage chip, the phase name, HP numbers, ENRAGED when it is, and small bars for big separate parts (the Choir's singers, the Mouth's Watchers, the Keeper's banner, the Vigil's spear). **Status icons** for the player's debuffs at the left (name, stacks, seconds). The day clock sits at the top.
- **Dialogue**: a speech bubble above the boss, typed out at 40 chars/s, with the boss's own voice grumble, plus a subtitle line above the bar (so you can read it off-screen). One taunt every 9–14 s, plus event lines: intro, hitting you (25%), you below 30% HP, phase change, enrage, revive (Choir), your death, its death.
- **Lighting**: every boss carries a moving light into the world shader (up to 8 at once: the boss plus lanterns, Watcher eyes, singers, banner, the thrown crown) that flares ×1.6 while it telegraphs, and an additive glow behind its sprite. Telegraphs flash the sprite in the boss colour; phase changes flash the screen white and shake it (1.5 s invulnerable roar); Burnout, Erase Light and The Quiet darken the screen; Long Night and Smoke Blind shrink your sight to a circle.
- **Screen effects**: status colour on the screen edge, the Seasick wobble, the Silence's grey-out, Waterlogged muffles the sound, Silenced turns it down, Unremembered hides the HUD.
- **Camera**: shake on heavy impacts (2–11 px).
- **Facing**: the body turns to face the player every frame, tweened through `scale.x` rather than snapped with `flip_h` (the cut art already faces left, so `flip_h` on top of a negative `scale.x` would mirror a second time and cancel the turn). The logic value `facing` is refreshed after `_move()` on every boss, including the ones that never mirror, and is what knockback, the melee arcs and the `tele_*` reaches read. The mirror itself is gated per boss by `flips()`: the Choir and the Mouth are symmetric and stay at `scale.x = 1`. `turn_speed` in `data/bosses.json` is the tween rate — default **12.0** (≈0.18 s to cover 90% of the turn), and **18.0** for the agile trio (the Choir, the First Visitor, the Forgotten King of Crystal).
- **Music**: the stinger plays with the warning, then the looping theme fades in; on its death the theme fades and the victory stinger plays; if you die, the boss says its line, the defeat drone plays and it leaves after 4 s.

### The art is the arsenal (what each boss throws)
Every boss picture was cut into its parts (`assets/sprites/bosses/<id>/`). Anything that floats around a boss in its picture orbits it in the game and is thrown at you, then regrows a few seconds later (`Boss.add_orbiters()` / `launch_orbiter()`).
| Boss | Parts cut from the art | How they fight |
|---|---|---|
| The Buried King | body, crown, bone, courtier | The crown is thrown like a boomerang (Crown Toss; he takes +20% while bareheaded). Bone Scatter throws 6 bone shards. In phase 2 five bones circle him and he flings one every 2.2 s while he stalks. Courtiers rise in Raise the Court. |
| The Choir | cantor, alto, basso, shard, shardling | The three singers are separate targets that share the life bar. Seven crystal shards circle them: Shard Volley throws them. The Cantor's halo is the Halo Pulse ring; shardlings are Basso's brood. |
| The Rotmother | body, mushroom, heart, sporeling | Mushroom caps float around her: Mushroom Mortar lobs them (each leaves a spore puff) and they grow into healing Spore Pods. The heart glows open after Belly Flop (+50% damage taken). |
| The Mouth's Keeper | body, banner, spike | Four pauldron spikes hover over his shoulders: Spike Volley rips them off, they stick and explode. The banner is planted as a 200-HP part that sends fire waves. Bridge Break really drops 4 tiles of floor for 12 s. |
| Warden of the Deep Verdant | body, bird, squirrel, mushroom, flower | The creatures on its crown circle it: the birds dive in Bird Swoop and come back, the squirrel's acorns bounce twice, petals blow off in Petal Storm. Root Cage raises 8 breakable root pillars. |
| The Iron Congregation | body, gear, saw_gear, skull, congregant | Cogs spin around the chimney and are flung as rolling, wall-bouncing saw-gears. Skull Furnace fires the furnace skulls. Congregants roll out and explode. |
| The Frozen Vigil | body, ice_shard, spear | Six ice shards circle it: every dive landing throws them as a ring; Icicle Rain drops them. The spear is planted as a 300-HP turret. Ice Pillars raise real snow walls for 5 s. |
| The Drowned Choir-Below | body, chorister, coral | Eleven pipe tops light up in melody order and fire notes in that order. Coral drifts around it and is thrown; Coral Growth sprouts breakable spiked coral. Each singing chorister adds +10% damage. |
| The First Visitor | body, ring, 7 trophies, star_orb | The great ring turns behind it and opens into the Arrival portal. The seven stolen trophies orbit it: Trophy Throw hurls sword / helmet (bounces) / banner (floor wave) / crown (boomerang); Blade Ring spins them out to 4 tiles. Star orbs are Starfinger's fans. |
| The Mouth | maw, watcher_left, watcher_right, 14 rune stones | The 14 rune stones orbit the maw. Rune Hurl throws one (bat it back with a melee hit: 300 to the core), Rune Wall lines six into a sweeping wall with one gap, The Quiet fires six in the dark. While a Watcher lives the maw takes 10%. |
| The Grinning Trader | body, shadow, coin, wheel, debtor | He juggles six coins and flicks them (Coin Toss) or rains them (Coin Rain). The wagon wheel rolls and bounces. His shadow slides across the floor to you before the hands burst up. |
| Hive Mother | body, bee, larva, drone | Six bees circle her; Bee Swarm turns them (and more) into real minions. Larvae are lobbed and hatch in 2 s. Drones hover between you and her as the Royal Guard. |
| The Singed One | body, lantern, moth, page | Her lantern is the room's main light: Lantern Sweep is its beam, Burnout puts it out. Eight ember-moths circle her and peel off (homing, they explode); burning pages fall in Page Rain. |
| The Silence | body, door | Its door opens next to you (Portal Door warps you 20 tiles) and it stands at it during The Gap. It takes your torches (they really go out), the ground under you, your sound and your HUD. |
| The Tides of Vael | body, wheel, oar, boat, anchor, bell, mask, sailor | Her wreckage circles her and all of it is thrown: the wheel rolls, the oar comes back, the boat breaks into planks, the anchor swings on its chain, the bell tolls; the masks home on you; sailors climb out. |
| The Forgotten King of Crystal | body, anchor_0–4, courtier | Five anchor crystals hang in a slow ring (300 HP each): he Blinks to them (break them all and he can't), and each fires a shard in Shard Cascade. Mirror Court splits him into three; only one casts real shards. |

## The bosses
<a id="boss-buried-king"></a>
---

### 1. The Buried King
*Last Lord of Durn*

Reference art: `boss_01_buried_king.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `buried_king` |
| Biome + depth band | Stonebeds — ~50 below the surface (throne chamber, band 30–60) |
| Progression tier | 1 (gear tier 1) · main boss, story slot 1 of 10 |
| Order in progression | Before: — (first boss of the game) · After: The Choir (#2) |
| Fighting archetype | Bruiser |
| Fight method | **Ground melee** — Walks, charges, swings. Never leaves the floor. |
| Movement speed | 4.5 walk · 12 charge tiles/s |
| Sprite size | 96 × 112 world px (player is 28 × 44) |
| Counters / weak to | Counters **Warrior, Ranger** · weak to **Mage, Summoner** |
| Why | Royal Guard: his tattered mantle blocks 80% of FRONTAL physical hits (melee and arrows) and reflects 30% of blocked melee. Magic ignores the guard (×1.15) and minions flank him from behind where he can't guard (×1.15). Warrior/Ranger damage ×0.85. |

**Lore hook.** Durn was the stone city of the nine, and its king refused to flee when the Wells sealed. He ordered his whole court bricked into the Stonebeds with him to 'wait out the Silence' — the bones studding his sword are his courtiers. He is still waiting, and he is sure you are a grave-robber come for his crown.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Bones studding the sword | Bone Scatter: every slam sheds 6 courtier bones that arc out as projectiles. |
| Mossy iron crown | Crown Toss (phase 2): the crown is thrown as a spinning boomerang; while it's gone he takes +20% damage. |
| Torn moss-red mantle | Royal Guard stance: the mantle swings forward as a shield (gold outline). |
| Glowing ember eye | Every telegraph flares the eye; a red glint = melee coming. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `tarnished_crown` — Tarnished Crown |
| Recipe | 10 Stone + 6 Copper Bar + 5 Bone + 1 Skull @ Workbench |
| Where it's used | Any open chamber in the Stonebeds band (depth 30–60). Inside a generated throne room it uses that room. |
| Time of day | Any |
| What happens | The screen drains to sepia, dust sifts from the ceiling and the camera shakes for 1.5 s. A stone throne cracks out of the far wall, the King rises from it (2.5 s), the title card 'THE BURIED KING — Last Lord of Durn' slides in, then the bell-toll stinger plays. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Mine 300 stone-type blocks (stone, dark stone, moss stone) while in the Stonebeds band |
| Condition 2 | Open 3 treasure chests below depth 10 |
| Condition 3 | Be at depth 40–60 carrying at least 1 Skull |
| Trigger once all are met | The next stone block you break at depth 40–60 caves in: the floor opens into his tomb and he wakes (4 s after the warning). |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling (the altar lists every boss you can call where you stand) |
| Cost | 25% of your current HP + 50 copper coins; altar cooldown 1 in-game day |
| Where | Only inside the Stonebeds band (he won't leave his tomb) |
| Depth | Depth 10–60 only |

**Warning message** (bottom of screen, 3.5 s, white `#FFFFFF`, 56 characters):
`The stone beneath you begins to grind, like old teeth...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 800 | Tier 1 target |
| Defense | 6 | 6 → -3 per hit (Health: dmg − def/2) |
| Contact damage | 18 | Walking into him |
| Melee damage | 24 | Grave Sweep |
| Ranged damage | 14 | Bone Scatter bones |
| Magic damage | — | — |
| Summon damage | 10 | Risen courtiers (contact) |
| Knockback resist | 0.85 | Barely budges |
| Move speed | 4.5 tiles/s | 12 during Charge |
| Attack speed | 0.6 attacks/s | One attack every ~1.7 s |
| Sight range | 40 tiles | Tiles; wakes and chases inside this |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×0.85 · Ranger ×0.85 · Mage ×1.15 · Summoner ×1.15

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Gravebound** (`gravebound`) | Grave Grasp bone hands | 1.2 s | Rooted: can't walk or jump, can still attack and turn. | Grey bone fingers clamp the feet; dust ring on the floor. |
| **Crown's Tithe** (`crowns_tithe`) | Every Grave Sweep hit | instant | Steals 2% of carried coins (min 1). He drops them all back on death. | Gold coins fly from the player into the King; tiny 'clink'. |

| Player effect type | This boss |
|---|---|
| Status | Gravebound (root) · Crown's Tithe (coin drain) |
| Screen | Sepia dust tint (0.5 s) + camera shake 6 px on every slam; 2.5 s heavy shake on Throne Quake |
| Movement | Big knockback on slam (320 px/s), root on grasp |
| Resource drain | Coins: 2% per sword hit |

#### Phases
- **Phase 1 — The King Receives (100%–50%):** Walks toward you, Grave Sweep up close, Charge from range, Bone Scatter slam, Royal Guard + Grave Grasp combo. 1 attack / 1.7 s.
- **Phase 2 — The Court Answers (50%–0%):** Roars (1.5 s invulnerable). +15% move & attack speed. Adds Crown Toss, Raise the Court (2 risen courtiers) and Throne Quake (falling rocks).
- **Enrage — You leave the throne chamber (more than 40 tiles from where he rose) or the fight passes 3:00:** 'There is no door in a tomb': the chamber seals with rubble, +50% damage, ×1.5 move speed, Throne Quake every 6 s.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `stalk` Stalk | Walks at you; picks the next attack by distance (≤3 tiles → Sweep, ≥10 → Charge, else pattern). | — | 2.0 s | 18 (contact) | — | next in phase pattern |
| `grave_sweep` Grave Sweep | 180° sword arc in front, 4-tile radius. Steals coins (Crown's Tithe). | 0.6 s — Sword raised behind him, red glint on the eye, 'Kneel!' | 0.3 s | 24 | 1.2 s | stalk |
| `charge` Charge | Dashes up to 14 tiles at 12 t/s. Hitting a wall stuns HIM for 1.0 s (free hits). | 0.5 s — Scrapes his feet twice, dust puffs | 1.2 s | 26 | 2.0 s | stalk |
| `bone_scatter` Bone Scatter | Overhead slam: ground shockwave 8 tiles each side (jump it) + 6 bones in arcs. | 0.8 s — Sword overhead, bones on the blade glow green | 0.4 s | 20 (wave 20 · bone 14) | 3.0 s | royal_guard |
| `royal_guard` Royal Guard | Mantle forward: frontal physical hits −80%, reflects 30% of blocked melee. Hit him from behind or with magic. | 0.2 s — Gold outline flashes | 1.5 s | 0 | — | grave_grasp |
| `grave_grasp` Grave Grasp | Bone hands erupt in 3 one-tile columns under/around you. Gravebound 1.2 s. | 0.7 s — Ground cracks under the player, finger tips poke out | 0.5 s | 16 | 4.0 s | grave_sweep |
| `crown_toss` Crown Toss *(P2+)* | Throws the crown as a boomerang (16 tiles out and back, pierces). Bareheaded = takes +20% damage until it returns. | 0.5 s — Lifts the crown, it glows gold | 2.2 s | 18 | 7.0 s | stalk |
| `raise_court` Raise the Court *(P2+)* | Kneels, fist to the floor: 2 risen courtiers (60 HP, 12 contact) claw out of the ground. Max 4 alive. | 1.0 s — Kneels, green moss-light seeps from the floor | 0.6 s | 10 (courtier contact) | 12.0 s | stalk |
| `throne_quake` Throne Quake *(P2+)* | Slams the floor: rocks fall in 5 marked columns around you. | 1.2 s — Dust trickles from 5 ceiling spots + rumble | 1.0 s | 22 | 9.0 s | stalk |

**Pattern loop (deterministic, never random per tick):** Phase 1: grave_sweep → stalk → charge → stalk → bone_scatter → royal_guard → grave_grasp → (repeat) · Phase 2: grave_sweep → crown_toss → stalk → bone_scatter → royal_guard → grave_grasp → raise_court → charge → throne_quake → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Warm dim amber (0.55, 0.45, 0.32) — torch-lit tomb; the throne casts a cold green moss glow |
| Boss light | Ember-red point light on the eye (radius 3 tiles), flares to 6 tiles on every telegraph |
| Flashes | White-gold flash 0.08 s on Bone Scatter impact; red pulse on enrage |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Throne of Dust** (`boss_01_buried_king_throne_of_dust.ogg`) |
| Mood | Grim, regal, dusty — a funeral march that refuses to end |
| Tempo | 92 BPM |
| Key / mode | D Phrygian |
| Time signature | 4/4 |
| Primary instruments | Low brass (tuba + 3 trombones), Taiko & timpani, Cello/contrabass ostinato, Tubular bells, Low male choir |
| What it evokes | A procession in a sealed tomb: the dead court still marches behind its king, step by heavy step. |
| Reference | Dark Souls III — 'Iudex Gundyr' meets Hollow Knight — 'False Knight' |
| Duration | 48 bars ≈ 2:05 loop |
| Loop point | bar 48 → bar 1 |
| Entrance stinger | Funeral bell toll on D, low brass swell D→E♭ (the Phrygian half-step), one taiko hit — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Grave Bellow | Low growl through a stone throat + rubble rumble (1.8 s) | `sfx/buried_king/roar.ogg` |
| hurt | Bone Clatter | Armor clank + dry bone rattle (0.3 s) | `sfx/buried_king/hurt.ogg` |
| melee | Sweep Whoosh | Heavy blade whoosh with a stone scrape (0.5 s) | `sfx/buried_king/melee.ogg` |
| projectile | Bone Whistle | Spinning bone whistles through the air (0.4 s) | `sfx/buried_king/projectile.ogg` |
| spell | Grasp Crack | Ground cracks and bone fingers snap out (0.6 s) | `sfx/buried_king/spell.ogg` |
| summon | Court Rises | Chord of moaning voices + rattling (1.2 s) | `sfx/buried_king/summon.ogg` |
| aoe | Throne Slam | Huge stone boom + debris (1.0 s) | `sfx/buried_king/aoe.ogg` |
| phase | Crown Ring | Crown rings like a bell, then roar (1.6 s) | `sfx/buried_king/phase.ogg` |
| death | The King Falls | Bones and armor collapse, last bell toll (3.0 s) | `sfx/buried_king/death.ogg` |
| ambient | Tomb Air | Dust trickles, distant chanting (loop 6 s) | `sfx/buried_king/ambient.ogg` |
| summon_item | Crown Raised | Metallic shimmer + stone grind (summon item use) | `sfx/buried_king/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Another grave-robber. Kneel, and I'll make it quick." |
| Taunts (every 9–14 s) | "You dig like a dog. You'll die like one." / "My court had better manners than you." / "This crown outlived nine cities. It will outlive you." / "Crawl back to the surface, worm." / "Kneel!" |
| When it hits you | "Feel that? That is royalty." / "Your coin is mine now. Tithe!" |
| You drop below 30% HP | "Your bones will make a fine footstool." |
| Phase changes | "Court! Rise for your king!" |
| Enrage | "Running? There is no door in a tomb." |
| You die | "Another subject for the Stonebeds." |
| It dies | "The Silence... was it... ours...?" |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `durn_signet` — Signet of Durn | key | The King's seal-ring. Holding it lets iron ore 'wake' — it can be mined. |
| Coins | currency | 3 silver – 6 silver (300–600 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `buried_king_warrior_wpn` | Warrior | greatsword | Courtier-Breaker | 30 | Every 3rd swing sheds 2 bone shards (8 dmg each). | `grave_claymore` |
| `buried_king_mage_wpn` | Mage | scepter | Crozier of Durn | 22 | Bolt splits into 3 bone shards on hit · 8 mana. | `grave_crozier` |
| `buried_king_ranger_wpn` | Ranger | bow | Tithe-Taker | 20 | Crits knock 1–3 copper coins out of the target. | `marrow_recurve` |
| `buried_king_summoner_wpn` | Summoner | staff | Scepter of the Sealed Court | 14 | Summons a risen courtier (bone minion) that taunts enemies. | `null_skull_staff` |

**Armor drop (15% chance — one random piece)** — set: *Mossbone Regalia*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `mossbone_crown` — Moss Crown | head | 3 | Royal Guard: taking a hit grants +4 defense for 4 s (10 s cooldown). |
| `mossbone_cuirass` — Mossbone Cuirass | body | 4 | ″ |
| `mossbone_greaves` — Grave Greaves | legs | 3 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `unbent_knee` — The Unbent Knee | Immune to Gravebound/root; stuns on you last 50% shorter. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `buried_king_pet` — Little Lord | Follows you; pulls coins within 6 tiles to you. | A knee-high skeleton wearing an oversized mossy crown that keeps slipping over its eyes. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `buried_king_mount` — Throne Crawler | 2.2× walk | Landing stomp damages enemies (15) and you take no fall damage | Use the 'Throne Key' item (mount slot) |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `crown_of_durn` — Crown of Durn (vanity) | The mossy crown, with a faint gold glint. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `royal_bone` — Royal Bone | 5–10 | Tier-1/2 armor (Mossbone Regalia), iron-tier upgrades |
| `kingsdust` — Kingsdust | 1–3 | Tier-2 weapons; First Visitor summon |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Iron ore (depth 30–120) wakes: its veins can now be mined (needs a copper pickaxe or better) |
| New crafting station | Anvil recipe unlocked (iron anvil) |
| New area access | The rubble seal at the bottom of the Stonebeds cracks: the way into the Crystal Caverns opens |
| New NPC | The Blacksmith moves in (needs a valid house) |
| World state change | Durn's carved tablets in the Stonebeds become readable (first lore) |
| New recipes | Iron tools, weapons and armor; Mossbone Regalia; Tuning Shard (Choir summon) |
| New ability | Dash (double-tap a direction, 0.6 s cooldown) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Shoulders rise and fall, mantle sways, eye pulses |
| Move | 6 | Heavy limping stride, sword dragging |
| Telegraph | 2 | Sword drawn back / overhead |
| Attack A — Grave Sweep | 4 | Wind-up → 180° arc → follow-through → recover |
| Attack B — Bone Scatter | 4 | Overhead → slam → bones burst → recover |
| Attack C — Charge | 4 | Lean → stride → stride → skid |
| Cast / summon — Raise the Court | 6 | Kneel, fist down, moss glow rises, stand |
| Crown Toss | 4 | Lift crown → throw → empty-handed → catch |
| Hurt | 2 | Flinch back, bones rattle |
| Phase transition | 3 | Roar, crown rings, cape snaps |
| Death | 8 | Kneels, sword drops, armor slumps, skull rolls, dust |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A heavy, readable duel against a stubborn old king: you learn his three tells, dance behind his guard and punish his wall-stun. Winning feels like earning the right to go deeper — the first door of the world swinging open.

<a id="boss-choir"></a>
---

### 2. The Choir
*Three Voices, One Throat*

Reference art: `boss_02_choir.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `choir` |
| Biome + depth band | Crystal Caverns — ~150 below the surface (cathedral cavern, band 100–200) |
| Progression tier | 2 (gear tier 2) · main boss, story slot 2 of 10 |
| Order in progression | Before: The Buried King (#1) · After: Warden of the Deep Verdant (#5, optional) or The Rotmother (#3) |
| Fighting archetype | Caster (phase 1) → Summoner (phase 2) |
| Fight method | **Flying mage** — Three crystal singers hover and orbit one point, casting from the air. Each has its own HP. |
| Movement speed | 7 orbit · 9 free flight (phase 2) tiles/s |
| Sprite size | 160 × 120 world px (player is 28 × 44) |
| Counters / weak to | Counters **Mage, Summoner** · weak to **Warrior, Ranger** |
| Why | Resonance: crystals absorb spells (magic ×0.7, 25% chance to refract the bolt back at you) and their song confuses minions (minions deal ×0.7 and lose target every 3 s). Physical blows shatter facets: melee ×1.2, arrows ×1.2 and pierce through the lined-up singers. |

**Lore hook.** When the hum began, the singers of Esmer were sent to the Wells to answer it, and their song is what sealed the Wells shut. Their voices froze into crystal — the Cantor (cyan), the Alto (violet) and the Basso (rose) — and they still sing the closing hymn. To them, every living sound is noise that might open the Wells again.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| The two floating shards beside the Cantor | Shard Volley ammunition — the shards are fired, then regrow. |
| The Cantor's cyan halo ring | Halo Pulse: the halo detaches and expands into a ring with two gaps. |
| The orbit trails around all three | The orbit is a real path: contact damage on the circle; Triangle Crescendo turns it into beam edges. |
| Rose crystal sprouts on the Basso | Basso fires the sprouts as spikes and drops them as Shardlings. |
| Violet glowing core of the Alto | Charges the Prism Beam. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `tuning_shard` — Tuning Shard |
| Recipe | 12 Crystal Shard + 5 Iron Bar + 2 Glass @ Anvil |
| Where it's used | Inside the Crystal Caverns band (depth 100–200), in a cavern at least 20 tiles wide |
| Time of day | Any |
| What happens | You strike the shard; it rings one clear note. The cavern answers in three voices, the screen tints cyan, crystals tear out of the walls and spiral together into the three singers, who settle into their orbit (3 s). Title card: 'THE CHOIR — Three Voices, One Throat'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Break 40 crystal formations in the Crystal Caverns |
| Condition 2 | Kill 15 enemies in the Crystal Caverns band |
| Condition 3 | Stand still for 10 s in a cavern at depth 100–200 |
| Trigger once all are met | While you stand still the crystals around you start humming; at 10 s they sing and the Choir assembles. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 30% of current HP + 2 silver coins |
| Where | Crystal Caverns only |
| Depth | 100–200 |

**Warning message** (bottom of screen, 3.5 s, white `#FFFFFF`, 53 characters):
`A low hum grows in your teeth. It has three voices...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 2,000 | Split 667 / 667 / 666 across Cantor, Alto, Basso |
| Defense | 8 | Each crystal |
| Contact damage | 22 | Touching a crystal or the orbit ring |
| Melee damage | — | — |
| Ranged damage | 18 | Shard Volley shard |
| Magic damage | 26 | Halo Pulse / Prism Beam tick / Chord |
| Summon damage | 14 | Shardling contact |
| Knockback resist | 1.00 | Immune (floating) |
| Move speed | 7 tiles/s | Orbit speed; free flight 9 in phase 2 |
| Attack speed | 0.8 attacks/s | One cast every ~1.25 s (they take turns) |
| Sight range | 48 tiles | Whole cavern |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.2 · Ranger ×1.2 · Mage ×0.7 · Summoner ×0.7

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Resonance** (`resonance`) | Any Choir magic hit (+1 stack, max 5) | 8 s (refreshes) | +6% damage taken per stack. At 5 stacks you SHATTER: 30 damage + stunned 0.8 s, stacks clear. | Crystal facets grow on the player's outline; a rising chime per stack. |
| **Dissonance** (`dissonance`) | Chord (phase 2+) | 3 s | Confusion: left/right are inverted. | Chromatic split (RGB offset) on the screen + warbling hum. |

| Player effect type | This boss |
|---|---|
| Status | Resonance (stacking mark → Shatter stun) · Dissonance (inverted controls) |
| Screen | Chromatic aberration during Dissonance; white flash on Shatter; cyan tint while summoning |
| Movement | Halo Pulse knockback (260 px/s) outward |
| Resource drain | Mana: the Hum drains 4 mana/s while you're within 6 tiles of the Cantor |

#### Phases
- **Phase 1 — Plainsong (100%–60%):** The three orbit a center 8 tiles above the floor, taking turns: Cantor → Halo Pulse, Alto → Prism Beam, Basso → Shard Volley.
- **Phase 2 — Harmony (60%–25%):** They break orbit and hunt independently (free flight), add the Chord (all three at once) and Basso's Shardling Brood.
- **Phase 3 — One Throat (25%–0%):** They lock into a spinning triangle whose edges are beams (Triangle Crescendo); everything 20% faster.
- **Enrage — You leave the depth band 100–200, or the fight passes 4:00:** 'Fortissimo': projectile counts ×2, Resonance stacks ×2 per hit.
- **Special rule:** Kill together or they revive: when one singer dies the others sing for 10 s (glowing countdown halo) and revive it at 50% HP. All three must die within that window. The total HP bar is the sum of the three.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `orbit` Orbit | The three circle the center; contact on the ring. Next caster in turn order. | — | 2.5 s | 22 (contact) | — | next in phase pattern |
| `halo_pulse` Halo Pulse (Cantor) | Halo detaches and expands to 14 tiles in 1.0 s. Ring has 2 rotating gaps — stand in a gap or jump the ring's floor arc. | 0.8 s — Halo brightens + rising chime | 1.0 s | 26 | 4.0 s | orbit |
| `prism_beam` Prism Beam (Alto) | Thin aim line tracks you, freezes 0.3 s, then a 0.6 s beam (ticks every 0.2 s). | 1.0 s — Violet aim line follows you, then locks (stops following) | 0.6 s | 9 (per 0.2 s tick (27 total)) | 3.5 s | orbit |
| `shard_volley` Shard Volley (Basso) | 5 shards in a 20° fan at 14 t/s. | 0.5 s — Rose sprouts glow, crystalline tick | 0.3 s | 18 | 3.0 s | orbit |
| `chord` Chord *(P2+)* | All three fire a harmonized blast at once: 3 converging waves. Each hit = Dissonance 3 s. | 1.2 s — Three tones harmonize, screen tints cyan | 0.5 s | 26 | 10.0 s | orbit |
| `shardling_brood` Shardling Brood (Basso) *(P2+)* | Drops 3 Shardlings (40 HP, 12 contact) that skitter at you. Max 6. | 0.8 s — Basso cracks open, rose glow | 0.5 s | 12 (Shardling contact) | 9.0 s | orbit |
| `revive` Revive Hymn | Whenever a singer is dead: the survivors sing 10 s, then it returns at 50% HP. Kill them first to cancel. | — | 10.0 s | 0 | — | orbit |
| `triangle_crescendo` Triangle Crescendo *(P3+)* | They form a spinning triangle (radius 7 tiles) whose edges are beams for 6 s. Stay inside or outside. | 1.0 s — They snap into a triangle, edges flicker | 6.0 s | 10 (per 0.25 s on an edge) | 12.0 s | orbit |

**Pattern loop (deterministic, never random per tick):** Phase 1: halo_pulse → orbit → prism_beam → orbit → shard_volley → orbit → (repeat) · Phase 2: chord → shard_volley → prism_beam → shardling_brood → halo_pulse → orbit → (repeat) · Phase 3: triangle_crescendo → halo_pulse → chord → prism_beam → shard_volley → shardling_brood → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Cold cyan cathedral light (0.35, 0.65, 0.75); the three cast cyan/violet/rose point lights that move with them |
| Boss light | Each singer: point light radius 5 tiles in its own color; Halo Pulse ring lights tiles as it passes |
| Flashes | White flash 0.1 s on Shatter; screen tints toward the caster's color during Chord |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Three Voices, One Throat** (`boss_02_choir_three_voices.ogg`) |
| Mood | Ethereal but urgent — a hymn that wants you gone |
| Tempo | 132 BPM |
| Key / mode | F♯ Lydian |
| Time signature | 3/4 |
| Primary instruments | Three-part wordless choir (Voice Oohs), Celesta, Glockenspiel, Bowed glass, Concert harp |
| What it evokes | Light refracting through a cathedral of glass while the singers circle closer, sweet and cold. |
| Reference | Hollow Knight — 'Crystal Peak' meets Ori and the Blind Forest — 'Ginso Tree' |
| Duration | 96 bars ≈ 2:10 loop |
| Loop point | bar 96 → bar 1 |
| Entrance stinger | Three voices enter one by one (F♯, A♯, C♯) then the Lydian B♯ rings out on glockenspiel — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Three-Part Cry | A sung triad that cracks into a shriek (1.6 s) | `sfx/choir/roar.ogg` |
| hurt | Facet Crack | Glass cracking + a hurt note (0.3 s) | `sfx/choir/hurt.ogg` |
| projectile | Shard Flight | Crystal shards chiming through the air (0.4 s) | `sfx/choir/projectile.ogg` |
| spell | Prism Hum | Charging hum rising to a beam zap (1.2 s) | `sfx/choir/spell.ogg` |
| summon | Shardling Birth | Crystal splitting + skitter (0.8 s) | `sfx/choir/summon.ogg` |
| aoe | Halo Pulse | Expanding ringing chime, doppler (1.0 s) | `sfx/choir/aoe.ogg` |
| phase | Harmony Breaks | Choir chord detunes and splits (1.8 s) | `sfx/choir/phase.ogg` |
| death | Last Note | Three voices fade on an unresolved chord, glass shatters (3.5 s) | `sfx/choir/death.ogg` |
| ambient | Crystal Choir Air | Soft resonant drones, glass ticks (loop 8 s) | `sfx/choir/ambient.ogg` |
| summon_item | Tuning Strike | One clear tuning-fork note (summon item use) | `sfx/choir/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "We were the voices of Esmer. You are only noise." |
| Taunts (every 9–14 s) | "Off-key. Off-key. OFF-KEY." / "Hush, little digger. Hush forever." / "We sang the Wells shut. We can sing you shut." / "Every step you take is a wrong note." |
| When it hits you | "Resonate for us." / "Hold that note. Hold it... break." |
| You drop below 30% HP | "Your heartbeat is out of tempo." |
| Phase changes | "Harmony! Break the noise apart!" / "One throat. ONE VOICE." |
| Revive | "Sister! Sing her back!" |
| Enrage | "Fortissimo!" |
| You die | "Silence. Finally, silence." |
| It dies | "...the song... was a warning..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `tuning_prism` — Tuning Prism | key | Rings when silver ore is near. Silver ore can now be mined. |
| Coins | currency | 8 silver – 14 silver (800–1400 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `choir_warrior_wpn` | Warrior | sword | Cantor's Edge | 40 | Every 4th hit releases a 3-tile halo pulse (12 dmg). | `shard_sword` |
| `choir_mage_wpn` | Mage | orb | Alto's Prism | 30 | Beam splits into 3 colors: cyan slows, violet pierces, rose bursts · 10 mana. | `lumen_sphere` |
| `choir_ranger_wpn` | Ranger | rifle | Basso Profundo | 34 | Shots shatter into 4 shards on a wall hit (6 dmg each). | `geode_rifle` |
| `choir_summoner_wpn` | Summoner | sentry staff | Choirmaster's Baton | 18 | Summons a singing crystal sentry: +10% damage to your other minions. | `crystal_sentry_staff` |

**Armor drop (15% chance — one random piece)** — set: *Resonant Glass*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `resonant_circlet` — Halo Circlet | head | 5 | Harmony: every 5th hit you land rings a chime that heals 3 HP. |
| `resonant_mail` — Prism Mail | body | 6 | ″ |
| `resonant_greaves` — Facet Greaves | legs | 5 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `tuning_fork_pendant` — Tuning-Fork Pendant | Immune to Dissonance and Resonance; +8% magic damage. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `choir_pet` — Choirlings | Three tiny crystals orbit you and hum; +2 light radius. | Thumb-sized cyan, violet and rose crystals that harmonize when you stand still. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `choir_mount` — Singing Shard | 1.8× walk | Hovers over gaps for 2 s | 'Tuning Whistle' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `choir_halo` — Choir Halo | A floating cyan halo over your head. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `choir_shard` — Choir Shard | 6–12 | Tier-2 armor (Resonant Glass) |
| `resonant_essence` — Resonant Essence | 1–3 | Tier-2 weapons; First Visitor summon |
| `silent_note` — Silent Note | 1 | Summons The Silence and the Forgotten King |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Silver ore (depth 80–200) wakes and can be mined |
| New crafting station | Prism Bench (cut crystals, silver jewelry) |
| New area access | The glass seal at the bottom of the Crystal Caverns shatters: the way into the Fungal Deeps opens |
| New NPC | The Chronicler moves in (translates the tablets) |
| World state change | Crystal formations now hum and glow brighter (light radius +1) |
| New recipes | Silver gear, Resonant Glass set, Sweetrot Offering, Heartwood Seed |
| New ability | Double jump ('Echo Step') |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Each crystal bobs and its glow pulses (3 sprites × 4) |
| Move | 6 | Orbit drift with motion trails |
| Telegraph | 2 | Brighten + inner flare |
| Attack A — Halo Pulse | 4 | Halo lifts → expands → gap spin → fades |
| Attack B — Prism Beam | 4 | Core charge → aim → fire → cool |
| Attack C — Shard Volley | 4 | Sprouts glow → recoil → regrow |
| Cast / summon — Shardlings / Revive | 6 | Basso cracks open, shardlings fall; revive = shards fly back together |
| Hurt | 2 | Facet flash white |
| Phase transition | 3 | Orbit snaps apart / into triangle |
| Death | 8 | Each crystal cracks, sings a last note, shatters into glitter |
| **Total frames** | **43** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A bullet-hell waltz: you read three different casters at once and choose who dies first, then race the revive timer. Winning feels like silencing a cathedral — sudden quiet, glitter falling, the cave suddenly yours.

<a id="boss-rotmother"></a>
---

### 3. The Rotmother
*She Who Feeds the Deep*

Reference art: `boss_03_rotmother.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `rotmother` |
| Biome + depth band | Fungal Deeps — ~350 below the surface (mycelium nursery, band 280–420) |
| Progression tier | 3 (gear tier 3) · main boss, story slot 4 of 10 |
| Order in progression | Before: Warden of the Deep Verdant (#5, optional) — else The Choir (#2) · After: The Iron Congregation (#6, optional) or The Frozen Vigil (#7) |
| Fighting archetype | Caster (with brood summons) |
| Fight method | **Ground mage** — Squats on her mushroom bed and casts; 'teleports' by sinking into the mycelium and rising from another bed. |
| Movement speed | 2 waddle · root-teleport between 3 beds tiles/s |
| Sprite size | 128 × 128 world px (player is 28 × 44) |
| Counters / weak to | Counters **Ranger, Summoner** · weak to **Warrior, Mage** |
| Why | Spore Shroud: projectiles flying through a spore cloud lose 50% damage and speed; minions in a cloud take 4 damage/s and deal ×0.6. Warriors burst spore pods and hit her heart during Belly Flop recovery (×1.25); FIRE damage burns clouds and pods away (×1.5), mages ×1.15. |

**Lore hook.** When the expeditions stopped coming back, the Fungal Deeps kept feeding on what came down the Wells. The rot grew a mother — a swollen thing with a glowing heart that 'loves' everything it digests. She thinks the surface people are starving and wants to bring them all down to be fed.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Orange spotted mushrooms on her head | Mushroom Mortar: the caps are launched and burst into spore puffs. |
| Green breath curling from her mouth | Rot Breath cone and the lingering spore clouds. |
| Glowing yellow heart in her chest | Weak point: opens after Belly Flop and in phase 3 (×1.5 damage). |
| Root tendrils under her body | Root Submerge (teleport) and the root spikes she erupts with. |
| Orange mushroom bed she sits on | Grows Spore Pods that heal her unless you burst them. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `sweetrot_offering` — Sweetrot Offering |
| Recipe | 10 Spore Pod + 5 Glow Mushroom + 3 Honey Jar + 1 Raw Meat @ Workbench |
| Where it's used | On fungal ground in the Fungal Deeps band (depth 280–420) |
| Time of day | Night (she feeds at night) |
| What happens | You set the offering down. The mushroom bed swells and gurgles, spores drift up, the screen fogs green, and she heaves herself out of the mycelium with a wet coo (3 s). Title card: 'THE ROTMOTHER — She Who Feeds the Deep'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Break 60 glow mushrooms |
| Condition 2 | Eat 5 food items while in the Fungal Deeps |
| Condition 3 | Be below 50% hunger at depth 280–420 at night |
| Trigger once all are met | She smells your hunger: 5 s after the warning she rises from the nearest mushroom bed. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 35% of current HP + all food in your hotbar |
| Where | Fungal Deeps only |
| Depth | 280–420 |

**Warning message** (bottom of screen, 3.5 s, yellow `#FFD84A`, 62 characters):
`The air turns sweet and heavy. Something rotten coos nearby...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 4,000 | Tier 3 target |
| Defense | 12 | Heart open: 0 |
| Contact damage | 30 | Touching her body |
| Melee damage | 32 | Belly Flop |
| Ranged damage | 22 | Mushroom Mortar impact |
| Magic damage | 26 | Rot Breath tick ×4/s; Rot Wave 30 |
| Summon damage | 16 | Sporeling contact (explode 18) |
| Knockback resist | 0.95 | Huge |
| Move speed | 2 tiles/s | Waddle; teleport via roots |
| Attack speed | 0.7 attacks/s | ~1 attack / 1.4 s |
| Sight range | 40 tiles | Tiles |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.25 · Ranger ×0.8 · Mage ×1.15 · Summoner ×0.8

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Rot Bloom** (`rot_bloom`) | Rot Breath / spore clouds (+1 stack per 0.5 s inside) | 6 s | At 3 stacks mushrooms sprout on you: 3 damage/s and −25% healing received. | Tiny orange mushrooms pop up on the sprite; green tint. |
| **Spore Sleep** (`spore_sleep`) | Staying 4 s in any cloud | 4 s | Drowsy: jump height −40%, attack speed −25%. | Heavy-eyelid vignette (top/bottom darken) + slow-motion sway. |

| Player effect type | This boss |
|---|---|
| Status | Rot Bloom (DoT + anti-heal) · Spore Sleep (slow/drowsy) |
| Screen | Green fog vignette that thickens with Rot Bloom stacks; shake on Belly Flop |
| Movement | Belly Flop knockback, Rot Wave must be jumped |
| Resource drain | Hunger drains 3× faster during the fight (the sweet smell) |

#### Phases
- **Phase 1 — Feeding Time (100%–60%):** Sits on her bed: Rot Breath, Mushroom Mortar, Belly Flop when you're close. A Spore Pod grows on a bed every 6 s and heals her 20 HP per 2 s until burst.
- **Phase 2 — The Brood (60%–30%):** Births Sporelings, teleports between 3 beds with Root Submerge, root spikes on arrival.
- **Phase 3 — Full Bloom (30%–0%):** Her chest opens (heart exposed, ×1.5 damage) but spore fog slowly rises from the floor — fight from the high ledges. Adds Rot Wave.
- **Enrage — You leave the Fungal Deeps band, or 10 Spore Pods are alive at once:** 'Overgrowth': heals 15% once, clouds double in size, Rot Breath every 4 s.
- **Special rule:** Burn the spores: any fire-element hit destroys a spore cloud or a pod instantly.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `idle_breathe` Idle (breathing) | Sways on her bed, regrows pods; chooses next by pattern. | — | 2.0 s | 30 (contact) | — | next in phase pattern |
| `rot_breath` Rot Breath | Cone 8 tiles × 60° for 2 s; leaves clouds for 4 s. | 0.8 s — Cheeks inflate, green glow in the mouth | 2.0 s | 8 (per 0.25 s tick + Rot Bloom) | 5.0 s | idle_breathe |
| `mushroom_mortar` Mushroom Mortar | Launches 3 caps in arcs toward you; each bursts into a 3 s spore puff. | 0.6 s — Head mushrooms pulse orange | 0.6 s | 22 | 3.0 s | idle_breathe |
| `belly_flop` Belly Flop | Rises on her roots and slams: shockwave 6 tiles each side. Heart opens for 1.5 s after. | 1.0 s — Lifts up, shadow grows on the floor | 0.6 s | 32 | 6.0 s | idle_breathe |
| `spore_pod` Spore Pod Growth | Passive, every 6 s: a pod (30 HP) grows on a bed and heals her 20 HP / 2 s. Fire or 1 melee hit bursts it. | — | — | 0 (heals her) | 6.0 s | — |
| `sporeling_brood` Sporeling Brood *(P2+)* | Births 3 Sporelings (45 HP, 16 contact) that explode into a small cloud on death (18). Max 6. | 1.0 s — Belly bulges and wriggles | 0.8 s | 16 | 10.0 s | idle_breathe |
| `root_submerge` Root Submerge *(P2+)* | Sinks (0.8 s), travels 1.2 s under the floor, rises at another bed; root spikes erupt 3 tiles around her. | 0.8 s — Sinks with a gurgle; roots ripple toward the target bed | 1.2 s | 26 | 8.0 s | idle_breathe |
| `rot_wave` Rot Wave *(P3+)* | Vomits a 1-tile-high wave of rot rolling both ways along the floor (12 t/s). Jump it. +2 Rot Bloom. | 1.5 s — Heaving retch build-up, belly glows | 1.5 s | 30 | 9.0 s | idle_breathe |

**Pattern loop (deterministic, never random per tick):** Phase 1: rot_breath → idle_breathe → mushroom_mortar → belly_flop → idle_breathe → mushroom_mortar → (repeat) · Phase 2: sporeling_brood → rot_breath → root_submerge → mushroom_mortar → belly_flop → root_submerge → (repeat) · Phase 3: rot_wave → rot_breath → sporeling_brood → root_submerge → mushroom_mortar → belly_flop → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Sickly bioluminescent green-purple (0.38, 0.45, 0.30); mushroom beds glow orange |
| Boss light | Yellow-green heart light (radius 4 tiles) that throbs like a heartbeat; brighter when the heart is open |
| Flashes | Green pulse on Rot Wave; orange flash when a pod bursts |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Sweet Rot Lullaby** (`boss_03_rotmother_sweet_rot_lullaby.ogg`) |
| Mood | Nauseous lullaby — maternal, warm and deeply wrong |
| Tempo | 72 BPM |
| Key / mode | B♭ harmonic minor |
| Time signature | 6/8 |
| Primary instruments | Detuned music box, Bassoon, Pizzicato strings, Marimba (wet, low), Goblin pad, Brush drum kit |
| What it evokes | A cradle song hummed by something with too many mouths; the tune keeps slipping out of tune like it's melting. |
| Reference | Little Nightmares — 'The Lady' meets Darkest Dungeon — 'The Weald' |
| Duration | 72 bars ≈ 2:00 loop |
| Loop point | bar 72 → bar 1 |
| Entrance stinger | Music box plays the first phrase, winds down out of tune, a wet bassoon note — 5 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Mother's Coo | A huge wet coo that turns into a gurgle (2.0 s) | `sfx/rotmother/roar.ogg` |
| hurt | Squelch | Fleshy squelch + spore puff (0.3 s) | `sfx/rotmother/hurt.ogg` |
| melee | Belly Slam | Heavy wet thud + ground rumble (0.8 s) | `sfx/rotmother/melee.ogg` |
| projectile | Cap Launch | Pop + whistling cap in flight (0.5 s) | `sfx/rotmother/projectile.ogg` |
| spell | Rot Breath | Long exhaled hiss with bubbling (2.0 s) | `sfx/rotmother/spell.ogg` |
| summon | Brood Birth | Bulging, squelch, baby squeaks (1.0 s) | `sfx/rotmother/summon.ogg` |
| aoe | Rot Wave | Retch + rolling slosh (1.5 s) | `sfx/rotmother/aoe.ogg` |
| phase | Full Bloom | Ribcage creak opening + heartbeat thump (1.8 s) | `sfx/rotmother/phase.ogg` |
| death | Last Lullaby | Deflating sigh, mushrooms pop, the music box winds down (3.5 s) | `sfx/rotmother/death.ogg` |
| ambient | Nursery Air | Drips, distant chittering, slow breathing (loop 8 s) | `sfx/rotmother/ambient.ogg` |
| summon_item | Offering Set Down | Wet plop + a pleased hum (summon item use) | `sfx/rotmother/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Oh! A little one! Come here, let Mother feed you." |
| Taunts (every 9–14 s) | "Shh, shh. Rot is just a kind of sleep." / "You smell of the surface. Clean. Disgusting. I'll fix that." / "Such a skinny thing. Mother will fatten you up." / "My babies are hungry, dear." |
| When it hits you | "There, there. Breathe it in." / "Doesn't that smell sweet?" |
| You drop below 30% HP | "Almost ripe..." |
| Phase changes | "Children! Mother's home!" / "Look, dear — Mother's heart is open for you." |
| Enrage | "You're wasting food!" |
| You die | "There we go. Back to the soil, sweetling." |
| It dies | "...I only... wanted them... fed..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `mothers_heartcap` — Mother's Heartcap | key | Her still-warm heart. Gold ore and sporesteel veins can now be mined. |
| Coins | currency | 15 silver – 25 silver (1500–2500 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `rotmother_warrior_wpn` | Warrior | greatsword | Heartcap Cleaver | 52 | Hits apply Rot Bloom to enemies (3 dmg/s, 4 s). | `puffcap_greatsword` |
| `rotmother_mage_wpn` | Mage | scepter | Lullaby Scepter | 40 | Bolt leaves a 3 s spore cloud (6 dmg/s) · 12 mana. | `mold_scepter` |
| `rotmother_ranger_wpn` | Ranger | shotgun | Sporelung Blunderbuss | 14 | 6 pellets; each leaves a spore puff (4 dmg/s, 2 s). | `sporebloom_scattergun` |
| `rotmother_summoner_wpn` | Summoner | staff | Mother's Cradle | 26 | Summons 2 sporelings that explode into clouds when they die. | `puffcap_shroom_staff` |

**Armor drop (15% chance — one random piece)** — set: *Mycelial Swaddle*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `mycelial_capcrown` — Capcrown | head | 6 | Overgrowth: every kill spawns a healing puffball (5 HP). |
| `mycelial_shawl` — Spore Shawl | body | 7 | ″ |
| `mycelial_rootwraps` — Rootwrap Boots | legs | 6 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `clean_lungs` — Clean Lungs | Immune to Rot Bloom, Spore Sleep and poison. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `rotmother_pet` — Sporeling | Waddles behind you, burps harmless spore puffs; sniffs out herbs within 10 tiles. | A pear-sized baby Rotmother with one wobbly mushroom on its head. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `rotmother_mount` — Rot Toad | 1.6× walk | 3× jump height, no fall damage | 'Rot Toad Lure' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `mushroom_bonnet` — Mushroom Bonnet | An orange spotted cap worn like a bonnet. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `spore_sac` — Rotmother Spore Sac | 5–10 | Tier-3 armor (Mycelial Swaddle) |
| `heartcap_essence` — Heartcap Essence | 1–3 | Tier-3 weapons; First Visitor summon |
| `living_mycelium` — Living Mycelium | 3–6 | Hive Mother summon, fungal bricks |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Gold ore (depth 100–280) and sporesteel ore (Fungal Deeps) wake and can be mined |
| New crafting station | Alchemy Table recipe (potions) |
| New area access | The Hive side-cave opens (Hive Mother) and the lower Fungal Deeps become passable — the rot recedes from the tunnels |
| New NPC | The Alchemist moves in |
| World state change | 'The Rot Recedes': spore fog in the Fungal Deeps lifts by 50% (visibility up) |
| New recipes | Gold and sporesteel gear, Mycelial Swaddle, potions, Hymnal Cog, Unlit Vigil Candle |
| New ability | Spore Glide (hold jump in the air to fall slowly) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Belly heaves, mushrooms bob, heart pulses |
| Move | 6 | Root-waddle shuffle |
| Telegraph | 2 | Cheeks puff / body rises |
| Attack A — Rot Breath | 4 | Inhale → open mouth → exhale cone → close |
| Attack B — Belly Flop | 4 | Rise → peak → slam → jiggle |
| Attack C — Mushroom Mortar | 4 | Caps glow → pop → caps regrow ×2 |
| Cast / summon — Sporeling Brood | 6 | Belly bulges, splits, sporelings tumble out, belly seals |
| Root Submerge | 4 | Sink → gone → roots → rise |
| Hurt | 2 | Squash flinch |
| Phase transition | 3 | Ribcage peels open, heart flares |
| Death | 8 | Deflates, mushrooms wilt, heart dims, collapses into a mound |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A claustrophobic siege against a monster that heals if you ignore the room: you're juggling pods, clouds and babies while she coos at you. Winning feels like opening a window in a sick-room — the fog lifts and you can breathe.

<a id="boss-mouths-keeper"></a>
---

### 4. The Mouth's Keeper
*No One Passes*

Reference art: `boss_04_mouths_keeper.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `mouths_keeper` |
| Biome + depth band | Ash Halls — ~700 below the surface (the Last Bridge over the lava lake, band 620–780) |
| Progression tier | 4 (gear tier 4) · main boss, story slot 7 of 10 |
| Order in progression | Before: The Frozen Vigil (#7) · After: The Drowned Choir-Below (#8) |
| Fighting archetype | Bruiser |
| Fight method | **Ground melee** — Fights on a 40-tile obsidian bridge over lava; walks, charges, cleaves and breaks the bridge. |
| Movement speed | 5 walk · 16 charge tiles/s |
| Sprite size | 112 × 112 world px (player is 28 × 44) |
| Counters / weak to | Counters **Warrior, Mage** · weak to **Ranger, Summoner** |
| Why | Ember Guard: melee attackers who touch him take 10 thorns damage + Cinderbrand, and his chest core 'eats' spells (magic ×0.75; 10% of absorbed magic heals him). He can't reach range: arrows ×1.2, and minions ignore burn (summoner ×1.2). Warrior ×0.8. |

**Lore hook.** The nine cities built one bridge over the lava of the Ash Halls, and set a knight of Brisk to keep it so nothing could come UP. When the Silence fell he stayed. Two hundred years in the heat fused his armor to him; his blood is lava and his banner is ash. He doesn't care who you are — no one passes, in either direction.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Torn ash banner on his back | Banner Plant: planted on the bridge, it sends fire waves along the floor and buffs him until you break it. |
| Lava dripping off the jagged sword | Molten Charge leaves a burning lava trail; Cleave drips lava puddles. |
| Glowing chest core and crack-veins | Core Pulse charge-up and the phase-3 Eruptions (cracks flare first). |
| Obsidian spikes on his pauldrons | Spike Volley (phase 3): ripped off and thrown, they stick in the bridge and explode. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `ember_toll` — Ember Toll |
| Recipe | 5 Ember Core + 10 Crystal Shard + 1 Gold Coin @ Anvil |
| Where it's used | Over lava in the Ash Halls band (depth 620–780): the toll raises the Last Bridge (40 tiles) if none is there |
| Time of day | Any |
| What happens | You toss the toll into the lava. The lava bulges, an obsidian bridge cools out of it plank by plank, and at the far end he walks out of a curtain of fire, plants his banner and points his sword at you (3.5 s). Title card: 'THE MOUTH'S KEEPER — No One Passes'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Reach depth 700 |
| Condition 2 | Kill 30 enemies in the Ash Halls |
| Condition 3 | Carry 5 Ember Cores and stand on any obsidian block over lava |
| Trigger once all are met | The obsidian under you groans; he walks out of the heat haze at the far end of the lava lake. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 40% of current HP + 5 Ember Cores |
| Where | Ash Halls only |
| Depth | 620–780 |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 64 characters):
`The heat rises. Somewhere ahead, a bridge groans under weight...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 9,000 | Tier 4 target |
| Defense | 24 | Phase 3: 12 (armor sheds) |
| Contact damage | 40 | + Cinderbrand |
| Melee damage | 52 | Cleave |
| Ranged damage | 36 | Spike Volley spike (+20 explosion) |
| Magic damage | 40 | Banner fire wave · Core Pulse 60 |
| Summon damage | — | — |
| Knockback resist | 1.00 | Immune |
| Move speed | 5 tiles/s | 16 during Molten Charge |
| Attack speed | 0.8 attacks/s | ~1 attack / 1.25 s |
| Sight range | 50 tiles | Whole bridge |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×0.8 · Ranger ×1.2 · Mage ×0.75 · Summoner ×1.2

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Cinderbrand** (`cinderbrand`) | Cleave, contact, fire waves, lava trail | 5 s (refreshes) | Burn: 6 damage/s and healing −50%. Your light radius shrinks to 60% (reduced vision). | Glowing brand mark on the sprite, ember particles, dimmer player light. |
| **Molten Weight** (`molten_weight`) | Standing in lava residue (trail / puddles) | while inside + 1 s | Slow −35%, 8 damage/s. | Orange crust on the feet, hiss. |

| Player effect type | This boss |
|---|---|
| Status | Cinderbrand (burn + anti-heal + reduced vision) · Molten Weight (slow) |
| Screen | Heat-haze wobble + red vignette + floating embers; white-orange flash on Core Pulse |
| Movement | Knockback off the bridge edge is lethal (lava); broken segments force jumps |
| Resource drain | Thirst drains 4× faster on the bridge (once the thirst meter exists; until then −1 mana/s) |

#### Phases
- **Phase 1 — The Keeper Holds (100%–60%):** Holds the bridge center: Cleave, Banner Plant, Molten Charge.
- **Phase 2 — The Bridge Breaks (60%–30%):** Smashes bridge segments into the lava (they reform after 12 s); charges leave lava trails.
- **Phase 3 — Core Unbound (30%–0%):** Chest core flares: defense halves but he's 25% faster, rips off his spikes (Spike Volley) and lava Eruptions burst up through the bridge every 3 s.
- **Enrage — You run past him to the far end of the bridge, or leave the bridge for 8 s:** 'NO ONE PASSES': defense ×2, damage +50%, Molten Charge every 3 s.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `advance` Advance | Walks to the bridge center / at you. | — | 1.5 s | 40 (contact + Cinderbrand) | — | next in phase pattern |
| `cleave` Cleave | 270° front arc, 5-tile radius, drips 2 lava puddles (4 s). | 0.7 s — Sword pulled back, its lava glows brighter | 0.4 s | 52 | 1.5 s | advance |
| `banner_plant` Banner Plant | Plants the banner (200 HP) for 8 s: 3 fire waves roll along the bridge 1.0 s apart; he gets +15% damage while it stands. | 1.0 s — Raises the banner high, embers swirl | 8.0 s | 36 | 12.0 s | advance |
| `molten_charge` Molten Charge | Charges the bridge at 16 t/s; leaves a lava trail (4 s, Molten Weight). | 0.8 s — Sword scrapes sparks, he crouches | 1.4 s | 48 | 4.0 s | advance |
| `bridge_break` Bridge Break *(P2+)* | Overhead slam on a glowing 4-tile segment: it falls into the lava for 12 s. | 1.5 s — Sword overhead, the target segment glows red | 0.5 s | 40 | 10.0 s | advance |
| `core_pulse` Core Pulse *(P2+)* | The core blasts a 7-tile radius. Get out of range. | 1.2 s — Chest core charges with a rising whine | 0.3 s | 60 | 9.0 s | advance |
| `spike_volley` Spike Volley *(P3+)* | Rips off 4 pauldron spikes and throws them in arcs; they stick and explode 1 s later (20). | 0.6 s — Pauldron spikes glow white-hot | 0.5 s | 36 | 6.0 s | advance |
| `eruption` Eruption *(P3+)* | Passive every 3 s in phase 3: lava pillars burst up at 2 marked columns. | 0.8 s — Bubbling orange marks on the bridge | 0.6 s | 44 | 3.0 s | — |

**Pattern loop (deterministic, never random per tick):** Phase 1: cleave → advance → banner_plant → cleave → molten_charge → advance → (repeat) · Phase 2: bridge_break → cleave → molten_charge → core_pulse → banner_plant → cleave → (repeat) · Phase 3: spike_volley → cleave → molten_charge → core_pulse → bridge_break → cleave → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Lava-lit red-orange from below (0.75, 0.38, 0.22); heavy contrast, black ceiling |
| Boss light | Orange core light radius 5 tiles; flares white on Core Pulse; the banner glows while planted |
| Flashes | White-orange flash on Core Pulse and Eruptions; red pulse on enrage |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **The Last Bridge Burns** (`boss_04_mouths_keeper_last_bridge.ogg`) |
| Mood | Furious, relentless, heroic-tragic |
| Tempo | 168 BPM |
| Key / mode | C minor |
| Time signature | 7/8 |
| Primary instruments | Brass section, Distortion guitar (chugs), Timpani, Taiko, Chanting choir, Orchestra hits |
| What it evokes | A knight who has held a bridge for two centuries finally getting the fight he was made for — no mercy, no retreat. |
| Reference | Dark Souls III — 'Soul of Cinder' meets DOOM (2016) — 'BFG Division' |
| Duration | 104 bars ≈ 2:10 loop |
| Loop point | bar 104 → bar 1 |
| Entrance stinger | Power chord + brass blast, choir shouts 'KEEP!', timpani roll — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Keeper's Challenge | Armored roar through a furnace helm + flame whoosh (1.8 s) | `sfx/mouths_keeper/roar.ogg` |
| hurt | Molten Clang | Hot metal clang + hiss (0.3 s) | `sfx/mouths_keeper/hurt.ogg` |
| melee | Cleave | Huge blade whoosh + lava splatter (0.6 s) | `sfx/mouths_keeper/melee.ogg` |
| projectile | Spike Throw | Metal rip + whistling spike (0.5 s) | `sfx/mouths_keeper/projectile.ogg` |
| spell | Core Charge | Rising furnace whine to a blast (1.4 s) | `sfx/mouths_keeper/spell.ogg` |
| aoe | Bridge Break | Obsidian cracking and crashing into lava (1.2 s) | `sfx/mouths_keeper/aoe.ogg` |
| phase | Core Unbound | Armor plates clatter off, core roars (2.0 s) | `sfx/mouths_keeper/phase.ogg` |
| death | The Keeper Kneels | Sword hits the bridge, armor cools with a long hiss, banner flaps once (3.5 s) | `sfx/mouths_keeper/death.ogg` |
| ambient | Lava Lake | Bubbling lava, distant roar, crackling embers (loop 8 s) | `sfx/mouths_keeper/ambient.ogg` |
| summon_item | Toll Paid | Coin sizzles into lava, the bridge rises (summon item use) | `sfx/mouths_keeper/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "No one passes. Not the nine kings. Not you." |
| Taunts (every 9–14 s) | "You smell like ash already." / "I held this bridge for two hundred years. You'll last two minutes." / "Turn back, little ember." / "Burn. BURN." |
| When it hits you | "Feel the heat? That's the bridge welcoming you." / "Down you go." |
| You drop below 30% HP | "Kneel on the bridge. It's warm." |
| Phase changes | "Then let the bridge fall with you!" / "Unbind the core. Let it all burn." |
| Enrage | "NO ONE PASSES." |
| You die | "As I said." |
| It dies | "...tell the Mouth... I held..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `keepers_brand` — Keeper's Brand | key | His brand, still glowing. Obsidian can now be mined and forged (tier 5). |
| Coins | currency | 40 silver – 70 silver (4000–7000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `mouths_keeper_warrior_wpn` | Warrior | warhammer | Bridgebreaker | 82 | Slams leave a lava puddle (2 s, 10 dmg/s to enemies). | `ember_maul` |
| `mouths_keeper_mage_wpn` | Mage | horn | Banner of the Last Watch | 58 | Blast sends a fire wave along the ground · 14 mana. | `pyre_warhorn` |
| `mouths_keeper_ranger_wpn` | Ranger | launcher | Keeper's Spikethrower | 70 | Obsidian spikes stick and explode after 1 s. | `ember_bombard` |
| `mouths_keeper_summoner_wpn` | Summoner | sentry staff | Ash Knight Standard | 42 | Plants a banner sentry that summons an ash knight. | `magma_obelisk` |

**Armor drop (15% chance — one random piece)** — set: *Ashwarden Plate*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `ashwarden_helm` — Keeper's Helm | head | 12 | Hold the Line: standing still 1 s grants +10 defense and a burning aura (8 dmg/s). |
| `ashwarden_cuirass` — Ashwarden Cuirass | body | 14 | ″ |
| `ashwarden_greaves` — Cinder Greaves | legs | 11 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `emberheart_locket` — Emberheart Locket | Immune to Cinderbrand/burn; 7 s of lava immunity. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `mouths_keeper_pet` — Ember Squire | Clanks after you; +3 light radius and keeps you warm. | A tiny walking helm with lava eyes and a scrap of banner for a cape. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `mouths_keeper_mount` — Cinder Destrier | 2.4× walk | Walks on lava | 'Ashen Reins' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `torn_banner_cape` — Torn Banner of the Last Watch | His ash banner worn as a cape. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `keeper_plate` — Keeper's Obsidian Plate | 6–12 | Tier-4 armor (Ashwarden Plate) |
| `core_ember` — Core Ember | 1–3 | Tier-4 weapons; First Visitor summon |
| `banner_scrap` — Torn Banner Scrap | 2–4 | Vanity, Cinder Forge |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Obsidian (depth 500–950) can be mined and smelted into obsidian bars (tier 5) |
| New crafting station | Cinder Forge (obsidian + emberite smelting) |
| New area access | The far side of the Last Bridge: the lower Ash Halls and the flooded shafts down to the Drowned Choir |
| New NPC | — (none) |
| World state change | 'The Halls Cool': lava damage in the Ash Halls −30% |
| New recipes | Obsidian tools/weapons/armor, Ashwarden Plate, Waterlogged Psalter |
| New ability | Ember Walk (3 s lava immunity after touching lava) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Breath steam, banner flutters, core pulses |
| Move | 6 | Heavy armored stride, sword trailing sparks |
| Telegraph | 2 | Wind-up / sword overhead |
| Attack A — Cleave | 4 | Pull back → sweep → lava spray → recover |
| Attack B — Molten Charge | 4 | Crouch → lunge → run ×2 → skid |
| Attack C — Bridge Break | 4 | Overhead → slam → crack → recover |
| Cast — Banner Plant / Core Pulse | 6 | Raise banner → plant / core glow → blast |
| Spike Volley | 4 | Grab spikes → throw ×2 → empty pauldrons |
| Hurt | 2 | Staggers, sparks |
| Phase transition | 3 | Plates fall, core flares, roar |
| Death | 8 | Drops to a knee, sword planted, cools to black, banner falls |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A pure gauntlet on a collapsing bridge over certain death — every dodge is a jump, every jump could be the last. Winning feels like being the first person to cross in two hundred years.

<a id="boss-warden"></a>
---

### 5. Warden of the Deep Verdant
*The Grove Remembers*

Reference art: `boss_05_warden_of_the_deep_verdant.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `warden` |
| Biome + depth band | Verdant Hills (surface altar) — Surface (a grove altar on grass, depth 0) |
| Progression tier | 2.5 (gear tier 2) — optional on the ore chain · main boss, story slot 3 of 10 |
| Order in progression | Before: The Choir (#2) · After: The Rotmother (#3) |
| Fighting archetype | Beast (melee + nature magic hybrid) |
| Fight method | **Burrowing** — Dives into the soil, travels underground as a ripple of roots, erupts under you, fights rooted, then dives again. |
| Movement speed | 8 underground · 0 when rooted tiles/s |
| Sprite size | 144 × 128 world px (player is 28 × 44) |
| Counters / weak to | Counters **Ranger, Summoner** · weak to **Warrior, Mage** |
| Why | Barkskin: arrows stick in the bark (ranged ×0.75); while burrowed it can't be targeted and its birds snatch minions out of the air (summoner ×0.8). Axes and blades cut it (warrior ×1.3), and FIRE burns it (fire ×1.5, mage ×1.1). |

**Lore hook.** Aldren was the green city, and its Well was planted with a tree so the hole would always have roots holding it closed. The tree grew a face. When people stopped coming back it kept the grove; now it hears every axe on the surface. You have cut a lot of its children to get this far.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| The two little birds on its branch | Bird Swoop: they dive-bomb you (and snatch minions). |
| The squirrel in the knot-hole | Acorn Barrage: chitters, then throws bouncing acorns. |
| Root-fingered branch arms | Root Whip, Root Grab (pull) and Root Cage pillars. |
| Flower crown | Petal Storm (phase 2): homing petals that cause Hay Fever. |
| Glowing green heart in the hollow | Weak point: exposed while it is rooted above ground; heals in sunlight in phase 2. |
| Mushrooms on the branches | Burst into a pollen puff when it emerges (visual tell). |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `heartwood_seed` — Heartwood Seed |
| Recipe | 25 Wood + 10 Leaves + 3 Red Berries + 1 Sapling @ Workbench |
| Where it's used | Planted on grass in the Verdant Hills or forest, with at least 5 trees within 20 tiles |
| Time of day | Day (0:00–8:00 game clock) |
| What happens | You push the seed into the grass. Every bird in the area takes off at once, the trees lean toward you and the ground bulges; the Warden tears up out of the soil showering dirt and leaves (3 s). Title card: 'WARDEN OF THE DEEP VERDANT — The Grove Remembers'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Chop 150 trees in this world |
| Condition 2 | Chop 10 trees within one in-game day |
| Condition 3 | Stand in a grove (8+ trees within 20 tiles) at dawn (18:00–20:00) |
| Trigger once all are met | The grove goes silent; the Warden erupts from the ground under the last tree you cut. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 25% of current HP + 20 Wood |
| Where | Any surface biome |
| Depth | Surface only (depth ≤ 9) |

**Warning message** (bottom of screen, 3.5 s, white `#FFFFFF`, 58 characters):
`The trees behind you go silent. The roots are listening...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 1,500 | Tier 2.5 target |
| Defense | 5 | Bark |
| Contact damage | 20 | Emerging trunk |
| Melee damage | 22 | Root Whip / Emerge |
| Ranged damage | 12 | Acorns (bounce 2×) |
| Magic damage | 18 | Petal Storm petal / Root Cage |
| Summon damage | 10 | Bird dive |
| Knockback resist | 1.00 | Rooted |
| Move speed | 8 tiles/s | Only while burrowed |
| Attack speed | 0.7 attacks/s | ~1 attack / 1.4 s |
| Sight range | 36 tiles | Hears axes from 36 tiles |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.3 · Ranger ×0.75 · Mage ×1.1 · Summoner ×0.8

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Entangled** (`entangled`) | Root Grab / Root Cage contact | 2.5 s (mash jump: −0.3 s per press) | Move speed −60%; while grabbed you're pulled 1 t/s toward it and lose 6 HP/s (it heals that). | Vines wrap the legs; green leaves fall from the player. |
| **Hay Fever** (`hay_fever`) | Petals and the emerge pollen puff | 6 s | Every 2 s, 30% chance to sneeze: 0.4 s stun + a tiny hop backward. | Pollen motes around the head; screen blurs for the sneeze. |

| Player effect type | This boss |
|---|---|
| Status | Entangled (slow + pull + HP leech) · Hay Fever (random sneeze stuns) |
| Screen | Green-gold pollen blur on Hay Fever; leaf particles across the screen during Petal Storm |
| Movement | Pulled toward the trunk by Root Grab; Emerge knockback upward |
| Resource drain | HP leech (6/s while grabbed heals the Warden) |

#### Phases
- **Phase 1 — The Grove Stirs (100%–50%):** Burrows, ripples toward you, erupts; while rooted: Root Whip, Acorn Barrage, Bird Swoop, Root Grab; then dives again.
- **Phase 2 — Old Growth (50%–0%):** The flower crown blooms: heals 1%/s in sunlight unless burning, adds Petal Storm and Root Cage, burrows 30% faster.
- **Enrage — You chop a tree during the fight, or the fight passes 3:00:** 'Wrath of the Grove': every tree within 30 tiles throws branches at you (12 each, every 3 s) and the Warden deals +40% damage.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `burrow` Burrow | Sinks (0.6 s) and travels underground toward you as a visible ripple of dirt and roots (1.5–2.5 s). Untargetable. | 0.6 s — Leaves shake, it sinks; a dirt ripple runs along the floor | 2.0 s | 0 | — | emerge |
| `emerge` Emerge | Erupts under the ripple's end: 3-tile radius, launches you upward. Pollen puff. | 0.9 s — Ground bulges, leaves spray up | 0.8 s | 22 | — | next in phase pattern |
| `root_whip` Root Whip | Two branch arms lash 6 tiles to each side, one after the other. | 0.5 s — Arm raised, creaking | 0.6 s | 22 | 2.0 s | next in phase pattern |
| `acorn_barrage` Acorn Barrage | The squirrel throws 6 acorns that bounce twice. | 0.4 s — Squirrel pops out and chitters | 1.2 s | 12 | 3.0 s | next in phase pattern |
| `bird_swoop` Bird Swoop | The 2 birds dive at you from above (and grab a minion if you have one). | 0.6 s — Birds take off with a caw | 1.4 s | 10 | 4.0 s | next in phase pattern |
| `root_grab` Root Grab | Roots creep along the floor toward you (10 t/s). Caught = Entangled + pulled + leeched 3 s. | 0.7 s — Root tips crawl out of the trunk | 3.0 s | 6 (per second (leech)) | 6.0 s | burrow |
| `petal_storm` Petal Storm *(P2+)* | 12 homing petals (slow turn) from the crown. Hay Fever. | 1.0 s — Crown glows and opens | 1.5 s | 8 | 7.0 s | next in phase pattern |
| `root_cage` Root Cage *(P2+)* | 8 root pillars rise in a ring around you and close in over 2 s. Break one (60 HP) to escape. | 1.0 s — Ring of root tips appears around you | 2.0 s | 18 | 10.0 s | burrow |

**Pattern loop (deterministic, never random per tick):** Phase 1: burrow → emerge → root_whip → acorn_barrage → bird_swoop → root_grab → (repeat) · Phase 2: burrow → emerge → petal_storm → root_whip → root_cage → burrow → emerge → acorn_barrage → bird_swoop → root_grab → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Natural daylight; dappled shadow under the canopy |
| Boss light | Green heart light radius 4 tiles (stronger in phase 2); the burrow ripple glows faint green |
| Flashes | Golden pollen flash on sneeze; green flash when it heals |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Heartwood** (`boss_05_warden_heartwood.ogg`) |
| Mood | Ancient, wounded and protective — a folk dance turned into a war dance |
| Tempo | 112 BPM |
| Key / mode | A Dorian |
| Time signature | 5/4 |
| Primary instruments | Pan flute, Nylon guitar, Kalimba, Fiddle, Hand drums & shaker, Slow strings |
| What it evokes | A forest festival tune played by the forest itself, uneven and stomping, beautiful and angry. |
| Reference | Ori and the Blind Forest — 'Kuro's Tale' meets Okami — 'Ryoshima Coast' |
| Duration | 48 bars ≈ 2:08 loop |
| Loop point | bar 48 → bar 1 |
| Entrance stinger | Bird calls cut off, a deep wooden creak, pan flute cry over a drum roll — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Timber Groan | Huge creaking trunk + wind through leaves (2.0 s) | `sfx/warden/roar.ogg` |
| hurt | Bark Chop | Wood chop + leaf rustle (0.3 s) | `sfx/warden/hurt.ogg` |
| melee | Root Lash | Whip crack of a wet root (0.4 s) | `sfx/warden/melee.ogg` |
| projectile | Acorn Toss | Squirrel chitter + little 'pok' bounces (0.5 s) | `sfx/warden/projectile.ogg` |
| spell | Petal Storm | Whooshing petals and a soft chime (1.5 s) | `sfx/warden/spell.ogg` |
| summon | Bird Call | Two caws + wing flaps (0.8 s) | `sfx/warden/summon.ogg` |
| aoe | Erupt | Dirt explosion + roots tearing (1.0 s) | `sfx/warden/aoe.ogg` |
| phase | Old Growth | Flowers blooming (rising shimmer) + trunk groan (1.8 s) | `sfx/warden/phase.ogg` |
| death | Felled | Long cracking fall, leaves raining, a last bird song (3.5 s) | `sfx/warden/death.ogg` |
| ambient | Silent Grove | Wind in leaves, no birds, distant creaks (loop 8 s) | `sfx/warden/ambient.ogg` |
| summon_item | Seed Planted | Soft dig + heartbeat thump underground (summon item use) | `sfx/warden/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Another axe. Another stump. NO MORE." |
| Taunts (every 9–14 s) | "The grove remembers every tree you cut." / "You smell of sawdust and lies." / "Stand still, little woodcutter." / "Sleep in the soil. Feed my saplings." |
| When it hits you | "Rooted, like you rooted them out." / "Bleed sap for me." |
| You drop below 30% HP | "You'll make good compost." |
| Phase changes | "Grow, my children! GROW!" |
| Enrage | "You cut one IN FRONT OF ME?!" |
| You die | "Compost." |
| It dies | "...plant... something... in my place..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `sprouted_heartwood` — Sprouted Heartwood | key | No ore gate (side boss). Plant it: a Heartwood tree grows and unlocks the Living Loom and nature recipes. |
| Coins | currency | 6 silver – 12 silver (600–1200 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `warden_warrior_wpn` | Warrior | battleaxe | Grove-Splitter | 34 | Hits root enemies for 0.5 s. | `verdant_executioner` |
| `warden_mage_wpn` | Mage | wand | Sapling Wand | 26 | Bolts sprout thorn vines on the floor (6 dmg/s, 2 s) · 8 mana. | `bramble_switch` |
| `warden_ranger_wpn` | Ranger | revolver | Squirrel's Revenge | 22 | Shoots acorns that bounce twice. | `verdant_sixgun` |
| `warden_summoner_wpn` | Summoner | staff | Birdcall Staff | 15 | Summons a songbird that dive-bombs enemies. | `wildwood_watcher_staff` |

**Armor drop (15% chance — one random piece)** — set: *Barkskin*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `barkskin_crown` — Flower Crown | head | 4 | Photosynthesis: +1 HP/s in daylight on the surface. |
| `barkskin_vest` — Barkskin Vest | body | 5 | ″ |
| `barkskin_boots` — Rootstep Boots | legs | 4 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `cheek_pouch` — Squirrel Cheek Pouch | +20% pickup range; 10% chance not to use ammo; immune to Entangled. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `warden_pet` — Nutkin | Follows you, collects acorns, chitters near hidden chests (10 tiles). | The Warden's red squirrel, with a flower stuck behind one ear. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `warden_mount` — Rootstrider | 1.6× walk | Climbs 2-tile steps without jumping | 'Walking Seed' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `birds_nest_hat` — Bird's Nest Hat | A nest with a sleepy bird in it. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `heartwood` — Heartwood | 5–10 | Barkskin armor, Living Loom |
| `verdant_essence` — Verdant Essence | 1–3 | Nature weapons |
| `golden_acorn` — Golden Acorn | 1 | Plant → a fruit tree that drops golden apples |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no ore gate; side boss on the chain) |
| New crafting station | Living Loom (Heartwood + leaves → Barkskin, living planks) |
| New area access | The Old Grove: giant trees now generate in Verdant Hills chunks you haven't visited |
| New NPC | — (none) |
| World state change | Saplings grow 2× faster; the grove birds return |
| New recipes | Barkskin set, living planks, nature weapons |
| New ability | Vine Grapple (grappling vine, 12-tile reach) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Branches sway, birds hop, heart glows |
| Move (burrow ripple) | 6 | Dirt-ripple strip that travels |
| Telegraph | 2 | Leaves shake / arm raised |
| Attack A — Root Whip | 4 | Raise → lash → recoil ×2 |
| Attack B — Emerge | 4 | Bulge → burst → shower → settle |
| Attack C — Acorn Barrage | 4 | Squirrel pops → throw ×2 → hides |
| Cast / summon — Petal Storm / Bird Swoop | 6 | Crown opens, petals pour / birds launch |
| Burrow | 4 | Sinks into the soil |
| Hurt | 2 | Bark splinters |
| Phase transition | 3 | Crown blooms, heart flares |
| Death | 8 | Leans, cracks, topples, leaves rain, heart fades |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A game of whack-a-tree: you follow the ripple, punish it when it surfaces, and dodge a forest that's angry at YOU specifically. Winning feels bittersweet — you beat it, and it asks you to plant something.

<a id="boss-iron-congregation"></a>
---

### 6. The Iron Congregation
*Hymn of Pistons*

Reference art: `boss_06_iron_congregation.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `iron_congregation` |
| Biome + depth band | Stonebeds forge — ~200 below the surface (the Brisk forge-chapel, band 160–240) |
| Progression tier | 3 (gear tier 3) — optional on the ore chain · main boss, story slot 5 of 10 |
| Order in progression | Before: The Rotmother (#3) · After: The Frozen Vigil (#7) |
| Fighting archetype | Bruiser (siege engine) |
| Fight method | **Ground melee** — A treaded furnace-machine: rolls, slams, grabs. Never jumps; climbs 1-tile steps. |
| Movement speed | 3 roll · 10 tread-dash tiles/s |
| Sprite size | 160 × 112 world px (player is 28 × 44) |
| Counters / weak to | Counters **Ranger, Mage** · weak to **Warrior, Summoner** |
| Why | Boilerplate: frontal arrows and bullets deflect (ranged ×0.7 unless you hit the glowing eye or the open furnace: ×1.5); grounded hull eats spells (magic ×0.75). Warriors crack its plates (×1.2) and minions swarm the rear vents (×1.2). |

**Lore hook.** The miners of Brisk built a machine to dig to the bottom of their Well faster, and prayed to it while it worked. When the Silence came they climbed inside its furnace to keep warm, and their skulls are still riveted to its hull. It sings their hymn through its steam whistles and wants a new congregation.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Skulls riveted to the hull | Skull Furnace: burning skulls are fired from the open furnace. |
| Gears on the shoulders and hull | Gear Toss: saw-gears are flung and roll along the floor. |
| Valve wheels and the brass chimney | Steam Vent and Overheat: valves spin, steam bursts; the chimney glows white in phase 3. |
| Hammer arm | Hammer Slam shockwave. |
| Saw / drill / claw arm | Saw Grab: catches you, grinds, throws you. |
| Orange crosshair eye | Magnet Pull: the eye turns blue and pulls you in; weak spot for ranged. |
| Organ-pipe exhausts on its back | The 'hymn': pipes whistle the summon chord (Congregant Call). |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `hymnal_cog` — Hymnal Cog |
| Recipe | 20 Iron Bar + 10 Gold Bar + 5 Skull + 1 Well Bell @ Anvil |
| Where it's used | Inside the Brisk forge-chapel (depth 160–240) or any 30-tile-wide chamber in that band |
| Time of day | Any |
| What happens | You slot the cog into a dead machine-altar. Pistons wheeze, the furnace door blazes orange, steam whistles play a four-note hymn, and the Congregation grinds out of the forge wall on its treads (3.5 s). Title card: 'THE IRON CONGREGATION — Hymn of Pistons'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Smelt 100 metal bars |
| Condition 2 | Kill 25 enemies in the 160–240 band |
| Condition 3 | Carry 5 Skulls into the forge-chapel |
| Trigger once all are met | The forge relights itself; the skulls in your bag rattle, and the machine rolls out to collect them. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 35% of current HP + 10 Iron Bar |
| Where | Stonebeds forge band only |
| Depth | 160–240 |

**Warning message** (bottom of screen, 3.5 s, yellow `#FFD84A`, 57 characters):
`Metal scrapes against metal, deep below. A hymn begins...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 5,500 | Tier 3 target |
| Defense | 22 | Phase 3: 14 (plates fall off) |
| Contact damage | 36 | Treads |
| Melee damage | 44 | Hammer Slam (wave 26) |
| Ranged damage | 28 | Saw-gear / burning skull 24 |
| Magic damage | — | — (steam is physical: Scalded) |
| Summon damage | 16 | Congregant contact (explode 30) |
| Knockback resist | 1.00 | Immune |
| Move speed | 3 tiles/s | 10 during tread-dash |
| Attack speed | 0.9 attacks/s | ~1 attack / 1.1 s |
| Sight range | 44 tiles | Tiles |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.2 · Ranger ×0.7 · Mage ×0.75 · Summoner ×1.2

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Magnetized** (`magnetized`) | Magnet Pull | 3 s | You're dragged toward the machine at 1.5 t/s and can't dash. | Blue sparks between you and the eye; metal items on you rattle. |
| **Scalded** (`scalded`) | Steam Vent / Overheat | 4 s | Steam burn: 5 damage/s, white steam fogs the screen. | White steam puffs from the player; screen whiteout at edges. |
| **Corroded** (`corroded`) | Saw Grab | 8 s (stacks ×2) | Vulnerability: −6 defense per stack. | Rust-brown speckles on the sprite. |

| Player effect type | This boss |
|---|---|
| Status | Magnetized (pull) · Scalded (DoT + steam blindness) · Corroded (−defense) |
| Screen | Steam whiteout at the edges; heavy shake on Hammer Slam; orange flash when the furnace opens |
| Movement | Magnet pull, Saw Grab throw (420 px/s) |
| Resource drain | Defense (Corroded) |

#### Phases
- **Phase 1 — Matins (100%–60%):** Rolls slowly: Hammer Slam, Gear Toss, Steam Vent, Magnet Pull → Saw Grab combo.
- **Phase 2 — Vespers (60%–25%):** The furnace door stays open (weak point, ×1.5 for ranged): Skull Furnace, Congregant Call.
- **Phase 3 — Last Rites (25%–0%):** Overheating: plates fall off (defense 14), +30% speed, loses 0.5% HP/s, adds Overheat blasts. The hymn reaches its climax.
- **Enrage — You stay outside the chapel for 6 s, or the fight passes 4:00:** 'Overpressure': the boiler vents arena-wide every 5 s (50 damage unless you're behind cover).

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `roll` Roll | Treads toward you; climbs 1-tile steps. | — | 2.0 s | 36 (contact) | — | next in phase pattern |
| `hammer_slam` Hammer Slam | 3-tile radius impact + floor shockwave 5 tiles each side (26). | 0.8 s — Hammer raised, valves squeal | 0.4 s | 44 | 2.0 s | roll |
| `gear_toss` Gear Toss | Flings 3 saw-gears that roll along the floor and bounce off walls for 4 s. | 0.5 s — Shoulder gear spins up with a whine | 0.5 s | 28 | 4.0 s | roll |
| `steam_vent` Steam Vent | 4 floor vents burst steam for 2 s (ticks every 0.5 s) + Scalded. | 0.6 s — Hiss, valve wheels spin, vents glow | 2.0 s | 10 | 5.0 s | roll |
| `magnet_pull` Magnet Pull | 3 s pull toward the machine (Magnetized). Always followed by Saw Grab. | 1.0 s — Eye turns blue + rising hum | 3.0 s | 0 | 9.0 s | saw_grab |
| `saw_grab` Saw Grab | Claw lunges 4 tiles. If it catches you: 3 grinds of 16 + Corroded, then a throw. | 0.4 s — Claw opens, saw spins up | 1.2 s | 16 (× 3 grinds) | 2.0 s | roll |
| `skull_furnace` Skull Furnace *(P2+)* | Fires 5 burning skulls that home weakly (turn 1.2 rad/s). | 0.8 s — Furnace door blazes white-orange | 1.0 s | 24 | 6.0 s | roll |
| `congregant_call` Congregant Call *(P2+)* | Steam-whistle chord: 2 skull-bots (70 HP, 16 contact) roll out; they explode on death (30). Max 4. | 1.0 s — Pipes play a 4-note hymn | 0.6 s | 16 | 12.0 s | roll |
| `overheat` Overheat *(P3+)* | Chimney blast: 9-tile radius steam explosion. | 1.2 s — Chimney glows white, alarm whistle | 0.4 s | 40 | 10.0 s | roll |

**Pattern loop (deterministic, never random per tick):** Phase 1: hammer_slam → roll → gear_toss → steam_vent → roll → magnet_pull → (repeat) · Phase 2: skull_furnace → hammer_slam → congregant_call → gear_toss → magnet_pull → steam_vent → (repeat) · Phase 3: overheat → hammer_slam → skull_furnace → magnet_pull → gear_toss → congregant_call → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Forge-orange over cold stone (0.62, 0.48, 0.36); sparks constantly |
| Boss light | Furnace light radius 6 tiles (orange); eye light (orange → blue during Magnet Pull) |
| Flashes | Orange flash when the furnace opens; white flash on Overheat |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Hymn of Pistons** (`boss_06_iron_congregation_hymn_of_pistons.ogg`) |
| Mood | Industrial, devotional, crushing |
| Tempo | 126 BPM |
| Key / mode | E♭ minor |
| Time signature | 4/4 |
| Primary instruments | Pipe organ, Synth bass, Anvil & metal percussion, Timpani, Industrial drum kit, Steam-whistle choir (pan pipes, overdriven) |
| What it evokes | A cathedral that is also a factory: the organ plays the hymn and the pistons keep time. |
| Reference | Bloodborne — 'Ludwig, the Holy Blade' (organ) meets DOOM (2016) — 'Rip & Tear' |
| Duration | 64 bars ≈ 2:01 loop |
| Loop point | bar 64 → bar 1 |
| Entrance stinger | Organ chord slams in, steam whistle shriek, anvil clang ×3 — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Steam Hymn | Four steam whistles in a chord + pistons (2.0 s) | `sfx/iron_congregation/roar.ogg` |
| hurt | Plate Clank | Iron plate struck, rattling rivets (0.3 s) | `sfx/iron_congregation/hurt.ogg` |
| melee | Hammer Slam | Mechanical windup + massive iron impact (0.8 s) | `sfx/iron_congregation/melee.ogg` |
| projectile | Saw-Gear | Spinning saw whine with ground scrape (0.6 s) | `sfx/iron_congregation/projectile.ogg` |
| spell | Magnet Hum | Rising electromagnetic hum (1.0 s) | `sfx/iron_congregation/spell.ogg` |
| summon | Congregant Call | Organ-pipe chord + skull-bot clatter (1.2 s) | `sfx/iron_congregation/summon.ogg` |
| aoe | Overheat Blast | Boiler explosion with steam roar (1.4 s) | `sfx/iron_congregation/aoe.ogg` |
| phase | Last Rites | Alarm whistle, plates clatter off (2.0 s) | `sfx/iron_congregation/phase.ogg` |
| death | The Fire Goes Out | Pistons slow, furnace dims with a long hiss, skulls rattle loose (4.0 s) | `sfx/iron_congregation/death.ogg` |
| ambient | Forge-Chapel | Distant hammering, steam leaks, low organ drone (loop 8 s) | `sfx/iron_congregation/ambient.ogg` |
| summon_item | Cog Slotted | Cog clicks in, pistons wheeze to life (summon item use) | `sfx/iron_congregation/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "WE GATHER. WE HAMMER. WE BURN THE UNBELIEVER." |
| Taunts (every 9–14 s) | "YOUR BONES WILL FUEL OUR HYMN." / "KNEEL BEFORE THE ANVIL." / "SOFT. SO SOFT. LET US FORGE YOU." / "AMEN. AMEN. AMEN." |
| When it hits you | "CONVERTED." / "THE SAW ABSOLVES." |
| You drop below 30% HP | "ONE MORE SKULL FOR THE HULL." |
| Phase changes | "VESPERS. THE FURNACE OPENS." / "LAST RITES. WE BURN TOGETHER." |
| Enrage | "OVERPRESSURE. NO ONE LEAVES MASS." |
| You die | "ANOTHER VOICE FOR THE CHOIR OF IRON." |
| It dies | "...the... fire... goes out... we... are... free..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `congregation_cog` — Congregation Cog | key | No ore gate (side boss). Unlocks the Steam Forge and every mech recipe. |
| Coins | currency | 25 silver – 40 silver (2500–4000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `iron_congregation_warrior_wpn` | Warrior | mace | Piston Hammer | 46 | Every 3rd hit vents steam (3 tiles, 12 dmg + Scalded). | `storm_mace` |
| `iron_congregation_mage_wpn` | Mage | tome | Furnace Psalter | 36 | Fires burning skulls that home weakly · 10 mana. | `magma_tome` |
| `iron_congregation_ranger_wpn` | Ranger | throwing knives | Gearthrower | 32 | Saw-gears roll along the floor and bounce off walls. | `galvanic_knives` |
| `iron_congregation_summoner_wpn` | Summoner | sentry staff | Congregant Bell | 26 | Places a skull-bot turret that explodes when it expires. | `gilded_turret_staff` |

**Armor drop (15% chance — one random piece)** — set: *Boilerplate*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `boiler_helm` — Furnace Helm | head | 9 | Steam Vent: when hit, you vent steam 3 tiles around you (15 dmg, 5 s cooldown). |
| `boiler_chest` — Boilerplate Chest | body | 11 | ″ |
| `boiler_greaves` — Tread Greaves | legs | 8 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `pressure_valve` — Pressure Valve | +15% attack speed below 50% HP; immune to Scalded and Magnetized. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `iron_congregation_pet` — Cogling | Trundles after you on tiny treads and vacuums up item drops within 5 tiles. | A lunchbox-sized furnace bot with one skull rivet and a puffing chimney. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `iron_congregation_mount` — Steam Crawler | 1.9× walk | Can't jump but climbs any 2-tile slope; breaks dirt/sand it drives into | 'Boiler Key' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `valve_wheel_halo` — Valve-Wheel Halo | A brass valve wheel that spins over your head. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `psalm_plate` — Iron Psalm Plate | 6–12 | Boilerplate armor |
| `boiler_heart` — Boiler Heart | 1–3 | Mech weapons, Steam Jetpack |
| `saw_gear` — Saw-Gear | 3–6 | Mech recipes, minecart rails |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no ore gate; side boss on the chain) |
| New crafting station | Steam Forge (crafts 2× faster, mech recipes) |
| New area access | The forge lift: a shaft elevator from the Stonebeds down to depth 350 (fast travel) |
| New NPC | — (none) |
| World state change | Abandoned minecarts can be ridden on rails |
| New recipes | Boilerplate, Steam Jetpack, rails, mech weapons |
| New ability | Steam Jetpack (1.2 s of upward thrust, recharges on the ground) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Pistons pump, chimney puffs, eye scans |
| Move | 6 | Treads roll (tread-strip cycle) |
| Telegraph | 2 | Hammer up / eye flare |
| Attack A — Hammer Slam | 4 | Raise → slam → shockwave → lift |
| Attack B — Saw Grab | 4 | Claw out → clamp → grind → throw |
| Attack C — Gear Toss | 4 | Gear spins → fling ×2 → reload |
| Cast / summon — Congregant Call / Skull Furnace | 6 | Door opens, glow, skulls / bots pour out, door slams |
| Hurt | 2 | Plates rattle, sparks |
| Phase transition | 3 | Alarm, plates eject, chimney white |
| Death | 8 | Pistons stop, eye fades, furnace dies, hull sags, skulls fall |
| **Total frames** | **43** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A slow, crushing tank fight that turns into a frantic boiler-room panic — learn its combos, then outlast its overheating. Winning feels like freeing the miners inside: quiet, cooling metal, and loot that changes how you build.

<a id="boss-frozen-vigil"></a>
---

### 7. The Frozen Vigil
*Two Hundred Winters*

Reference art: `boss_07_frozen_vigil.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `frozen_vigil` |
| Biome + depth band | Tundra (surface) — Surface (a frozen Well-mouth in the Tundra, depth 0) |
| Progression tier | 3.5 (gear tier 3) · main boss, story slot 6 of 10 |
| Order in progression | Before: The Iron Congregation (#6, optional) — else The Rotmother (#3) · After: The Mouth's Keeper (#4) |
| Fighting archetype | Duelist |
| Fight method | **Flying melee** — Hovers high and dives spear-first; the crater of shattered ice at its feet in the art is where it lands. Changed from 'ground' reading: the shatter-crater shows it attacks by falling. |
| Movement speed | 9 flight · 24 dive tiles/s |
| Sprite size | 96 × 112 world px (player is 28 × 44) |
| Counters / weak to | Counters **Mage, Ranger** · weak to **Warrior, Summoner** |
| Why | Cold Aura: projectiles inside 5 tiles of it are slowed 50%, and non-fire magic is absorbed into its core (magic ×0.75, ranged ×0.8). When it dives it lands within sword reach (warrior ×1.25) and minions keep hitting it while it recovers (summoner ×1.15); fire ×1.5. |

**Lore hook.** Hesk, the northern city, posted a knight at its Well to wait for the expeditions to come back up. The Vigil swore not to move until they did. Two hundred winters later it is ice to the bone, its oath-crest burned off its shoulder by the cold, and it hates you for being warm, alive, and not them.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Ring of ice shards around its feet | Every dive landing throws out a ring of 6 shards. |
| Icicle spikes on the shoulders | Icicle Rain: the spikes are flung up and fall on marked spots. |
| The ice spear | Spear Dive; in phase 3 it plants the spear as a turret. |
| Ice cape | Cape Gale: the cape becomes a blizzard wind. |
| Cracked chest with blue core | Frost Nova charge (the crack glows first) and phase-3 weak point. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `unlit_vigil_candle` — Unlit Vigil Candle |
| Recipe | 1 Candle + 10 Ice + 10 Snow + 5 Gold Bar @ Workbench |
| Where it's used | In the Tundra, on snow, with open sky above (no blocks over you) |
| Time of day | Night (10:00–18:00 game clock) |
| What happens | You set the candle in the snow; it won't light. The wind stops dead and snowflakes freeze in mid-air. A shape drops out of the sky and lands spear-first, shattering the ice in a ring (2.5 s). Title card: 'THE FROZEN VIGIL — Two Hundred Winters'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Spend 3 full in-game nights in the Tundra |
| Condition 2 | Break 50 ice blocks |
| Condition 3 | Stand at a frozen Well-mouth (ice block with open sky) after midnight (14:00) |
| Trigger once all are met | Snow stops falling; it lands in front of you 4 s after the warning. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 35% of current HP + 1 Candle |
| Where | Tundra only |
| Depth | Surface only |

**Warning message** (bottom of screen, 3.5 s, yellow `#FFD84A`, 62 characters):
`The wind stops. The snow holds still. Something is watching...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 7,000 | Tier 3.5 target |
| Defense | 18 | Phase 3 core exposed: 9 |
| Contact damage | 34 | Body / cape |
| Melee damage | 46 | Spear Dive (shards 18) |
| Ranged damage | 30 | Icicle |
| Magic damage | 34 | Frost Nova (+2 Frostbite) |
| Summon damage | — | — (phase 3 spear turret 22) |
| Knockback resist | 1.00 | Immune |
| Move speed | 9 tiles/s | Dive 24 |
| Attack speed | 1 attacks/s | ~1 attack / 1 s |
| Sight range | 56 tiles | Tiles |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.25 · Ranger ×0.8 · Mage ×0.75 · Summoner ×1.15

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Frostbite** (`frostbite`) | Any Vigil hit (+1 stack; Nova +2) | 6 s (refreshes) | −15% move speed per stack (max 4). At 4 stacks: FROZEN SOLID 1.5 s (can't move, CAN attack), then stacks clear. | Ice crust grows over the sprite; blue tint; frozen = solid ice block around you. |
| **Long Night** (`long_night`) | Blizzard (phase 2+) | while the storm lasts | Visibility: the screen frosts inward from the edges (view radius ~12 tiles). | Frost crystals creep in from the screen corners. |

| Player effect type | This boss |
|---|---|
| Status | Frostbite (stacking slow → Frozen Solid) · Long Night (vision) |
| Screen | Frost creeping from the edges, white-out snowstorm in phase 2, blue flash on freeze |
| Movement | Cape Gale pushes you 4 t/s; dive landings knock back |
| Resource drain | Body heat: −4 warmth/s (until a temperature meter exists: −1 HP/s while Frozen Solid) |

#### Phases
- **Phase 1 — The Sentry (100%–60%):** Hovers high, circles, and dives along a telegraphed line; Icicle Rain; Cape Gale.
- **Phase 2 — Blizzard (60%–30%):** A snowstorm (Long Night), dives chain ×3, Ice Pillars rise to box you in, Frost Nova.
- **Phase 3 — Last Watch (30%–0%):** Plants its spear as a turret (300 HP) and fights with frozen fists: Glacial Grasp swoops. Core exposed.
- **Enrage — Dawn arrives (18:00) mid-fight, or you leave the Tundra:** 'Dawn Never Comes': the sky stays dark, +50% speed and dive count ×2.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `hover` Hover | Circles above you at ~8 tiles. | — | 1.5 s | 34 (contact) | — | next in phase pattern |
| `spear_dive` Spear Dive | Dives along the locked line at 24 t/s; landing throws a ring of 6 shards (18). | 0.7 s — Rises, a red-blue aim line + spear glint | 0.6 s | 46 | 2.0 s | hover |
| `icicle_rain` Icicle Rain | 8 icicles fall on spots marked on the floor around you. +Frostbite. | 0.8 s — Shoulder spikes glow; floor marks appear 0.6 s before | 1.0 s | 30 | 4.0 s | hover |
| `cape_gale` Cape Gale | Wind pushes you away at 4 t/s for 2.5 s, +1 Frostbite per second. | 0.6 s — Cape flares wide, snow streaks | 2.5 s | 0 | 6.0 s | hover |
| `frost_nova` Frost Nova | 7-tile ring from the core. +2 Frostbite. | 1.0 s — Chest crack glows bright blue | 0.4 s | 34 | 6.0 s | hover |
| `triple_dive` Triple Dive *(P2+)* | Three Spear Dives chained 0.4 s apart, re-aimed each time. | 0.7 s — Three aim lines flicker in sequence | 2.4 s | 46 | 7.0 s | hover |
| `ice_pillars` Ice Pillars *(P2+)* | 4 pillars burst up around you (26) and stay 5 s as walls. | 1.0 s — Cracks spread on the floor | 0.5 s | 26 | 8.0 s | hover |
| `spear_turret` Spear Turret *(P3+)* | Plants the spear (300 HP): it fires a shard at you every 1.0 s until broken. | 0.8 s — Spear raised, slammed into the ground | 0.5 s | 22 | — | glacial_grasp |
| `glacial_grasp` Glacial Grasp *(P3+)* | Swoops at you with open fists; a catch = Frozen Solid 1.5 s + 30. | 0.6 s — Fists frost over, it pulls back | 0.8 s | 30 | 3.0 s | hover |

**Pattern loop (deterministic, never random per tick):** Phase 1: spear_dive → hover → icicle_rain → spear_dive → cape_gale → frost_nova → (repeat) · Phase 2: triple_dive → ice_pillars → icicle_rain → frost_nova → spear_dive → cape_gale → (repeat) · Phase 3: spear_turret → glacial_grasp → icicle_rain → triple_dive → frost_nova → glacial_grasp → ice_pillars → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Pale moonlit blue (0.45, 0.55, 0.75) — the sky darkens when it arrives |
| Boss light | Blue core light radius 4 tiles; the aim line is lit; the spear glows |
| Flashes | Blue-white flash when you freeze; lightning-white flash on dive impact |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Vigil Without Dawn** (`boss_07_frozen_vigil_without_dawn.ogg`) |
| Mood | Cold, relentless, grieving duty |
| Tempo | 146 BPM |
| Key / mode | B minor |
| Time signature | 4/4 |
| Primary instruments | Tremolo strings, Solo violin, French horns, Ice Rain bells, Snare (military), Contrabass & timpani |
| What it evokes | A sentinel's march in a blizzard — the solo violin is the oath it can't stop keeping. |
| Reference | Dark Souls III — 'Dancer of the Boreal Valley' meets Celeste — 'Reach for the Summit' |
| Duration | 80 bars ≈ 2:11 loop |
| Loop point | bar 80 → bar 1 |
| Entrance stinger | Wind cuts out, a solo violin high B, horns enter on a cold chord, snare roll — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Frozen Oath | Armored cry through ice + wind howl (1.8 s) | `sfx/frozen_vigil/roar.ogg` |
| hurt | Ice Crack | Ice cracking + armor ping (0.3 s) | `sfx/frozen_vigil/hurt.ogg` |
| melee | Spear Dive | Falling whistle into a shattering impact (0.8 s) | `sfx/frozen_vigil/melee.ogg` |
| projectile | Icicle | Icicle whistle + shatter (0.5 s) | `sfx/frozen_vigil/projectile.ogg` |
| spell | Frost Nova | Charging crystalline hum into a burst (1.2 s) | `sfx/frozen_vigil/spell.ogg` |
| aoe | Blizzard Gale | Roaring gust with ice grit (2.5 s) | `sfx/frozen_vigil/aoe.ogg` |
| phase | Last Watch | Spear driven into ice, deep crack (1.6 s) | `sfx/frozen_vigil/phase.ogg` |
| death | Thaw | Ice cracks apart, armor falls, a long sigh of wind, dripping (4.0 s) | `sfx/frozen_vigil/death.ogg` |
| ambient | Still Snow | Muffled wind, creaking ice (loop 8 s) | `sfx/frozen_vigil/ambient.ogg` |
| summon_item | Candle Set | Soft crunch in snow, the wind stops (summon item use) | `sfx/frozen_vigil/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Halt. You are not the ones I wait for." |
| Taunts (every 9–14 s) | "Two hundred winters. You are not worth one." / "Your warmth offends the watch." / "Freeze, and be still, like the rest." / "Kneel in the snow." |
| When it hits you | "Colder." / "Stillness suits you." |
| You drop below 30% HP | "Your breath is slowing. Good." |
| Phase changes | "The storm keeps the watch with me." / "Then I will hold the line with my hands." |
| Enrage | "Dawn never comes here." |
| You die | "Still. Finally still. Like them." |
| It dies | "...did they... come back...? ...no... no..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `unmelting_core` — Unmelting Core | key | The Vigil's core, still freezing to the touch. Crystal ore wakes (tier 4). |
| Coins | currency | 30 silver – 50 silver (3000–5000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `frozen_vigil_warrior_wpn` | Warrior | halberd | Vigil Spear | 60 | Hold attack to charge a lunge (dashes 6 tiles, 1.5× damage). | `icebound_guisarme` |
| `frozen_vigil_mage_wpn` | Mage | wand | Winter Core Wand | 44 | Bolts apply Frostbite to enemies · 10 mana. | `frost_baton` |
| `frozen_vigil_ranger_wpn` | Ranger | crossbow | Sentinel's Arbalest | 56 | Bolts pierce 3 enemies and leave an ice spike (12). | `hoarfrost_arbalest` |
| `frozen_vigil_summoner_wpn` | Summoner | staff | Eye of the Long Watch | 30 | Summons a frost eye that slows what it looks at. | `winter_eye_staff` |

**Armor drop (15% chance — one random piece)** — set: *Rimeguard*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `rimeguard_helm` — Vigil Helm | head | 10 | Stand Watch: +12% damage and knockback immunity while not moving. |
| `rimeguard_plate` — Rimeguard Plate | body | 12 | ″ |
| `rimeguard_greaves` — Snowtread Greaves | legs | 9 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `ember_in_a_jar` — Ember in a Jar | Immune to Frostbite and freeze; you stay warm in any biome. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `frozen_vigil_pet` — Little Watcher | Follows you; when you stop it stands sentry and its core lights the area (+2 light). | A doll-sized ice knight with a toothpick spear. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `frozen_vigil_mount` — Steed of the Long Watch | 2.2× walk | Freezes water it walks on (walk on water) | 'Frozen Bridle' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `cape_of_the_watch` — Cape of the Long Watch | A tattered ice cape. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `rime_plate` — Rime Plate | 6–12 | Tier-3/4 armor (Rimeguard) |
| `unmelting_ice` — Unmelting Ice | 1–3 | Tier-4 weapons; First Visitor summon |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Crystal ore (depth 250–550) wakes and can be mined (gold pickaxe or better) |
| New crafting station | Frost Kiln (crystal smelting) |
| New area access | The Frozen Well: an ice shaft in the Tundra drops straight to the Ash Halls (shortcut) |
| New NPC | — (none) |
| World state change | Tundra blizzards calm; the Vigil's crater becomes a respawn shrine |
| New recipes | Crystal gear, Rimeguard, Ember Toll |
| New ability | Wall cling + wall jump |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Hovering bob, cape ripples, core glints |
| Move | 6 | Flight glide with cape trail |
| Telegraph | 2 | Rise + spear aim |
| Attack A — Spear Dive | 4 | Aim → dive → impact → rise |
| Attack B — Frost Nova | 4 | Core glow → burst → ring → settle |
| Attack C — Cape Gale | 4 | Cape spreads → gust ×2 → fold |
| Cast — Icicle Rain / Ice Pillars | 6 | Spikes launch / pillars rise |
| Glacial Grasp | 4 | Fists frost → swoop → clamp → release |
| Hurt | 2 | Ice chips fly |
| Phase transition | 3 | Plants spear, core cracks wider |
| Death | 8 | Kneels in the snow, ice cracks, melts into the cape |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A fast, aerial duel where you read lines in the sky and punish landings — then a blizzard takes your sight and it gets personal. Winning feels like ending someone's endless shift: sad, quiet, the snow starts falling again.

<a id="boss-drowned-choir"></a>
---

### 8. The Drowned Choir-Below
*Hymns Under Pressure*

Reference art: `boss_08_drowned_choir_below.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `drowned_choir` |
| Biome + depth band | Deep water (flooded cathedral) — ~600 below the surface (a flooded Well-chapel, band 540–660) |
| Progression tier | 4 (gear tier 4) · main boss, story slot 8 of 10 |
| Order in progression | Before: The Mouth's Keeper (#4) · After: The First Visitor (#9) |
| Fighting archetype | Caster |
| Fight method | **Swimming** — Water-bound: it drifts and swims inside a flooded chamber (only spawns in a water arena; the summon floods one if needed). |
| Movement speed | 6 swim tiles/s |
| Sprite size | 192 × 128 world px (player is 28 × 44) |
| Counters / weak to | Counters **Warrior, Ranger** · weak to **Mage, Summoner** |
| Why | Water drag: melee swings are 30% slower underwater and arrows lose half their speed (warrior ×0.8, ranger ×0.8). Spells don't care about water (mage ×1.2) and minions swim fine (summoner ×1.2). Mirror of The Choir's counters. |

**Lore hook.** The Choir up in the crystals is only the voices of Esmer. Their bodies were lowered into a Well-chapel as an offering, singing, so the hum would stop. The water came up and they kept singing. Coral grew through the organ they were chained to; bones became its frame. They are the Choir's other half, and they want company in the hymn.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Organ pipes with singing faces | Pipe Sequence: each face fires a note in melody order; Screaming Sweep from the central face. |
| Coral branches | Coral Growth: coral spikes sprout from floor and walls. |
| Bat-like coral wings | Wing Current: a fold of the wings sends a current through the water. |
| Ribcage of bones | Ribcage Close: snaps shut on you if you hug it. |
| Tattered blue cloth & water swirls | Whirlpool and Hymn Pressure waves. |
| Water dripping from cracked pipes | Telegraphs which pipe is about to fire. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `waterlogged_psalter` — Waterlogged Psalter |
| Recipe | 1 Tome of the Wells + 10 Obsidian Bar + 5 Raw Fish + 3 Cloth @ Anvil |
| Where it's used | Fully underwater in a flooded chamber at depth 540–660 (it floods a 40×20 chamber if you're in an air pocket) |
| Time of day | Any |
| What happens | You open the book underwater; the pages sing. The water pressure drops, your ears pop, and an organ rises out of the dark below playing a slow chord, faces opening their mouths one by one (3.5 s). Title card: 'THE DROWNED CHOIR-BELOW — Hymns Under Pressure'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Defeat The Choir |
| Condition 2 | Spend 120 s fully underwater below depth 500 |
| Condition 3 | Carry the Silent Note while underwater at depth 540–660 |
| Trigger once all are met | The Silent Note starts singing on its own; the organ rises beneath you. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling (placed underwater) |
| Cost | 40% of current HP + 10 Raw Fish |
| Where | Underwater only |
| Depth | 540–660 |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 63 characters):
`The water pressure drops. Something is singing up from below...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 11,000 | Tier 4 target |
| Defense | 26 | Organ hull |
| Contact damage | 44 | Touching the organ or ribs |
| Melee damage | — | — (Ribcage Close 60) |
| Ranged damage | 38 | Note projectile |
| Magic damage | 48 | Hymn Pressure (+2 Pressure) |
| Summon damage | 28 | Drowned Chorister contact |
| Knockback resist | 1.00 | Immune |
| Move speed | 6 tiles/s | Swim |
| Attack speed | 1 attacks/s | ~1 attack / 1 s |
| Sight range | 52 tiles | Whole chamber |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×0.8 · Ranger ×0.8 · Mage ×1.2 · Summoner ×1.2

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Pressure** (`pressure`) | Hymn Pressure, notes (+1), Whirlpool center | 10 s (stacks to 5) | Each stack: −8% jump/swim height and +5% damage taken. | Bubbles stream from the player; the screen darkens and muffles per stack. |
| **Waterlogged** (`waterlogged`) | Any hit while underwater | 5 s | Breath drains 2× faster; out of breath = 10% max HP per second. | Blue tint, bubble meter flickers, audio low-pass. |

| Player effect type | This boss |
|---|---|
| Status | Pressure (stacking −jump +damage taken) · Waterlogged (breath drain) |
| Screen | Underwater wobble shader + darkening per Pressure stack; the whole mix goes muffled (low-pass) |
| Movement | Wing Current pushes 4 t/s; Whirlpool pulls 3 t/s |
| Resource drain | Breath (until a breath meter exists: −2 HP/s while Waterlogged) |

#### Phases
- **Phase 1 — Introit (100%–65%):** Hangs at the back of the chapel: Pipe Sequences (notes fired in melody order), Hymn Pressure, Coral Growth, Wing Current.
- **Phase 2 — Requiem (65%–30%):** Swims around the chamber, adds Whirlpool and Drowned Choristers who buff it while they sing.
- **Phase 3 — Dies Irae (30%–0%):** All pipes scream: Screaming Sweep beam, Ribcage Close when you're close, the water level rises and air pockets shrink.
- **Enrage — You leave the water / the chamber for 5 s:** 'The Hymn Rises': it sings the water up after you — the whole arena floods, +50% damage.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `drift` Drift | Swims slowly to a new spot in the chamber. | — | 2.0 s | 44 (contact) | — | next in phase pattern |
| `pipe_sequence` Pipe Sequence | Pipes light in melody order (0.2 s each), then fire notes in the same order at 10 t/s. | 1.2 s — Pipe faces light up one by one | 1.4 s | 38 | 3.0 s | drift |
| `hymn_pressure` Hymn Pressure | 12-tile pressure wave. +2 Pressure unless you're inside an air bubble. | 1.2 s — Low organ swell, screen darkens | 0.5 s | 48 | 6.0 s | drift |
| `coral_growth` Coral Growth | Coral spikes sprout at 4 marked spots and stay 6 s as obstacles. | 0.8 s — Pink coral buds glow on floor/walls | 0.5 s | 32 | 6.0 s | drift |
| `wing_current` Wing Current | Pushes you toward the pipes at 4 t/s for 2.5 s. | 0.6 s — Wings fold, sand stirs | 2.5 s | 0 | 7.0 s | pipe_sequence |
| `whirlpool` Whirlpool *(P2+)* | 4 s pull to the chamber center (3 t/s); 12 per 0.5 s at the center. | 1.0 s — Water spirals, debris circles | 4.0 s | 12 | 9.0 s | drift |
| `chorister_summon` Drowned Choristers *(P2+)* | 2 choristers (120 HP, 28 contact) rise; each one singing gives it +10% damage. Max 4. | 1.0 s — Two faces leave the pipes | 0.8 s | 28 | 12.0 s | drift |
| `screaming_sweep` Screaming Sweep *(P3+)* | The central face screams: a beam sweeps 120° over 2.5 s (ticks every 0.25 s). | 1.5 s — Central face opens wide, water boils | 2.5 s | 20 | 8.0 s | drift |
| `ribcage_close` Ribcage Close *(P3+)* | If you're within 3 tiles: the ribs snap shut. | 1.0 s — Ribs creak open wider | 0.4 s | 60 | 5.0 s | drift |

**Pattern loop (deterministic, never random per tick):** Phase 1: pipe_sequence → drift → hymn_pressure → coral_growth → wing_current → (repeat) · Phase 2: whirlpool → pipe_sequence → chorister_summon → hymn_pressure → coral_growth → wing_current → (repeat) · Phase 3: screaming_sweep → pipe_sequence → ribcage_close → whirlpool → hymn_pressure → chorister_summon → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Deep underwater blue-black (0.20, 0.30, 0.42) with caustic shimmer |
| Boss light | Cold blue glow inside the ribcage (radius 6 tiles); each pipe face lights as it sings |
| Flashes | Dark pulse (screen dims) on Hymn Pressure; pale flash on Screaming Sweep |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Hymns Under Pressure** (`boss_08_drowned_choir_hymns_under_pressure.ogg`) |
| Mood | Crushing, mournful, enormous |
| Tempo | 60 BPM |
| Key / mode | C♯ Phrygian |
| Time signature | 9/8 |
| Primary instruments | Drowned reed organ (low-passed), Choir oohs bent downward, Bottle-blow flutes, Low tremolo strings, Whale-song synth, Seashore swell |
| What it evokes | A church service heard from the bottom of the sea — slow, swaying, pressing on your ears. |
| Reference | Bloodborne — 'Orphan of Kos' meets BioShock — 'Welcome to Rapture' |
| Duration | 40 bars ≈ 2:00 loop |
| Loop point | bar 40 → bar 1 |
| Entrance stinger | Pressure drop (low thump), organ cluster rising from silence, voices bend down a semitone — 5 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Drowned Chord | Organ cluster + choir scream under water (2.2 s) | `sfx/drowned_choir/roar.ogg` |
| hurt | Pipe Crack | Hollow pipe clonk + bubbles (0.3 s) | `sfx/drowned_choir/hurt.ogg` |
| projectile | Sung Note | Pitched underwater note whoosh (0.5 s) | `sfx/drowned_choir/projectile.ogg` |
| spell | Hymn Pressure | Sub-bass swell + ear-pop (1.4 s) | `sfx/drowned_choir/spell.ogg` |
| summon | Chorister Rises | Bubbling moan rising (1.0 s) | `sfx/drowned_choir/summon.ogg` |
| aoe | Whirlpool | Swirling water roar (2.0 s) | `sfx/drowned_choir/aoe.ogg` |
| phase | Dies Irae | All pipes scream at once (2.0 s) | `sfx/drowned_choir/phase.ogg` |
| death | Amen | A final plagal 'amen' chord dissolving into bubbles (4.5 s) | `sfx/drowned_choir/death.ogg` |
| ambient | Flooded Chapel | Deep water hum, distant whale-like singing (loop 10 s) | `sfx/drowned_choir/ambient.ogg` |
| summon_item | Psalter Opens | Wet pages + a sung note underwater (summon item use) | `sfx/drowned_choir/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Come down, come down, where the singing never stops." |
| Taunts (every 9–14 s) | "Breathe for us. We forgot how." / "Your lungs are so loud." / "Sink. Sink. Join the hymn." / "They threw us down to quiet the Wells. Who will they throw down for you?" |
| When it hits you | "Deeper." / "Hold your breath, little voice." |
| You drop below 30% HP | "Almost in tune with us." |
| Phase changes | "Requiem for the dry one." / "Dies irae. Dies illa." |
| Enrage | "The water follows the hymn." |
| You die | "...and one more voice joins in..." |
| It dies | "...sister... above... we're done singing..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `drowned_hymnal` — Drowned Hymnal | key | Grants Gills (breathe underwater) and wakes emberite ore in the drained vents. |
| Coins | currency | 50 silver – 80 silver (5000–8000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `drowned_choir_warrior_wpn` | Warrior | mace | Reef Requiem | 88 | No water drag; hits ring a note that deals 20% splash. | `reef_bludgeon` |
| `drowned_choir_mage_wpn` | Mage | staff | Kraken's Hymn | 64 | Notes bounce off walls twice · 14 mana. | `kraken_crook` |
| `drowned_choir_ranger_wpn` | Ranger | greatbow | Coral Siegebow | 82 | Arrows split into 3 coral shards on hit. | `tide_siegebow` |
| `drowned_choir_summoner_wpn` | Summoner | staff | Chorister's Roost | 44 | Summons drowned choir-bats; they sing (+5% minion damage each). | `tide_roost_staff` |

**Armor drop (15% chance — one random piece)** — set: *Abyssal Vestments*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `abyssal_mitre` — Drowned Mitre | head | 13 | Deep Choir: breathe underwater and +15% damage while submerged. |
| `abyssal_robe` — Hymn-Robe | body | 15 | ″ |
| `abyssal_greaves` — Coral Greaves | legs | 12 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `ear_of_the_deep` — Ear of the Deep | Immune to Pressure; breath lasts 2×. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `drowned_choir_pet` — Little Pipe | Floats beside you humming; lights water around you (radius 4). | One tiny organ pipe with a sleepy singing face. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `drowned_choir_mount` — Ribcage Ray | 2.5× in water, 1.2× on land | Breathes for you while mounted | 'Bone Whistle' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `chorister_robe` — Drowned Chorister's Robe | A tattered blue choir robe that drips. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `sunken_pipe` — Sunken Pipe | 6–12 | Tier-4/5 armor (Abyssal Vestments) |
| `hymn_essence` — Hymn Essence | 1–3 | Tier-5 weapons; First Visitor summon |
| `coral_bone` — Coral Bone | 3–6 | Coral recipes |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Emberite ore (depth 700–950): the drained water crusts it in the lower vents — now mineable |
| New crafting station | Abyssal Anvil (emberite + coral) |
| New area access | Deep water access: the flooded Well-shaft drains → the way down to the First Visitor's hollow (depth ~880) |
| New NPC | — (none) |
| World state change | The Wells' hum drops a semitone (music in deep biomes shifts) |
| New recipes | Emberite gear, Abyssal Vestments, Blank Compass |
| New ability | Gills: breathe underwater indefinitely, swim 1.5× faster |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Pipes breathe, faces murmur, cloth drifts |
| Move | 6 | Swim sway with wings beating |
| Telegraph | 2 | Faces light / wings fold |
| Attack A — Pipe Sequence | 4 | Faces open in sequence ×4 |
| Attack B — Hymn Pressure | 4 | Swell → pulse → ripple → settle |
| Attack C — Wing Current | 4 | Fold → sweep ×2 → spread |
| Cast / summon — Choristers / Whirlpool | 6 | Faces detach and swim out / water spirals |
| Screaming Sweep | 4 | Central mouth opens → scream ×2 → close |
| Hurt | 2 | Pipes clonk, bubbles |
| Phase transition | 3 | All mouths open, water darkens |
| Death | 8 | Faces close one by one, coral crumbles, it sinks into the dark |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A slow, heavy underwater mass where the music IS the attack pattern — you learn its melody to dodge it. Winning feels like surfacing: the muffled world snaps back into sound and you can breathe again.

<a id="boss-first-visitor"></a>
---

### 9. The First Visitor
*Someone Was Here Before You*

Reference art: `boss_09_first_visitor.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `first_visitor` |
| Biome + depth band | The Hollow (deepest optional) — ~880 below the surface (the Hollow above the Mouth, band 840–900) |
| Progression tier | 5 (gear tier 5) · main boss, story slot 9 of 10 |
| Order in progression | Before: The Drowned Choir-Below (#8) · After: The Mouth (#10) |
| Fighting archetype | Duelist (mirrors your class) |
| Fight method | **Hybrid — flying** — Hovers and blinks around the Hollow; its combat style copies the counter to YOUR class each phase (melee → ranged → magic → summon), then cycles. |
| Movement speed | 10 flight · blink 8 tiles tiles/s |
| Sprite size | 80 × 120 world px (player is 28 × 44) |
| Counters / weak to | Counters **Warrior, Ranger, Mage, Summoner** · weak to **— (mirror)** |
| Why | Mirror: at each phase start it reads the class of the weapon in your hand and fights as that class's counter — vs Warrior it kites as a Ranger, vs Ranger it swarms you as a Summoner, vs Mage it rushes you as a Warrior, vs Summoner it nukes minions as a Mage. Your class deals ×0.85; switching class mid-fight resets its read (×1.15 for 20 s). |

**Lore hook.** Long before the nine cities sent their expeditions, someone went down a Well alone and reached the bottom. It came back wrong. On every layer it took a piece of what lived there — Durn's crown, the Keeper's banner, the Rotmother's mushrooms, the Vigil's ice — and wore it. It knows your moves because it has made them all before. It is what you become if you keep digging.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Ring of trophies orbiting it (crowns, swords, banner, helmet, broken blade, stones) | Trophy Throw: each trophy is a different projectile; phase 3 Blade Ring makes them a spinning barrier. |
| Five star-orbs at each set of fingertips | Starfinger: 10 orbs fire in two fans; phase 4 they home. |
| Ribcage (Durn's bones) | Echo: Grave Grasp. |
| Mushrooms in its belly (Rotmother) | Echo: Rot Breath. |
| Lava-cracked arm (Keeper) | Echo: Molten Charge. |
| Ice-crusted foot (Vigil) | Echo: Spear Dive (stomp version). |
| The void ring itself | Arrival: it becomes a portal that inhales. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `blank_compass` — Blank Compass |
| Recipe | 1 Surveyor's Compass + 1 each: Kingsdust, Resonant Essence, Heartcap Essence, Unmelting Ice, Core Ember, Hymn Essence @ Abyssal Anvil |
| Where it's used | In the Hollow (depth 840–900) |
| Time of day | Any |
| What happens | The compass needle spins and points at you. The ring of trophies fades in around an empty space; a figure steps out of it, head tilted, and copies your idle pose exactly (3 s). Title card: 'THE FIRST VISITOR — Someone Was Here Before You'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Defeat The Buried King, The Choir, The Rotmother, The Frozen Vigil, The Mouth's Keeper and The Drowned Choir-Below |
| Condition 2 | Die 3 times below depth 800 |
| Condition 3 | Return to the Hollow where you last died |
| Trigger once all are met | Your own last death marker stands up and walks toward you. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 50% of current HP + one boss trophy (any progression key) |
| Where | Below depth 800 |
| Depth | 800–900 |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 58 characters):
`Reality folds at the edges. Someone was here before you...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 13,000 | Tier 5 target |
| Defense | 30 | Void skin |
| Contact damage | 50 | Touching the body |
| Melee damage | 58 | Mirror Strike (warrior mode) |
| Ranged damage | 44 | Mirror Strike (ranger mode) / trophies 38–44 |
| Magic damage | 54 | Mirror Strike (mage mode) / Starfinger 30 |
| Summon damage | 30 | Void wisps (summoner mode) |
| Knockback resist | 1.00 | Immune |
| Move speed | 10 tiles/s | Blinks 8 tiles |
| Attack speed | 1.1 attacks/s | ~1 attack / 0.9 s |
| Sight range | 64 tiles | The whole Hollow |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1 · Ranger ×1 · Mage ×1 · Summoner ×1

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Forgotten Slot** (`forgotten_slot`) | Mirror Strike hits | 8 s | The hotbar slot you used most this fight is sealed — you can't select it. | The slot greys out with a void crack; a whisper of your own footsteps. |
| **Hollowing** (`hollowing`) | Any hit | rest of the fight | −10 max HP per hit (max −60); restored when the fight ends. | Your heart icons crack. |
| **Mirror Mark** (`mirror_mark`) | Place Swap | until its next hit (max 6 s) | Its next attack deals +25% to you. | A star-shaped mark over your head. |

| Player effect type | This boss |
|---|---|
| Status | Forgotten Slot (hotbar seal) · Hollowing (max-HP drain) · Mirror Mark |
| Screen | Color-inversion flash on Place Swap; a star-field overlay grows each phase; whispers in the mix |
| Movement | Place Swap teleports you to where it stood; Arrival inhales you |
| Resource drain | Max HP (Hollowing) |

#### Phases
- **Phase 1 — Visitor (100%–75%):** Fights as the counter to your class (Mirror Strike) + Trophy Throw + Starfinger.
- **Phase 2 — Collector (75%–50%):** Adds Echoes: one previous boss's signature every 6 s, in order (Grave Grasp → Halo Pulse → Rot Breath → Molten Charge → Spear Dive).
- **Phase 3 — Mirror (50%–20%):** Switches counter-class every 25 s regardless of what you hold; Blade Ring barrier; Place Swap.
- **Phase 4 — Arrival (20%–0%):** Its ring tears open: Arrival inhales, star-orbs home, it whispers your own recent actions back to you.
- **Enrage — You leave the Hollow, or use the same weapon for 60 s straight:** 'I know this one': immune to that weapon for 10 s (leaving the Hollow: it follows and Arrival triggers immediately).

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `drift` Drift | Keeps the distance its current class wants (warrior 2, ranger 12, mage 9, summoner 10 tiles). | — | 1.2 s | 50 (contact) | — | next in phase pattern |
| `mirror_strike` Mirror Strike | Class attack: warrior = blink-slash (58); ranger = 3-arrow spread (44); mage = void orb that bursts (54); summoner = 2 void wisps (30). Forgotten Slot on hit. | 0.6 s — Its body flashes the class color (red/green/blue/violet) | 0.6 s | 54 (58 / 44 / 54 / 30 by mode) | 1.5 s | drift |
| `trophy_throw` Trophy Throw | A trophy leaves the ring: sword (fast, straight, 44), helmet (bounces, 40), banner (sweeping wave, 40), crown (boomerang, 38). | 0.6 s — That trophy glows and stops orbiting | 1.0 s | 42 | 3.0 s | drift |
| `starfinger` Starfinger | 10 star-orbs fire in two fans (one per hand). | 0.8 s — Fingertip orbs brighten | 0.6 s | 30 | 4.0 s | drift |
| `echo` Echo *(P2+)* | Casts the next previous-boss signature with its own numbers (Grave Grasp 40, Halo Pulse 44, Rot Breath 12/tick, Molten Charge 50, Spear Dive 52). | 0.8 s — The matching body piece glows (ribs / halo / mushrooms / arm / foot) | 1.5 s | 46 | 6.0 s | drift |
| `place_swap` Place Swap *(P3+)* | Both outlines glow, then you swap places. Mirror Mark. | 0.5 s — Your outline and its outline glow white | 0.1 s | 0 | 8.0 s | mirror_strike |
| `blade_ring` Blade Ring *(P3+)* | The trophies spin around it at 4 tiles for 6 s (contact 36 each). | 0.8 s — Trophies speed up with a rising whine | 6.0 s | 36 | 12.0 s | drift |
| `arrival` Arrival *(P4+)* | Its ring opens into a portal: 2 s inhale (pull 4 t/s), then 10 homing star-orbs. | 1.5 s — Ring rips open, stars swirl inward | 3.0 s | 34 | 10.0 s | drift |

**Pattern loop (deterministic, never random per tick):** Phase 1: mirror_strike → drift → trophy_throw → mirror_strike → starfinger → (repeat) · Phase 2: echo → mirror_strike → trophy_throw → starfinger → mirror_strike → (repeat) · Phase 3: place_swap → blade_ring → echo → mirror_strike → starfinger → trophy_throw → (repeat) · Phase 4: arrival → mirror_strike → echo → place_swap → starfinger → blade_ring → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Near-black with violet star-light (0.25, 0.20, 0.38); the ring of trophies is lit lilac |
| Boss light | Violet point light radius 6 tiles; the class color tints it per mode |
| Flashes | Color-inversion flash on Place Swap; white star flash on Arrival |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Someone Was Here Before You** (`boss_09_first_visitor_someone_was_here.ogg`) |
| Mood | Uncanny, intimate, then overwhelming |
| Tempo | 116 BPM |
| Key / mode | A♭ Lydian ↔ F minor |
| Time signature | 4/4 |
| Primary instruments | Grand piano, Synth strings, Space-voice pad, Electric grand, Reversed cymbals, Fantasia pad |
| What it evokes | A piano that keeps quoting the songs of every boss you've killed, slightly wrong, as if remembered by someone else. |
| Reference | Hollow Knight — 'Radiance' meets NieR: Automata — 'Weight of the World' (piano) |
| Duration | 64 bars ≈ 2:12 loop |
| Loop point | bar 64 → bar 1 |
| Entrance stinger | A reversed cymbal swells into one piano chord that is the Buried King's motif played backwards — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Your Own Breath | Your footsteps and breathing played back, reversed, into a choir swell (2.0 s) | `sfx/first_visitor/roar.ogg` |
| hurt | Void Crack | Glassy crack with a star-chime (0.3 s) | `sfx/first_visitor/hurt.ogg` |
| melee | Blink-Slash | Teleport whoosh + blade ring (0.5 s) | `sfx/first_visitor/melee.ogg` |
| projectile | Trophy Whirl | Metal spinning with a whistle (0.5 s) | `sfx/first_visitor/projectile.ogg` |
| spell | Starfinger | Ten bright chimes in a fan (0.8 s) | `sfx/first_visitor/spell.ogg` |
| summon | Void Wisps | Two breathy whispers (0.8 s) | `sfx/first_visitor/summon.ogg` |
| aoe | Arrival Inhale | Huge reverse whoosh + low rumble (2.5 s) | `sfx/first_visitor/aoe.ogg` |
| phase | Mirror Turn | Mirror shatter played backwards (1.6 s) | `sfx/first_visitor/phase.ogg` |
| death | It Goes Home | Trophies clatter to the floor one by one, the ring closes with a sigh (4.0 s) | `sfx/first_visitor/death.ogg` |
| ambient | The Hollow | Distant echoes of every biome's ambience, faint (loop 10 s) | `sfx/first_visitor/ambient.ogg` |
| summon_item | Compass Spins | Needle spin + a chime (summon item use) | `sfx/first_visitor/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Oh. You came down too. I came down first." |
| Taunts (every 9–14 s) | "I know that swing. I invented that swing." / "You think you're the first? You're the four-hundredth." / "Every layer kept a piece of me. Let me take a piece of you." / "You don't even remember your name, do you? I do." |
| When it hits you | "Forget that one." / "Mine now." |
| You drop below 30% HP | "You're starting to look like me." |
| Phase changes | "Let me show you everyone you killed." / "Let's switch. You be me for a while." / "I'm going home. Come with me." |
| Enrage | "I know this one." |
| You die | "Don't worry. You'll come down again. We always do." |
| It dies | "...go on then... the Mouth is... very... hungry..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `visitors_compass` — Visitor's Compass | key | Points down. Voidstone (vortexium) ore wakes; tier-6 weapons unlock. |
| Coins | currency | 80 silver – 1.2 gold (8000–12000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `first_visitor_warrior_wpn` | Warrior | broadsword | Borrowed Blade | 108 | Every hit echoes for 30% damage 0.5 s later. | `void_broadsword` |
| `first_visitor_mage_wpn` | Mage | tome | Starfinger Codex | 82 | Channels 5 star-orbs that home · 16 mana. | `void_codex` |
| `first_visitor_ranger_wpn` | Ranger | rifle | Trophy Repeater | 104 | Shots cycle 5 elements (bone, crystal, spore, fire, frost). | `void_musket` |
| `first_visitor_summoner_wpn` | Summoner | sentry staff | Ring of Trophies | 56 | Summons orbiting trophies that strike nearby enemies. | `void_warden_staff` |

**Armor drop (15% chance — one random piece)** — set: *Visitor's Skin*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `visitor_hood` — Starless Hood | head | 16 | Been Here Before: 10% chance to dodge any hit; after a dodge you blink 4 tiles away. |
| `visitor_wrap` — Constellation Wrap | body | 18 | ″ |
| `visitor_greaves` — Voidwalk Greaves | legs | 15 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `blank_name_tag` — Blank Name Tag | Immune to Forgotten Slot and Hollowing; +10% all damage. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `first_visitor_pet` — Little Visitor | Follows you and copies your idle animation a second late. | A palm-sized void figure with a backpack full of tiny trophies. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `first_visitor_mount` — Void Ring | 3.0× walk | Blink 6 tiles every 3 s | 'Ring Shard' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `constellation_dye` — Constellation Skin | Your body becomes a starfield (dye). |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `void_fragment` — Void Fragment | 8–14 | Tier-5/6 armor (Visitor's Skin) |
| `borrowed_essence` — Borrowed Essence | 2–4 | Tier-6 weapons |
| `trophy_shard` — Trophy Shard | 1 | Rematch tokens for earlier bosses |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | Voidstone / vortexium ore (depth 900+) wakes and can be mined |
| New crafting station | Void Anvil (vortexium, tier-6 weapons) |
| New area access | The last seal above the Mouth opens: the shaft to the bottom of the world |
| New NPC | — (the Chronicler finishes the true history) |
| World state change | Stars appear in the underground backgrounds of the Mouth band |
| New recipes | Tier-6 weapons for all four classes, Visitor's Skin, Wellbreaker Seal |
| New ability | Blink (6-tile teleport toward the cursor, 4 s cooldown) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Copies your idle; trophies orbit, stars twinkle |
| Move | 6 | Glide with star-trail |
| Telegraph | 2 | Body flashes class color |
| Attack A — Mirror Strike | 4 | Class pose → strike → follow-through → reset |
| Attack B — Trophy Throw | 4 | Trophy stops → pulls → throws → ring refills |
| Attack C — Starfinger | 4 | Hands open → orbs flare → fire → close |
| Cast — Echo / Arrival | 6 | Body piece glows / ring tears open and inhales |
| Place Swap | 3 | Outline glow → invert → swap |
| Hurt | 2 | Void cracks, stars spill |
| Phase transition | 3 | Head tilts, copies a new class pose |
| Death | 8 | Trophies fall away, body empties into stars, ring closes |
| **Total frames** | **46** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A fight against your own playstyle: it punishes whatever you lean on and forces you to change. Winning feels unsettling and huge — you beat the one who came first, and now YOU are the one who got furthest.

<a id="boss-the-mouth"></a>
---

### 10. The Mouth
*The Bottom of the World*

Reference art: `boss_10_mouth.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `the_mouth` |
| Biome + depth band | The Mouth — The floor of the world (nominal depth 1024 = bedrock floor, band 900+) |
| Progression tier | Final (gear tier 6) · main boss, story slot 10 of 10 |
| Order in progression | Before: The First Visitor (#9) · After: — (ending: Seal or Descend → New Game+) |
| Fighting archetype | Summoner (with everything) |
| Fight method | **Stationary** — Rooted: a spiral maw between two Watcher pillars. It never moves; its rune stones, tendrils, Watchers and spawn do. |
| Movement speed | 0 (rooted) · rune stones orbit at 6 t/s tiles/s |
| Sprite size | 400 × 224 world px (player is 28 × 44) |
| Counters / weak to | Counters **Warrior, Ranger, Mage, Summoner** · weak to **— (mirror)** |
| Why | Story boss — each phase takes something from a class: Inhale swallows projectiles (ranged/magic), tendrils snatch minions (summoner), rune walls block melee approaches (warrior). No class multiplier; instead, parrying a thrown rune stone back (any melee hit on it) deals 300 to the core. |

**Lore hook.** The Wells were never holes. They were throats, and this is the mouth they all lead to. Two hundred years ago it closed — that was the Silence. Now it hums again and pulls at everything above. It speaks with every voice it has eaten: the King's, the Choir's, the Mother's, the Keeper's. Beat it and you choose: seal it forever, or step inside.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Floating rune stones (cyan glyphs) | Rune Hurl: a stone stops orbiting and is thrown (melee can bat it back for 300). Rune Wall and The Quiet use them too. |
| Two Watcher pillars with starry eye-rifts | Watcher Beam: each pillar's eye opens and fires; destroy both (2,000 HP each) to unshield the core. |
| Dark tendrils hanging under the maw | Tendril Slam and minion snatching. |
| The spiral vortex | Inhale: the spiral spins faster and pulls everything in. |
| Tiny violet motes | Void Spawn: motes condense into minions. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `wellbreaker_seal` — Wellbreaker Seal |
| Recipe | The 9 city sigils (Aldren, Brisk, Corvel, Durn, Esmer, Fenn, Galt, Hesk, Ister) + 10 Vortexium Bar + 1 Well Key @ Void Anvil |
| Where it's used | At the bottom of the world (bedrock floor), in the Mouth band |
| Time of day | Any |
| What happens | Everything goes silent — music and ambience cut. One sustained note fades in. The darkness ahead turns out to be a spiral, and it starts turning. The two Watchers open their eyes (5 s). Title card: 'THE MOUTH — The Bottom of the World'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Defeat The First Visitor |
| Condition 2 | Collect all 9 city sigils |
| Condition 3 | Stand on the bedrock floor of the Mouth band for 60 s without attacking |
| Trigger once all are met | The hum stops. The Mouth opens in front of you. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 50% of current HP + 1 Well Key (consumed) |
| Where | Mouth band only |
| Depth | 900+ |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 63 characters):
`The world has been very quiet. It is about to stop being quiet.`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 20,000 | Core; + 2 Watchers × 2,000 |
| Defense | 34 | 40 while shielded (Watchers alive): core takes 10% |
| Contact damage | 60 | Touching the maw (+Unmade) |
| Melee damage | 64 | Tendril Slam |
| Ranged damage | 52 | Rune stone (shatters into 4 × 20) |
| Magic damage | 70 | Watcher Beam ticks 18 ×4/s |
| Summon damage | 34 | Void spawn contact; boss shades |
| Knockback resist | 1.00 | Immovable |
| Move speed | 0 tiles/s | Rooted |
| Attack speed | 1.2 attacks/s | ~1.2 attacks/s across all parts |
| Sight range | 80 tiles | Arena-wide |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1 · Ranger ×1 · Mage ×1 · Summoner ×1

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Unmade** (`unmade`) | Touching the maw / Inhale / 'Unmaking' cast every 20 s in phase 4 | 12 s countdown | Doom: when the countdown ends you die — unless you heal 30% of max HP or shatter a rune stone first. | Your sprite pixelates and drifts away in violet squares; a countdown over your head. |
| **The Pull** (`the_pull`) | Always, in the arena | while in the arena | Gravity toward the maw: 1 t/s (phase 1) → 1.5 → 2 → 2.5. | Particles stream past you into the spiral. |

| Player effect type | This boss |
|---|---|
| Status | Unmade (Doom) · The Pull (constant gravity toward the maw) |
| Screen | Violet vignette, gravitational lensing ripple around the maw, stars; phase 4 lights out except the stones |
| Movement | Permanent pull, Inhale (4 t/s) |
| Resource drain | Stress / sanity rises 5/s (when the stress meter exists); until then mana regen −50% |

#### Phases
- **Phase 1 — The Hum (100%–70%):** Watchers fire beams and rune stones are hurled. The core is shielded (takes 10%) until BOTH Watchers are destroyed.
- **Phase 2 — The Inhale (70%–40%):** The maw opens: Inhale every 10 s, Tendril Slams, Void Spawn, Rune Walls.
- **Phase 3 — The Echo (40%–15%):** It speaks with stolen voices and summons boss shades one at a time (Buried King, Choir shard, Keeper; 600 HP each). Watchers regrow.
- **Phase 4 — The Quiet Ends (15%–0%):** Music cuts to one sustained note. Lights out except the rune stones. Unmaking every 20 s; The Quiet barrage.
- **Enrage — The fight passes 12:00:** 'The Mouth closes': the arena walls close in by 1 tile every 10 s.
- **Special rule:** On death: the ending choice (Seal / Descend) → New Game+.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `hum` Hum | Rune stones orbit; The Pull is on. | — | 2.0 s | 60 (maw contact + Unmade) | — | next in phase pattern |
| `rune_hurl` Rune Hurl | A stone is thrown at 18 t/s and shatters into 4 fragments (20). Hit it with melee to bat it back into the core (300). | 0.6 s — One stone's rune flares cyan and stops orbiting | 0.5 s | 52 | 1.5 s | hum |
| `watcher_beam` Watcher Beam | A Watcher's eye opens and fires a beam along its locked aim line for 1.2 s (ticks every 0.25 s). | 1.0 s — Eye rift opens, thin aim line | 1.2 s | 18 (per 0.25 s tick) | 3.0 s | hum |
| `rune_wall` Rune Wall *(P2+)* | 6 stones line up into a vertical wall with one gap and sweep across the arena. | 0.8 s — Stones align with a click-chime | 2.0 s | 40 | 8.0 s | hum |
| `inhale` Inhale *(P2+)* | 3 s of 4 t/s pull to the maw. Touching it: 120 + Unmade. Your projectiles are swallowed. | 1.5 s — Spiral spins faster, deep rumble | 3.0 s | 120 | 10.0 s | hum |
| `tendril_slam` Tendril Slam *(P2+)* | Tendrils slam the floor at 3 shadow-marked spots. | 0.8 s — Shadows on the floor | 0.5 s | 64 | 4.0 s | hum |
| `void_spawn` Void Spawn *(P2+)* | 3 void spawns (150 HP, 34 contact) condense from motes. Max 6. | 1.0 s — Violet motes swirl into knots | 0.8 s | 34 | 9.0 s | hum |
| `echo_summon` Echo Summon *(P3+)* | Summons the next boss shade (Buried King → Choir shard → Keeper; 600 HP each) — one at a time. | 1.2 s — A stolen voice speaks a line | 1.0 s | 30 | 20.0 s | hum |
| `the_quiet` The Quiet *(P4+)* | Lights out. The 6 stones fire one after another at 1.2 s intervals; Unmaking cast every 20 s. | 1.0 s — Music cuts to the single note; stones brighten | 7.2 s | 52 | 6.0 s | hum |

**Pattern loop (deterministic, never random per tick):** Phase 1: rune_hurl → watcher_beam → hum → rune_hurl → rune_hurl → watcher_beam → (repeat) · Phase 2: inhale → tendril_slam → rune_hurl → void_spawn → rune_wall → watcher_beam → tendril_slam → (repeat) · Phase 3: echo_summon → rune_hurl → inhale → watcher_beam → tendril_slam → rune_wall → void_spawn → (repeat) · Phase 4: the_quiet → inhale → rune_hurl → tendril_slam → the_quiet → rune_wall → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Near-black with violet accents (0.18, 0.14, 0.28); rune stones are the only cyan lights |
| Boss light | Violet spiral glow radius 10 tiles; Watcher eyes white-blue radius 4; phase 4: all off except the stones |
| Flashes | White flash on each Watcher death; violet pulse on Inhale; the screen fades to black at The Quiet |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **The Quiet Ends** (`boss_10_the_mouth_the_quiet_ends.ogg`) |
| Mood | Apocalyptic, sacred, then utterly still |
| Tempo | 76 BPM |
| Key / mode | F Locrian (F pedal) |
| Time signature | 4/4 (3+3+2 accents) |
| Primary instruments | Full choir, Brass section, Pipe organ, Taiko ensemble, Slow strings, Sine drone on F (the Wells' hum) |
| What it evokes | The hum you've heard since the start of the game, finally revealed as a voice — and everything you've fought singing along with it. |
| Reference | Hollow Knight — 'Radiance' meets Journey — 'Apotheosis' meets Shadow of the Colossus — 'The Opened Way' |
| Duration | 64 bars ≈ 3:22 loop |
| Loop point | bar 64 → bar 1 |
| Entrance stinger | Total silence 1 s, then the single sustained F fades in alone — 5 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | The Hum Speaks | The game-long hum swelling into a vast choir-like breath (3.0 s) | `sfx/the_mouth/roar.ogg` |
| hurt | Core Tremor | Deep sub thud + glass (0.4 s) | `sfx/the_mouth/hurt.ogg` |
| melee | Tendril Slam | Wet heavy impact with a void crackle (0.7 s) | `sfx/the_mouth/melee.ogg` |
| projectile | Rune Hurl | Stone release + rune whine (0.6 s) | `sfx/the_mouth/projectile.ogg` |
| spell | Watcher Beam | Eye opening + high beam drone (1.4 s) | `sfx/the_mouth/spell.ogg` |
| summon | Stolen Voice | A boss's voice line reversed into the hum (1.2 s) | `sfx/the_mouth/summon.ogg` |
| aoe | Inhale | Enormous inward rush + rumble (3.0 s) | `sfx/the_mouth/aoe.ogg` |
| phase | The Quiet | Everything cuts to one note (2.0 s) | `sfx/the_mouth/phase.ogg` |
| death | The Mouth Closes | Spiral slows, a vast exhale, the hum stops forever (6.0 s) | `sfx/the_mouth/death.ogg` |
| ambient | The Bottom | Near silence, a single far tone, motes ticking (loop 12 s) | `sfx/the_mouth/ambient.ogg` |
| summon_item | Seal Broken | Nine sigils chime in sequence (summon item use) | `sfx/the_mouth/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "...there you are..." |
| Taunts (every 9–14 s) | "You dug all this way to be eaten. How polite." / "Every Well was a throat. Every city, a meal." / "Your king. Your choir. Your mother. Your keeper. All mine. All me." / "Little thing. Be quiet now." |
| When it hits you | "Come closer." / "Unmade." |
| You drop below 30% HP | "You taste like the surface." |
| Phase changes | "Open wide." / "Do you recognise them? They recognise you." / "...shhh..." |
| Enrage | "Closing now." |
| You die | "...again. Come down again. We'll wait..." |
| It dies | "...you can close me... or you can stay... choose..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `heart_of_the_vortex` — Heart of the Vortex | key | The ending choice: Seal or Descend. Unlocks New Game+ and the endgame tier. |
| Coins | currency | 2 gold – 3 gold (20000–30000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `the_mouth_warrior_wpn` | Warrior | warhammer | Quietus | 128 | Slams pull enemies 3 tiles in before impact. | `rift_crusher` |
| `the_mouth_mage_wpn` | Mage | horn | Watcher's Eye | 96 | A beam that splits into two Watcher beams · 18 mana. | `rift_conch` |
| `the_mouth_ranger_wpn` | Ranger | launcher | Runestone Sling | 120 | Rune stones shatter into 4 homing fragments. | `starless_rocketeer` |
| `the_mouth_summoner_wpn` | Summoner | whip | Maw Tendril | 70 | Lashes summon a tendril for 3 s at the tip. | `rift_vinewhip` |

**Armor drop (15% chance — one random piece)** — set: *Vortex Regalia*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `vortex_crown` — Crown of the Quiet | head | 20 | The Hum: enemies within 6 tiles are pulled 1 t/s toward you and take +10% damage. |
| `vortex_mantle` — Maw Mantle | body | 24 | ″ |
| `vortex_greaves` — Rune Greaves | legs | 19 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `seal_fragment` — Seal Fragment | Immune to Unmade and every pull effect; +12% all damage. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `the_mouth_pet` — Tiny Vortex | A little spiral that follows you and eats junk drops (auto-trash list). | A fist-sized spiral flanked by two blinking toothpick Watchers. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `the_mouth_mount` — Rune Throne | 2.6× walk | True flight (infinite) | 'Rune Key' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `wellkeeper_mask` — Wellkeeper's Mask | A smooth mask with a spiral where the face should be. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `runestone_fragment` — Runestone Fragment | 10–16 | Endgame armor (Vortex Regalia) |
| `silence_essence` — Silence Essence | 3–5 | Endgame weapons, NG+ upgrades |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | New Game+ ore: 'Well-forged' vortexium variants in every band (NG+) |
| New crafting station | Well-Seal Altar (rematch any boss) |
| New area access | Ending: SEAL (Wells sealed, daylight returns to the surface) or DESCEND (the Mouth's biome spreads in two violet stripes across the world, like a mid-game world change) |
| New NPC | — (ending) |
| World state change | New Game+: enemies +50% HP/damage, every boss gets a 'Remembered' variant with one extra attack |
| New recipes | Vortex Regalia, endgame weapons |
| New ability | Vortex Wings (true flight, 4 s, recharges on the ground) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Spiral turns, Watcher eyes blink, tendrils sway |
| Move (stone orbit) | 6 | Rune stones orbit (separate sprites) |
| Telegraph | 2 | Spiral brightens / eye opens |
| Attack A — Rune Hurl | 4 | Stone stops → glows → launches → orbit refills |
| Attack B — Watcher Beam | 4 | Eye opens → aim → fire → close |
| Attack C — Tendril Slam | 4 | Lift → slam → drag → retract |
| Cast / summon — Void Spawn / Echo | 6 | Motes knot together into a body |
| Inhale | 4 | Spiral spins faster ×4 |
| Hurt | 2 | Spiral ripples |
| Phase transition | 3 | Maw opens / lights go out |
| Death | 8 | Spiral slows, stones fall, Watchers close, the maw shrinks to a point |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A long, sacred, overwhelming finale: the whole arena is the boss, and every phase strips a crutch away until it's just you, the stones and one note. Winning feels like silence you chose — then the hardest decision in the game.

<a id="boss-grinning-trader"></a>
---

### O1. The Grinning Trader
*Everyone Has a Price*

Reference art: `boss_optional_01_grinning_trader.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `grinning_trader` |
| Biome + depth band | Roams (disguised NPC) — Anywhere he walks — he appears as a travelling merchant (surface to depth 500) |
| Progression tier | O1 (fights at gear tier 4) · optional |
| Order in progression | Before: Best after The Rotmother (#3) · After: — (optional) |
| Fighting archetype | Summoner |
| Fight method | **Ground summoner** — Stays back and keeps 8 tiles away; his shadow and his 'past customers' do the fighting. |
| Movement speed | 3.5 sidle (kites) tiles/s |
| Sprite size | 64 × 96 world px (player is 28 × 44) |
| Counters / weak to | Counters **Summoner** · weak to **Warrior, Mage** |
| Why | He 'buys' your minions: every 3 s one minion turns on you for 5 s (summoner ×0.7). Warriors cut through his debtors (×1.15) and magic ignores his coin-shield (×1.15). |

**Lore hook.** Galt was the merchant city. He sold the other eight the rope they lowered their expeditions on, and when the hum started he made a deal with what was at the bottom: a coin for every soul that went down. His mask never stops smiling because his face stopped long ago. He wanders Vael as a friendly trader and keeps very careful books.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Scales with a bone in each pan | Scale Judgement: weighs your HP% against his. |
| Gold coins dropping from his hand | Coin Toss and Coin Rain — coins stay on the floor and pay off Debt if you grab them. |
| Pouch full of skulls | Call Debtors: the skulls rattle and his 'past customers' come to collect. |
| Wagon wheel at his hip | Wheel Roll: thrown and bouncing along the floor. |
| The checkered ghost behind him | The debtors look like this: half-erased past customers. |
| Long cosmic shadow with clawed hands | Shadow Hands (phase 2): the shadow detaches and grabs from the floor. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `counterfeit_coin` — Counterfeit Coin |
| Recipe | 1 Gold Coin + 3 Copper Bar + 1 Skull @ Anvil |
| Where it's used | Hand it to the Trader NPC when he visits (talk → 'Pay with this') |
| Time of day | Any |
| What happens | He bites the coin. Stops smiling for one frame. The shop UI closes, the music drops out to a single tango bandoneon, his arms unfold to twice their length, and his shadow peels off the ground (3 s). Title card: 'THE GRINNING TRADER — Everyone Has a Price'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Buy from him 25 times |
| Condition 2 | Sell him 10 items back right after buying them (haggle) |
| Condition 3 | Carry at least 50 silver on a new-moon night (every 8th night) |
| Trigger once all are met | The next time you open his shop, he drops the act. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Attack him while he's disguised (or offer at an Altar of Calling while he's visiting) |
| Cost | Altar: 20% of current HP + 5 silver; attacking him: you lose his shop for 3 days if you win |
| Where | Anywhere he is |
| Depth | Any depth he walks |

**Warning message** (bottom of screen, 3.5 s, yellow `#FFD84A`, 56 characters):
`Somewhere close, coins are being counted. Very slowly...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 6,000 | Optional, ~tier 4 |
| Defense | 14 | Health: damage − defense/2, min 1 (caps the reduction at 50% of a typical hit at this tier) |
| Contact damage | 26 |  |
| Melee damage | 30 | Long-Arm Grab |
| Ranged damage | 24 | Coins / wheel 28 |
| Magic damage | 32 | Scale Judgement |
| Summon damage | 22 | Debtor contact / Shadow Hands 30 |
| Knockback resist | 0.90 |  |
| Move speed | 3.5 tiles/s | Keeps 8 tiles away |
| Attack speed | 0.9 attacks/s | ~1 / 1.1 s |
| Sight range | 44 tiles |  |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.15 · Ranger ×1 · Mage ×1.15 · Summoner ×0.7

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Indebted** (`indebted`) | Shadow Hands, Long-Arm Grab (+1 Debt per hit, max 5) | until paid | Weakness: you deal −4% damage per Debt. Every coin you pick up pays 1 Debt instead of going to your purse. | A ledger number floats over your head; your coins look grey. |
| **Price Tag** (`price_tag`) | Scale Judgement (you weigh more) | 6 s | Mark: +25% damage taken. | A swinging price tag over your head. |

| Player effect type | This boss |
|---|---|
| Status | Indebted (weakness until paid) · Price Tag (mark) |
| Screen | Sepia + gold glints; the screen 'weighs' (tilts 2°) during Judgement |
| Movement | Judgement can swap your places; Long-Arm Grab yanks you |
| Resource drain | Coins: −3% per grab; Debt eats pickups |

#### Phases
- **Phase 1 — Haggling (100%–60%):** Polite and slippery: Coin Toss, Wheel Roll, Scale Judgement, Call Debtors.
- **Phase 2 — Collections (60%–25%):** His shadow detaches (Shadow Hands) and his arms stretch (Long-Arm Grab).
- **Phase 3 — Final Offer (25%–0%):** He stops and offers a deal: walk away with 50 gold (fight ends, no loot, he keeps one random item of yours) — or refuse and he goes wild with Coin Rain.
- **Enrage — You run more than 60 tiles away:** 'No Refunds': he teleports beside you and Long-Arm Grab every 3 s.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `sidle` Sidle | Keeps ~8 tiles away, facing you, always smiling. | — | 1.5 s | 26 (contact) | — | next in phase pattern |
| `coin_toss` Coin Toss | Flicks 5 coins in arcs; they bounce and stay 4 s (pick them up to pay Debt). | 0.4 s — Thumb flick, glint | 0.4 s | 24 | 2.0 s | sidle |
| `scale_judgement` Scale Judgement | Weighs HP%: if yours is higher → golden strike (32 + Price Tag); if lower → he swaps places with you. | 1.0 s — Scales rise and wobble | 0.5 s | 32 | 6.0 s | sidle |
| `wheel_roll` Wheel Roll | Rolls the wagon wheel along the floor; bounces off walls 3 times. | 0.6 s — Unhooks the wheel | 3.0 s | 28 | 5.0 s | sidle |
| `call_debtors` Call Debtors | 3 checkered ghosts (80 HP, 22 contact) come to collect; they drop coins when they die. Max 6. | 1.0 s — Pouch skulls rattle and laugh | 0.6 s | 22 | 10.0 s | sidle |
| `shadow_hands` Shadow Hands *(P2+)* | His shadow slides to you and 3 hands burst up. +1 Debt each. | 0.8 s — The shadow stretches across the floor toward you | 0.5 s | 30 | 6.0 s | sidle |
| `long_arm` Long-Arm Grab *(P2+)* | An arm shoots out 7 tiles; caught = 30 + 3% of your coins + 1 Debt. | 0.5 s — Arm coils back | 0.4 s | 30 | 5.0 s | sidle |
| `final_offer` Final Offer *(P3+)* | At 25% he stops, opens a deal dialog (10 s to answer). Accept = fight ends. Refuse → Coin Rain. | — | 10.0 s | 0 | — | coin_rain |
| `coin_rain` Coin Rain *(P3+)* | 30 coins fall over 3 s across the arena. | 1.2 s — Jingling builds overhead | 3.0 s | 20 | 7.0 s | sidle |

**Pattern loop (deterministic, never random per tick):** Phase 1: coin_toss → sidle → wheel_roll → scale_judgement → call_debtors → (repeat) · Phase 2: shadow_hands → coin_toss → long_arm → wheel_roll → call_debtors → scale_judgement → (repeat) · Phase 3: coin_rain → shadow_hands → long_arm → call_debtors → scale_judgement → wheel_roll → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Lantern-warm gold that turns sickly (0.62, 0.55, 0.40) |
| Boss light | A soft gold light on the mask; violet on the shadow |
| Flashes | Gold flash on Judgement; violet flash when the shadow detaches |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **A Fair Price** (`boss_o1_grinning_trader_a_fair_price.ogg`) |
| Mood | Sly, theatrical, menacing |
| Tempo | 118 BPM |
| Key / mode | G harmonic minor |
| Time signature | 4/4 (habanera) |
| Primary instruments | Bandoneon, Pizzicato strings, Harpsichord, Clarinet, Tuba, Castanets & wood block |
| What it evokes | A tango in an empty shop after closing time; the salesman leads and you can't let go. |
| Reference | Cuphead — 'Die House' meets Gotan Project — 'Santa María' |
| Duration | 64 bars ≈ 2:10 loop |
| Loop point | bar 64 → bar 1 |
| Entrance stinger | Cash-register 'ding' turned minor, bandoneon sting, a laugh — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | The Grin Drops | A long tired exhale through a smile + coins scattering (1.6 s) | `sfx/grinning_trader/roar.ogg` |
| hurt | Ledger Slap | Leather and coin clink (0.3 s) | `sfx/grinning_trader/hurt.ogg` |
| melee | Long Arm | Stretching sinew snap (0.5 s) | `sfx/grinning_trader/melee.ogg` |
| projectile | Coin Flick | Coin flip ping + bounces (0.5 s) | `sfx/grinning_trader/projectile.ogg` |
| spell | Judgement | Scales creak, a gavel knock (1.0 s) | `sfx/grinning_trader/spell.ogg` |
| summon | Debtors Come | Laughing skulls + chains (1.0 s) | `sfx/grinning_trader/summon.ogg` |
| aoe | Coin Rain | Avalanche of coins (3.0 s) | `sfx/grinning_trader/aoe.ogg` |
| phase | Collections | Shadow tearing off the floor (1.4 s) | `sfx/grinning_trader/phase.ogg` |
| death | Closing Time | The mask cracks, coins pour out, a shop bell (3.5 s) | `sfx/grinning_trader/death.ogg` |
| ambient | Counting | Soft coin counting, a ticking clock (loop 8 s) | `sfx/grinning_trader/ambient.ogg` |
| summon_item | Bad Coin | A tooth biting a coin (summon item use) | `sfx/grinning_trader/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Every deal has fine print, friend. You just found it." |
| Taunts (every 9–14 s) | "That swing? I'll give you two coppers for it." / "Everyone has a price. Yours is very low." / "Smile! It's free. Everything else costs." / "Sold! To the one with no future." |
| When it hits you | "Put it on your tab." / "Interest is due." |
| You drop below 30% HP | "I'll take the rest in installments." |
| Phase changes | "Collections department!" / "Tell you what. Walk away. I'll even pay YOU." |
| Enrage | "No refunds." |
| You die | "Pleasure doing business." |
| It dies | "...no refunds... no... refunds..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `traders_ledger` — Trader's Ledger | key | No progression gate. The Trader returns unmasked and honest as a vendor. |
| Coins | currency | 60 silver – 1 gold (6000–10000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `grinning_trader_warrior_wpn` | Warrior | battleaxe | Debt Collector | 64 | Kills drop 50% more coins. | `blood_waraxe` |
| `grinning_trader_mage_wpn` | Mage | orb | Scales of Galt | 52 | +50% damage to enemies with a higher HP% than you · 12 mana. | `gilded_crystal_ball` |
| `grinning_trader_ranger_wpn` | Ranger | revolver | Coin Flinger | 48 | Spends 1 copper per shot for ×1.25 damage. | `waxen_wheelgun` |
| `grinning_trader_summoner_wpn` | Summoner | staff | Pouch of Debtors | 34 | Summons a debtor ghost that steals coins from enemies. | `geode_bonecaller` |

**Armor drop (15% chance — one random piece)** — set: *Merchant's Finery*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `finery_hat` — Wide-Brim Hat | head | 10 | Haggler: shop prices −20%; enemies drop 25% more coins. |
| `finery_vest` — Bloodied Vest | body | 12 | ″ |
| `finery_boots` — Road Boots | legs | 9 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `smiling_mask` — The Smiling Mask | +15% crit chance, −10 max HP; immune to Indebted. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `grinning_trader_pet` — Copper | Hops after you and magnetizes coins (8 tiles). | A walking coin pouch with a tiny painted grin. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `grinning_trader_mount` — Rattling Cart | 2.0× walk | Acts as a mobile chest (20 slots) | 'Cart Bell' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `cracked_grin_mask` — Cracked Grin Mask | His mask, cracked across the smile. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `tarnished_coin` — Tarnished Coin | 10–20 | Curse/luck recipes |
| `shadow_thread` — Shadow Thread | 2–4 | Merchant's Finery, Rattling Cart |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no progression gate — side boss) |
| New crafting station | — |
| New area access | — |
| New NPC | The Honest Trader (sells pet eggs, mount items and modifier rerolls) |
| World state change | Travelling merchants visit twice as often |
| New recipes | Merchant's Finery, luck charms |
| New ability | — |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Weighs the scales, coin drips, grin |
| Move | 6 | Sidling walk, wheel swinging |
| Telegraph | 2 | Head tilt / scales up |
| Attack A — Coin Toss | 4 | Flick ×2 → catch → bow |
| Attack B — Long-Arm Grab | 4 | Coil → shoot → grab → retract |
| Attack C — Wheel Roll | 4 | Unhook → bowl → wave → reach for new wheel |
| Cast / summon — Debtors / Shadow Hands | 6 | Pouch opens, ghosts spill / shadow peels up |
| Final Offer | 3 | Spreads arms, bows, holds out hand |
| Hurt | 2 | Mask jolts |
| Phase transition | 3 | Shadow tears off, arms unfold |
| Death | 8 | Mask cracks, coins pour, he folds into his shadow |
| **Total frames** | **46** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A swindle you fight: you're juggling debt, ghosts and greed, and at the end he offers you an easy way out. Winning feels smug and expensive — you refused the deal and took everything.

<a id="boss-hive-mother"></a>
---

### O2. Hive Mother
*Queen of the Rot-Comb*

Reference art: `boss_optional_02_hive_mother.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `hive_mother` |
| Biome + depth band | Fungal side area (the Hive) — ~400 below the surface (the Hive, a comb-walled side cave, band 320–480) |
| Progression tier | O2 (fights at gear tier 3) · optional |
| Order in progression | Before: Unlocked by The Rotmother (#3) · After: — (optional) |
| Fighting archetype | Summoner (ranged in phase 1) |
| Fight method | **Ground summoner** — Crawls slowly on six legs, spits and throws from range; in phase 2 parks on her comb and spawns; phase 3 she takes flight. |
| Movement speed | 4 crawl · 11 flight (phase 3) tiles/s |
| Sprite size | 160 × 112 world px (player is 28 × 44) |
| Counters / weak to | Counters **Ranger, Warrior** · weak to **Mage, Summoner** |
| Why | Royal Guard drones body-block projectiles (ranged ×0.75) and honey gums up weapons (warrior attack speed −20%, ×0.9). Fire burns the comb and the bees (fire ×1.6, mage ×1.2); minions fight bees on equal terms (×1.1). |

**Lore hook.** When the Fungal Deeps rotted, the orchard bees of Vael fled down the Wells and found the rot was sweet. Their queen grew fat on rot-honey and bred a colony in the mushrooms — the Rotmother's rival, and her neighbour. She clutches her larvae like jewels and thinks you've come to steal them.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Larvae clutched in her front legs and under her | Larva Lob: thrown larvae hatch into bees in 2 s if not killed. |
| Honey drips | Honey Bomb puddles (Honeyed). |
| Spiked crown | Spike Volley: the crown spikes are fired as stingers. |
| Small bees by the comb | Bee Swarm minions. |
| Honeycomb column (with its see-through cells) | The comb spawns bees from its cells and is where she heals (Jelly Heal). |
| Wings | Phase-3 flight and Buzz Dive. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `stolen_royal_comb` — Stolen Royal Comb |
| Recipe | 6 Honey Jar + 10 Grub Chitin + 5 Spore Pod @ Workbench |
| Where it's used | In the Hive side area (depth 320–480) |
| Time of day | Any |
| What happens | You crack the comb open; honey pours out and the whole cave starts buzzing. Larvae squirm out of the walls, and she drags herself out of the hive column, clutching her young (3 s). Title card: 'HIVE MOTHER — Queen of the Rot-Comb'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Break 30 hive/comb blocks |
| Condition 2 | Kill 50 bees |
| Condition 3 | Eat a Honey Jar inside the Hive |
| Trigger once all are met | The colony takes it personally: she crawls out of the nearest comb. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 30% of current HP + 5 Honey Jar |
| Where | The Hive only |
| Depth | 320–480 |

**Warning message** (bottom of screen, 3.5 s, yellow `#FFD84A`, 54 characters):
`The walls are humming. Honey drips from the ceiling...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 4,500 | Optional, ~tier 3 |
| Defense | 10 | Health: damage − defense/2, min 1 (caps the reduction at 50% of a typical hit at this tier) |
| Contact damage | 28 | + Venom |
| Melee damage | — | — |
| Ranged damage | 26 | Stinger spike / larva 22 |
| Magic damage | — | — |
| Summon damage | 18 | Bee contact (+Venom) |
| Knockback resist | 0.90 |  |
| Move speed | 4 tiles/s | Flight 11 in phase 3 |
| Attack speed | 1 attacks/s |  |
| Sight range | 40 tiles |  |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×0.9 · Ranger ×0.75 · Mage ×1.2 · Summoner ×1.1

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Honeyed** (`honeyed`) | Honey Bomb / puddles | 3 s (re-applied while standing in honey) | Jump height −50% and move speed −30%. | Golden drips on the sprite; sticky footstep sound. |
| **Venom** (`venom`) | Stingers, bees, Buzz Dive (+1 stack, max 3) | 6 s | Poison: 4 damage/s per stack. | Green-yellow tint and a sting icon. |

| Player effect type | This boss |
|---|---|
| Status | Honeyed (slow + low jump) · Venom (stacking poison) |
| Screen | Amber edges + buzzing that gets louder with the swarm |
| Movement | Stuck in honey; Buzz Dive knockback |
| Resource drain | Hunger drains 2× (sweet smell) |

#### Phases
- **Phase 1 — Court (100%–55%):** Crawls, Spike Volley, Honey Bombs, Larva Lob.
- **Phase 2 — Swarm (55%–20%):** Parks on her comb: Bee Swarms, Royal Guard drones, Jelly Heal.
- **Phase 3 — Nuptial Flight (20%–0%):** Takes flight: Buzz Dives and stingers from the air.
- **Enrage — You break 10 comb blocks during the fight:** 'Queen's Wrath': +60% damage, swarms ×2.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `crawl` Crawl | Crawls toward you on six legs. | — | 2.0 s | 28 (contact) | — | next in phase pattern |
| `spike_volley` Spike Volley | 7 crown spikes in a fan. +Venom. | 0.5 s — Crown spikes glow | 0.4 s | 26 | 2.5 s | crawl |
| `honey_bomb` Honey Bomb | 3 honey globs in arcs; they leave puddles for 6 s. | 0.6 s — Abdomen pumps | 0.5 s | 18 | 4.0 s | crawl |
| `larva_lob` Larva Lob | Throws 2 larvae; they hatch into bees (30 HP) after 2 s unless killed. | 0.6 s — Lifts a larva | 0.6 s | 22 | 5.0 s | crawl |
| `bee_swarm` Bee Swarm *(P2+)* | 6 bees pour from the comb cells (25 HP, 18 contact + Venom). Max 12. | 0.8 s — Loud buzz swell | 0.6 s | 18 | 7.0 s | crawl |
| `royal_guard` Royal Guard *(P2+)* | 2 armored drones (120 HP) hover between you and her, blocking projectiles. | 0.8 s — Deep drone hum | 0.5 s | 20 | 12.0 s | crawl |
| `jelly_heal` Jelly Heal *(P2+)* | Sips royal jelly: heals 3% over 1.5 s unless hit 3 times (interrupt). | 1.0 s — Turns to the comb, jelly glows | 1.5 s | 0 | 12.0 s | crawl |
| `buzz_dive` Buzz Dive *(P3+)* | Flies up and dives at you. +2 Venom. | 0.7 s — Wings blur, high whine | 0.7 s | 32 | 2.5 s | crawl |

**Pattern loop (deterministic, never random per tick):** Phase 1: spike_volley → crawl → honey_bomb → larva_lob → spike_volley → (repeat) · Phase 2: bee_swarm → spike_volley → royal_guard → honey_bomb → jelly_heal → larva_lob → (repeat) · Phase 3: buzz_dive → spike_volley → buzz_dive → bee_swarm → honey_bomb → buzz_dive → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Warm amber honey-light (0.70, 0.55, 0.30) through the comb |
| Boss light | Golden glow from her thorax (radius 4) |
| Flashes | Amber flash when the swarm spawns; white flash when she takes flight |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Royal Jelly** (`boss_o2_hive_mother_royal_jelly.ogg`) |
| Mood | Frantic, buzzing, regal |
| Tempo | 138 BPM |
| Key / mode | E Phrygian dominant |
| Time signature | 4/4 |
| Primary instruments | Spiccato strings (buzzing ostinato), Shenai, Oboe, Xylophone, Saw-lead buzz synth, Darbuka & frame drum |
| What it evokes | A royal court of a thousand insects — every line crawls and nothing ever sits still. |
| Reference | Rimsky-Korsakov — 'Flight of the Bumblebee' meets Hollow Knight — 'Hive Knight' |
| Duration | 72 bars ≈ 2:05 loop |
| Loop point | bar 72 → bar 1 |
| Entrance stinger | A swarm swells left-to-right, shenai cry, darbuka roll — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Royal Buzz | Huge layered wing-drone + chittering shriek (1.8 s) | `sfx/hive_mother/roar.ogg` |
| hurt | Chitin Crack | Shell crack + angry buzz (0.3 s) | `sfx/hive_mother/hurt.ogg` |
| projectile | Stinger Volley | Sharp darts in a fan (0.5 s) | `sfx/hive_mother/projectile.ogg` |
| spell | Honey Bomb | Gloopy pump + splat (0.8 s) | `sfx/hive_mother/spell.ogg` |
| summon | Swarm | Rising swarm buzz (1.2 s) | `sfx/hive_mother/summon.ogg` |
| aoe | Buzz Dive | Doppler wing-whine into an impact (0.9 s) | `sfx/hive_mother/aoe.ogg` |
| phase | Nuptial Flight | Wings unfolding, buzz pitches up (1.6 s) | `sfx/hive_mother/phase.ogg` |
| death | The Comb Falls Quiet | Buzz fades, honey drips, a sigh (3.5 s) | `sfx/hive_mother/death.ogg` |
| ambient | The Hive | Low constant hum, drips (loop 8 s) | `sfx/hive_mother/ambient.ogg` |
| summon_item | Comb Cracked | Wax snapping + honey pour (summon item use) | `sfx/hive_mother/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Bzz... a thief at the comb. The colony will eat you down to the wax." |
| Taunts (every 9–14 s) | "You're sticky now, aren't you?" / "My children are hungry and you are so... sweet." / "Dance for the queen!" / "The Rotmother sends a snack? How kind." |
| When it hits you | "Sting!" / "Hold still for the colony." |
| You drop below 30% HP | "Into the larder with you." |
| Phase changes | "Children! The comb is under attack!" / "Then I'll do it MYSELF!" |
| Enrage | "MY COMB!" |
| You die | "Into the larder." |
| It dies | "...the comb... will... remember..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `queens_royal_jelly` — Queen's Royal Jelly | key | No progression gate. Consumable: permanently +20 max HP (once). |
| Coins | currency | 20 silver – 35 silver (2000–3500 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `hive_mother_warrior_wpn` | Warrior | halberd | Royal Stinger | 48 | Hits apply Venom (4/s). | `hive_poleaxe` |
| `hive_mother_mage_wpn` | Mage | grimoire | Honeycomb Codex | 38 | Honey bolts slow enemies 30% · 9 mana. | `waxen_spellbook` |
| `hive_mother_ranger_wpn` | Ranger | crossbow | Stinger Repeater | 40 | Rapid stingers (3 per shot). | `amber_windlass` |
| `hive_mother_summoner_wpn` | Summoner | staff | Queen's Scepter | 28 | Summons 2 bees (1 slot). | `sun_drone_staff` |

**Armor drop (15% chance — one random piece)** — set: *Royal Chitin*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `chitin_crown` — Queen's Spined Crown | head | 7 | Swarm Mind: +1 minion slot; friendly bees sometimes join fights. |
| `chitin_thorax` — Chitin Thorax | body | 9 | ″ |
| `chitin_greaves` — Honeyed Greaves | legs | 7 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `honey_locket` — Honey Locket | Heals 2 HP/s while standing in honey; immune to Honeyed and Venom. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `hive_mother_pet` — Grubling | Wiggles after you; every 5 min it leaves a Honey Jar. | A fat, happy larva wearing a tiny spiked crown. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `hive_mother_mount` — Drone Mount | 2.0× walk | 4 s of flight | 'Royal Saddle' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `bee_antennae` — Bee Antenna Crown | Fuzzy antennae on a thin crown. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `royal_wax` — Royal Wax | 5–10 | Royal Chitin, comb blocks |
| `queens_jelly` — Queen's Jelly | 1–3 | Hive weapons, potions |
| `stinger` — Stinger | 4–8 | Arrows, darts |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no progression gate — side boss) |
| New crafting station | Apiary (farm honey) |
| New area access | — |
| New NPC | — |
| World state change | The Hive's bees become passive |
| New recipes | Royal Chitin, honey potions |
| New ability | — |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Wings flutter, larvae squirm, honey drips |
| Move | 6 | Six-leg crawl |
| Telegraph | 2 | Abdomen pump / crown glow |
| Attack A — Spike Volley | 4 | Crown glow → fire → recoil → regrow |
| Attack B — Honey Bomb | 4 | Pump ×2 → spit → wipe |
| Attack C — Larva Lob | 4 | Lift → throw → grab another |
| Cast / summon — Bee Swarm / Royal Guard | 6 | Comb cells open, bees pour out |
| Buzz Dive (flight) | 4 | Wings blur → dive → impact → rise |
| Hurt | 2 | Chitin flash |
| Phase transition | 3 | Wings unfold, lifts off |
| Death | 8 | Falls on her back, legs curl, larvae squirm away |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A loud, crowded brawl: you're cutting through a colony to reach a queen who keeps healing behind her children. Winning feels like sudden silence in a beehive — and a jar of the best honey in the world.

<a id="boss-singed-one"></a>
---

### O3. The Singed One
*The Last Lamplighter*

Reference art: `(no reference image — designed from the description; sprite generated in-house)`

#### Identity
| Field | Value |
|---|---|
| Id | `singed_one` |
| Biome + depth band | Ash Halls magma chamber — ~800 below the surface (a domed magma chamber, band 760–880) |
| Progression tier | O3 (fights at gear tier 4–5) · optional |
| Order in progression | Before: Best after The Mouth's Keeper (#4) · After: — (optional) |
| Fighting archetype | Caster (ranged) |
| Fight method | **Ground mage** — Floats a hand's width over the floor, casts from range and teleports through fire pillars. |
| Movement speed | 4 float · fire-pillar teleport tiles/s |
| Sprite size | 64 × 96 world px (player is 28 × 44) |
| Counters / weak to | Counters **Mage, Warrior** · weak to **Ranger, Summoner** |
| Why | Heat shimmer: she's immune to fire and halves non-fire magic (mage ×0.6); her heat aura burns anyone in melee range (warrior ×0.85 + 6 dmg/s within 2 tiles). Ranged keeps out of the aura (×1.2); minions don't mind burning (×1.2); frost ×1.5. |

**Lore hook.** Corvel's expeditions were the last to go down, and she was their lamplighter. When the Silence fell their lamps were the only light in the Ash Halls, and she kept them burning the only way she had left — by burning herself. Everyone she lit the way for is gone. She hates anyone who carries a light, because it should have been hers.

**Visual design (no image supplied).** No image was supplied, so here is the visual brief used for her sprite: a thin humanoid silhouette of cracked black charcoal over a white-hot core that shows through the cracks; her hair is a constant upward plume of orange-to-white fire; her forearms melt into dripping magma hands; a half-melted brass expedition lantern is fused into her chest and is her brightest point; scraps of a burning map flutter around her waist like a skirt; ember-moths orbit her slowly; she floats a few pixels above the floor and leaves molten footprints. Palette: #1a1a2e outline, charcoal #2b2026 / #4a3433, core #fff3c4 / #ffd25a, flame #ff8a2a / #e2471f, brass #c9a24a.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Ember-moths orbiting her | Moth Swarm: they peel off and home in, exploding on contact. |
| Fused expedition lantern | Lantern Sweep beam; in phase 3 it breaks and the whole arena goes dark. |
| Fire-plume hair | Pillar Step: she becomes a pillar of fire to teleport. |
| Dripping magma hands | Ember Bolts and the magma vents she calls up. |
| Burning map scraps | Page Rain: the pages float down in zig-zags and ignite you. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `snuffed_lantern` — Snuffed Lantern |
| Recipe | 1 Lantern + 10 Ember Core + 5 Obsidian Bar @ Cinder Forge |
| Where it's used | In a magma chamber in the Ash Halls (depth 760–880) — must be dark (no torches within 15 tiles) |
| Time of day | Any |
| What happens | You open the lantern in the dark. Every flame in the chamber leans toward it, then gets sucked out of the lantern into a single point; she unfolds from it, hair igniting upward (3 s). Title card: 'THE SINGED ONE — The Last Lamplighter'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Place 100 torches in your world |
| Condition 2 | Let 10 torches burn out / be destroyed in the Ash Halls |
| Condition 3 | Stand in total darkness in the Ash Halls for 20 s |
| Trigger once all are met | Your own torch flickers and leans toward the dark; she lights up behind you. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 40% of current HP + 10 Torches |
| Where | Ash Halls only |
| Depth | 760–880 |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 50 characters):
`Your torch flickers, then leans toward the dark...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 8,000 | Optional, ~tier 4.5 |
| Defense | 20 | Health: damage − defense/2, min 1 (caps the reduction at 50% of a typical hit at this tier) |
| Contact damage | 38 | + Ignited; heat aura 6/s within 2 tiles |
| Melee damage | — | — |
| Ranged damage | 40 | Ember Bolt |
| Magic damage | 48 | Lantern Sweep tick 16 / Pillar 48 |
| Summon damage | 20 | Ember moth (explodes) |
| Knockback resist | 0.90 |  |
| Move speed | 4 tiles/s |  |
| Attack speed | 1.1 attacks/s |  |
| Sight range | 50 tiles |  |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×0.85 · Ranger ×1.2 · Mage ×0.6 · Summoner ×1.2

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Ignited** (`ignited`) | Ember Bolts, pages, pillars, contact | 4 s (refreshes) | Burn 8 damage/s AND every light source within 12 tiles of you goes out (torches can be relit). | Flames on the sprite; nearby torch sprites puff out. |
| **Smoke Blind** (`smoke_blind`) | Moth explosions, Burnout | 2 s | Blind: the screen goes dark except a 4-tile circle around you. | Black smoke vignette closing in. |

| Player effect type | This boss |
|---|---|
| Status | Ignited (burn + snuffs your lights) · Smoke Blind (dark overlay) |
| Screen | Heat shimmer, black smoke vignette, flashes; phase 3: total darkness but her |
| Movement | Fire-pillar knockback |
| Resource drain | Thirst 3× (until thirst exists: −1 mana/s) |

#### Phases
- **Phase 1 — Lamplighter (100%–60%):** Ember Bolts, Lantern Sweep, Moth Swarm, Pillar Step teleports.
- **Phase 2 — Pyre (60%–25%):** Page Rain, Magma Vents, and fire walls creep in from the arena edges (the arena shrinks 10%).
- **Phase 3 — Burnout (25%–0%):** The lantern breaks: all light goes out except her. She fires constantly; follow her glow.
- **Enrage — The fight passes 5:00, or you hit her with water/ice 20 times (she goes berserk):** 'Wildfire': fire walls close to half the arena, bolts ×2.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `drift` Drift | Floats to keep ~10 tiles from you. | — | 2.0 s | 38 (contact) | — | next in phase pattern |
| `ember_bolts` Ember Bolts | 3 bursts of 3 bolts at you. +Ignited. | 0.4 s — Hand glows white | 1.2 s | 40 | 2.0 s | drift |
| `lantern_sweep` Lantern Sweep | Lantern beam sweeps 90° over 1.5 s (ticks every 0.25 s). | 1.0 s — Lantern brightens, aim cone shows | 1.5 s | 16 | 5.0 s | drift |
| `moth_swarm` Moth Swarm | 8 ember-moths peel off and home slowly; explode for 20 + Smoke Blind. | 0.8 s — Moths stop orbiting and turn to face you | 4.0 s | 20 | 7.0 s | drift |
| `pillar_step` Pillar Step | Teleports through fire: the origin becomes a 1 s fire pillar (48), she reappears at the marked spot. | 0.7 s — A fire mark appears where she'll arrive | 1.0 s | 48 | 4.0 s | next in phase pattern |
| `page_rain` Page Rain *(P2+)* | 10 burning map pages zig-zag down over the arena. +Ignited. | 0.8 s — Pages scatter upward from her skirt | 3.0 s | 24 | 8.0 s | drift |
| `magma_vents` Magma Vents *(P2+)* | 4 vents erupt at marked spots. | 0.8 s — Floor glows and bubbles | 0.6 s | 44 | 6.0 s | drift |
| `burnout` Burnout *(P3+)* | Lights out: she fires a bolt every 0.33 s for 4 s, moving constantly. | 1.0 s — The lantern cracks; everything dims | 4.0 s | 30 | 6.0 s | pillar_step |

**Pattern loop (deterministic, never random per tick):** Phase 1: ember_bolts → drift → lantern_sweep → pillar_step → moth_swarm → (repeat) · Phase 2: page_rain → ember_bolts → magma_vents → pillar_step → lantern_sweep → moth_swarm → (repeat) · Phase 3: burnout → ember_bolts → magma_vents → moth_swarm → page_rain → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Lava-dim (0.55, 0.30, 0.20); torches flicker out over time |
| Boss light | Her lantern: warm white-orange radius 7 tiles (the main light in the room) |
| Flashes | White flash on each Pillar Step; phase 3: the arena goes black except her |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Lamplighter's Pyre** (`boss_o3_singed_one_lamplighters_pyre.ogg`) |
| Mood | Passionate, desperate, blazing |
| Tempo | 156 BPM |
| Key / mode | A Phrygian dominant |
| Time signature | 3/4 ↔ 6/8 (bulería hemiola) |
| Primary instruments | Flamenco guitar (rasgueado), Solo trumpet, Palmas (hand claps), Cajón, Low strings, Fire crackle |
| What it evokes | A flamenco dance in a burning room — fierce footwork, a trumpet that sounds like a scream holding a tune. |
| Reference | Paco de Lucía — 'Entre dos aguas' meets Guacamelee! — 'Flame Face' boss theme |
| Duration | 104 bars ≈ 2:00 loop |
| Loop point | bar 104 → bar 1 |
| Entrance stinger | Guitar rasgueado flourish, trumpet cry, claps stop dead — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Flare Up | A huge flame whoosh with a woman's scream inside (1.6 s) | `sfx/singed_one/roar.ogg` |
| hurt | Charcoal Crack | Crumbling charcoal + sizzle (0.3 s) | `sfx/singed_one/hurt.ogg` |
| projectile | Ember Bolt | Fiery zip (0.4 s) | `sfx/singed_one/projectile.ogg` |
| spell | Lantern Sweep | Lantern hum into a roaring beam (1.6 s) | `sfx/singed_one/spell.ogg` |
| summon | Moth Swarm | Fluttering paper-wings on fire (1.0 s) | `sfx/singed_one/summon.ogg` |
| aoe | Pillar Step | Fire column roar (1.0 s) | `sfx/singed_one/aoe.ogg` |
| phase | Burnout | Glass lantern shattering, light dies (1.8 s) | `sfx/singed_one/phase.ogg` |
| death | Finally Cool | Fire dies to embers, a long hiss, wind (3.5 s) | `sfx/singed_one/death.ogg` |
| ambient | Magma Chamber | Lava pops, crackles (loop 8 s) | `sfx/singed_one/ambient.ogg` |
| summon_item | Lantern Snuffed | Lantern door creak, flame sucked out (summon item use) | `sfx/singed_one/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Put out that torch. PUT IT OUT. Light is mine." |
| Taunts (every 9–14 s) | "You carry fire like a child carries a knife." / "I kept the lamps lit while they screamed. You're next." / "Burn bright, burn brief." / "Does it hurt? It stops hurting. Eventually." |
| When it hits you | "Your light is mine." / "Snuffed." |
| You drop below 30% HP | "Almost out, little candle." |
| Phase changes | "The map burns. Nobody finds the way down again." / "Then let it be DARK." |
| Enrage | "EVERYTHING BURNS." |
| You die | "One less lamp." |
| It dies | "...finally... it's... cool..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `lamplighters_wick` — Lamplighter's Wick | key | No progression gate. Permanent: +2 light radius. |
| Coins | currency | 45 silver – 70 silver (4500–7000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `singed_one_warrior_wpn` | Warrior | rapier | Pyre Rapier | 72 | Thrusts apply Ignited to enemies. | `magma_needle` |
| `singed_one_mage_wpn` | Mage | censer | Lamplighter's Lantern | 56 | A slow burning cloud that lights the area · 12 mana. | `scorch_thurible` |
| `singed_one_ranger_wpn` | Ranger | rifle | Moth-Burner | 76 | Bullets release an ember-moth on hit. | `scorch_marksman` |
| `singed_one_summoner_wpn` | Summoner | staff | Pyre Wraith Staff | 44 | Summons ember-moths that explode. | `ember_wraith_staff` |

**Armor drop (15% chance — one random piece)** — set: *Charred Pilgrim*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `pilgrim_hood` — Singed Hood | head | 12 | Afterburn: dashing leaves a 2 s fire trail (10 dmg/s). |
| `pilgrim_coat` — Charcoal Coat | body | 14 | ″ |
| `pilgrim_treads` — Molten Treads | legs | 11 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `unlit_lamp` — The Unlit Lamp | Immune to Ignited and Smoke Blind; your light can't be snuffed. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `singed_one_pet` — Ember Moth | Flutters around your head; +3 light radius. | A moth with wings like burning paper that never burns up. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `singed_one_mount` — Cinder Moth | 2.1× walk | 3 s of flight, leaves ember trail | 'Moth Lamp' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `lamplighter_hat` — Lamplighter's Charred Hat | A brimmed hat with a tiny lit wick on top. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `charcoal_heart` — Charcoal Heart | 1–3 | Fire weapons |
| `living_ember` — Living Ember | 5–10 | Charred Pilgrim, eternal torches |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no progression gate — side boss) |
| New crafting station | — |
| New area access | — |
| New NPC | — |
| World state change | Ash Halls lamps can be relit and work as respawn checkpoints |
| New recipes | Eternal Torch (never snuffed), Charred Pilgrim |
| New ability | — |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Hair plume flickers, moths orbit, lantern pulses |
| Move | 6 | Floating drift with molten footprints |
| Telegraph | 2 | Hand / lantern flare |
| Attack A — Ember Bolts | 4 | Wind → throw ×3 |
| Attack B — Lantern Sweep | 4 | Lantern raise → beam → sweep → lower |
| Attack C — Pillar Step | 4 | Ignite → pillar → vanish → appear |
| Cast / summon — Moth Swarm / Page Rain | 6 | Arms open, moths / pages pour out |
| Burnout | 4 | Lantern cracks → white flare → dark |
| Hurt | 2 | Charcoal flakes |
| Phase transition | 3 | Hair explodes upward |
| Death | 8 | Flames shrink, charcoal cracks, she cools into a kneeling statue |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A shoot-out in a room where the light itself is the resource — every hit she lands makes your world darker. Winning feels like letting someone finally rest; the room goes cool and dim, and your torch stays lit.

<a id="boss-the-silence"></a>
---

### O4. The Silence
*(nobody wrote this down)*

Reference art: `boss_optional_04_silence.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `the_silence` |
| Biome + depth band | Any (it follows you) — Any depth — it comes to wherever you are standing in darkness |
| Progression tier | O4 (fights at gear tier 5) · optional |
| Order in progression | Before: Needs the Silent Note from The Choir (#2); best after The Drowned Choir-Below (#8) · After: — (optional; changes the ending text) |
| Fighting archetype | Trapper |
| Fight method | **Burrowing** — Phases through stone like water: it 'burrows' through any tile, surfaces from walls/floors for short windows, then sinks again. It never attacks. |
| Movement speed | 7 phasing through tiles tiles/s |
| Sprite size | 56 × 104 world px (player is 28 × 44) |
| Counters / weak to | Counters **Summoner, Mage** · weak to **Warrior, Ranger** |
| Why | Minions can't see it while it's inside stone (summoner ×0.6) and its Hush silences spells — you can't cast for 6 s (mage ×0.8 effective). Warriors and rangers just need to react fast during its 1.5 s surface windows (×1.1 each). |

**Lore hook.** The Silence is not a monster. It is the two hundred years nobody wrote down, and it is made of the words that should have been. Its hand is on the door the Wells closed through. It doesn't hurt you — it erases you: your light, your sounds, your footing, your memory. Each time you hit it, a line on its body becomes readable. Beat it and you learn what really happened.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Lines of handwriting across its chest | Erase Ground: letters spill onto the tiles under you and those tiles vanish. |
| The oval portal it touches | Portal Door: it opens doors under you that warp you 20 tiles away. |
| The floating dotted text in the air | The 'echo words' that block your projectiles in phase 2 and spell lore when it's beaten. |
| Its raised hand | Hush: finger to the lips — Silenced. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `blank_page` — Blank Page |
| Recipe | 1 Ancient Scroll + 1 Quill and Ink + 1 Silent Note @ Workbench |
| Where it's used | Anywhere, in complete darkness (no light within 12 tiles) |
| Time of day | Any |
| What happens | You open the page; it stays blank. Every sound stops — ambience, music, your footsteps. Text crawls out from the edges of the screen, gathers into a pale figure with its hand on a door of light (3 s). No title card — a blank card fades in instead, and then: '(nobody wrote this down)'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Hold the Silent Note |
| Condition 2 | Read 9 Durn tablets (lore) |
| Condition 3 | Stand completely still in total darkness for 30 s |
| Trigger once all are met | Your footsteps stop making sound; it is simply there when you turn around. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling |
| Cost | 30% of current HP + 1 Quill and Ink + your light (all torches within 20 tiles go out) |
| Where | Anywhere |
| Depth | Any depth |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 60 characters):
`Your footsteps stop making a sound. So does everything else.`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 6,666 | Optional, ~tier 5 — damage only lands while it's surfaced |
| Defense | 0 | None |
| Contact damage | 0 | None — it never touches you |
| Melee damage | — | — |
| Ranged damage | — | — |
| Magic damage | — | — |
| Summon damage | — | — |
| Knockback resist | 1.00 | Immovable |
| Move speed | 7 tiles/s | Phases through tiles |
| Attack speed | 0.5 attacks/s | One erasure every ~2 s |
| Sight range | Unlimited | Always knows where you are |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.1 · Ranger ×1.1 · Mage ×0.8 · Summoner ×0.6

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Silenced** (`silenced`) | Hush | 6 s | You can't cast (mana use blocked) and all game sound is muted. | Your sprite's outline goes white; audio drops out; a 'shh' glyph over your head. |
| **Unremembered** (`unremembered`) | Unremember (phase 2) | 8 s | Your HUD disappears: hearts, mana, hotbar, boss bar. You keep playing blind. | The UI dissolves into floating letters. |
| **Erased Step** (`erased_step`) | Erase Ground | 6 s | The 3×3 tiles under you become nothing; you fall. They come back after 6 s (and push you out if you're inside). | Letters crawl over the tiles, then they turn to white paper and vanish. |

| Player effect type | This boss |
|---|---|
| Status | Silenced (can't cast + muted) · Unremembered (HUD erased) · Erased Step (floor removed) |
| Screen | Desaturates toward full grayscale over the fight; text crawls on the screen edges; white-out in phase 3 |
| Movement | Floors erased under you; portals warp you 20 tiles |
| Resource drain | Light: snuffs every light within 20 tiles; enemies spawn 3× while it's here |

#### Phases
- **Phase 1 — Hush (100%–66%):** Phases through the walls; surfaces for 1.5 s windows; erases your light and the floor under you; Hush.
- **Phase 2 — Unwriting (66%–33%):** Erases your HUD, opens Portal Doors, fills the air with echo-words that block shots. The music thins out (sparse mix).
- **Phase 3 — The Gap (33%–0%):** Stops running and stands at its door. The world erases into white around you in a closing ring; you must reach it before the path is gone.
- **Enrage — The fight passes 3:00:** 'Forgotten': it fades away — the fight fails (no penalty, no loot) and it can be called again next night.
- **Special rule:** It never deals damage. You can still die — from falls, enemies drawn by the dark, lava under erased floors.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `submerged` Submerged Drift | Moves inside stone toward a wall/floor near you; a faint text ripple shows where it is. Untargetable. | — | 2.5 s | 0 | — | surface |
| `surface` Surface | Leans out of a wall or floor for 1.5 s: the only time it can be hurt. | 0.5 s — Letters on a wall glow and gather | 1.5 s | 0 | — | next in phase pattern |
| `erase_light` Erase Light | Every light source within 20 tiles goes out (torches drop as items). | 0.5 s — Its hand closes | 0.2 s | 0 | 8.0 s | submerged |
| `erase_ground` Erase Ground | 3×3 tiles under you vanish for 6 s. | 0.8 s — Letters appear on the tiles under you | 0.2 s | 0 | 5.0 s | submerged |
| `hush` Hush | Finger to lips: Silenced 6 s (no casting, no sound). | 1.0 s — It raises a finger; a whispered 'shh' | 0.2 s | 0 | 10.0 s | submerged |
| `unremember` Unremember *(P2+)* | Your HUD dissolves for 8 s. | 1.0 s — Letters peel off your UI | 0.2 s | 0 | 14.0 s | submerged |
| `portal_door` Portal Door *(P2+)* | Opens a door under/next to you; touching it warps you 20 tiles away. | 0.8 s — An oval of light draws itself | 3.0 s | 0 | 9.0 s | submerged |
| `the_gap` The Gap *(P3+)* | Stands still at its door; the world erases in a ring closing 1 tile/s toward you. Reach it and hit it. | 1.0 s — The edges of the screen turn to paper | 20.0 s | 0 | — | the_gap |

**Pattern loop (deterministic, never random per tick):** Phase 1: submerged → surface → erase_light → submerged → surface → erase_ground → submerged → surface → hush → (repeat) · Phase 2: submerged → surface → unremember → submerged → surface → portal_door → submerged → surface → erase_ground → hush → (repeat) · Phase 3: the_gap → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Whatever is there — it removes light: every torch near you goes out |
| Boss light | It glows pale blue-white itself (radius 5): you find it by its glow |
| Flashes | No flashes. The world desaturates instead; phase 3 white-out |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Unwritten** (`boss_o4_the_silence_unwritten.ogg`) |
| Mood | Hushed, weightless, unbearably sad |
| Tempo | 48 BPM |
| Key / mode | E Lydian |
| Time signature | 4/4 (very free) |
| Primary instruments | Vibraphone (motor off), Halo pad, Breath noise, Alto flute, Pure sine tones, Quill scratching |
| What it evokes | A page that someone started writing and stopped. Notes arrive, hang, and aren't followed by anything. |
| Reference | Journey — 'Nascence' meets Max Richter — 'On the Nature of Daylight' (thinned to almost nothing) |
| Duration | 24 bars ≈ 2:00 loop |
| Loop point | bar 24 → bar 1 (game switches to the '_sparse' mix in phase 2) |
| Entrance stinger | Everything cuts. 2 s of silence, then one vibraphone note and a quill scratch — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Absence | All sound ducks to zero, one breath in (2.0 s) | `sfx/the_silence/roar.ogg` |
| hurt | Ink Blot | A pen stab and a soft paper tear (0.3 s) | `sfx/the_silence/hurt.ogg` |
| spell | Hush | Whispered 'shh' with a vacuum drop (1.0 s) | `sfx/the_silence/spell.ogg` |
| summon | Portal Drawn | Chalk scratching a circle, then a hum (0.8 s) | `sfx/the_silence/summon.ogg` |
| aoe | Erase | Rubber-eraser scrub, paper flutter (0.8 s) | `sfx/the_silence/aoe.ogg` |
| phase | Unwriting | Pages tearing in reverse (1.6 s) | `sfx/the_silence/phase.ogg` |
| death | Written Down | A quill writing quickly, a page turning, a sigh (4.0 s) | `sfx/the_silence/death.ogg` |
| ambient | Nothing | Room tone only, very faint ticking (loop 10 s) | `sfx/the_silence/ambient.ogg` |
| summon_item | Blank Page | A page unfolding in total quiet (summon item use) | `sfx/the_silence/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "(nobody wrote this down)" |
| Taunts (every 9–14 s) | "you are a typo." / "unimportant." / "no one will write your name." / "shh." / "you were not supposed to remember." |
| When it hits you | "(a line becomes readable)" / "...the cities did not empty. they were emptied..." |
| You drop below 30% HP | "almost blank." |
| Phase changes | "we closed the wells from the inside." / "(the rest of this page is missing)" |
| Enrage | "(forgotten)" |
| You die | "(no one wrote this down either)" |
| It dies | "It was not the Mouth that closed. It was us. We sealed the Wells with our own voices, and then we made ourselves forget why." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `missing_page` — The Missing Page | key | No progression gate. The true history: changes the ending epilogue text and lets the Chronicler finish his book. |
| Coins | currency | None — it carries nothing. It drops 3–6 Unwritten Pages instead. |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `the_silence_warrior_wpn` | Warrior | rapier | Hush | 70 | Hits silence enemies (they can't cast for 1 s). | `dawn_foil` |
| `the_silence_mage_wpn` | Mage | tome | Blank Codex | 60 | Every 5 spells writes a sentence: a nova (60) · 0 mana cost every 5th spell. | `quartz_lexicon` |
| `the_silence_ranger_wpn` | Ranger | longbow | Quillshot | 72 | Arrows erase enemy projectiles they pass through. | `radiant_farshot` |
| `the_silence_summoner_wpn` | Summoner | staff | Pen of Nobody | 40 | Summons an unwritten echo that copies your last attack. | `lumen_blob_staff` |

**Armor drop (15% chance — one random piece)** — set: *Unwritten Linens*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `unwritten_mask` — Blank Mask | head | 14 | Unheard: enemies notice you at 50% range; your footsteps are silent. |
| `unwritten_wraps` — Inked Wraps | body | 16 | ″ |
| `unwritten_steps` — Quiet Steps | legs | 13 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `written_name` — A Name, Written Down | Immune to Silenced, Unremembered and Erased Step; +8% crit. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `the_silence_pet` — Ink Blot | Floats beside you and writes your kill count in the air. | A drifting drop of ink with a tiny blank face. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `the_silence_mount` — The Door | 2.4× walk | Phases through 1-tile walls | 'Door Handle' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `inked_skin` — Inked Skin | Faint handwriting all over your body (dye). |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `unwritten_page` — Unwritten Page | 3–6 | Unwritten Linens, lore books |
| `silence_essence` — Silence Essence | 1–2 | Endgame recipes |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no progression gate — side boss) |
| New crafting station | — |
| New area access | — |
| New NPC | The Chronicler finishes the true history (new dialogue) |
| World state change | 'Remembered' flag: the ending epilogue gains its true final paragraph |
| New recipes | Unwritten Linens |
| New ability | Hush Step (silent walking: enemy notice range −30%) |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Text on its body drifts, hand on the door |
| Move (phasing) | 6 | Sinks into / glides out of stone |
| Telegraph | 2 | Letters gather / finger rises |
| Attack A — Erase | 4 | Hand sweeps → letters spill → tiles fade |
| Attack B — Hush | 4 | Finger to lips → 'shh' ripple |
| Attack C — Portal Door | 4 | Draws an oval → it lights |
| Cast — Unremember / The Gap | 6 | Letters peel from the screen / world turns to paper |
| Surface | 3 | Leans out of a wall |
| Hurt | 2 | A line on its body becomes readable |
| Phase transition | 3 | Turns to face the door |
| Death | 8 | Writing fills its whole body, it becomes a page, the page turns |
| **Total frames** | **46** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A hunt, not a duel: it never touches you, but it takes away everything you rely on until you're fighting in grey silence with no HUD. Winning feels like remembering something you didn't know you'd forgotten — the screen fills back up with color and sound, and you get the truth.

<a id="boss-tides-of-vael"></a>
---

### O5. The Tides of Vael
*Mother of Wrecks*

Reference art: `boss_optional_05_tides_of_vael.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `tides_of_vael` |
| Biome + depth band | World-edge ocean — Surface, at the world-edge ocean (the last pier; water arena) |
| Progression tier | O5 (fights at gear tier 5) · optional |
| Order in progression | Before: Best after The Drowned Choir-Below (#8) · After: — (optional) |
| Fighting archetype | Archer (ranged) |
| Fight method | **Swimming** — Lives in the open sea next to the last pier; rises, swims under the surface and throws wreckage. Water arena only. |
| Movement speed | 7 swim tiles/s |
| Sprite size | 160 × 144 world px (player is 28 × 44) |
| Counters / weak to | Counters **Ranger, Warrior** · weak to **Mage, Summoner** |
| Why | Her water body swallows projectiles (ranged ×0.6 unless you hit the mask face: ×1.5) and drags melee (warrior ×0.85). Storm magic arcs through water (mage ×1.25, storm ×1.5) and minions don't drown (summoner ×1.15). |

**Lore hook.** Fenn was the port city. When the Wells sealed, Fenn's sailors tried to find another way down — by sea, past the edge of the world. Every ship sank. The sea kept them: wheels, bells, anchors, the faces of the drowned. Their grief stood up out of the water as her. She calls everyone who comes to the shore her children, and she wants them home.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Crab claws holding anchors | Anchor Swing on chains; Claw Snap up close. |
| Wreckage inside her body: ship's wheel, little ship, oars, planks | Wreck Throw: the wheel rolls, oars spin, planks fly. |
| Bronze ship's bell | Bell Toll: a sonic ring that makes you seasick. |
| Drowned faces / masks swirling in her | Soul Masks (phase 3) and Drowned Crew summons. |
| Halo of spray | Waterspout (phase 3). |
| Fish and crabs in the water | Fodder that bursts out of each wave. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `wreck_bell` — Wreck Bell |
| Recipe | 1 Well Bell + 10 Raw Fish + 5 Gold Bar + 1 Aquamarine @ Anvil |
| Where it's used | Rung at the end of a pier or beach at the world-edge ocean |
| Time of day | Night, at high tide (10:00–18:00) |
| What happens | You ring the bell. The tide pulls back too far, exposing wrecks on the sea floor; then the water comes back as a woman, wreckage turning inside her, screaming through a drowned mask (3.5 s). Title card: 'THE TIDES OF VAEL — Mother of Wrecks'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Catch 30 fish |
| Condition 2 | Loot 3 shipwreck chests on the coast |
| Condition 3 | Stand on the last pier at night during rain |
| Trigger once all are met | A bell rings under the waves; she rises 5 s later. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling (placed on a beach) |
| Cost | 35% of current HP + 10 Raw Fish |
| Where | World-edge coast only |
| Depth | Surface |

**Warning message** (bottom of screen, 3.5 s, red `#FF4A3D`, 60 characters):
`The tide pulls back too far. A bell rings under the waves...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 12,000 | Optional, ~tier 5 |
| Defense | 24 | Health: damage − defense/2, min 1 (caps the reduction at 50% of a typical hit at this tier) |
| Contact damage | 42 |  |
| Melee damage | 50 | Claw Snap / Anchor Swing |
| Ranged damage | 44 | Wreckage |
| Magic damage | 50 | Tidal Wash / Bell Toll 30 |
| Summon damage | 26 | Drowned Crew contact |
| Knockback resist | 1.00 |  |
| Move speed | 7 tiles/s | Swim |
| Attack speed | 1 attacks/s |  |
| Sight range | 60 tiles |  |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×0.85 · Ranger ×0.6 · Mage ×1.25 · Summoner ×1.15

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Undertow** (`undertow`) | Claw Snap, Tidal Wash | 3 s | Pulled down/toward her at 2 t/s and you can't jump out of the water. | Dark water tendrils drag at the feet. |
| **Seasick** (`seasick`) | Bell Toll | 2 s | Confusion: left and right are inverted. | The camera rocks side to side. |
| **Brine-Soaked** (`brine_soaked`) | Any splash hit | 6 s | Heavy: fall speed ×1.4, dash disabled. | Dripping sprite, darker colors. |

| Player effect type | This boss |
|---|---|
| Status | Undertow (pull) · Seasick (inverted controls) · Brine-Soaked (heavy) |
| Screen | Rocking camera sway, water droplets on screen, storm darkening |
| Movement | Waves push you along the pier; Waterspout lifts and drops you |
| Resource drain | Breath while submerged (until breath exists: −2 HP/s underwater) |

#### Phases
- **Phase 1 — Swell (100%–60%):** Rises out of the sea beside the pier: Anchor Swing, Wreck Throw, Bell Toll, Claw Snap.
- **Phase 2 — Storm (60%–30%):** A storm: Tidal Wash sweeps the pier every 8 s (jump it), Drowned Crew climb onto the pier.
- **Phase 3 — Grief (30%–0%):** She screams: Soul Masks home in, her halo spins into a Waterspout.
- **Enrage — You retreat more than 30 tiles inland:** 'Flood': the waves follow you inland, +40% damage.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `surge` Surge | Swims an arc around the pier, half-submerged. | — | 2.0 s | 42 (contact) | — | next in phase pattern |
| `anchor_swing` Anchor Swing | An anchor on a chain swings a 180° arc of radius 8 tiles across the pier. | 0.8 s — Chain rattles, anchor lifts | 1.0 s | 50 | 4.0 s | surge |
| `wreck_throw` Wreck Throw | Throws the next wreck piece: wheel (rolls), oar (spins, boomerang), 5 planks (volley). | 0.6 s — The piece rises out of her body | 1.0 s | 44 | 3.0 s | surge |
| `bell_toll` Bell Toll | The bell rings: an expanding ring (radius 12). Seasick 2 s. | 1.0 s — Bell glows bronze, a low pre-ring | 0.8 s | 30 | 7.0 s | surge |
| `claw_snap` Claw Snap | If you're within 4 tiles: claws snap. +Undertow. | 0.4 s — Claws open wide | 0.3 s | 50 | 3.0 s | surge |
| `tidal_wash` Tidal Wash *(P2+)* | A 3-tile-high wave crosses the whole pier at 14 t/s. Jump it or get pushed and soaked. | 1.5 s — The horizon rises; roar builds | 2.0 s | 40 | 8.0 s | surge |
| `drowned_crew` Drowned Crew *(P2+)* | 3 sailors (140 HP, 30 contact) climb onto the pier. Max 6. | 1.0 s — Masks drift to the surface | 0.8 s | 30 | 12.0 s | surge |
| `soul_masks` Soul Masks *(P3+)* | 6 masks fly out and home on you. | 0.8 s — Her face screams | 3.0 s | 26 | 6.0 s | surge |
| `waterspout` Waterspout *(P3+)* | Her halo spins into a spout under you: lifts you up 8 tiles, then drops you (12 + fall). | 1.0 s — Spray circle on the pier under you | 1.5 s | 12 | 9.0 s | surge |

**Pattern loop (deterministic, never random per tick):** Phase 1: wreck_throw → surge → anchor_swing → bell_toll → claw_snap → wreck_throw → (repeat) · Phase 2: tidal_wash → wreck_throw → drowned_crew → anchor_swing → bell_toll → claw_snap → (repeat) · Phase 3: soul_masks → tidal_wash → waterspout → wreck_throw → anchor_swing → bell_toll → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Storm-dark sea (0.30, 0.40, 0.55); lightning flashes in phase 2 |
| Boss light | Pale sea-glow from her body (radius 6), the mask is lit |
| Flashes | Lightning-white flashes (random every 6–10 s in phase 2+), bronze flash on Bell Toll |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Mother of Wrecks** (`boss_o5_tides_of_vael_mother_of_wrecks.ogg`) |
| Mood | Epic, salty, grieving |
| Tempo | 124 BPM |
| Key / mode | D Dorian |
| Time signature | 6/8 |
| Primary instruments | Tin whistle, Trombones, Contrabass ostinato, Ocean drum & timpani rolls, Low male choir ('heave'), Seashore swell |
| What it evokes | A sea shanty sung by drowned sailors while the storm keeps time. |
| Reference | Assassin's Creed IV — shanties meets Pirates of the Caribbean — 'Davy Jones' |
| Duration | 128 bars ≈ 2:03 loop |
| Loop point | bar 128 → bar 1 |
| Entrance stinger | A ship's bell, the tide sucking out, whistle cry over a timpani roll — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | The Sea Screams | A woman's scream inside a crashing wave (2.0 s) | `sfx/tides_of_vael/roar.ogg` |
| hurt | Splash | Water splash + wood knock (0.3 s) | `sfx/tides_of_vael/hurt.ogg` |
| melee | Anchor Swing | Chain rattle + heavy whoosh (0.8 s) | `sfx/tides_of_vael/melee.ogg` |
| projectile | Wreck Throw | Creaking wood whirling (0.6 s) | `sfx/tides_of_vael/projectile.ogg` |
| spell | Bell Toll | Deep bronze bell with wobble (1.4 s) | `sfx/tides_of_vael/spell.ogg` |
| summon | Drowned Crew | Gurgling 'heave-ho' voices (1.0 s) | `sfx/tides_of_vael/summon.ogg` |
| aoe | Tidal Wash | Huge wave roar crashing across wood (2.0 s) | `sfx/tides_of_vael/aoe.ogg` |
| phase | Grief | Storm swell + scream (1.8 s) | `sfx/tides_of_vael/phase.ogg` |
| death | Low Tide | Water drains, the bell rings once more, gulls (4.0 s) | `sfx/tides_of_vael/death.ogg` |
| ambient | Last Pier | Surf, creaking pier, gulls far off (loop 10 s) | `sfx/tides_of_vael/ambient.ogg` |
| summon_item | Wreck Bell | A bell rung under water (summon item use) | `sfx/tides_of_vael/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Another little boat. Another little hull. Come, let me hold you." |
| Taunts (every 9–14 s) | "The sea took every ship that tried. What makes you special?" / "I have a thousand captains in my belly." / "Sink, little one. It's quiet at the bottom." / "Ring the bell! Ring it for the drowned!" |
| When it hits you | "Down you go." / "Come home." |
| You drop below 30% HP | "Almost home now." |
| Phase changes | "STORM!" / "WHY DID THEY ALL LEAVE ME?" |
| Enrage | "The sea goes where I go." |
| You die | "Into the wreck you go." |
| It dies | "...the tide... goes out..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `heart_of_the_tide` — Heart of the Tide | key | No progression gate. Permanent: 2× breath and +30% swim speed. |
| Coins | currency | 70 silver – 1 gold (7000–10000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `tides_of_vael_warrior_wpn` | Warrior | greatsword | Anchor of Vael | 96 | Swings pull enemies 2 tiles toward you. | `brine_colossus` |
| `tides_of_vael_mage_wpn` | Mage | scroll | Shipwreck Edict | 70 | Hurls a random wreck piece (wheel/oar/plank) · 14 mana. | `coral_edict` |
| `tides_of_vael_ranger_wpn` | Ranger | pistol | Harpoon of the Last Pier | 84 | Harpoon pulls light enemies to you. | `brine_flintlock` |
| `tides_of_vael_summoner_wpn` | Summoner | staff | Captain's Bell | 48 | Summons a drowned sailor. | `coral_familiar_staff` |

**Armor drop (15% chance — one random piece)** — set: *Wreckcaller*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `wreck_crown` — Seaweed Crown | head | 14 | Tidal: +25% speed in water; every 10 s a wave pushes nearby enemies away. |
| `wreck_hull` — Hull-Plate | body | 16 | ″ |
| `wreck_boots` — Barnacle Boots | legs | 13 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `ship_in_a_bottle` — Ship in a Bottle | Immune to Undertow, Seasick and Brine-Soaked; +1 jump in water. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `tides_of_vael_pet` — Hermit | Scuttles behind you; rings its bell-shell near buried treasure (8 tiles). | A crab living in a tiny ship's bell. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `tides_of_vael_mount` — Wreck Raft | 2.8× on water, 1.0× on land | Rides waves | 'Raft Lashing' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `seaweed_wig` — Seaweed Wig | Long dripping seaweed hair. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `drowned_brass` — Drowned Brass | 6–12 | Wreckcaller |
| `tide_essence` — Tide Essence | 1–3 | Tide weapons |
| `pearl_of_grief` — Pearl of Grief | 1 | Jewelry |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no progression gate — side boss) |
| New crafting station | — |
| New area access | Shipwrecks along the world-edge coast become explorable (loot) |
| New NPC | — |
| World state change | Calm seas: no more drowning currents at the world edge |
| New recipes | Wreckcaller, boats |
| New ability | — |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Water churns, wreckage turns, halo spins |
| Move | 6 | Half-submerged swim |
| Telegraph | 2 | Wreck rises / bell glows |
| Attack A — Anchor Swing | 4 | Lift → swing → slam → drag back |
| Attack B — Wreck Throw | 4 | Piece rises → throw → ripple → refill |
| Attack C — Claw Snap | 4 | Open → snap → hold → release |
| Cast / summon — Drowned Crew / Soul Masks | 6 | Masks rise to the surface and leave |
| Tidal Wash | 4 | Arms raised → wave rises → crash |
| Hurt | 2 | Splash |
| Phase transition | 3 | Screams, storm breaks |
| Death | 8 | Collapses into a wave, wreckage sinks, the mask floats |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A storm fight on a narrow pier where the sea itself attacks — every wave is a timing test. Winning feels like the storm breaking: the sea goes flat and a little crab with a bell follows you home.

<a id="boss-forgotten-king"></a>
---

### O6. The Forgotten King of Crystal
*Whose Name Was Sung Away*

Reference art: `boss_optional_06_forgotten_king_of_crystal.jpeg`

#### Identity
| Field | Value |
|---|---|
| Id | `forgotten_king` |
| Biome + depth band | Crystal Caverns secret chamber — ~180 below the surface (a sealed throne chamber behind the Choir's mural, band 140–220) |
| Progression tier | O6 (fights at gear tier 4) · optional |
| Order in progression | Before: Needs The Choir (#2); best after The Frozen Vigil (#7) · After: — (optional) |
| Fighting archetype | Caster |
| Fight method | **Teleporting** — Blinks between the 5 anchor crystals floating in a slow ring around his throne; seated in phase 1, standing in phase 2, splits into mirror images in phase 3. |
| Movement speed | 2 drift · blink to any anchor crystal tiles/s |
| Sprite size | 128 × 112 world px (player is 28 × 44) |
| Counters / weak to | Counters **Ranger, Summoner** · weak to **Warrior, Mage** |
| Why | He blinks away from 30% of incoming projectiles (ranged ×0.7) and his cold aura freezes minions for 1 s every 4 s (summoner ×0.75). Melee catches him after a blink (warrior ×1.2); fire magic shatters his ice (mage ×1.15, fire ×1.5). |

**Lore hook.** Ister was the glass city, and its king was the one who ordered the Choir of Esmer to sing the Wells shut. It worked — and the song took his name with it. Nobody remembers him; not his city, not his singers. He sat down on his throne in the dark and froze there, with a black heart and a crown that keeps growing. He hates the Choir for forgetting him, and you for never having known.

**Particles in the art → used as attacks**
| Element in the art | How the fight uses it |
|---|---|
| Six dark crystals floating around the throne | His teleport anchors (300 HP each — break them to pin him) and Shard Cascade guns. |
| Ice spikes around the base | Ice Spikes: erupt in a line toward you. |
| Black crystal heart | Heart Beam (curse). |
| Crown of clear and pink crystals | Crown Prism lasers (phase 2). |
| The throne | Royal Summons pulls you to kneel before it. |

#### Summoning — 3 methods
**Method A — Crafted summon item (preferred)**
| Field | Value |
|---|---|
| Summon item | `forgotten_crown` — Forgotten Crown |
| Recipe | 1 Well Crown + 20 Crystal Shard + 1 Silent Note @ Prism Bench |
| Where it's used | In the secret throne chamber behind the Choir's mural (Crystal Caverns, depth 140–220) |
| Time of day | Midnight (14:00) |
| What happens | You set the crown on the empty throne. The ice on the throne thickens into a seated figure; six black crystals rise around it and his red eyes open (3 s). The title card is blank for a beat, then letters force themselves in: 'THE FORGOTTEN KING OF CRYSTAL — Whose Name Was Sung Away'. |

**Method B — Conditional summon**
| Field | Value |
|---|---|
| Condition 1 | Defeat The Choir |
| Condition 2 | Break the Choir's mural (a cracked crystal wall at depth 140–220) to find the chamber |
| Condition 3 | Place 3 Choir Shards on the empty throne at midnight (14:00) |
| Trigger once all are met | The throne answers; he forms out of the ice. |
| Warning shown? | Yes |

**Method C — Force-summon (always available)**
| Field | Value |
|---|---|
| Item / action | Offer at an Altar of Calling (inside the chamber) |
| Cost | 35% of current HP + 10 Crystal Shard |
| Where | The secret chamber only |
| Depth | 140–220 |

**Warning message** (bottom of screen, 3.5 s, yellow `#FFD84A`, 61 characters):
`The crystals turn to face you. A throne creaks in the dark...`

#### Stats
| Stat | Value | Notes |
|---|---|---|
| Max HP | 10,000 | Optional, ~tier 4.5 |
| Defense | 20 | Phase 1 on the throne: 30 |
| Contact damage | 32 |  |
| Melee damage | — | — (Royal Summons slam 30) |
| Ranged damage | 38 | Crystal shard |
| Magic damage | 52 | Heart Beam (+curse) |
| Summon damage | 24 | Crystal courtier contact |
| Knockback resist | 1.00 |  |
| Move speed | 2 tiles/s | Blinks |
| Attack speed | 1 attacks/s |  |
| Sight range | 54 tiles |  |

Class damage multipliers (applied in `BossHealth` before defense): Warrior ×1.2 · Ranger ×0.7 · Mage ×1.15 · Summoner ×0.75

#### Signature status effect(s) on the player
| Effect | How applied | Duration | Effect | Visual cue |
|---|---|---|---|---|
| **Crystallized** (`crystallized`) | Shards, Ice Spikes (+25% each) | builds to 100%, decays 10%/s after 3 s | At 100% you're ENCASED for 2 s (can't act), then take 20 when it breaks. | Crystal grows over you in visible stages. |
| **Forgotten** (`forgotten`) | Heart Beam | 6 s | Curse: you can't heal. | Your hearts turn grey with a crack. |

| Player effect type | This boss |
|---|---|
| Status | Crystallized (build-up → Encased stun) · Forgotten (Curse: no healing) |
| Screen | Prismatic refraction around the edges, crystal crackle vignette |
| Movement | Royal Summons teleports you to kneel before the throne |
| Resource drain | Mana: −5 per crown hit |

#### Phases
- **Phase 1 — Audience (100%–60%):** Seated: blinks the throne between anchor crystals, Shard Cascade, Ice Spikes, Heart Beam, Royal Summons.
- **Phase 2 — Coronation (60%–30%):** Stands up (throne empty): Crown Prism lasers, Crystal Courtiers.
- **Phase 3 — Forgotten (30%–0%):** The crown shatters: he splits into 3 mirror images (Mirror Court). Only the real one has red eyes; fakes shatter in one hit.
- **Enrage — You leave the chamber:** 'Banished': crystal walls seal the chamber and he gains +50% damage.

#### Attack pattern (state machine)
| State | What it does | Telegraph | Duration | Damage | Cooldown | Next state |
|---|---|---|---|---|---|---|
| `throne_idle` Throne Idle | Sits; the anchor crystals orbit slowly. | — | 1.5 s | 32 (contact) | — | next in phase pattern |
| `blink` Blink | Teleports to an anchor crystal (and the throne with him in phase 1). Also triggered by 30% of your projectiles. | 0.4 s — The destination crystal flashes; an afterimage stays | 0.2 s | 0 | 3.0 s | next in phase pattern |
| `shard_cascade` Shard Cascade | Every anchor crystal fires a shard at you. | 0.6 s — All crystals turn to point at you | 0.6 s | 38 | 3.0 s | throne_idle |
| `ice_spikes` Ice Spikes | Spikes erupt in a line from him toward you, one tile at a time (12 t/s). +Crystallized. | 0.8 s — A sparkle line runs across the floor | 1.2 s | 34 | 4.0 s | throne_idle |
| `heart_beam` Heart Beam | The black heart fires a 1 s beam. Forgotten (no healing) 6 s. | 1.2 s — Heart throbs with a dark pulse | 1.0 s | 52 | 7.0 s | throne_idle |
| `royal_summons` Royal Summons | Pulls you to his feet (6 t/s) and slams you down (30). | 1.0 s — Raises one hand, a regal chord | 0.8 s | 30 | 9.0 s | shard_cascade |
| `courtiers` Crystal Courtiers *(P2+)* | 2 courtiers (150 HP, 24 contact) that reflect projectiles from the front. Max 4. | 1.0 s — Two statues crack free of the walls | 0.6 s | 24 | 12.0 s | throne_idle |
| `crown_prism` Crown Prism *(P2+)* | 3 lasers from the crown rotate for 2 s (ticks every 0.25 s). | 0.8 s — Crown crystals flare pink | 2.0 s | 14 | 8.0 s | throne_idle |
| `mirror_court` Mirror Court *(P3+)* | Splits into 3; fakes cast fake shards (harmless), the real one casts real ones. 6 s. | 1.0 s — His image doubles, then triples | 6.0 s | 38 | 12.0 s | throne_idle |

**Pattern loop (deterministic, never random per tick):** Phase 1: shard_cascade → blink → ice_spikes → throne_idle → heart_beam → blink → royal_summons → (repeat) · Phase 2: crown_prism → blink → courtiers → shard_cascade → heart_beam → ice_spikes → blink → (repeat) · Phase 3: mirror_court → blink → crown_prism → ice_spikes → heart_beam → shard_cascade → blink → (repeat)

#### Lighting during the fight
| Layer | Spec |
|---|---|
| Arena ambient | Cold blue-violet crystal light (0.40, 0.45, 0.70) |
| Boss light | Red eye glow (radius 2) and a dark violet heart pulse; anchor crystals glow faintly |
| Flashes | Prism flash on each blink; pink flash on Crown Prism |

#### Soundtrack theme
| Field | Value |
|---|---|
| Track name | **Coronation in Ice** (`boss_o6_forgotten_king_coronation_in_ice.ogg`) |
| Mood | Stately, decayed, bitter |
| Tempo | 104 BPM |
| Key / mode | F♯ minor |
| Time signature | 3/4 (minuet) |
| Primary instruments | Hammered dulcimer, Solo cello, Tinker bell, Crystal pad, Viola, Soft timpani |
| What it evokes | A coronation minuet for a king nobody remembers — the Choir's own melody, turned to minor and played on cracked glass. |
| Reference | Dark Souls — 'Gwyn, Lord of Cinder' meets Bloodborne — 'Lady Maria of the Astral Clocktower' |
| Duration | 64 bars ≈ 1:50 loop |
| Loop point | bar 64 → bar 1 |
| Entrance stinger | A dulcimer arpeggio freezes mid-air, solo cello enters on a long F♯ — 4 s |

#### Sound effects
| Slot | Name | Sound | File |
|---|---|---|---|
| roar | Royal Decree | A cold regal shout echoing in crystal (1.8 s) | `sfx/forgotten_king/roar.ogg` |
| hurt | Ice Chip | Crystal chipping + a disdainful hiss (0.3 s) | `sfx/forgotten_king/hurt.ogg` |
| projectile | Shard Cascade | Six high crystal pings in sequence (0.6 s) | `sfx/forgotten_king/projectile.ogg` |
| spell | Heart Beam | Dark heartbeat into a humming beam (1.4 s) | `sfx/forgotten_king/spell.ogg` |
| summon | Courtiers Wake | Statues cracking free (1.0 s) | `sfx/forgotten_king/summon.ogg` |
| aoe | Ice Spikes | Rapid ice eruptions in a line (1.2 s) | `sfx/forgotten_king/aoe.ogg` |
| phase | Crown Shatters | Crown breaking + three echoes (1.8 s) | `sfx/forgotten_king/phase.ogg` |
| death | A Name | Glass shattering into a whisper of a name nobody hears clearly (4.0 s) | `sfx/forgotten_king/death.ogg` |
| ambient | Throne Room | Creaking ice, faint dulcimer resonance (loop 8 s) | `sfx/forgotten_king/ambient.ogg` |
| summon_item | Crown Placed | Crown set on ice, it freezes (summon item use) | `sfx/forgotten_king/summon_item.ogg` |

#### Fight dialogue (speech bubble + voice blips; boss taunts the player)
| When | Lines |
|---|---|
| On spawn | "Kneel. Ah — you don't know who I am. No one does. THEY took my name." |
| Taunts (every 9–14 s) | "A peasant with a pickaxe, in MY court." / "My Choir sang for me once. Now it sings for no one." / "Bow, or be made a chandelier." / "I ruled the glass city. You rule a hole in the dirt." |
| When it hits you | "Freeze, subject." / "Forget your healing, as they forgot me." |
| You drop below 30% HP | "You'll make a fine ornament." |
| Phase changes | "Rise! The king stands!" / "Who... who am I fighting? Who am I?" |
| Enrage | "You are BANISHED from leaving." |
| You die | "Another ornament." |
| It dies | "...my name... it was... it was..." |

#### LOOT — full drop table
**Guaranteed drops (100%)**
| Item | Type | What it does |
|---|---|---|
| `unforgotten_name` — Unforgotten Name | key | No progression gate. Permanent: +1 accessory slot. |
| Coins | currency | 50 silver – 80 silver (5000–8000 copper) |

**Weapon drops (one per class; 1 guaranteed for your class, each other at 25%)**
| Weapon id | Class | Type | Name | Damage | Special | Art/rig base |
|---|---|---|---|---|---|---|
| `forgotten_king_warrior_wpn` | Warrior | warhammer | Shatterscepter | 74 | Hits spawn 3 crystal shards (10 each). | `prism_breaker` |
| `forgotten_king_mage_wpn` | Mage | tome | Blackheart Grimoire | 60 | Beam curses enemies (they take +15% damage) · 14 mana. | `quartz_lexicon` |
| `forgotten_king_ranger_wpn` | Ranger | longbow | Royal Prism Bow | 66 | Arrows refract into 3 after 6 tiles. | `shard_sightbow` |
| `forgotten_king_summoner_wpn` | Summoner | staff | Courtier's Chandelier | 42 | Summons a crystal courtier that reflects shots. | `geode_bonecaller` |

**Armor drop (15% chance — one random piece)** — set: *Glass Throne*
| Piece | Slot | Defense | Set bonus |
|---|---|---|---|
| `glass_crown` — Shattered Crown | head | 13 | Royal Blink: double-tap down to teleport 6 tiles (5 s cooldown). |
| `glass_robe` — Frostglass Robe | body | 15 | ″ |
| `glass_slippers` — Crystal Slippers | legs | 12 | ″ |

**Accessory (10% chance)**
| Accessory | Effect |
|---|---|
| `forgotten_signet` — Forgotten Signet | Immune to Crystallized and Curse; +10% magic damage. |

**Pet (5% chance)**
| Pet | Behavior | Flavor |
|---|---|---|
| `forgotten_king_pet` — Princeling Shard | Rides on your shoulder and sparkles; +5% crit chance in the Crystal Caverns. | A tiny crowned crystal with red pinpoint eyes. |

**Mount (3% chance)**
| Mount | Speed | Special | How summoned |
|---|---|---|---|
| `forgotten_king_mount` — Glass Throne | 2.0× walk | Hovers 2 tiles over the ground | 'Throne Shard' item |

**Vanity / rare (1% chance)**
| Item | What it is |
|---|---|
| `crown_of_the_forgotten` — Crown of the Forgotten (vanity) | His crystal crown. |

**Crafting materials (100%)**
| Material | Amount | Used for |
|---|---|---|
| `black_heart_crystal` — Black Heart Crystal | 1–2 | Curse weapons |
| `royal_ice` — Royal Ice | 6–12 | Glass Throne set |

#### Unlocks — what this boss gates
| Unlock | What |
|---|---|
| New ore | — (no progression gate — side boss) |
| New crafting station | — |
| New area access | — |
| New NPC | — |
| World state change | The Choir's mural becomes readable (lore); crystal chandeliers spawn as light props |
| New recipes | Glass Throne set |
| New ability | — |

#### Animation frames needed
| Animation | Frame count | Description |
|---|---|---|
| Idle | 4 | Seated, crown sparkles, heart beats |
| Move (blink) | 6 | Fade out → prism → fade in |
| Telegraph | 2 | Eyes flare / hand raised |
| Attack A — Shard Cascade | 4 | Crystals aim → fire ×3 |
| Attack B — Heart Beam | 4 | Heart throb → beam → hold → close |
| Attack C — Ice Spikes | 4 | Hand down → spikes run → fade |
| Cast / summon — Courtiers / Mirror Court | 6 | Statues crack free / he triples |
| Royal Summons | 4 | Beckon → pull → slam → sit |
| Hurt | 2 | Ice chips |
| Phase transition | 3 | Stands from the throne / crown shatters |
| Death | 8 | Cracks spread, he whispers, shatters into falling glitter |
| **Total frames** | **47** | In the game build these are driven procedurally from the cut-out sprite (see the Cline task); the counts are the hand-animated target. |

#### Fight feel
A cold, stately puzzle: you break his anchors to pin him down, then read three kings at once to find the real one. Winning feels like hearing a name nobody has said in two hundred years — almost.

