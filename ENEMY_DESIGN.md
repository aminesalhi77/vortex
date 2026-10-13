# Vortex — Enemy Design

Design only. No code and no task files. Every creature in this document comes from the 13 enemy sheets you generated; the crops are in `assets/reference/enemies/<biome>/<id>.png`.

---

## 1. THE 10 ARCHETYPES

One GDScript per archetype. Every enemy is a data row that names one of them. Movement is a separate component (`ground`, `climb`, `fly`, `hover`, `phase`, `burrow`, `rooted`), so a Charger can be a wolf on the floor or a spider on the ceiling without a new script.

| # | Archetype | Covers | Summary | Movement | Attack | Pictured users |
|---|---|---|---|---|---|---|
| 1 | Slime | wildcard | Hops at you; elites split on death | ground (hop) | contact | Mother Slime, Slimeling, Crystal Larva Swarm, Great Sporeling (4) |
| 2 | Brawler | melee ground | Walks in, winds up, swings, recovers | ground | melee | Roadside Bandit, Hollow Farmer, Fungal Grunt, Burrow Rat … (15) |
| 3 | Ranged | ranged ground | Keeps distance, telegraphs, shoots / lobs / casts | ground, hover | projectile, AoE | Hedge Hermit, Moss Hood, Bramble Archer, Waylayer … (29) |
| 4 | Charger | charger | Stalks, telegraphs, dashes in a locked line | ground, climb | contact dash | Blightback Boar, Dusk Cutthroat, Satchel Fox, Hill Wolf … (16) |
| 5 | Brute | tanky brute | Slow super-armored slams with a floor shockwave | ground | melee AoE | Bandit Chief, Cave Troll, Rock Golem, Ironclad Golem … (13) |
| 6 | Flyer | flying | Orbits, swoops through you, retreats | fly, phase | contact, pulse | Thornbee Swarm, Rootbat Swarm, Ghost Rat, Dust Wraith … (12) |
| 7 | Burrower | burrowing | Travels inside rock, erupts under you | burrow | AoE + bite | Lamp Mole, Deep Worm, Tunnel Tyrant, Spore Wyrm … (5) |
| 8 | Sentinel | stationary | Dormant until near, then fires on a fixed rhythm | rooted | beam, bite, volley | Stone Mimic, Iron Sentinel, Mimic Mother, Crystal Queen … (5) |
| 9 | Summoner | summoner | Keeps away and raises minions up to a cap | ground, climb, hover | summon | Hollow Shepherd, Druid of the Rot, Spore Caller, Rat Lord … (10) |
| 10 | Bomber | explosive | Homes in, arms a fuse, detonates | fly, ground | AoE + zone | Pebble Crab, Refraction, Poison Cloud, Ember Wisp (4) |

Shared by all ten:
- **HURT** freezes the brain, applies knockback × `(1 − knockback_resist)` and flashes white. Brutes and Sentinels flinch without losing their current state.
- **DIE** stops collisions, plays the death row, rolls the drop table, fades and frees the node.
- **SPOT** is a 0.4 s pause with a "!" pip before the first attack. This is the player's warning.
- **FLEE** (below 20% HP) is a flag in `ai_params`, used by Rogue- and Beast-class enemies only (brief §8).
- **Call for help** (brief §8): when a pack member is hit, others of the same id within 10 tiles switch to CHASE.
- **Telegraphs** come before every damaging move, and their length is data: `ai_params.telegraph`.

### 1.1 Slime — wildcard (hop + split)
| Item | Spec |
|---|---|
| Behavior | Hops toward you. Does contact damage only while airborne. Elites split into smaller slimes when they die. |
| States | IDLE → SPOT → CROUCH (telegraph) → HOP → LAND → (cooldown) → CROUCH … · HURT · DIE → SPLIT |
| Frames (22) | idle 4 · crouch 2 · hop 3 · land 2 · hurt 2 · die 6 · spawn 3 |
| Movement | ground (hop arcs only, no walking) |
| Attack | contact |
| Special | `split: {into, count}`; spawned children play the spawn row. No knockback while airborne. Contact damage only on hop frames, so a grounded slime is safe to touch. |
| Code hint | Timer-driven: `hop_interval` starts CROUCH; CROUCH plays the telegraph and then applies one impulse aimed at the player. LAND is detected on the first grounded frame. 11B's slime is this script; making it read `ai_params` turns it into the archetype. |

### 1.2 Brawler — melee ground
| Item | Spec |
|---|---|
| Behavior | Walks up to you and swings. Shield users block from the front. |
| States | IDLE → PATROL → SPOT → CHASE → WINDUP → STRIKE → RECOVER → CHASE · BLOCK · HURT · FLEE · DIE |
| Frames (26, +2 block) | idle 4 · walk 6 · windup 3 · strike 3 · recover 2 · hurt 2 · die 6 · (block 2) |
| Movement | ground (TileBody, 1-tile step-up, jumps 1-tile walls) |
| Attack | melee hitbox in front, `reach` in tiles; `combo` 1–3 strikes |
| Special | `block_front` cuts frontal damage by 80% except during RECOVER; `mirror_player` (Reflection) picks the swing or shot attack set from the player's held weapon class |
| Code hint | Enter WINDUP when the player is inside `reach`. The strike hitbox exists only on STRIKE frame 2. RECOVER is the punish window. All damage goes through `Combat.hit()`. |

### 1.3 Ranged — ranged ground (archers, throwers, casters)
| Item | Spec |
|---|---|
| Behavior | Holds `preferred_range`, aims with a visible telegraph, fires, then repositions. |
| States | IDLE → PATROL → SPOT → KITE → AIM → FIRE → RELOAD → KITE · BLINK (casters) · HURT · FLEE · DIE |
| Frames (23, +4 blink) | idle 4 · walk 6 · aim 3 · release 2 · hurt 2 · die 6 · (blink 4) |
| Movement | ground or hover |
| Attack | `mode: shot` (straight), `lob` (arc), `spell` (ground-target AoE or homing orb) |
| Special | Aim line (shot) or ground glyph (spell) for the full `telegraph`. Backs away if the player is closer than `min_range`; blinks (casters) if cornered. |
| Code hint | KITE moves along x to keep distance inside `[min_range, preferred_range]`. Projectiles are 11C's projectile class with `faction = "enemy"` and a WeaponFX sheet key, so enemy arrows and spells reuse the weapon art pipeline. |

### 1.4 Charger — dash attacker (beasts, assassins, wall-crawlers)
| Item | Spec |
|---|---|
| Behavior | Stalks to `dash_range`, telegraphs, then dashes in a locked direction and skids. |
| States | IDLE → PROWL → SPOT → STALK → TELEGRAPH → DASH → SKID → STALK · HANG/DROP (climb) · HURT · FLEE · DIE |
| Frames (27, +4 climb) | idle 4 · run 6 · telegraph 3 · dash 3 · skid 3 · hurt 2 · die 6 · (hang 2 · drop 2) |
| Movement | ground or climb (walls and ceilings) |
| Attack | contact during DASH |
| Special | DASH cannot turn. Hitting a wall stuns for 1 s. Packs circle at `orbit_radius` and dash one at a time. `steal_and_flee` (Satchel Fox); `fade` (Dusk Cutthroat) |
| Code hint | Store the dash vector at the end of TELEGRAPH and apply constant velocity for `dash_time`. Climb mode swaps the gravity vector to the surface normal. A ceiling-hanger drops when the player is within 2 tiles horizontally. |

### 1.5 Brute — tanky brute
| Item | Spec |
|---|---|
| Behavior | Slow, heavy, hard to interrupt. Long windup, huge hit, then a long recovery. |
| States | IDLE → SPOT → ADVANCE → WINDUP → SLAM → RECOVER → ADVANCE · ENRAGE (≤ 50% HP) · DIE |
| Frames (32) | idle 4 · walk 6 · windup 4 · slam 3 · recover 3 · hurt 1 (flinch) · die 8 · roar 3 |
| Movement | ground |
| Attack | melee slam + optional floor shockwave (travels along the floor, jumpable) |
| Special | Super-armor during WINDUP; `knockback_resist` 0.8–1.0. ENRAGE plays roar and cuts windup by 30%. `reflect_front` (Prism Golem), `grab_throw` (Ashen Ogre) |
| Code hint | Same skeleton as Brawler with longer timers, no HURT interrupt, and a shockwave node that walks the floor tiles at fixed speed until it hits a wall or ledge. |

### 1.6 Flyer — flying
| Item | Spec |
|---|---|
| Behavior | Ignores gravity. Bobs, orbits you, then swoops through you and retreats. |
| States | DRIFT → SPOT → ORBIT → TELEGRAPH → SWOOP → RETREAT → ORBIT · HURT · DIE |
| Frames (19) | fly 6 (also idle) · telegraph 2 · swoop 3 · hurt 2 · die 6 |
| Movement | fly (collides with tiles) or phase (passes through tiles) |
| Attack | contact on SWOOP; optional pulse (ring AoE) or pull |
| Special | Swarms (bees, bats, larvae) are one body drawn as N particles; HP scales with the particle count shown. `stress_damage` for echoes. |
| Code hint | Position is `anchor + orbit(t)` with a sine bob. SWOOP moves on a quadratic curve through the player's position at telegraph start, so the player can step off the line. |

### 1.7 Burrower — burrowing
| Item | Spec |
|---|---|
| Behavior | Travels inside solid ground (invulnerable), surfaces under you, bites, then dives again. |
| States | BURROWED → RUMBLE (telegraph) → ERUPT → EXPOSED → SUBMERGE → BURROWED · HURT (exposed only) · DIE |
| Frames (28) | emerge 4 · idle-exposed 4 · bite 3 · submerge 4 · travel mound 3 · rumble 2 · hurt 2 · die 6 |
| Movement | burrow (moves cell-to-cell through solid tiles; never edits the world) |
| Attack | eruption AoE + bite |
| Special | RUMBLE puts dust particles on the surface tile above the target for `telegraph`; EXPOSED is the damage window. Lamp Mole targets the nearest torch, not the player. Only the Tunnel Tyrant boss edits tiles (temporary, restored after the fight). |
| Code hint | No TileBody. Path through solid cells with a greedy step toward the target, using `WorldData.get_tile` to test solidity. Rendering while burrowed is only the mound sprite on the nearest surface tile. |

### 1.8 Sentinel — stationary
| Item | Spec |
|---|---|
| Behavior | Rooted. Dormant until you're close, then fires or bites on a fixed rhythm. |
| States | DORMANT → WAKE → WATCH → TELEGRAPH → ATTACK → COOLDOWN → WATCH · DISGUISE (mimics, after 10 s without a target) · HURT · DIE |
| Frames (26) | dormant 2 · wake 4 · watch 4 · telegraph 3 · attack 3 · hurt 2 · die 6 · disguise 2 |
| Movement | rooted (no knockback) |
| Attack | beam, bite (short lunge from the spot), projectile volley or summon (queens) |
| Special | Takes ×2 damage while DORMANT (reward for spotting it). Mimics stand among real cave chests. Rotating beam option (`beam_sweep_deg`). |
| Code hint | A pure timer loop with a wake radius. Beams are a RayCast2D against tiles, drawn as a stretched FX sprite. A mimic in DISGUISE uses the chest sprite and is not counted by the spawner's enemy cap. |

### 1.9 Summoner — summoner
| Item | Spec |
|---|---|
| Behavior | Keeps far away, channels to raise minions up to a cap, panics when exposed. |
| States | IDLE → SPOT → KEEP_AWAY → CHANNEL → SUMMON → COOLDOWN → KEEP_AWAY · PANIC · HURT · DIE |
| Frames (26) | idle 4 · walk 6 · channel 4 · release 2 · hurt 2 · die 6 · panic 2 |
| Movement | ground, climb or hover |
| Attack | summon (`minions.ids`, `minions.cap`) + a weak personal attack |
| Special | CHANNEL is interrupted by any hit of `interrupt_damage` or more. Minions drop nothing. `die_with_owner` makes minions crumble when the summoner dies. |
| Code hint | The minion cap counts live children by owner id. SUMMON spawns through the same spawner validation (air cell, floor below) next to the summoner, never inside walls. |

### 1.10 Bomber — explosive
| Item | Spec |
|---|---|
| Behavior | Homes in, stops, arms a visible fuse and detonates. |
| States | DRIFT → SPOT → HOME → ARM → DETONATE · FIZZLE (killed before ARM) |
| Frames (15 + shared blast FX) | move 6 · arm 4 · fizzle 3 · hurt 2 · blast FX 6 (one sheet per element, shared) |
| Movement | fly or ground |
| Attack | radial AoE, optional lingering zone (poison 4 s, burn 3 s, shrapnel) |
| Special | Stops moving during ARM, so backing off is the counterplay. The blast hits other enemies too. It never breaks tiles. |
| Code hint | ARM is a fixed `fuse` timer with the flash rate doubling each 0.25 s. DETONATE calls `Combat.hit()` on everything in the radius (player and enemies) and spawns the zone node. |

### 1.11 Bosses
A boss row uses an archetype for its base movement and attacks, plus a `boss` block that names one extension script (`extends` the archetype). That makes 11 boss scripts, each adding phases and one unique mechanic.

---

## 2. THE ROSTER

**Rules this roster follows**
- **Every creature is from your pictures:** 113 pictured enemies (including 4 minions that appear inside another enemy's picture). No new creatures were added.
- **How it reaches 200+:** each biome also has a palette variant of each of its regular enemies (same creature and sprite, recolored by a shader, stronger and deeper), plus an NG+ "Vortex-touched" variant of each elite. **Total: 113 pictured + 66 depth/night variants + 29 NG+ variants = 208.** To keep only the pictured 113, delete the variant tables; nothing else changes.
- **Depth band** means tiles below the local surface, the same measure the world generator uses (`CAVE_*_DEPTH` in `constants.gd`): Topsoil 0–20, Stonebeds 20–250, Crystal 250–500, Fungal 500–700, Ash 700–900, The Mouth 900–bedrock. VISION §2 agrees with these. `PROJECT_BRIEF.md` §4 doesn't (Stonebeds −10 to −60, Crystal −60 to −200, and so on), and neither do its boss depths. This roster follows the generator; the brief table needs correcting.
- **Names:** labelled pictures keep your names. Unlabelled pictures got names from me (listed per biome). Rename freely, but keep the ids stable.

| Biome | Pictured | Variants | NG+ | Total | Elites | Bosses |
|---|---|---|---|---|---|---|
| Verdant Hills | 17 | 11 | 4 | 32 | 4 | 1 |
| Topsoil Caves | 19 | 10 | 5 | 34 | 5 | 2 |
| Stonebeds | 18 | 12 | 4 | 34 | 4 | 2 |
| Crystal Caverns | 17 | 11 | 4 | 32 | 4 | 2 |
| Fungal Deeps | 17 | 11 | 4 | 32 | 4 | 2 |
| Ash Halls | 17 | 11 | 4 | 32 | 4 | 2 |
| The Mouth | 8 | 0 | 4 | 12 | 4 | 0 |
| **Total** | **113** | **66** | **29** | **208** | **29** | **11** |

### 2.1 Verdant Hills (surface): 32 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Roadside Bandit | Brawler | — | Surface (night) | Red-bandana thug: spiked-club swing, knife jab when you hug him. | `roadside_bandit.png` |
| Blightback Boar | Charger | — | Surface (day+night) | Moss-blighted boar. Paws the ground, then gores in a straight line. Passive by day until hit. | `blightback_boar.png` |
| Hollow Farmer | Brawler | — | Surface (night) | Straw-hatted villager from the emptied cities. Shambles, hooks with a sickle. | `hollow_farmer.png` |
| Hedge Hermit | Ranged | — | Surface (night) | Pointy-eared hedge wizard. Lobs arcing green wisp-bolts. | `hedge_hermit.png` |
| Moss Hood | Ranged | — | Surface (night) | Lichen-cloaked druid with green eyes. Roots burst from the ground under you. | `moss_hood.png` |
| Bramble Archer | Ranged | — | Surface (night) | Wiry green-skinned archer. Thorn arrows, keeps 8 tiles away. | `bramble_archer.png` |
| Waylayer | Ranged | — | Surface (night) | Masked road crossbowman. One heavy bolt, then backs off to reload. | `waylayer.png` |
| Dusk Cutthroat | Charger | — | Surface (night) | Small hooded shadow. Fades out, reappears behind you and dash-stabs. | `dusk_cutthroat.png` |
| Satchel Fox | Charger | — | Surface (day+night) | Fox with a courier satchel. Nips and bolts; run it down for the satchel loot. | `satchel_fox.png` |
| Hill Wolf | Charger | — | Surface (night) | Grey wolf. Packs of 2-3 that circle before lunging. | `hill_wolf.png` |
| Thornbee Swarm | Flyer | — | Surface (day+night) | Three fat bees moving as one body. Poison sting. Passive by day until hit. | `thornbee_swarm.png` |
| Hollow Sheep | Charger | minion | Surface (night) | Glow-eyed sheep. Head-butts. Only appears with the Hollow Shepherd. | in `hollow_shepherd` |
| Hollow Shepherd | Summoner | Elite | Surface (night) | Sack-hooded shepherd with crook and green lantern-staff. Herds Hollow Sheep at you (cap 3). | `hollow_shepherd.png` |
| Alpha Wolf | Charger | Elite | Surface (night) | Scarred pack leader. Howl calls 2 Hill Wolves; its lunge knocks you down. | `alpha_wolf.png` |
| Bandit Chief | Brute | Elite | Surface (night) | Pauldroned axeman. Wind-up cleave with super-armor; shouts Roadside Bandits in. | `bandit_chief.png` |
| Wandering Mage | Ranged | Elite | Surface (night) | Blue-robed old mage with a spellbook. Homing blue orbs; blinks away when you close in. | `wandering_mage.png` |
| Druid of the Rot | Summoner | **BOSS** | Surface (altar, night) | Bark-faced rotting druid. BOSS: rot spreads across the grass; P1 grows Thornbee hives, P2 sinks and travels as root bumps. | `druid_of_the_rot.png` |

**Names I gave to unlabelled pictures:** Roadside Bandit, Blightback Boar, Hollow Farmer, Hedge Hermit, Moss Hood, Bramble Archer, Waylayer, Dusk Cutthroat, Satchel Fox, Hill Wolf, Thornbee Swarm, Hollow Sheep, Hollow Shepherd.

The second fox on your Verdant sheet is the same fox in another pose. It is one enemy here; use the second pose as a run-frame reference.

Day is safe (brief §17). Day spawns are only the animals, and they are `aggro: provoked` (passive until hit). Everything else is `time: night`.

**Nightfall variants** (same sprite, palette swap; 11 rows)

| Variant | Of (pictured) | Archetype | Depth band | Change |
|---|---|---|---|---|
| Nightfall Roadside Bandit | Roadside Bandit | Brawler | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Blightback Boar | Blightback Boar | Charger | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Hollow Farmer | Hollow Farmer | Brawler | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Hedge Hermit | Hedge Hermit | Ranged | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Moss Hood | Moss Hood | Ranged | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Bramble Archer | Bramble Archer | Ranged | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Waylayer | Waylayer | Ranged | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Dusk Cutthroat | Dusk Cutthroat | Charger | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Satchel Fox | Satchel Fox | Charger | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Hill Wolf | Hill Wolf | Charger | Surface (night) | Night-only, darker palette, ×1.25 |
| Nightfall Thornbee Swarm | Thornbee Swarm | Flyer | Surface (night) | Night-only, darker palette, ×1.25 |

**Vortex-touched (NG+ only, violet palette, ×1.6):** Hollow Shepherd, Alpha Wolf, Bandit Chief, Wandering Mage.

### 2.2 Topsoil Caves (depth 0–20): 34 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Fungal Grunt | Brawler | — | 1–20 | Shelf-fungus toad with a spear. 2-tile reach poke. | `fungal_grunt.png` |
| Blind Prophet | Ranged | — | 8–20 | Faceless hood tracing a rune. Rune circles appear under you and detonate after 1 s. | `blind_prophet.png` |
| Spore Caller | Summoner | — | 8–20 | Mushroom-crowned troll-thing. Shakes its staff to raise Fungal Grunts (cap 2). | `spore_caller.png` |
| Bone Thrower | Ranged | — | 1–20 | Skeleton with a bone quiver. Lobs bone javelins in an arc. | `bone_thrower.png` |
| Tunnel Scout | Ranged | — | 5–20 | Spyglass crossbow. Red aim-line for 0.8 s, then a long-range bolt. | `tunnel_scout.png` |
| Web Lurker | Charger (climb) | — | 1–20 | Red-eyed black spider. Hangs from the ceiling, drops onto you. | `web_lurker.png` |
| Lost Delver | Charger (climb) | — | 10–20 | Pale, gaunt crawler: what is left of an expedition member. Skitters along walls. | `lost_delver.png` |
| Rootbat Swarm | Flyer | — | 1–20 | Cloud of small brown bats. Erratic path, chip damage. | `rootbat_swarm.png` |
| Lamp Mole | Burrower | — | 1–20 | Miner-lamp mole. Tunnels toward light (your torches), pops up to claw. | `lamp_mole.png` |
| Slimeling | Slime | — | 1–20 | Small purple slime. Spawns alone and from a Mother Slime. | in `mother_slime` |
| Burrow Rat | Brawler | minion | 5–20 | Grey rat. Only appears with the Rat Lord. | in `rat_lord` |
| Ghost Rat | Flyer (phase) | minion | 15–20 | Spectral rat that runs through walls. Only appears with the Crowned Gnawer. | in `crowned_gnawer` |
| Cave Troll | Brute | Elite | 5–20 | Loincloth troll with a stone club. Floor slam sends a shockwave both ways. | `cave_troll.png` |
| Rat Lord | Summoner | Elite | 5–20 | Crowned rat in a red cape. Burrow Rats pour out from under the cape (cap 4). | `rat_lord.png` |
| Mother Slime | Slime | Elite | 5–20 | Huge purple slime. Splits into 3 Slimelings on death. | `mother_slime.png` |
| Bramble Shaman | Ranged | Elite | 8–20 | Feather-crowned goblin shaman. Skull-staff curse (slow) and a jade ward that blocks one hit. | `bramble_shaman.png` |
| Moldmask Crone | Ranged | Elite | 10–20 | Bark-masked crone dripping green ooze. Leaves poison puddles where her spells land. | `moldmask_crone.png` |
| The Crowned Gnawer | Summoner | **BOSS** | 15–20 (chamber) | Many-eyed crowned rat. BOSS: takes damage only while one of its eyes is open; Ghost Rats pass through walls. | `crowned_gnawer.png` |
| Web Matron | Summoner (climb) | **BOSS** | 15–20 (chamber) | Engraved giant spider. BOSS: egg sacs hatch young Web Lurkers; webs slow; retreats to the ceiling at 50%. | `web_matron.png` |

**Names I gave to unlabelled pictures:** Tunnel Scout, Web Lurker, Lost Delver, Rootbat Swarm, Lamp Mole, Slimeling, Burrow Rat, Ghost Rat, Bramble Shaman, The Crowned Gnawer, Web Matron, Moldmask Crone.

**Name clash:** "Mother Slime" is an existing Terraria enemy name, which the brief forbids. The creature stays; pick a new display name (for example "Brood Slime"). Only `display_name` changes, so the id can stay.

Topsoil is only 20 tiles deep in the generator, so all 19 share a thin band. Chambers (depth 15–20) hold the bosses.

**Rootbound variants** (same sprite, palette swap; 10 rows)

| Variant | Of (pictured) | Archetype | Depth band | Change |
|---|---|---|---|---|
| Rootbound Fungal Grunt | Fungal Grunt | Brawler | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Blind Prophet | Blind Prophet | Ranged | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Spore Caller | Spore Caller | Summoner | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Bone Thrower | Bone Thrower | Ranged | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Tunnel Scout | Tunnel Scout | Ranged | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Web Lurker | Web Lurker | Charger | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Lost Delver | Lost Delver | Charger | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Rootbat Swarm | Rootbat Swarm | Flyer | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Lamp Mole | Lamp Mole | Burrower | 10–20 | Root-brown palette, ×1.3 |
| Rootbound Slimeling | Slimeling | Slime | 10–20 | Root-brown palette, ×1.3 |

**Vortex-touched (NG+ only, violet palette, ×1.6):** Cave Troll, Rat Lord, Mother Slime, Bramble Shaman, Moldmask Crone.

### 2.3 Stonebeds (depth 20–250): 34 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Rock Golem | Brute | — | 20–150 | Mossy boulder golem. Slow, ground-pound shockwave. | `rock_golem.png` |
| Stone Mimic | Sentinel | — | 50–250 (chamber) | A stone chest that bites. Sits beside real treasure chests in chambers. | `stone_mimic.png` |
| Iron Sentinel | Sentinel | — | 80–250 | Rusted guardian with a green core. Wakes as you pass, fires a core beam. | `iron_sentinel.png` |
| Dust Wraith | Flyer | — | 40–250 | Red-eyed dust devil. Pulls you in; a hit dims your vision for 1 s. | `dust_wraith.png` |
| Geomancer | Ranged | — | 40–250 | Earth-mage with orbiting stones. Fires them one at a time. | `geomancer.png` |
| Boulder Thrower | Ranged | — | 20–200 | Caveman who hurls boulders that roll on after landing. | `boulder_thrower.png` |
| Quake Archer | Ranged | — | 20–200 | Arrows that stagger on impact. | `quake_archer.png` |
| Shard Master | Ranged | — | 120–250 | Faceless cloak crowned with floating shards. Fires shard fans. | `shard_master.png` |
| Cave Assassin | Charger | — | 40–250 | Twin-dagger cutter. Dash-slash through you. | `cave_assassin.png` |
| Stone Stalker | Charger (climb) | — | 60–250 | Rock-plated wall crawler. Pounces from walls. | `stone_stalker.png` |
| Deep Worm | Burrower | — | 100–250 | Ringed worm with a lamprey mouth. Erupts under you. | `deep_worm.png` |
| Pebble Crab | Bomber | — | 20–150 | Crab with a shell of loose stones. Curls up and bursts into pebble shrapnel. | `pebble_crab.png` |
| Golem Binder | Summoner | Elite | 60–250 | Hooded binder with a rune-egg. Animates a Rock Golem (cap 1); kill him and it crumbles. | `golem_binder.png` |
| Ironclad Golem | Brute | Elite | 120–250 | Horned iron-plated golem with mace and shield. Blocks hits from the front. | `ironclad_golem.png` |
| Dust Lord | Ranged (hover) | Elite | 150–250 | Skull-faced robe with a halo of stones. Sandstorm cone. | `dust_lord.png` |
| Shard Princess | Brawler | Elite | 150–250 | Crystal-gowned spear duelist. Lunge combos; parries if you attack mid-combo. | `shard_princess.png` |
| Mimic Mother | Sentinel | **BOSS** | 100–250 (chamber) | Giant fanged chest on a pile of gold. BOSS: tongue grab pulls you in; spits Stone Mimics; the gold is bait. | `mimic_mother.png` |
| Tunnel Tyrant | Burrower | **BOSS** | 200–250 (chamber) | Armored stone worm. BOSS: digs real (temporary) tunnels through the arena; collapses the pillars you hide behind. | `tunnel_tyrant.png` |

Brief §4 puts boss 1, "The Buried King", here at depth ~50. There is no picture of it, so the Tunnel Tyrant is proposed for that slot.

**Ironvein variants** (same sprite, palette swap; 12 rows)

| Variant | Of (pictured) | Archetype | Depth band | Change |
|---|---|---|---|---|
| Ironvein Rock Golem | Rock Golem | Brute | 135–150 | Rust-iron palette, ×1.3 |
| Ironvein Stone Mimic | Stone Mimic | Sentinel | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Iron Sentinel | Iron Sentinel | Sentinel | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Dust Wraith | Dust Wraith | Flyer | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Geomancer | Geomancer | Ranged | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Boulder Thrower | Boulder Thrower | Ranged | 135–200 | Rust-iron palette, ×1.3 |
| Ironvein Quake Archer | Quake Archer | Ranged | 135–200 | Rust-iron palette, ×1.3 |
| Ironvein Shard Master | Shard Master | Ranged | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Cave Assassin | Cave Assassin | Charger | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Stone Stalker | Stone Stalker | Charger | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Deep Worm | Deep Worm | Burrower | 135–250 | Rust-iron palette, ×1.3 |
| Ironvein Pebble Crab | Pebble Crab | Bomber | 135–150 | Rust-iron palette, ×1.3 |

**Vortex-touched (NG+ only, violet palette, ×1.6):** Golem Binder, Ironclad Golem, Dust Lord, Shard Princess.

### 2.4 Crystal Caverns (depth 250–500): 32 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Prism Golem | Brute | — | 250–500 | Magenta-cyan crystal golem. Reflects projectiles that hit its front. | `prism_golem.png` |
| Crystal Brute | Brute | — | 250–400 | Violet hulk. Leaping slam. | `crystal_brute.png` |
| Choral Wisp | Flyer | — | 250–500 | Singing cluster of shards. Chord pulse damages in a ring. | `choral_wisp.png` |
| Crystal Mage | Ranged | — | 300–500 | Shard-robed mage. Crystal bolts that split on impact. | `crystal_mage.png` |
| Refraction | Bomber | — | 250–500 | Floating white prism. Drifts close, splits into 3 rainbow beams, then shatters. | `refraction.png` |
| Shard Thrower | Ranged | — | 250–450 | Crystal-spined beast-man. Hurls shards. | `shard_thrower.png` |
| Prism Caller | Summoner | — | 300–500 | Glowing cyan spirit. Calls Choral Wisps (cap 2). | `prism_caller.png` |
| Crystal Spider | Charger (climb) | — | 250–500 | Obsidian spider with crystal spines. Ceiling drop and pounce. | `crystal_spider.png` |
| Reflection | Brawler | — | 300–500 | Mirror-man. Copies your held weapon class: swings if you swing, shoots if you shoot. | `reflection.png` |
| Crystal Larva Swarm | Slime | — | 250–500 | Heap of crystal larvae hopping as one. Splits into 2 smaller heaps. | `crystal_larva_swarm.png` |
| Prism Bat | Flyer | — | 250–500 | Iridescent bat. Swoops in arcs. | `prism_bat.png` |
| Crystal Queen | Sentinel | Elite | 350–500 | Lotus-seated crystal idol. Never moves; slow rotating beam. | `crystal_queen.png` |
| Prismatic Reflection | Brawler | Elite | 350–500 | Rainbow-cored Reflection. Changes damage element after each hit it takes. | `prismatic_reflection.png` |
| Crystal Countess | Ranged | Elite | 350–500 | Crystal-gowned noble. Fan sweeps send shard waves along the floor. | `crystal_countess.png` |
| Mirror Twin | Brawler | Elite | 350–500 | Two joined crystal statues. At 50% they split; each repeats the other's attacks mirrored. | `mirror_twin.png` |
| Wisp Choir | Flyer | **BOSS** | 400–500 (chamber) | Three chained wisps (cyan, pink, violet). BOSS: kill all three within 6 s or the dead ones are sung back to life. | `wisp_choir.png` |
| The Forgotten King of Crystal | Brute | **BOSS** | 400–500 (secret) | Dark crystal giant with twin spears and a pink flame fist. BOSS: armor plates shatter one by one before the body takes full damage. | `forgotten_king_of_crystal.png` |

**Names I gave to unlabelled pictures:** The Forgotten King of Crystal.

The unlabelled dark crystal giant (twin spears, pink flame fist) is named after the brief's optional boss "The Forgotten King of Crystal".

The Wisp Choir is the brief's main boss 2, "The Choir": three linked bodies matches "kill together or revive" exactly.

**Resonant variants** (same sprite, palette swap; 11 rows)

| Variant | Of (pictured) | Archetype | Depth band | Change |
|---|---|---|---|---|
| Resonant Prism Golem | Prism Golem | Brute | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Crystal Brute | Crystal Brute | Brute | 375–400 | Brighter glow palette, ×1.3 |
| Resonant Choral Wisp | Choral Wisp | Flyer | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Crystal Mage | Crystal Mage | Ranged | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Refraction | Refraction | Bomber | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Shard Thrower | Shard Thrower | Ranged | 375–450 | Brighter glow palette, ×1.3 |
| Resonant Prism Caller | Prism Caller | Summoner | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Crystal Spider | Crystal Spider | Charger | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Reflection | Reflection | Brawler | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Crystal Larva Swarm | Crystal Larva Swarm | Slime | 375–500 | Brighter glow palette, ×1.3 |
| Resonant Prism Bat | Prism Bat | Flyer | 375–500 | Brighter glow palette, ×1.3 |

**Vortex-touched (NG+ only, violet palette, ×1.6):** Crystal Queen, Prismatic Reflection, Crystal Countess, Mirror Twin.

### 2.5 Fungal Deeps (depth 500–700): 32 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Mushroom Knight | Brawler | — | 500–700 | Cap-helmed knight with sword and shield. Blocks frontal hits. | `mushroom_knight.png` |
| Rot Troll | Brute | — | 500–700 | Fungus-crusted troll with a log club. Leaves a spore puff on every slam. | `rot_troll.png` |
| Spore Priest | Ranged | — | 500–700 | Plague-masked priest. Spore orbs; heals nearby fungal enemies. | `spore_priest.png` |
| Mycelium Mage | Ranged | — | 550–700 | Tendril-robed mage. Tether beam that slows. | `mycelium_mage.png` |
| Spore Thrower | Ranged | — | 500–700 | Hunched carrier of spore sacs. Lobs sacs that leave poison clouds. | `spore_thrower.png` |
| Cap Sniper | Ranged | — | 500–700 | Hooded crossbow sniper. Long aim-line, piercing bolt. | `cap_sniper.png` |
| Rotmother Cultist | Summoner | — | 550–700 | Green-hooded cultist. Plants spore pods that hatch Cap Crawlers (cap 2). | `rotmother_cultist.png` |
| Rot Hound | Charger | — | 500–700 | Half-skeletal moss hound. Lunges, poison bite. | `rot_hound.png` |
| Cap Crawler | Charger (climb) | — | 500–700 | Mushroom-backed crawler. Walks on walls and ceilings. | `cap_crawler.png` |
| Spore Wyrm | Burrower | — | 550–700 | Spotted wyrm. Erupts, bites, dives. | `spore_wyrm.png` |
| Poison Cloud | Bomber | — | 500–700 | Living green cloud. Drifts to you and bursts into a poison zone. | `poison_cloud.png` |
| Rotfather | Charger | Elite | 550–700 | Giant wolf with a glowing mushroom grove on its back. Leaves a spore trail. | `rotfather.png` |
| Great Sporeling | Slime | Elite | 550–700 | Speckled egg-blob crowned with mushrooms. Bounces; bursts into 2 Poison Clouds. | `great_sporeling.png` |
| Mushroom Warlord | Brawler | Elite | 600–700 | Red-armored halberdier. Wide sweep, then an overhead chop. | `mushroom_warlord.png` |
| Mycelium Prophet | Ranged (hover) | Elite | 600–700 | Pale tendril ghost. Floats; tendrils lash from the floor. | `mycelium_prophet.png` |
| Fungal Queen | Sentinel | **BOSS** | 600–700 (chamber) | Six-armed queen enthroned on a stump. BOSS: never moves; spore rain and summons from the stump's mushrooms. | `fungal_queen.png` |
| Rotmother's Hand | Charger (climb) | **BOSS** | 650–700 (chamber) | A giant clawed hand with one green eye. BOSS: the eye is the weak point; spore patches regrow it unless burned with fire. | `rotmothers_hand.png` |

Your sheet labels the egg-blob both "Great Sporeling" and "Great Tfereling" (a typo); it is the Great Sporeling here.

**Overgrown variants** (same sprite, palette swap; 11 rows)

| Variant | Of (pictured) | Archetype | Depth band | Change |
|---|---|---|---|---|
| Overgrown Mushroom Knight | Mushroom Knight | Brawler | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Rot Troll | Rot Troll | Brute | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Spore Priest | Spore Priest | Ranged | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Mycelium Mage | Mycelium Mage | Ranged | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Spore Thrower | Spore Thrower | Ranged | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Cap Sniper | Cap Sniper | Ranged | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Rotmother Cultist | Rotmother Cultist | Summoner | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Rot Hound | Rot Hound | Charger | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Cap Crawler | Cap Crawler | Charger | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Spore Wyrm | Spore Wyrm | Burrower | 600–700 | Orange-cap palette, ×1.3 |
| Overgrown Poison Cloud | Poison Cloud | Bomber | 600–700 | Orange-cap palette, ×1.3 |

**Vortex-touched (NG+ only, violet palette, ×1.6):** Rotfather, Great Sporeling, Mushroom Warlord, Mycelium Prophet.

### 2.6 Ash Halls (depth 700–900): 32 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Cinder Knight | Brawler | — | 700–900 | Obsidian-armored knight with lava seams and a greatsword. | `cinder_knight.png` |
| Slag Golem | Brute | — | 700–900 | Magma-cracked golem. Leaves burning slag where it steps. | `slag_golem.png` |
| Ember Wisp | Bomber | — | 700–900 | Living flame. Rushes you and detonates (burn). | `ember_wisp.png` |
| Ash Pilgrim | Ranged | — | 700–900 | Eyeless grey-cloaked pilgrim with a torch staff. Firebolts. | `ash_pilgrim.png` |
| Soot Stalker | Ranged | — | 700–900 | Crouching crossbow assassin in soot-black leather. | `soot_stalker.png` |
| Molten Archer | Ranged | — | 750–900 | Bronze molten-skinned archer. Flaming arrows (burn). | `molten_archer.png` |
| Firewhirl Adept | Ranged (hover) | — | 750–900 | Hooded caster riding a floating rock. Sends fire tornadoes along the ground. | `firewhirl_adept.png` |
| Ember Cultist | Summoner | — | 700–900 | Small hooded cultist with a sparking staff. Calls Ember Wisps (cap 3). | `ember_cultist.png` |
| Smoke Shade | Flyer (phase) | — | 700–900 | Grey smoke ghost with red eyes. Drifts through walls; dims nearby light. | `smoke_shade.png` |
| Magma Hound | Charger | — | 700–900 | Lava-cracked hound. Lunge leaves a fire streak. | `magma_hound.png` |
| Magma Worm | Burrower | — | 750–900 | Molten worm. Swims through lava and rock alike. | `magma_worm.png` |
| Ashen Ogre | Brute | Elite | 750–900 | Ash-grey ogre with ember-burnt feet. Grabs and throws you. | `ashen_ogre.png` |
| Molten Knight | Brawler | Elite | 800–900 | Heart-core knight with a jagged greatsword. 3-hit combo; the core is exposed after it. | `molten_knight.png` |
| Fire Lord | Ranged (hover) | Elite | 800–900 | Crowned silhouette in a mantle of flame. Fire rain on telegraphed columns. | `fire_lord.png` |
| Ash Wraith Lord | Flyer | Elite | 800–900 | Skeletal reaper in ash robes with a molten scythe. Sweeping scythe arcs. | `ash_wraith_lord.png` |
| Obsidian King | Brute | **BOSS** | 850–900 (chamber) | Rune-pillared obsidian titan with a spear-staff. BOSS: the arena is a bridge over lava; his slams break bridge sections. | `obsidian_king.png` |
| The Smoldering | Brute | **BOSS** | 800–900 (chamber) | Black-rock colossus with white-hot fists. BOSS: chamber lava rises each phase; fist slams leave fire pools. | `the_smoldering.png` |

**Names I gave to unlabelled pictures:** Cinder Knight, Slag Golem, Ashen Ogre, Ember Wisp, Ash Pilgrim, Soot Stalker, Molten Archer, Firewhirl Adept, Ember Cultist, Smoke Shade, Magma Hound, Magma Worm.

Typos fixed: "Molen Knight" is the Molten Knight. "Ash Wraith Lord" is printed 3 times on the boss sheet; it is the skeletal reaper.

None of the 12 regulars on the first Ash sheet had labels; all their names are new.

**White-hot variants** (same sprite, palette swap; 11 rows)

| Variant | Of (pictured) | Archetype | Depth band | Change |
|---|---|---|---|---|
| White-hot Cinder Knight | Cinder Knight | Brawler | 800–900 | Brighter core palette, ×1.3 |
| White-hot Slag Golem | Slag Golem | Brute | 800–900 | Brighter core palette, ×1.3 |
| White-hot Ember Wisp | Ember Wisp | Bomber | 800–900 | Brighter core palette, ×1.3 |
| White-hot Ash Pilgrim | Ash Pilgrim | Ranged | 800–900 | Brighter core palette, ×1.3 |
| White-hot Soot Stalker | Soot Stalker | Ranged | 800–900 | Brighter core palette, ×1.3 |
| White-hot Molten Archer | Molten Archer | Ranged | 800–900 | Brighter core palette, ×1.3 |
| White-hot Firewhirl Adept | Firewhirl Adept | Ranged | 800–900 | Brighter core palette, ×1.3 |
| White-hot Ember Cultist | Ember Cultist | Summoner | 800–900 | Brighter core palette, ×1.3 |
| White-hot Smoke Shade | Smoke Shade | Flyer | 800–900 | Brighter core palette, ×1.3 |
| White-hot Magma Hound | Magma Hound | Charger | 800–900 | Brighter core palette, ×1.3 |
| White-hot Magma Worm | Magma Worm | Burrower | 800–900 | Brighter core palette, ×1.3 |

**Vortex-touched (NG+ only, violet palette, ×1.6):** Ashen Ogre, Molten Knight, Fire Lord, Ash Wraith Lord.

### 2.7 The Mouth (depth 900–bedrock): 12 enemies

| Enemy name | Archetype | Is elite | Depth band | One-line flavor | Picture |
|---|---|---|---|---|---|
| Pale Echo | Flyer | — | 900–bedrock | Glowing child-spirit. Drifts toward you. Hurts Stress, not Health. | `pale_echo.png` |
| Unmade Man | Brawler | — | 900–bedrock | Half-dissolved man. Moves only while you face away. Hurts Stress. | `unmade_man.png` |
| Afterimage | Flyer (phase) | — | 900–bedrock | Blurred figure replaying your last 3 s of movement. Hurts Stress. | `afterimage.png` |
| Smiling Sheet | Flyer | — | 900–bedrock | Waving sheet-ghost. Never hurts you; Stress drains while it is near. | `smiling_sheet.png` |
| Voidwarden | Brawler | Elite | 900–bedrock | Obsidian-plated spear knight with violet seams. 3-tile reach thrusts. | `voidwarden.png` |
| Silent Archivist | Ranged (hover) | Elite | 900–bedrock | Empty hood ringed by torn pages. Pages fly as homing blades; drops journal pages. | `silent_archivist.png` |
| Hollow Paladin | Brute | Elite | 900–bedrock | Expedition knight whose helmet holds only void. Spiked mace. | `hollow_paladin.png` |
| Shattered Expeditioner | Brawler | Elite | 900–bedrock | Cracked shadow with a broken sword. Reforms once after death unless killed in light. | `shattered_expeditioner.png` |

**Names I gave to unlabelled pictures:** Pale Echo, Unmade Man, Afterimage, Smiling Sheet, Voidwarden, Silent Archivist, Hollow Paladin, Shattered Expeditioner.

**Lore conflict.** The brief says the Mouth has "no enemies, atmosphere and the final choice", but your sheet has 8 figures. Proposed resolution:
- The 4 **echoes** (Pale Echo, Unmade Man, Afterimage, Smiling Sheet) have `faction: echo`. They raise Stress (brief §7) instead of hurting, so the Mouth stays enemy-free in combat terms but is still unsettling. The Smiling Sheet is the one kind presence: Stress drains while it is near.
- The 4 **guards** are hostile elites that spawn only in the outer rim, before the final chamber.
- The Mouth gets no depth variants, and its boss (The Mouth itself, brief main boss 5) has no picture.
- If you would rather keep the Mouth strictly empty, move the 4 guards to Ash Halls depth 850–900 and keep the echoes.

**Vortex-touched (NG+ only, violet palette, ×1.6):** Voidwarden, Silent Archivist, Hollow Paladin, Shattered Expeditioner.


### 2.8 Boss summary

| Boss | Biome | Archetype | Unique mechanic | Brief §10 slot |
|---|---|---|---|---|
| Druid of the Rot | Verdant Hills | Summoner | Rot spreads over grass tiles and drains HP while you stand on it. P1 grows Thornbee hives; P2 sinks and travels as root bumps (burrow movement). | Optional 6: Warden of the Deep Verdant |
| The Crowned Gnawer | Topsoil Caves | Summoner | Takes damage only while one of its 7 eyes is open; the eyes open in sequence. Ghost Rats run through walls. | New |
| Web Matron | Topsoil Caves | Summoner (climb) | Egg sacs hatch young Web Lurkers (shown at 0.6 scale); webs slow you; retreats to the ceiling at 50%. | New |
| Tunnel Tyrant | Stonebeds | Burrower | Digs temporary tunnels through the arena and collapses the pillars you hide behind. The tiles are restored after the fight. | Main 1, if you don't make art for "The Buried King" |
| Mimic Mother | Stonebeds | Sentinel | Tongue grab pulls you in; spits Stone Mimics; the gold pile is a lure. | New |
| Wisp Choir | Crystal Caverns | Flyer | Three linked wisps. Kill all three within 6 s or the dead ones are sung back to life. | Main 2: The Choir ("kill together or revive") |
| The Forgotten King of Crystal | Crystal Caverns | Brute | Armor plates shatter one by one; the body takes 25% damage until a plate breaks. | Optional 16: The Forgotten King of Crystal |
| Rotmother's Hand | Fungal Deeps | Charger (climb) | The eye is the only weak point. Spore patches regrow the hand unless burned with fire damage. | Main 3: The Rotmother ("burn spores") |
| Fungal Queen | Fungal Deeps | Sentinel | Never moves. Spore rain on telegraphed columns; summons from the stump's mushrooms. | Optional 12: Hive Mother |
| Obsidian King | Ash Halls | Brute | The arena is a bridge over lava, and his slams break bridge sections. | Main 4: The Mouth's Keeper ("breaking bridge") |
| The Smoldering | Ash Halls | Brute | Chamber lava rises each phase; white-hot fist slams leave fire pools. | Optional 13: The Singed One |

Brief bosses with **no picture** get no row here: The Buried King (unless the Tunnel Tyrant takes its slot), The Mouth (main boss 5), The Iron Congregation, The Frozen Vigil, The Drowned Choir-Below, The First Visitor, The Grinning Trader, The Silence and The Tides of Vael. The 9 city sigils (`sigil_of_aldren` … `sigil_of_ister`, already in `items_catalog.json`) fit as boss drops for the "Seal" ending.

---

## 3. THE BESTIARY DATA SCHEMA

**Files**
- `data/enemies/<biome>.json`: 7 files of about 30 rows each, easier to review than one 208-row file.
- `data/archetypes.json`: the default `ai_params`, sheet row layout and base stats per archetype.
- `data/drop_tables.json`: drop tables by id, with item ids checked against `items_catalog.json`.
- `data/palettes/`: an 8×1 PNG colour ramp per variant palette.

Spawning follows the existing 11B rules: a cave air cell with 2 air tiles above and solid ground below, depth inside the band, and only underground.

### 3.1 Full entry

```json
{
  "id": "mother_slime",
  "display_name": "Mother Slime",
  "archetype": "slime",
  "class": "Beast",
  "faction": "wild",
  "biome": "topsoil_caves",
  "tier": "elite",
  "is_elite": true,
  "is_boss": false,
  "variant_of": null,
  "depth_min": 5,
  "depth_max": 20,
  "spawn": {
    "weight": 3,
    "time": "any",
    "where": "cave_floor",
    "group": [1, 1],
    "max_alive": 1,
    "max_light": 0.6,
    "aggro": "sight",
    "ng_plus_only": false
  },
  "stats": {
    "hp": 60,
    "damage": 16,
    "defense": 0,
    "speed": 50,
    "knockback_resist": 0.5
  },
  "resist": { "slash": 1.0, "pierce": 0.75, "blunt": 1.25, "fire": 1.5, "poison": 0.0, "frost": 1.0, "shock": 1.0, "void": 1.0 },
  "immune": ["poison"],
  "on_hit": [ { "status": "slow", "chance": 0.3, "duration": 1.5 } ],
  "movement": "ground",
  "ai_params": {
    "hop_height": 2.5,
    "hop_distance": 4.0,
    "hop_interval": 1.4,
    "telegraph": 0.35,
    "sight_range": 14,
    "lose_range": 22,
    "attack_range": 1.5
  },
  "attacks": [
    { "id": "body_slam", "kind": "contact", "damage_mult": 1.0, "damage_type": "blunt", "active_row": "hop" }
  ],
  "split": { "into": "slimeling", "count": 3 },
  "minions": null,
  "body": { "size_class": "L", "hitbox": [40, 26] },
  "sprites": {
    "sheet": "res://assets/sprites/enemies/topsoil_caves/mother_slime.png",
    "cell": [64, 64],
    "rows": "slime",
    "palette": null,
    "fps_scale": 1.0
  },
  "light": null,
  "drop_table": "mother_slime",
  "renown": 12,
  "sound_set": "beast_wet",
  "stress_damage": 0,
  "boss": null,
  "art_ref": "res://assets/reference/enemies/topsoil_caves/mother_slime.png"
}
```

### 3.2 Field reference

| Field | Meaning |
|---|---|
| `id` | Stable snake_case key. Saves, drop tables and spawn logs use it. Never rename. |
| `display_name` | Shown on hover, in the bestiary and on the boss bar. Safe to rename. |
| `archetype` | Which of the 10 scripts runs it. |
| `class` | Brief §9 class: Brute, Caster, Archer, Summoner, Rogue, Beast, or Echo (The Mouth). It drives the hurt and death sound set, class-specific weapon bonuses and the FLEE flag. |
| `faction` | `wild` (hostile) or `echo` (deals Stress, not Health). Bomber blasts and future infighting check this. |
| `biome` | Which biome file it lives in and which spawn pool it joins. |
| `tier` | `regular`, `elite`, `boss` or `minion`. Minions never spawn on their own. |
| `is_elite` / `is_boss` | Kept as plain bools for quick checks (the boss bar, elite glow outline). They must agree with `tier`. |
| `variant_of` | null for pictured enemies. On a variant row, the base id: every field not set on the variant is inherited. |
| `depth_min` / `depth_max` | Tiles below the local surface. Negative means above the surface (Verdant Hills). |
| `spawn.weight` | Relative pick chance within the biome pool. |
| `spawn.time` | `any`, `day`, `night`. Verdant's day is safe, so most surface rows are `night`. |
| `spawn.where` | `cave_floor`, `ceiling`, `wall`, `surface`, `lava`, `chamber`, `arena`. Ceiling and wall spawns are for climb movement. |
| `spawn.group` | [min, max] spawned together (packs). |
| `spawn.max_alive` | Cap for this id near the player. |
| `spawn.max_light` | Spawns only where the light level is at or below this (brief: light affects spawns). Torches push spawns away. |
| `spawn.aggro` | `sight` (line of sight, as 06 specified), `provoked` (passive until hit: day animals) or `always`. |
| `spawn.ng_plus_only` | true on Vortex-touched rows. |
| `stats.hp` | Max HP of the 11A `Health` node. |
| `stats.damage` | Base damage. Each attack multiplies it by `damage_mult`. Contact damage uses it directly. |
| `stats.defense` | Flat reduction applied inside `Combat.hit()` (minimum 1 damage). |
| `stats.speed` | px/s for walking, flying and burrow travel. Dash speed is in `ai_params`. |
| `stats.knockback_resist` | 0 = full knockback, 1 = none. |
| `resist` | Damage multiplier per damage type (brief §8: slash, pierce, blunt, plus elements). 0 = immune, 1.5 = weak. |
| `immune` | Status effects that never apply (burn, poison, bleed, slow, stun, freeze, shock). |
| `on_hit` | Status effects this enemy applies to the player. |
| `movement` | Movement component: `ground`, `climb`, `fly`, `hover`, `phase`, `burrow`, `rooted`. |
| `ai_params` | Archetype-specific numbers. Missing keys fall back to `archetypes.json`. Tiles for distances, seconds for times. |
| `attacks` | Each attack: `kind` (`contact`, `melee`, `shot`, `lob`, `spell_aoe`, `homing`, `beam`, `pulse`, `explode`, `summon`), `damage_type`, `range`, `cooldown`, `telegraph`, and `fx` (a WeaponFX sheet key for projectiles). |
| `split` | Spawn these children on death (Slime). |
| `minions` | `{ "ids": [...], "cap": 3, "die_with_owner": true }` (Summoner). |
| `body.size_class` | S / M / L / XL / BOSS. Sets the cell size (section 5). |
| `body.hitbox` | Pixels, centred on the bottom-centre pivot. Smaller than the cell, like the player's 14×26. |
| `sprites.sheet` / `cell` | One PNG per pictured enemy; the cell size in pixels. |
| `sprites.rows` | Archetype row layout name in `archetypes.json`. |
| `sprites.palette` | Palette ramp for the swap shader. null = original colours. |
| `sprites.fps_scale` | Speeds the whole animation up or down (elites 0.85: heavier feel). |
| `light` | `{ "color", "radius" }` for glowing enemies (wisps, crystals, lava), fed into the light grid. |
| `drop_table` | Key in `drop_tables.json`. |
| `renown` | XP or renown granted (brief: renown levels). |
| `sound_set` | Hurt, death and attack sounds by class (VISION §5.2: brutes growl, casters shriek, beasts snarl). |
| `stress_damage` | Stress added on hit (echoes). Health damage is 0 for `faction: echo`. |
| `boss` | null, or the boss block below. |
| `art_ref` | Your original picture crop. Not loaded by the game; used by the art pipeline and the bestiary page. |

### 3.3 Variant row (inherits everything from the base)

```json
{
  "id": "ironvein_rock_golem",
  "variant_of": "rock_golem",
  "display_name": "Ironvein Rock Golem",
  "depth_min": 135,
  "depth_max": 250,
  "stat_mult": 1.3,
  "sprites": { "palette": "stonebeds_ironvein" },
  "spawn": { "weight": 6 }
}
```

### 3.4 Boss block

```json
"boss": {
  "slot": "main_2",
  "title": "The Choir",
  "arena": "crystal_choir_hall",
  "music": "boss_choir",
  "script": "res://scripts/enemies/bosses/wisp_choir.gd",
  "phases": [1.0, 0.6, 0.3],
  "bodies": 3,
  "revive_window": 6.0,
  "drops_once": ["sigil_of_esmer", "heart_crystal"]
}
```

### 3.5 Drop table

```json
"mother_slime": [
  { "item": "gel",           "min": 4, "max": 8, "chance": 1.0 },
  { "item": "amethyst",      "min": 1, "max": 1, "chance": 0.15 },
  { "item": "copper_coin",   "min": 5, "max": 15, "chance": 1.0 }
]
```
These item ids already exist in `items_catalog.json`, along with other useful drops such as `bone`, `skull`, `feather`, `leather`, `silk`, `spore_pod`, `ember_core`, `crystal_shard`, `expedition_journal` and `calm_draught`.

### 3.6 Stat formula (so 208 rows don't need 208 hand-tuned numbers)

`stat = archetype_base × biome_mult × tier_mult × variant_mult`. Override any number in the row if it needs it.

| Archetype | HP | Damage | Defense | Speed |
|---|---|---|---|---|
| Slime | 30 | 8 | 0 | 60 |
| Brawler | 45 | 10 | 2 | 70 |
| Ranged | 30 | 9 | 0 | 60 |
| Charger | 40 | 14 | 0 | 80 (dash 260) |
| Brute | 120 | 18 | 6 | 40 |
| Flyer | 22 | 7 | 0 | 90 |
| Burrower | 60 | 14 | 4 | 50 |
| Sentinel | 70 | 12 | 8 | 0 |
| Summoner | 40 | 6 | 0 | 50 |
| Bomber | 18 | 30 (blast) | 0 | 80 |

| Biome | HP / damage × | Defense + |
|---|---|---|
| Verdant Hills | 0.8 | +0 |
| Topsoil Caves | 1.0 | +0 |
| Stonebeds | 1.6 | +3 |
| Crystal Caverns | 2.5 | +6 |
| Fungal Deeps | 3.6 | +10 |
| Ash Halls | 5.0 | +15 |
| The Mouth | 6.5 | +20 |

Tier: elite ×2 (prompt rule), boss ×12 HP and ×1.5 damage, minion ×0.5. Variant: depth/night ×1.25–1.3, NG+ ×1.6. The player has 100 base HP (brief §7).

---

## 4. ANIMATION SPEC — SLIME (gold standard)

The **Slimeling** sheet. Cell 32×32 px, facing right, pivot bottom-centre (x = 16, feet on y = 31). Outline 1 px `#1a1a2e`. Palette: 5 purples (`#2b1640` shadow, `#5a2d82` dark, `#8a4fc0` body, `#b07cff` light, `#e6d2ff` highlight), eyes `#1a1a2e` with a 1 px white glint. Body sizes are in pixels, measured to the outline. Mother Slime uses the same frames at a 64×64 cell with every size doubled, plus 2–3 dark brood shapes inside the body and the 3 bubble-blobs from your picture orbiting her.

| # | Row · col | Name | Visual description | Duration (s) | Event |
|---|---|---|---|---|---|
| 0 | 0·0 | idle_rest | Dome 20 w × 14 h, flat base on y31. Eyes 2×3 px, 4 px apart, 5 px from the top. Highlight 3×2 px top-left. | 0.20 | — |
| 1 | 0·1 | idle_sag | Same dome squashed: 22 w × 13 h. Eyes 1 px lower; highlight 1 px lower. | 0.20 | — |
| 2 | 0·2 | idle_rest_b | Exactly frame 0, but the highlight is shifted 1 px right (surface shimmer). | 0.20 | — |
| 3 | 0·3 | idle_rise | Stretched: 19 w × 15 h. Eyes 1 px higher. | 0.20 | loop → 0 |
| 4 | 1·0 | crouch_in | 24 w × 11 h. Eyes squint to 2×2. Base row one shade darker (`#2b1640`). | 0.10 | — |
| 5 | 1·1 | crouch_hold | **Telegraph.** 26 w × 9 h. Eyes become 3×1 lines. Highlight turns full white `#ffffff`, 4×2. 1 px tremble left/right (a 2-frame jitter is optional). | 0.25 | jump impulse at end |
| 6 | 2·0 | hop_launch | Teardrop 16 w × 20 h, base pinched to 8 px. Two 2×2 droplets left on the ground at x 10 and x 22. | 0.06 | contact damage ON |
| 7 | 2·1 | hop_rise | Rounded, taller: 18 w × 17 h. Eyes wide 2×4. | held while rising | — |
| 8 | 2·2 | hop_fall | 20 w × 15 h. Base starts to flatten; pupils look 1 px down. | held while falling | — |
| 9 | 3·0 | land_splat | 28 w × 8 h. Four 2×2 droplets thrown sideways, 3 px above the ground. | 0.06 | contact damage OFF, dust FX |
| 10 | 3·1 | land_wobble | 22 w × 12 h, top edge leaning 1 px opposite to travel. | 0.10 | → idle or crouch |
| 11 | 4·0 | hurt_flash | Silhouette of the current pose filled `#ffffff`, outline kept. | 0.05 | — |
| 12 | 4·1 | hurt_dent | 20 w × 13 h, the hit side pushed in 3 px. Eyes become ×-shapes. Two droplets fly away from the hit. | 0.15 | → previous state |
| 13 | 5·0 | die_swell | 24 w × 17 h. Three 1-px light cracks (`#e6d2ff`) across the body. Eyes wide. | 0.08 | contact OFF, collision OFF |
| 14 | 5·1 | die_bulge | 26 w × 18 h, with three 3-px bumps on the top edge. | 0.08 | — |
| 15 | 5·2 | die_burst | No body. 8 blobs (3×3) in a ring of radius 10 around the old centre. | 0.06 | split spawns (elites), drop roll |
| 16 | 5·3 | die_splash | 6 blobs falling (y +4 from frame 15). A puddle 24 w × 3 h starts on y31. | 0.10 | — |
| 17 | 5·4 | die_puddle | Puddle 26 w × 3 h, two droplets beside it. | 0.30 | — |
| 18 | 5·5 | die_fade | Same puddle at 50% checker dither (every other pixel clear). | 0.30 | free node |
| 19 | 6·0 | spawn_drop | Blob 8 w × 6 h at the parent's burst position. | 0.08 | invulnerable |
| 20 | 6·1 | spawn_grow | 14 w × 10 h. Eyes appear (1×2). | 0.08 | invulnerable |
| 21 | 6·2 | spawn_pop | Overshoot 21 w × 15 h, then hand over to frame 0. | 0.10 | AI starts |

**Timing rules every archetype follows (from this template)**
- Telegraph ≥ 0.3 s for regulars and ≥ 0.5 s for elites and bosses. The telegraph frame is always the "held" one.
- The active (damage) frames are flagged in the sheet's row data, not guessed from time.
- HURT is 0.2 s total. The white flash lasts exactly one frame of 0.05 s.
- DIE is about 0.9 s: swell, break, settle, then a 2-step dither fade. No enemy pops out of existence in one frame.
- Every row starts and ends on a silhouette that matches the idle frame within 2 px, so state changes don't jump.

---

## 5. ASSET PIPELINE SPEC

### 5.1 Sprite size

| Size class | Cell | Who | Why |
|---|---|---|---|
| S | 32×32 | slimelings, rats, bats, bees, crab, wisps, fox, sheep | 2×2 tiles; small enough to read as "small" next to the 48-px-tall player |
| M | 48×48 | humanoids: bandits, archers, casters, knights | Matches the player's 32×48 hero scale (VISION §1), with 16 px of room for weapons and spell glows |
| L | 64×64 | brutes, golems, hounds, worms, Mother Slime, spiders | 4×4 tiles; reads as a threat at zoom 1.3 |
| XL | 96×96 | elites drawn bigger than their base (Ironclad Golem, Ashen Ogre, Rotfather, Molten Knight) | 2 sizes up from the base without any non-integer scaling |
| BOSS | 128–192 | bosses | Fills a third of the screen height at default zoom |

All of these are multiples of the 16-px tile, the player's frame height is one of them, and none needs filtered scaling (nearest-neighbour only, VISION §1).

### 5.2 Sheet layout
- **One PNG per pictured enemy.** Rows are states and columns are frames. The row order is fixed per archetype in `archetypes.json`, so one loader slices every sheet.
- **Right-facing only.** Left is `flip_h` (VISION §1: one direction + flip).
- **Pivot** bottom-centre: feet on the last pixel row of the cell, body centred on x.
- No padding between cells. Transparent background (real alpha). 1 px `#1a1a2e` outline.
- **File:** `assets/sprites/enemies/<biome>/<id>.png`. Variants have no file; they are a palette ramp in `data/palettes/`.

### 5.3 Frames per archetype

| Archetype | Rows | Frames (full) | Lean set (regulars only) |
|---|---|---|---|
| Slime | idle 4, crouch 2, hop 3, land 2, hurt 2, die 6, spawn 3 | 22 | 14 |
| Brawler | idle 4, walk 6, windup 3, strike 3, recover 2, hurt 2, die 6 (+block 2) | 26 | 14 |
| Ranged | idle 4, walk 6, aim 3, release 2, hurt 2, die 6 (+blink 4) | 23 | 14 |
| Charger | idle 4, run 6, telegraph 3, dash 3, skid 3, hurt 2, die 6 (+hang 2, drop 2) | 27 | 15 |
| Brute | idle 4, walk 6, windup 4, slam 3, recover 3, flinch 1, die 8, roar 3 | 32 | 16 |
| Flyer | fly 6, telegraph 2, swoop 3, hurt 2, die 6 | 19 | 11 |
| Burrower | emerge 4, exposed 4, bite 3, submerge 4, mound 3, rumble 2, hurt 2, die 6 | 28 | 15 |
| Sentinel | dormant 2, wake 4, watch 4, telegraph 3, attack 3, hurt 2, die 6, disguise 2 | 26 | 14 |
| Summoner | idle 4, walk 6, channel 4, release 2, panic 2, hurt 2, die 6 | 26 | 14 |
| Bomber | move 6, arm 4, fizzle 3, hurt 2 (+shared blast FX 6) | 15 | 10 |
| **Template total** | | **244** | **137** |

Bosses add about 30 frames each (phase change, the unique attack, and an intro pose).

### 5.4 How variants are made
- **Palette swap only.** One `enemy_palette.gdshader` remaps each sprite's colour ramp to a variant ramp (an 8×1 PNG).
  - Each pictured enemy has 3 palettes at most: original, the biome's depth/night variant, and Vortex-touched (NG+).
  - Cost: about 10 minutes per palette, with no new frames.
- **Detail additions (horns, armor, spots):** only where a separate picture already exists. Your elites are separate pictures (Alpha Wolf, Ironclad Golem, Molten Knight…), so they get their own sheets. Variants never get new details; that is what keeps 95 variants nearly free.
- **Scale for elites:** never scale a regular's sheet by 1.5 or 2 (it blurs pixel art or doubles the pixel size). Elites are drawn at their own cell size. If an elite ever lacks its own art, it uses an integer 2× scale plus a 1 px elite rim-light outline in the shader, as a stopgap only.
- **Vortex-touched (NG+):** the violet ramp from The Mouth's palette plus the same rim-light shader. No new frames.

### 5.5 Getting consistent frames from Nano Banana

Your 13 sheets are the **model sheets** (the look to match), not game sprites. They are JPEGs with a fake checkerboard and text labels baked in, at about 150–250 px per figure. Game frames have to be generated as new images using them as reference.

**Every prompt must specify:**
1. **Reference image attached:** the crop from `assets/reference/enemies/…`. Start with "Same character as the reference: same design, colours, proportions, outfit and weapon. No changes."
2. **One row per image, never one frame per image.** Example: "A horizontal strip of 6 equal cells, each 384×384 px, frames of one walk cycle, left to right." Frames generated together share a character; frames generated separately drift.
3. **Locked camera:** "Pure side view, facing right, same scale in every cell, feet touching the same baseline at the bottom of every cell, character centred horizontally."
4. **Flat background:** "Solid #FF00FF magenta background, no checkerboard, no shadow, no ground, no text, no labels, no border." Magenta keys out cleanly; a fake checkerboard does not.
5. **Palette:** list the 6–10 hex colours taken from the reference crop, plus "1-pixel dark indigo #1a1a2e outline".
6. **Only the delta per frame:** "Cell 1: contact pose, left foot forward. Cell 2: down pose, knees bent. …" Use the frame descriptions from section 4 as the model.
7. **Size ×8:** generate at 8× the cell (384 px for 48, 512 for 64), then downscale nearest-neighbour and quantize to the listed palette. Don't ask the model for 48 px directly.

**Cleanup checklist per row (the "10 min per frame")**
- Key out the magenta and check the feet are on the baseline.
- Downscale ÷8, then quantize.
- Onion-skin against frame 0: the silhouette must stay within 2 px except for the moving part.
- Fix the outline gaps, then export the row into the sheet.

**Prompt template**
```
Same character as the attached reference image (exact same design, colors, outfit, weapon).
Pixel art sprite strip: {N} equal cells in one row, each 384x384 px, solid #FF00FF background,
no checkerboard, no text, no shadow, no ground. Pure side view facing right. Same scale and the
same feet baseline in every cell. Palette: {hex list}, 1-pixel #1a1a2e outline.
Animation: {state name}, {N} frames, left to right:
1) {pose delta}  2) {pose delta}  ...
```

---

## 6. BUILD ORDER

### 6.1 Archetypes

| Order | Archetype | Why this position |
|---|---|---|
| 1 | Slime | 11B already ships a slime. Turning it into the data-driven archetype proves the registry, the sheet loader and the spawner with the least new code (Slimeling, Mother Slime). |
| 2 | Brawler | 15 users. It is the template for every walking, melee enemy, and the first user of WINDUP/STRIKE/RECOVER. |
| 3 | Charger | 16 users. It adds the **climb** movement component, reused by 7 enemies (Web Lurker, Lost Delver, Stone Stalker, Crystal Spider, Cap Crawler, Web Matron, Rotmother's Hand). |
| 4 | Ranged | 29 users, the biggest group. Needs 11C's projectile class with an enemy faction. |
| 5 | Flyer | 12 users. No TileBody, so it is independent; adds phase-through-walls for ghosts. |
| 6 | Brute | 13 users. Brawler plus super-armor and the floor shockwave. |
| 7 | Summoner | 10 users. Needs 1–6 to exist, because its minions are those archetypes. |
| 8 | Bomber | 4 users. Small once Flyer exists. |
| 9 | Sentinel | 5 users. Dormant and disguise logic; the mimics need the cave-chest code. |
| 10 | Burrower | 5 users. The hardest: travel through tiles and surface telegraphs. Last, so it lands on a stable base. |

Bosses come after their biome's archetypes exist. Each boss is one extension script.

### 6.2 Biomes
1. **Topsoil Caves.** Combat starts underground (11B spawns only underground), it's where the player first fights, and its 19 pictured enemies use 8 of the 10 archetypes.
2. **Stonebeds.** Adds Sentinel and Bomber (all 10 archetypes now exist) and the first main boss.
3. **Verdant Hills.** Brief: surface enemies spawn at dusk and night. **Day/night isn't built yet**, so surface spawns wait for it, or run at a low rate until then.
4. **Crystal Caverns**, then 5. **Fungal Deeps**, then 6. **Ash Halls**, then 7. **The Mouth** (endgame; lore says to polish it last).

### 6.3 Minimum viable roster
**Topsoil Caves + Stonebeds: 37 pictured enemies (all 10 archetypes, 4 bosses, 9 elites), plus their 22 variants = 59 enemies.** It covers the first 250 tiles of depth, where the current game (ores up to iron and gold, task 04 building) actually takes place.

---

## 7. SCOPE REALITY CHECK

| Item | Number | How |
|---|---|---|
| Template frames, all 10 archetypes | **244** | Section 5.3 |
| Unique sheets | **113** (+4 shared blast FX) | One per pictured enemy |
| Total frames to draw | **3,217** | 113 sheets × their archetype's rows (+block/blink/climb extras, +30 per boss) + 24 FX |
| Total sprite variants | **208 enemies on 113 sheets + 95 palettes** | Variants cost one palette each |
| Art hours | **≈ 700 h** | 3,217 frames × 10 min cleanup = 536 h, plus generation time and about 30% re-rolls for drifted frames (≈ 13 min per frame) |
| Palette variants | **≈ 16 h** | 95 × 10 min |
| Code hours (your time supervising Cline) | **≈ 270 h** | Framework (registry, biome files, sheet loader, palette shader, spawner rules, drop tables, tests) 30 h · 10 archetypes 72 h · 11 boss scripts 110 h · 208 data rows 17 h · balancing and playtesting 40 h |
| **Total** | **≈ 985 h** | |
| **At 10 h/week** | **≈ 99 weeks, about 23 months** | |

**Is 200 too much?** The count isn't the problem. 95 of the 208 are palette swaps and cost about 16 hours in total. The problem is the 113 pictured designs × full animation sets.

| Option | Enemies | Frames | Total hours | At 10 h/week |
|---|---|---|---|---|
| Everything, full frame sets | 208 | 3,217 | ≈ 985 | ≈ 23 months |
| Everything, **lean sets for regulars** (elites and bosses stay full) | 208 | 2,456 | ≈ 820 | ≈ 19 months |
| **MVP:** Topsoil + Stonebeds, full sets | 59 (37 pictured + 22 variants) | 1,058 | ≈ 390 (art 230 + code 160) | **≈ 9 months** |

**Recommendation:** ship the MVP first (59 enemies, every archetype proven). Then add one biome at a time, about 3 months each, with lean sets for regulars.

**What to cut, in order, if time runs short**
1. Lean frame sets for regulars: −761 frames, about −165 h.
2. Bosses beyond the main slots: keep Tunnel Tyrant, Wisp Choir, Rotmother's Hand and Obsidian King, and defer the other 7 (about −380 frames, −80 h of art, −70 h of code).
3. The 29 NG+ rows. NG+ doesn't exist yet; they cost nothing until it does.
4. The Mouth's 4 hostile guards. The lore says the Mouth has no enemies, and the 4 echoes carry the mood on their own.

Don't cut archetypes. Ten scripts serve 208 rows, so dropping one saves about a week of code but strands 4–29 pictured enemies.

---

## Appendix: animation sheets

Every pictured enemy now has a finished animation sheet, made from its own picture: the creature is cut out, converted to pixel art at its size class (section 5.1) and posed frame by frame for every row in section 5.3.

| Item | Value |
|---|---|
| Sheets | 113, one per pictured enemy: `assets/sprites/enemies/<biome>/<id>.png` |
| Frames | 3,187 in total |
| Shared FX | 4 bomber blast sheets in `assets/sprites/enemies/_fx/` (shrapnel, light, poison, fire) |
| Layout | One row per animation, frames left to right, square cells, facing right (flip for left), feet on the bottom pixel row |
| Index | `data/enemy_sheets.json`: per enemy the sheet path, cell size, pivot, and every row's name, frame count, per-frame durations and loop flag |
| Loader | `scripts/entities/enemy_sprite_frames.gd`: `EnemySpriteFrames.build(id)` returns a ready `SpriteFrames`; `offset_for(id)` puts the feet on the node origin |
| Test | `tests/enemy_anim_probe.gd`: PASS=2116 FAIL=0 on Godot 4.7.2 |

Notes:
- Variants (section 2) and NG+ rows reuse these sheets through the palette shader, as planned. They need no new frames.
- Rows beyond the template: shield users have `block`, blinking casters have `blink`, wall crawlers have `hang` and `drop`, and each boss has `intro` (8), `phase` (8) and `special` (14).
- The frames are posed from one picture each: limbs swing, bodies squash, stretch and lean, and effects (telegraph rim, slash arcs, projectiles, dust, death dissolve) are drawn on top. Section 5.5's Nano Banana pipeline is now only for replacing a sheet with hand-drawn frames later, row by row, in the same layout. The loader and tests don't change when a sheet is replaced.
- Section 7's art hours assumed drawing every frame by hand. With these sheets in place, that cost applies only to sheets you choose to redraw.
