sandbox-combat-items
Use when coding Terraria-style combat and items: weapon use styles, projectiles, damage and defense, crits, knockback, i-frames, buffs, accessories, stats, mana, ammo, modifiers.

147 lines · 7,106 characters
View source
Combat, Items and Stats
Builds on sandbox-gameplay-systems (fixed timestep, data-driven content, config). All items and projectiles are data, behavior comes from a small set of reusable code types.

Item definition model
One item structure, many optional fields. Behavior is chosen by useStyle and shoot, not by making a class per item.

```json

{
  "id": "ember_bow", "rarity": 2, "value": 5400,
  "damage": 18, "damageClass": "ranged", "knockback": 2.5, "crit": 4,
  "useTime": 24, "useAnimation": 24, "useStyle": "hold", "autoReuse": true,
  "shoot": "arrow", "shootSpeed": 12, "useAmmo": "arrow",
  "manaCost": 0, "sound": "bow_shot"
}
useTime = ticks between uses; useAnimation = animation length. Different values allow bursts (e.g. 3 shots in one animation).
useStyle: swing (arc over the head, hitbox follows blade), thrust (spear/shortsword), hold (guns, bows, staves aimed at cursor), raise (consumables, summon items), channel (held down continuously, e.g. beams, yoyos).
Weapon use state machine
if useTimer > 0: useTimer--; animate; return
if input.use and canUse(item):          // enough mana, has ammo, not stunned
    consume mana / ammo
    useTimer = item.useTime
    if item.useStyle == swing: activate melee hitbox for the animation
    if item.shoot: spawn projectile toward cursor at shootSpeed
    if not item.autoReuse: require button release before next use
Projectiles
One projectile entity type with configurable behavior (aiStyle) instead of hundreds of classes:

| aiStyle | Behavior | |---|---| | straight | constant velocity, dies on tile hit | | arrow | gravity after a short delay, rotates to velocity | | bounce | reflect velocity on tile collision, N bounces max | | homing | steer toward nearest target within radius (limit turn rate) | | boomerang | fly out, return to player after time or hit | | explosive | on death: area damage + optional tile destruction (respect protected tiles) | | minion | follows player, targets enemies, lives while buff active |

Common fields: damage, pierce (number of enemies it can hit, -1 infinite), timeLeft, tileCollide, friendly/hostile, hitCooldownPerTarget. Use small hitboxes and swept collision for fast projectiles.

Damage pipeline (single function, used by everything)
float computeHit(attacker, source, target):
    dmg = source.baseDamage
    dmg *= 1 + attacker.stats.additiveDamage[source.class]    // sum of all % bonuses
    dmg *= attacker.stats.multiplicativeDamage[source.class]  // product of special multipliers
    dmg *= rng.range(0.85, 1.15)                              // variance
    dmg -= target.defense * DEFENSE_FACTOR                    // e.g. 0.5
    dmg = max(1, round(dmg))
    if rng.chance(attacker.stats.crit[source.class] + source.crit): dmg *= 2; isCrit = true
    return dmg
Keep ONE damage function; never compute damage inline in weapons or enemies.
Show damage numbers (different color for crits) and log hits in debug mode.
Difficulty modes scale enemy HP/damage and the defense factor through config.
Knockback
target.velocity += direction * knockback * (1 - target.knockbackResist). Bosses usually have high resist. Knockback on the player is capped so it never throws them into walls at huge speed.

Invincibility frames
Player: after taking damage, invulnerable ~0.5-0.7 s, sprite blinks. Contact damage respects this.
Enemies: track hit cooldown PER attacker/source, not global, so multiple players and weapons do not block each other:
immunity: Map<sourceId, ticksLeft>
canBeHitBy(src) = immunity.get(src.id, 0) <= 0
Piercing and fast-hitting projectiles use their own hitCooldownPerTarget (local immunity) for balanced DPS.
Stats system
Recompute the player's stats from scratch every tick (or when equipment/buffs change): start from base values, then apply armor, set bonus, accessories, buffs in a fixed order. Never permanently add/subtract bonuses (that causes stacking bugs when items are unequipped).

stats = baseStats.copy()
for piece in armor: piece.apply(stats)
if fullSet(armor): set.bonus.apply(stats)
for acc in accessories: acc.apply(stats)
for buff in activeBuffs: buff.apply(stats)
clampStats(stats)
Typical stats: maxLife, lifeRegen, maxMana, manaRegen, manaCostMult, defense, damage/crit per class, moveSpeed, runAccel, jumpBoost, maxJumps, dash, wingTime, fallDamageImmune, minionSlots, attackSpeed per class, pickSpeed, reach, lightEmission.

Accessories: fixed number of slots (expandable later as a progression reward). Forbid equipping two identical accessories.

Movement items (key Terraria-style progression)
| Item type | Implementation | |---|---| | Extra jump | jumpsLeft resets on ground; each extra jump sets vy to its own strength | | Dash | on double tap: set vx = dashSpeed, cooldown, short i-frames optional | | Wings / flight | flightTime resets on ground; holding jump in air gives upward accel until time runs out, then slow fall while held | | Grappling hook | projectile; on tile hit, pull player toward the hook point each tick; jump releases; N hooks max | | Speed boots | raise max run speed and accel via stats |

Stack movement bonuses through the stats system, never by special cases in the player controller.

Buffs and debuffs
```json

{ "id": "burning", "debuff": true, "lifeRegen": -8, "visual": "fire_particles" }
{ "id": "ironskin", "debuff": false, "defense": 8 }
Active buffs: list of {buffId, ticksLeft}, applied through the stats system.
Damage over time via negative lifeRegen, ticked at fixed intervals.
Reapplying a buff refreshes duration (does not stack) unless defined as stackable.
Potions: consumable items that add a buff; healing potions share a cooldown ('potion sickness' style) so healing cannot be spammed.
Mana and ammo
Mana: mana, maxMana, regen that is faster when not using magic for a while. Mana cost checked before use.
Ammo: items with an ammoType; weapon with useAmmo consumes the first matching ammo in ammo slots then inventory. Ammo adds its own damage and can change the projectile (fire arrows, etc.). Chance-to-not-consume stat.
Modifiers (random item prefixes)
Items get a random modifier when crafted or dropped, from a pool per item category (melee, ranged, magic, accessory).
Modifier = small stat changes (damage %, speed %, crit, knockback, size, mana cost) + item value change.
An NPC service lets players pay to reroll modifiers (money sink).
Store only the modifier id on the item instance; compute final stats on use.
Rarity and feedback
Rarity tier drives name color, drop sound, and value. Rare drops get a sparkle effect and a message. Use rarity consistently: tier N content = rarity N.

Tests
Damage pipeline: defense never gives below 1, crit doubles, variance range.
Stats recompute: equip/unequip returns exactly to base values.
Buff refresh vs stack.
Immunity per source: two players can both hit the same enemy.
Ammo consumption order and 'no ammo' case.
