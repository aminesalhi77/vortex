Use when coding character development: XP and levels, level caps tied to bosses, class talent trees, ability ranks, respec, and the power budget between levels and gear.

149 lines · 7,030 characters
View source
Character Development System
Relation to terraria-style-design (read first)
Pure Terraria has no levels: power comes only from gear. This project ADDS a character development system, with one rule: gear stays the main source of power (about 70-75%). Development gives the remaining 25-30% plus new options (abilities, playstyle choices). This overrides pillar 2 of terraria-style-design. Leveling must never let the player skip boss gates.

Layers of development
| System | Gives | Earned by | |---|---|---| | Level | talent points, small base stats | XP | | Class talent tree | stat nodes, ability unlocks, ability modifiers, keystones | talent points | | Ability ranks | stronger versions of abilities | talent nodes (rank nodes) | | Permanent consumables (Terraria-like) | max life, max mana | found or crafted items | | Gear | main power | crafting, loot |

XP
Sources are data-driven: enemy kills (xp in the enemy definition), first kill of each boss (large), first discovery of a biome or structure, first craft of each new item (small), rare ore mined (small), events completed.

xpGain = enemy.xp * clamp(1 - (playerLevel - enemy.level) * 0.1, 0.1, 1.2)
Enemies get a level from their tier and depth, so farming weak enemies gives ~10% XP (anti-grind).
Multiplayer: players within ~50 tiles share kill XP, e.g. each gets xp * (1 + 0.2 * (n - 1)) / n.
Small XP popups near the XP bar, merged when many arrive at once.
XP curve:

xpToNext(level) = round(BASE * level ^ EXPONENT)     // start with BASE = 100, EXPONENT = 1.6
Targets: early levels 3-5 minutes, late levels 15-25 minutes of normal play. Verify with a simulation script, not by guessing. One big XP gain can cross several levels: loop until xp is below the next threshold.

Level caps tied to bosses (critical)
levelCap = capTable[progressionIndex]   // e.g. start 10, boss 1 -> 15, boss 2 -> 20 ... final 50
progressionIndex comes from world flags (bosses defeated).
At the cap, extra XP is stored as overflow and shown ('Defeat the next boss to raise your level cap').
This keeps bosses as the real gates, like in Terraria.
Per-level gains
+1 talent point per level (optionally +1 bonus point every 10 levels).
Small flat stats per level (e.g. +1% class damage, +2 max life), all in config and counted in the power budget.
Talent trees
One tree per class with 3 branches, e.g.:

Warrior: Guardian (tank), Berserker (damage), Warlord (support).
Ranger: Sharpshooter (single target), Trapper (control), Pathfinder (mobility).
Mage: Pyromancer (burst), Cryomancer (control), Arcanist (utility/mana).
Summoner: Beastmaster (minions), Engineer (sentries), Spiritbinder (whips, buffs).
Plus a small general tree for all classes (mining speed, move speed, reach, luck).

```json

{ "id": "warrior_tree", "class": "warrior", "nodes": [
  { "id": "w_toughness", "pos": [0, 0], "maxRank": 5, "cost": 1,
    "effects": [{ "stat": "defense", "add": 1 }], "requires": [] },
  { "id": "w_charge_unlock", "pos": [1, 1], "maxRank": 1, "cost": 1,
    "effects": [{ "unlockAbility": "warrior_charge" }], "requires": ["w_toughness:3"] },
  { "id": "w_charge_stun", "pos": [2, 1], "maxRank": 2, "cost": 1,
    "effects": [{ "abilityMod": "warrior_charge", "field": "stunDuration", "add": 0.3 }],
    "requires": ["w_charge_unlock"] },
  { "id": "w_berserk", "pos": [4, 2], "maxRank": 1, "cost": 3, "keystone": true,
    "effects": [{ "flag": "rageNeverDecays" }, { "stat": "defense", "mult": 0.8 }],
    "requiresPointsInTree": 20 }
] }
Node types:

Stat: small % bonuses. Keep them small; they are the filler.
Ability unlock: adds an ability to the kit.
Ability modifier: changes behavior (extra projectile, stun, lower cost). These are the interesting nodes.
Keystone: big trade-off that changes playstyle. Expensive and deep in the tree.
Tier gating: rows unlock at 0 / 5 / 10 / 20 points spent in the tree.

Validate tree data at load: every requires exists, no cycles, unique positions, every node reachable. Fail loudly in debug builds.

canAllocate(node) =
    pointsAvailable >= node.cost and rank(node) < node.maxRank
    and requirementsMet(node) and pointsInTree >= node.requiresPointsInTree
Draft model: the talent screen edits a draft (free to add and remove). Apply commits it, Cancel discards it.

Respec
Full reset at an NPC for coins that scale with level, or with a consumable item.
Refund exactly every point spent. Test it.
Applying development to gameplay
Never modify stats permanently. The stats recompute pipeline reads development data:

stats = baseStats.copy()
applyLevel(stats, level)
applyTalents(stats, allocatedTalents)      // stat nodes and flags
applyEquipment(stats, armor, setBonus, accessories)
applyBuffs(stats, activeBuffs)
clampStats(stats)
Ability instance = base ability definition + rank changes + talent modifiers, merged into a computed ability. Recompute only when talents change.
Keystone flags: stats.hasFlag("rageNeverDecays").
Record the source of every contribution so the character sheet can show breakdowns.
Class switching (depends on class model)
Hybrid model: each class has its own tree and its own allocation saved. Switching primary class (at an NPC) swaps to that class's allocation. Points are per character.
Put the switching rule and its cost in config.
Power budget control
Table per tier in data: expected level, expected gear, share of power from each.
Cap talent totals (e.g. max +25% damage from all talents combined).
Simulation checks:
Tier-N gear + level cap for tier N can beat boss N with every class.
Max level + tier N-1 gear should struggle against boss N (levels cannot replace gear).
UI
Thin XP bar near the hotbar; exact numbers on hover.
Level up: big moment. Light burst on the player, sound, 'Level 12' text, and a pulsing talent button with the points available.
Talent screen: pan and zoom; node states (locked, available, partially ranked, maxed, keystone frame); requirement lines light up when met; tooltip with current and next rank; points counter; search that highlights nodes; Apply / Cancel / Respec buttons; controller navigation along tree connections.
Show the level cap and what raises it.
Save
Level, xp, overflow xp, allocated talents {nodeId: rank} per class, class, respec count. On load, validate against the current tree data: if a node was removed or changed in an update, refund its points. Never crash, never lose points.

Tests
One large XP gain crosses several levels correctly.
Level cap stops leveling; overflow stored; raising the cap consumes overflow.
Allocation rules, requirement checks, cycle detection.
Respec refunds exactly.
Save/load with a modified tree refunds removed nodes.
Stats recompute without talents returns exactly the base values.
Simulation: time per level within targets for every tier.
