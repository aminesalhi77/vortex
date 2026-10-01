# Task 05 — Health, damage and death

**This is an instruction to act, not a question.** First write a short plan (files + what changes in each), show it, then do it without waiting.

## Why
There's no danger yet, so there's no game. Enemies (task 06) need health and damage to exist first. Read `docs/skills/sandbox-combat-items.md` before starting. Its invariants apply: ONE damage pipeline, i-frames PER SOURCE, stats recomputed from base values.

## Design (follow it; ask before changing it)
- **Health component** — new file `scripts/combat/health.gd`, `class_name Health extends Node`:
  - `max_hp: int`, `hp: int`, signals `damaged(amount: int, source_id: String)`, `healed(amount: int)`, `died`.
  - `var _iframes: Dictionary` maps source_id to seconds left. Count it down in `_process`.
  - It never computes damage itself.
- **Damage pipeline** — new file `scripts/combat/damage.gd`, `class_name Damage`, static, no state. The ONLY way anything loses HP:
  - `static func apply(target: Health, amount: int, source_id: String, iframe_time: float = 0.5) -> int`
  - Returns the damage actually dealt: 0 if that source is still in i-frames, or if the target is already dead.
  - Defense/armor will be added here later. Leave a clearly named place for it (`_mitigate(amount, target)` returning `amount` for now).
- **Player**:
  - Add a `Health` child (max 100) in `VortexPlayer._build()`.
  - **Fall damage**: track the highest point while airborne. On landing, if the fall was more than 10 tiles, deal `(tiles - 10) * 5` via `Damage.apply(..., "fall", 0.0)`.
  - **Lava**: if any tile overlapping the body is `T_LAVA`, deal 10 every 0.5 s (source `"lava"`).
  - **Regeneration**: +1 HP every 2 s once 5 s have passed without damage.
  - **Death**: input is disabled, the sprite fades out over 1 s, then the player respawns at `world.find_spawn()` (resolved with the same `_spawn_column_clear` logic `main.gd` uses) with full HP. Keep the inventory for now (no item loss).
- **HUD**: a health bar top-left, plus a text "HP 80/100". Use the existing UI kit: `UITheme.box("bar_frame")` for the frame and `res://assets/ui/bar_health.png` for the fill (stretched). Flash it white for 0.2 s on damage. No new image files.
- **Hurt feedback**: the player sprite flashes white for 0.1 s, a small knockback away from the source, and a short screen shake (camera offset, 0.15 s). No new autoloads.

## Tests (add to `tests/gameplay_probe.gd`, typed as Node/Variant per the `.clinerules` test rule)
- Damage reduces HP. The same source within 0.5 s deals 0. A different source still deals damage.
- A 20-tile fall deals 50.
- Standing in lava for 1.2 s deals 30 (three ticks).
- HP 0 emits `died`, and after the respawn delay HP is full and the player stands on solid ground.
- Regen: after 5 s without damage, HP goes up.

## Rules
- Everything that hurts goes through `Damage.apply`. No `hp -=` anywhere else (search for it before finishing).
- Don't refactor the player's movement or collision code.

## Done when
All suites pass (cave_probe 161/161, gameplay_probe all, perf_walk PASS), and boot shows no `SCRIPT ERROR`. Manual check (tell the user): jump down a deep shaft → lose HP; touch lava → lose HP, die, respawn on the surface.

## Commit message
`feat: health component, single damage pipeline, fall/lava damage, death and respawn`
