sandbox-progression-npcs-events
Use when coding Terraria-style progression: bosses and phases, world flags, NPC housing and move-in, shops, events and invasions, biome spread, random tile ticks.

163 lines · 7,776 characters
View source
Progression, Bosses, NPC Town and Events
Builds on terraria-style-design (the why) and sandbox-gameplay-systems (SetTile, data-driven, config).

World flags = the progression backbone
A single WorldFlags store saved with the world: bossDefeated[bossId], eventCompleted[eventId], worldPhase (e.g. early / late), npcsUnlocked[npcId], and misc (meteor fallen, etc.).
Everything checks flags, never hardcoded order: spawn tables, NPC move-in, shop items, recipes that need a flag, events that can trigger.
Conditions are data:
```json

{ "condition": { "all": [ { "bossDefeated": "gloom_eye" }, { "timeOfDay": "night" } ] } }
Write ONE condition evaluator (all, any, not, and leaf checks like bossDefeated, hasItem, biome, depth, timeOfDay, worldPhase, playerMaxLife) and reuse it everywhere.

Bosses
Spawning
Summoned by a crafted item (used only in the right biome/time) and/or natural trigger (random chance at night when conditions are met, or destroying a special world object).
Announce the spawn with a message and music change.
Spawn off-screen at a set distance from the player.
AI structure
Bosses are state machines driven by timers and phases, NOT random every tick. Predictable patterns = fair and learnable.

state: current attack, timer: ticks in this attack, phase: 1..N

update():
    phase = hp / maxHp > 0.5 ? 1 : 2            // thresholds from data
    if phase changed: playTransition(); resetPattern()
    timer++
    switch state:
        case HOVER:   moveToward(player + offset); if timer > 120: next(DASH)
        case DASH:    telegraph 30 ticks, then dash 3 times; next(SPAWN_MINIONS)
        case SPAWN_MINIONS: ...; next(HOVER)
    if shouldDespawn(): flyAwayAndRemove()
Boss design rules:

Every attack has a telegraph (sound, flash, pose, warning line) before damage.
Phase 2 = faster, adds new attacks or combines them; never just more HP.
Enrage conditions (daytime, player leaves the biome) massively increase difficulty, to protect intended conditions.
Despawn when all players are dead or too far; the boss must never stay alive forever.
High knockback resist, usually no tile collision for flying bosses, contact damage.
Multi-part bosses (worm segments, separate hands): parts reference a main entity that owns the HP pool.
Multiplayer: scale HP by player count.
Rewards
On first defeat: set bossDefeated, show message, trigger world changes if any. Drops: a guaranteed progression material + random loot table (weapons per class so every class benefits) + an optional treasure bag in harder modes.

Major world change (midpoint event)
When the key boss is defeated for the first time:

Set worldPhase = late.
Carve 1-2 long diagonal stripes of new biome tiles through the world (convert existing tiles along a wide wandering line), for example one 'light' and one 'evil' stripe.
Enable the new ore generation mechanic (e.g. placing new ore veins when special objects are broken, or immediately).
Swap enemy spawn tables to harder versions. Show it with a strong message, screen shake and sound. Save immediately.
Random tile ticks (living world)
Each tick, pick RANDOM_TICKS_PER_CHUNK random tiles in each loaded chunk (or K random tiles across the world for finite worlds) and run their onRandomTick:

grass spreads to adjacent dirt that touches air
saplings grow into trees if space allows
plants and herbs grow stages
spreading biome converts neighbors (see below) This gives slow, organic change without simulating every tile.
Spreading biome
onRandomTick(evilTile at x,y):
    target = random tile within radius R
    if convertible(target) and not protected(target):
        SetTile(target, conversionMap[target.type])    // stone->evilStone, grass->evilGrass, sand->evilSand
Some tiles only spread to directly adjacent tiles (grass), so players can dig gaps to stop them.
Provide counter tools: a purifying item/spray, blocks that do not convert, and later a 'light' biome that fights back.
Count biome tiles near the player to decide the current biome (e.g. N evil tiles within the screen area = in evil biome).
NPC town
Valid housing check (iterative flood fill)
bool isValidHouse(startX, startY):
    visited = set; stack = [(startX, startY)]
    hasLight = hasTable = hasChair = hasEntrance = false
    while stack not empty:
        (x,y) = pop
        if visited has (x,y): continue
        visited.add((x,y))
        if visited.size > MAX_ROOM_TILES: return false     // too big / open to outside
        t = tile(x,y)
        if isSolidBlock(t): continue                        // room boundary
        if isDoor(t) or isPlatform(t): hasEntrance = true; continue
        if wall(x,y) == none: return false                  // hole in background = outside
        check furniture at (x,y): light / flat surface / comfort
        push 4 neighbors
    return visited.size >= MIN_ROOM_TILES and hasLight and hasTable and hasChair and hasEntrance
Terraria-like limits: roughly 60 tiles minimum and 750 maximum, frame included. Put your own values in config.
Furniture has a data flag: housing: light | table | chair.
Also validate that no other NPC already claims the room.
Re-check houses periodically (e.g. every few seconds on a background task) and when tiles change nearby.
Provide a housing query tool that shows why a room is invalid (missing chair, too small, hole in wall). Players need this feedback.
Move-in logic
every ~1 in-game hour, if daytime or a timer allows:
    for npc in npcDefinitions (in order):
        if not present and conditionMet(npc.moveInCondition) and exists free valid house:
            spawn npc at the house (or at world edge walking home); assign house; announce
            break                                         // one per check
Dead town NPCs respawn later through the same logic.
Town NPC behavior: wander inside/near house, go home at night, flee or fight enemies, talk when clicked.
Optional happiness: prices change with biome and neighbors (data table of likes/dislikes).
Shops
```json

{ "npc": "smith", "shop": [
  { "item": "iron_pickaxe", "price": 2000 },
  { "item": "ember_arrow", "price": 40, "condition": { "bossDefeated": "gloom_eye" } }
] }
Prices from item value (buy = value, sell = value / 5 is a common ratio). Coins are an item with automatic conversion (100 of a tier -> 1 of the next).

Events
An event is a temporary rule set:

```json

{ "id": "red_night", "trigger": { "chancePerNight": 0.1, "condition": { "playerMaxLife": 120 } },
  "spawnRateMult": 3, "spawnTable": "red_night_enemies", "skyTint": "#aa2222",
  "end": "dawn", "rewards": ["unique drops in table"] }
Types: special nights (end at dawn), invasions (a progress bar; ends when kill points reach a target, points per enemy), meteor/falling objects (create a new material deposit), seasonal (date-based).
Only one major event at a time unless designed otherwise.
Clear start/end messages, music change, and a completion flag (can unlock NPCs or items).
Death and respawn
On death: drop or lose a portion of coins (config), keep items by default; harder modes can drop everything.
Respawn timer (longer during boss fights), respawn at bed spawn point if set, else world spawn.
If all players die during a boss fight, the boss despawns.
Tests
Condition evaluator: every operator and leaf.
Housing: valid room, missing wall tile, too small, too big (open cave), missing furniture, room shared.
Boss phase transitions at thresholds; despawn when player dead/far.
Flags saved and loaded.
Spread respects protected tiles and gaps.
