# Vortex — Roadmap Additions

Recorded during Phase 3.5 (lag fix). Added by the user after noticing
they were missing from the original PROJECT_BRIEF.md roadmap.

## New Phase 5.5 — Biome visuals + mountains
**Inserted after:** Phase 5 (Crafting) · **Before:** Phase 6 (Ores, tools, armor) · **Effort:** 1-2 sessions

Goal: Make each biome visually distinct. Currently every biome uses the same tiles with different Z levels — no visual identity.

Deliverables:
- Each of the 7 biomes gets its own palette + tile variants
- Real mountains with dramatic peaks (ridge noise + secondary noise passes)
- Snow caps above Z ~950 on surface peaks
- Cave tiles tinted by surrounding biome
- Crystal caverns glow (emissive tiles)
- Ash halls tiles get lava-red ambient tint

Visual payoff: walking from grassy hills into stone caves into glowing crystal caverns should LOOK like different worlds.

## New Phase 7.5 — Random surface structures + loot chests
**Inserted after:** Phase 7 (Enemies + combat) · **Before:** Phase 8 (Survival + skills) · **Effort:** 1-2 sessions

Goal: Discoverable content on the surface. Reward exploration.

Deliverables:
- Procedural cabins, ruins, camps, shrines, watchtowers
- Each structure spawns loot chests
- Chests open with E, give random items
- Structures spawn once per world (deterministic from seed)
- Some contain NPCs to rescue (hooks into Phase 19)
- Structure density: ~1 per 200x200 tiles

## New Phase 8.5 — Dungeons with loot
**Inserted after:** Phase 8 (Survival + skills) · **Before:** Phase 9 (Day/night + lighting) · **Effort:** 2-3 sessions

Goal: Underground content. Discoverable rooms with rare rewards.

Deliverables:
- Procedural dungeon rooms underground (Minecraft-stronghold style)
- Room types: entrance, corridors, treasure rooms, mini-boss rooms
- Locked chests needing keys
- Mini-bosses guarding rare loot
- Dungeon map fragments (find 3 → reveals nearby dungeons)
- Dungeon density: ~1 per 500x500 tiles, deeper = better loot

## Updated Total
26 phases total (was 23).
Estimate each phase when starting it; the first goal is the vertical slice (tasks 04–07 in `cline_tasks/`).

## Order
1-3 done. 3.5 in progress (lag).
Then 4, 5, 5.5, 6, 7, 7.5, 8, 8.5, 9, 10-23.