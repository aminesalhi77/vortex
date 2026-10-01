terraria-style-design
Use when designing or judging a Terraria-style game: core loop, gear-based progression, tiers, bosses as gates, biomes, NPC towns, events, and game feel.

99 lines · 6,231 characters
View source
Terraria-Style Design Bible
This skill explains WHAT makes a game feel like Terraria, so every feature you build serves that feel. Read it before designing content or new mechanics. The technical how-to lives in the other skills (worldgen, rendering, gameplay, combat, progression).

Originality rule
Copy the structure and feel, never the content. Mechanics and game design ideas are free to use; names, sprites, music, boss designs, item names and text from Terraria are not. Always invent original names, art, bosses and lore.

The 7 pillars
Every action produces something. Mining gives blocks and ore, killing gives drops, exploring gives chests. The player should never do 30 seconds of work for zero reward.
Power comes from gear, not levels. No XP, no skill tree by default. The character gets stronger only through items: weapons, armor, accessories, potions, max-health items. So the loot IS the progression.
Crafting connects everything. Almost every drop is an ingredient. Recipes chain (ore -> bar -> tool -> better ore). Crafting stations are themselves crafted and unlock new recipe groups.
The world is vertical and layered. Surface is safe; going deeper means harder enemies and better loot. Each depth layer has its own tiles, enemies, ores, and background.
Bosses are the milestones. A boss is a skill + gear check that opens the next chunk of content. The world or economy changes after major bosses.
Build freely, and building has purpose. Houses attract NPCs who sell things; arenas help boss fights; farms produce resources. Building is not just decoration.
Discovery over instruction. Minimal tutorials. The world hides secrets: rare structures, hidden chests, rare drops, strange items. A guide NPC gives hints when asked.
Core loop
explore -> mine / fight / loot -> craft better gear -> reach new area or beat a boss
   ^                                                                        |
   +------------------ new ores, biomes, NPCs, recipes unlocked -----------+
Secondary loops that run in parallel: building a base and town, farming (herbs, fishing), collecting (rare items, vanity), preparing for bosses (arena, potions, buffs).

Progression structure (template to fill with your own content)
Think in tiers. Each tier must deliver ALL of these:

| Every tier adds | Example (original) | |---|---| | A new material (ore or drop) | 'Emberstone' ore, only mineable with tier-2 pickaxe | | A new crafting station or upgrade | 'Forge' crafted from the previous tier | | A full gear set (weapons per class, armor with set bonus, tools) | Emberstone sword, bow, staff, armor | | A new area that was dangerous before | Magma caves now survivable | | A boss or event that gates the next tier | Boss drops the key material | | A mobility upgrade | Double jump, dash, glide, grappling hook, wings |

Typical macro-structure (like Terraria's two halves):

Early game: basic ores in increasing hardness (4 tiers is common), first bosses summoned with crafted items, underground exploration, first NPCs.
Midpoint world change: beating a key boss transforms the world (new ores appear, new biome spreads, enemies everywhere get harder). This is the most memorable moment; design it on purpose.
Late game: a second chain of stronger ores and bosses, special events, endgame boss, endgame gear.
Pickaxe power gating: each ore needs a minimum pickaxe power, and the pickaxe that can mine it is made from the previous tier. This single rule creates most of the early progression.

Combat classes
Terraria-style games support several parallel ways to fight. Each class needs gear in every tier:

| Class | Resource | Identity | |---|---|---| | Melee | none | close range, high defense armor, swings and thrusts | | Ranged | ammo (arrows, bullets) | distance, ammo types change behavior | | Magic | mana | projectiles with special effects, mana potions | | Summoner | minion slots | minions fight for you, player positions and supports |

Armor sets usually boost one class and give a set bonus. Mixing is allowed but specialization is stronger.

Biomes
Each biome = tile palette + background + music + enemies + unique materials + unique loot. A biome without unique rewards is just a color swap.
Some biomes are dangerous and spreading (an evil biome that slowly converts tiles), giving the player a long-term world problem to manage.
Underground versions of surface biomes exist with harder enemies.
NPC town
NPCs are not found; they move in when conditions are met (a valid house is free + a condition like 'player has X' or 'boss Y defeated').
Each NPC sells useful things or provides services (reforge modifiers, healing, hints, crafting-related items).
This makes building houses a progression activity.
Events
Random or triggered periods that change the rules: special nights with stronger enemies, invasions with a kill-count bar, meteor falls creating a new material source, seasonal events. Events break routine and give unique drops.

Game feel checklist
Snappy movement: fast acceleration, short jump buffer and coyote time, instant turn.
Mining feels crunchy: particles, sound, small screen feedback, tile crack stages.
Hits feel strong: knockback, hit flash, damage numbers, short enemy stun, sound.
Loot is exciting: rarity colors on item names, rare drop sparkle/sound, stacks that merge.
Constant small goals visible: next ore, next NPC, next boss summon item.
Death is a setback, not a disaster: respawn at spawn point, lose some coins, keep items (by default).
Scale expectations
Tiles 16 px, player about 2 tiles wide and 3 tiles tall.
Huge amount of content is the genre's promise: plan data-driven content from day one so adding the 500th item costs the same as the 5th.
Design review questions (ask for every new feature)
What does the player GET from it?
Which tier does it belong to, and what does it unlock?
Does it connect to crafting (uses or produces materials)?
Is it discovered naturally in the world or through an NPC hint?
Does it respect the pillars above (gear-based power, vertical danger)?
