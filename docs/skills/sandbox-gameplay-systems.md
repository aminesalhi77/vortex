sandbox-gameplay-systems
Use when coding 2D sandbox gameplay (Terraria-like): tile collision, movement, mining/placing, items, crafting, liquids, enemies, spawning, save/load, debug tools.

192 lines · 9,883 characters
View source
2D Sandbox Gameplay Systems
Architecture rules
Fixed timestep for all gameplay/physics (60 Hz). Rendering interpolates.
accumulator += min(frameDt, 0.25)
while accumulator >= STEP:        // STEP = 1/60
    update(STEP)
    accumulator -= STEP
render(alpha = accumulator / STEP)
One entry point to change tiles: World.SetTile(x, y, type). It writes the array, then fires side effects: autotile 3x3 refresh, chunk dirty, lighting dirty, wake nearby liquids, check support of neighbors (torches, sand, trees), network sync. Gameplay code NEVER writes tile arrays directly.
Data-driven content. Tiles, items, recipes, enemies, loot tables are data files, not hardcoded classes.
Everything tunable lives in config (movement constants, reach, spawn rates).
Suggested structure:

/core        game loop, time, input, events, rng
/world       tile arrays, chunks, SetTile, worldgen, liquids
/render      camera, tile renderer, lighting, parallax
/entities    player, npc, items on ground, projectiles, physics
/systems     inventory, crafting, combat, spawning, day-night
/data        tiles.json, items.json, recipes.json, npcs.json
/save        serialization, versioning
/debug       overlay, console, cheats
/tests
Tile collision (number one source of bugs)
Entities use axis-aligned boxes (AABB). Never rotate collision boxes.
Resolve X and Y separately: move on X, fix overlaps, then move on Y, fix overlaps.
Anti-tunneling: if abs(velocity * STEP) > TILE / 2, split the move into smaller sub-steps.
moveX(e, dx):
    e.x += dx
    top = floor(e.top / T); bottom = floor((e.bottom - EPS) / T)
    if dx > 0:
        col = floor((e.right - EPS) / T)
        for row in top..bottom:
            if solid(col, row): e.x = col * T - e.w; e.vx = 0; break
    else if dx < 0:
        col = floor(e.left / T)
        for row in top..bottom:
            if solid(col, row): e.x = (col + 1) * T; e.vx = 0; break

moveY(e, dy): same idea; landing (dy > 0 collision) sets e.onGround = true
Use a small EPS on right/bottom edges or the entity snags on tiles it only touches.
Auto step-up (Terraria feel): when grounded and blocked horizontally by a 1-tile-high obstacle with free space above it and headroom, move the entity up one tile (smooth the sprite visually).
One-way platforms: collide only if moving down AND the entity's previous bottom was at or above the platform top. Holding down ignores platforms for ~0.2 s.
Slopes / half blocks: stored in tile flags; compute the floor height inside the tile from local x and use it in Y resolution. Add after basic collision works and is tested.
Ground check: probe 1 px below the feet, not "velocity == 0".
Movement feel
Work in tiles/second, convert with TILE. Starting values to tune:

| Parameter | Start value | |---|---| | Run speed | 8-12 tiles/s | | Ground accel / decel | reach max speed in ~0.1 s / stop in ~0.08 s | | Air control | 50-70% of ground accel | | Gravity | 60-90 tiles/s^2 | | Max fall speed | 25-35 tiles/s | | Jump height | 5-6 tiles -> jumpVelocity = sqrt(2 * gravity * height) | | Coyote time | 0.08-0.1 s after leaving a ledge | | Jump buffer | 0.1 s before landing | | Variable jump | on button release while rising: vy *= 0.5 |

Fall damage: compute from fall distance in tiles above a threshold.

Mining and placing
Mouse -> tile: screenToWorld through the camera inverse, then floor to tile coordinates.
Reach check from player center (e.g. 5-6 tiles, upgradeable).
Tiles have hardness / HP and required tool power. Each swing adds damage; progress resets if the target tile changes or after a timeout. Show crack overlay frames by progress.
On break: SetTile(air), spawn item drop, side effects happen automatically through SetTile.
Placement rules: tile is empty, does not overlap any entity AABB, has an anchor (adjacent solid tile or wall), item is placeable.
Multi-tile objects (doors, chests, tables, trees): store an origin tile + part index; breaking any part removes the whole object; validate all cells before placing. Containers like chests live in a separate tileEntities[x,y] map.
Support checks: torches, plants, doors break when support is removed; sand/gravel become falling entities and turn back into tiles when they land.
Data-driven definitions
```json

// tiles.json
{ "id": "copper_ore", "solid": true, "hardness": 2, "minPickaxe": 35,
  "drops": "copper_ore_item", "mergesWith": ["stone"], "light": null, "sound": "dig_stone" }

// items.json
{ "id": "copper_ore_item", "maxStack": 999, "places": "copper_ore", "value": 50 }

// recipes.json
{ "result": "copper_bar", "count": 1, "ingredients": { "copper_ore_item": 3 }, "station": "furnace" }
A registry maps string ids -> numeric ids at startup. Tile arrays store numeric ids.
Save files include the id table (numeric -> string) so adding content later does not corrupt old saves.
Inventory
Inventory = fixed array of slots {itemId, count} (+ optional per-item data: prefix, durability).
Operations: add (fill existing stacks first, then empty slots, return leftover), remove(itemId, count), count(itemId), split, swap, moveStack.
These are pure logic: unit test every edge case (full inventory, exact stack limit, partial add).
Dropped items: entities with gravity, pickup radius, magnet radius, merge with nearby identical drops, despawn after a timer.
Crafting
A recipe is available when the player has the ingredients AND a required station is within range (scan tiles in e.g. a 7x5 area around the player).
Cache the available recipe list; recompute only when the inventory changes or the player moves to another tile.
Crafting is atomic: verify everything, remove ingredients, then add the result (drop on ground if full).
Liquids (cellular automaton)
Per tile amount 0-255 and type (water, lava, honey...).
Only simulate an active set of liquid tiles that changed recently; a tile goes to sleep after N ticks without change and wakes when a neighbor changes.
Process bottom to top, alternate left->right / right->left each tick to avoid drift bias. Mark tiles already moved this tick.
for each active liquid tile (x,y), bottom row first:
    a = amount[x,y]
    // 1. fall
    if !solid(x, y+1):
        flow = min(a, 255 - amount[x, y+1]); move flow down; a -= flow
    // 2. spread sideways
    if a > 0:
        cells = self + non-solid left/right neighbors
        total = sum of amounts in cells
        give each cell total / count (remainder stays in self)
Interactions: water + lava -> obsidian, lava ignites/damages, liquids slow entities and change gravity/jump.
Tiny amounts (< ~3) evaporate to prevent endless 1-unit flicker.
Entities & AI
Keep it simple: base entity with position, velocity, AABB, health; behaviors as components or a small state machine. Do not build a big ECS framework unless needed.
Classic archetypes:
Slime: wait, hop toward player with random horizontal speed.
Fighter (zombie): walk toward player; if blocked and grounded -> jump; if stuck for a while -> turn around.
Flyer (bat/eye): no gravity, accelerate toward the player, bounce off tiles.
Worm: head steers toward player, body segments follow the previous segment at fixed distance.
Real pathfinding is rarely needed. If needed: A* on walkable tiles with jump/fall edges, computed on a timer, not every frame.
Contact damage + invincibility frames (~0.5-0.7 s after being hit), knockback away from the attacker, damage numbers.
Spawning
Spawn outside the screen but inside a spawn radius, on valid ground (solid below, empty space for the AABB), never inside tiles.
Rules by biome, depth, time of day, events; cap total enemies near each player.
Despawn when far from all players for some time. Bosses and town NPCs have their own rules.
Day / night
World time in ticks. A full day = e.g. 24 real minutes. Sky color from a gradient keyed by time; sunlight strength feeds lighting; spawn tables change at night.
Save / load
Versioned binary format: magic bytes, format version, id registry table, world size + seed, tile arrays compressed (RLE then deflate/gzip), tile entities (chests, signs), world flags (bosses defeated), time.
Player saved in a separate file (inventory, stats).
Safe writing: snapshot data, write to world.tmp on a background thread, then rename over the old file. Keep one backup.
Infinite worlds: save per chunk/region file, only modified chunks.
Test: save -> load -> hash of data identical.
Multiplayer (decide early)
If multiplayer is planned: server-authoritative, clients send intentions (mine at x,y), server validates and broadcasts tile change events, chunks streamed on demand. Retrofitting later is very expensive.

Debug tools (build before content)
F3 overlay, fly/noclip, god mode, give item command, teleport, set time, spawn enemy, show AABBs and hitboxes, regenerate world with a seed, slow motion / step one frame.

Tests to keep green
Inventory add/remove/split edge cases
Recipe availability and atomic crafting
Collision: corners, high speed, one-way platforms, step-up, walls on both sides
Save/load round trip
World generation determinism (same seed = same hash)
Agent workflow
Before adding a feature, read how SetTile and the event system work and reuse them.
Implement the logic part as pure, testable code; write the test; then connect input and rendering.
Small steps: one mechanic at a time, run the game or a headless test after each step.
Put new constants in config and new content in data files.
Do not refactor unrelated systems while adding a feature. If a refactor is needed, do it as a separate step and say so.
