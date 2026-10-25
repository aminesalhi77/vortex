# ENEMY UPGRADE PLAN

Project: /home/cheester/Projects/vortex  
Goal: Upgrade all enemies to match Slime's code quality while keeping them visually faithful to their existing sprite sheets and attack logic. Fix biome spawning so each enemy spawns in its correct biome.

## Overview
Slime sets the quality bar: procedural `_draw()` with squash-and-stretch, outlined rendering, custom hop AI. Most enemies use `AnimatedSprite2D` via `EnemySpriteFrames`. Upgrade them to match Slime polish without replacing sprite sheets.

## Constraints
- Do not rush. Refactor each enemy one by one.
- Preserve existing PNG sprite sheets perfectly.
- Preserve unique attack logic.
- Each enemy must have its own dedicated class/script.
- Do not break existing game behavior.
- Fix biome spawning.

## Architecture
- Add tasteful `_draw()` overlays and squash/stretch tied to velocity/state. Keep AnimatedSprite2D.
- Explicit state machines like Slime.
- Use Enemy hooks properly.
- Preserve contact damage gating, knockback, death timing, drops.

## Enemies
slime (ref), slimeling, brawler, charger, ranged, sentinel, summoner, bomber, brute, flyer, burrower, minion

## Step 1: Refactor Enemies
Read each script, preserve attack logic, add polish, improve structure, verify integration.

## Step 2: Fix Biome Spawning
Update BIOME_POOLS in enemy_spawner.gd to correct biome assignments per design. Resolve placeholders.

## Step 3: Verify and Commit
```bash
cd /home/cheester/Projects/vortex
godot --headless --import > /tmp/imp.log 2>&1
grep -E "Parse Error|SCRIPT ERROR" /tmp/imp.log | grep -v mcp_toolkit
git add scripts/combat/
git commit -m "Refactor: upgrade all enemy animations to Slime quality + fix biome spawning"
```
Report hash, enemies upgraded, biome confirmation.
