# Task 06 — First enemy (data-driven)

**This is an instruction to act, not a question.** First write a short plan (files + what changes in each), show it, then do it without waiting. Task 05 must be done.

## Why
One enemy, done properly, becomes the template for the ~85 in the design. It must be data-driven from the start, so adding enemy #2 is a JSON entry plus art, not new code.

Read first: `.clinerules`, `docs/skills/sandbox-combat-items.md`, `docs/skills/sandbox-progression-npcs-events.md`, `PROJECT_BRIEF.md` §5 (lore) and §8 (combat).

## The enemy
A slow, small cave creature for the Topsoil and Stonebeds layers (5–60 tiles below the surface). Working name: **Hollow Grub**. The user may rename it; keep the id `hollow_grub` stable.

`data/enemies.json` (create it):
```json
{ "enemies": [ {
  "id": "hollow_grub", "name": "Hollow Grub",
  "max_hp": 25, "contact_damage": 8, "speed": 40, "jump_speed": 260,
  "detect_range": 10, "lose_range": 16,
  "depth_min": 5, "depth_max": 60,
  "size": [14, 10], "color": "#b08a6a",
  "drops": [ { "item_id": "grub_chitin", "min": 1, "max": 2, "chance": 1.0 },
             { "item_id": "copper_ore", "min": 1, "max": 1, "chance": 0.25 } ]
} ] }
```
Add the item `grub_chitin` (category material) to `items.json`.

## Code
- `scripts/entities/enemy_registry.gd`: static loader for `enemies.json`, the same pattern as `ItemRegistry`, with validation errors for unknown drop items.
- `scripts/entities/tile_body.gd`, `class_name TileBody`: a small AABB-vs-tile mover (gravity, X then Y resolution, 1-tile step-up), used by enemies. **Don't refactor the player onto it in this task.**
- `scripts/entities/enemy.gd`, `class_name Enemy extends Node2D`: built from a registry entry. It has a `Health` child, a procedural sprite (`Image` drawn in code like `treasure_chest.gd` does, using `color` and `size`, 2-frame wiggle), and a state machine driven by timers, never random every tick:
  - `IDLE` (1–3 s) → `WANDER` (walk 2–5 tiles, jump at 1-tile walls)
  - → `CHASE` when the player is within `detect_range` with no solid tile on the straight line between them (Bresenham over tiles)
  - → back to `WANDER` beyond `lose_range`
  - `HURT`: knockback, 0.3 s
  - `DEAD`: drop items via main's `_spawn_drop`, fade, `queue_free`
  - Contact with the player calls `Damage.apply(player_health, contact_damage, "enemy:%d" % get_instance_id())`.
- `scripts/entities/enemy_spawner.gd` (a node created in `main.gd`):
  - Every 2 s, if there are fewer than 6 enemies within 60 tiles, try 10 random cells 25–50 tiles from the player and off screen.
  - A valid cell is a cave air cell with 2 tiles of air above and solid ground below, whose depth below the local surface is inside the enemy's `depth_min..depth_max`.
  - Despawn enemies more than 80 tiles away. Only spawn while the player is underground.
- **Player attack**: when the selected hotbar item has `tool_kind == "sword"`, left-click swings instead of mining.
  - 0.4 s cooldown, hitbox 1.5 tiles in front of the player and 2 tiles tall, damage = item `damage`, source `"player_sword"`, knockback.
  - Draw a simple swing arc for 0.15 s.
  - With no sword, left-click mines as now. The hand does not attack.

## Tests (`tests/gameplay_probe.gd`, untyped Node/Variant for player-related nodes)
- The registry loads `hollow_grub`, and every drop item exists.
- An enemy spawned next to the player damages the player within 2 s of physics frames, respecting i-frames.
- A wooden sword (damage 5) kills it in 5 swings (25 HP); it drops `grub_chitin`.
- The spawner never spawns on the surface, inside solid tiles, or outside the depth band (sample 200 attempts).
- `perf_walk` still passes with the spawner running.

## Rules
- Contact damage and sword damage go through `Damage.apply`. Stats come only from JSON; no balance numbers in `.gd` files except defaults.
- No `randf()` in world generation. Spawning may use a `RandomNumberGenerator` owned by the spawner.

## Done when
All suites pass, and boot shows no `SCRIPT ERROR`. Manual check (tell the user): dig to about 20 tiles down → grubs appear in caves → craft a wooden sword → kill one → pick up chitin.

## Commit message
`feat: data-driven enemies, Hollow Grub, spawner, sword attack`
