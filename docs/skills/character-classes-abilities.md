Use when designing or coding character classes (warrior, ranger, mage, summoner): class models, resources, active abilities, passives, minions, cooldowns, balance.

168 lines · 10,342 characters
View source
Character Classes and Abilities
Builds on sandbox-combat-items (damage pipeline, stats recompute, buffs, projectiles) and character-progression-system (how abilities unlock and rank up). Visual feedback: sandbox-juice-vfx-transitions.

Step 1: the class model (ask the user if not decided)
| Model | How it works | Trade-off | |---|---|---| | Soft classes (pure Terraria) | No chosen class; equipped gear defines how you fight | Max freedom, weak identity, no class abilities | | Hard classes | Chosen at creation, locked forever | Strong identity, but every tier needs 4 balanced gear sets | | Hybrid (default for this project) | Choose a primary class at creation: it gives the ability kit, resource and passive. Any weapon can be used, but off-class weapons deal less damage (e.g. -25%) and do not generate the class resource | Identity + freedom |

Store it as config.classModel and the off-class penalty in config. Code reads config, never hardcodes the model.

The four classes
| Class | Role | Ideal range | Resource | Defense | Strengths | Weaknesses | |---|---|---|---|---|---|---| | Warrior | frontline tank/bruiser | 0-4 tiles | Rage | high | survival, crowd control, close burst | kiting enemies, flying bosses | | Ranger | precise damage dealer | 10-40 tiles | Focus + ammo | medium | single-target DPS, mobility | ammo cost, swarms | | Mage | area damage + utility | 8-30 tiles | Mana | low | AoE, control, burst | fragile, resource-limited | | Summoner | commander | minion reach | Spirit + minion slots | low-medium | damage while dodging freely | low direct damage, minions struggle in tight caves |

Weapon families: Warrior: swords, spears, flails, yoyos, heavy axes. Ranger: bows, crossbows, guns, throwing weapons. Mage: staves, wands, tomes. Summoner: summon staves, sentry staves, whips.

Resources
Rage (warrior): 0-100. Gains per hit dealt and per damage taken. Decays after 3 s out of combat. Rewards staying in the fight.
Focus (ranger): 0-100. Regenerates quickly, faster while standing still. Abilities spend it; ammo still used by weapons.
Mana (mage): shared with magic weapons (see combat skill). Abilities cost mana.
Spirit (summoner): 0-100. Generated when minions hit enemies. Spent by abilities.
All resource numbers go in data per class.

Ability data model
```json

{
  "id": "warrior_charge", "class": "warrior", "slot": "mobility",
  "cost": { "rage": 20 }, "cooldown": 8.0, "castType": "instant",
  "targeting": "cursorDirection", "range": 12,
  "effects": [
    { "type": "dash", "speed": 40, "distance": 10, "stopOnWall": true, "iframes": 0.2 },
    { "type": "damageAlongPath", "coef": 1.5, "knockback": 8 },
    { "type": "applyBuff", "target": "hit", "buff": "stunned", "duration": 0.5 }
  ],
  "ranks": { "2": { "cooldown": 7.0 }, "3": { "coef": 2.0 } },
  "icon": "abilities/warrior_charge.png", "vfx": "charge_trail", "sfx": "charge"
}
Cast types: instant, castTime (short cast, cancelled if stunned), channel (hold, drains resource per second), charge (hold to charge, release; power scales with charge ratio), toggle (on/off, drains while on), passive (always on, applied through the stats system).

Targeting: self, cursorDirection, cursorPoint (clamped to range, needs line of sight), nearestEnemy, areaAroundSelf.

Effect primitives (implement once, reuse everywhere)
damage, areaDamage (radius, falloff), heal, shield (absorb amount + duration), applyBuff, spawnProjectile (by projectile id), dash (movement with normal tile collision), teleport, knockback / pull, summon (minion or sentry), placeObject (traps), empowerNext (next attack gets a bonus), taunt.

An EffectRunner executes the list with a context {caster, target, position, direction, rank, chargeRatio}. New abilities should be pure data whenever possible; new code only for a truly new primitive.

Teleport safety: the destination AABB must not overlap solid tiles. Search the nearest free spot along the line back toward the caster; never pass through the world border; if no spot is found, cancel and refund.

Ability scaling (keeps gear as the main power source)
sourceDamage = equippedClassWeapon ? weapon.damage : tierBaseDamage[worldTier] * 0.5
abilityHit   = computeHit(caster, { baseDamage: sourceDamage * ability.coef, class }, target)
Abilities scale with the current class weapon, so they stay relevant as gear improves without rebalancing every tier. Always go through the shared computeHit (defense, crit, variance).

Ability state machine
Ready --input and canCast--> Casting (castTime) --> Active (channel/duration) --> Cooldown --> Ready

canCast = offCooldown and hasResource and not stunned/silenced and globalCooldownDone and targetValid
Global cooldown 0.25-0.5 s between abilities (config).
Input buffer ~0.15 s: pressing slightly early queues the cast.
Resource is spent when the effect starts; refunded if cancelled before.
Cooldown reduction stat is capped (e.g. 40%).
Slots and input
3 active slots + 1 mobility + 1 ultimate. Named actions ability1, ability2, ability3, abilityMobility, abilityUltimate, all rebindable; gamepad on bumpers/triggers.
Ultimate: long cooldown (60-120 s) or a meter filled by fighting.
Starting kits (original, tune freely)
Warrior, passive Iron Will: +defense, taking damage builds extra Rage.

Mobility Charge: dash toward cursor, first enemy hit is stunned.
Shield Bash: short cone, stun 0.8 s, reflects projectiles for 0.3 s.
War Cry: +damage and +defense to self and nearby allies for 8 s, taunts nearby enemies.
Whirlwind: channel, spinning area damage, slower movement, drains Rage.
Ultimate Unbreakable: 6 s of -50% damage taken; cannot die during the first 3 s.
Ranger, passive Scavenger: 20% chance to not consume ammo; bonus crit against far targets.

Mobility Evasive Roll: short roll with 0.3 s invincibility.
Volley: fan of 5 projectiles using current ammo.
Snare Trap: placed on the ground (max 2), roots enemies.
Hunter's Mark: target takes +15% damage and is visible through walls.
Ultimate Arrow Storm: projectiles rain over an area for 5 s.
Mage, passive Arcane Flow: faster mana regen; spell crits restore mana.

Mobility Blink: teleport up to 8 tiles toward the cursor (teleport safety rules).
Fire Orb: charge cast, explosion radius grows with charge.
Frost Ring: area around self, slows 50% for 3 s.
Arcane Barrier: shield worth a % of max mana.
Ultimate Starfall: meteors strike the cursor area.
Summoner, passive Bond: +1 minion slot; minions inherit part of the player's summon bonuses.

Mobility Spirit Swap: swap places with a minion.
Command: all minions focus the target under the cursor for 8 s with bonus damage.
Sentry: place a stationary turret (uses sentry slots).
Empower: minion attack speed boost for 6 s.
Ultimate Grand Guardian: a large temporary guardian for 15 s that uses no slots.
Minion system (summoner core)
A summon staff creates the minion AND a buff. The minion lives while the buff is active; removing the buff despawns its minions.
Each minion has slotCost; total must stay under the maxMinions stat. Summoning over the limit replaces the oldest minion.
AI states:
Follow: idle near the player with formation offsets (they must not stack on one pixel).
Seek: target priority = Command target, then whip-tagged enemy, then nearest enemy within range OF THE PLAYER (not of the minion), preferring line of sight.
Attack: type-specific (melee dash, shoot projectile, orbit).
Return: if farther than ~50 tiles or stuck for 2 s, teleport to the player with a small effect.
Flying minions ignore tiles (simple and recommended). Ground minions reuse fighter AI: step-up, jump when blocked.
Minion damage uses summon stats and a per-target hit cooldown.
Whips: melee summon weapons that tag enemies; minions prioritize tagged enemies and deal bonus damage to them.
Sentries: stationary, separate maxSentries stat, placed on the ground at the cursor.
Performance: share one enemy query per tick for all minions.
Class stats (all through the stats recompute)
Per class: damage %, crit %, attack speed. Class-specific: rage gain, focus regen, max mana, mana cost, max minions, max sentries, minion knockback, ability cooldown reduction. Armor sets boost one class and give a set bonus.

Balance
Each class reaches similar DPS in its ideal situation per tier; the conditions differ (warrior must be close, mage must manage mana, summoner must keep minions in range).
Weapon DPS: avgHit * hitsPerSecond * (1 + critChance). Ability DPS measured over a 30 s rotation including cooldowns and resource limits.
Balance table per tier in data: target DPS and target effective HP per class (e.g. warrior EHP x1.3, mage x0.8).
A training dummy entity shows DPS over 10 s and 30 s in the debug overlay.
A simulation script runs each class's rotation with tier-N gear and reports DPS; flag anything outside +/-15% of the target.
Every class must be able to solo every boss.
UI
Ability bar next to the hotbar: icon, key glyph, radial cooldown sweep with seconds left, grayed when resource is missing, flash + sound when ready again.
Resource bar in class color: Rage red, Focus green, Mana blue, Spirit purple.
Tooltip: name, cost, cooldown, cast type, description with CURRENT computed numbers, rank and next-rank preview.
Cast bar for cast-time and charge abilities.
Ground-targeted abilities show an area preview while the key is held, cast on release (optional quick-cast setting).
Multiplayer
The server validates cooldowns and resources; the client plays visuals immediately. Ally buffs (War Cry) apply to players inside the radius on the server.

Tests
Cannot cast on cooldown, without resource, or while stunned.
Resource spent exactly once; refunded on cancel.
Cooldown reduction cap respected.
Teleport never ends inside tiles (fuzz test thousands of random positions).
Minion limit replaces the oldest; minions despawn when the buff is removed.
DPS simulation per class within +/-15% of target for every tier.
