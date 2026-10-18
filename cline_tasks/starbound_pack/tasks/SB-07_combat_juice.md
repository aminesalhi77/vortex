# SB-07 — Combat juice

**Goal:** hits feel heavy and readable: hitstop, camera trauma shake, flashes, recoil, knockback dust. Everything has a settings toggle.

## Read first
`docs/skills/sandbox-juice-vfx-transitions.md` (trauma model, hitstop rules), `data/weapon_handling.json` (`hitstop_ms`, `shake`, `recoil`), `scripts/combat/combat.gd` (`hit_landed` signal), `scripts/entities/player.gd` (camera follow), `scripts/ui/interface_settings.gd`.

## Steps
1. **`Juice` autoload** (`scripts/fx/juice.gd`, add to `project.godot` autoloads after `Combat`):
   - `add_trauma(amount: float)`; `_process`: `shake = trauma²`, offset = `MAX_OFFSET (10 px) × shake × noise(t × 18)` per axis (FastNoiseLite, two seeds), `trauma -= 1.6 × delta`. Applied as the player camera's `offset` (never the UI).
   - `hitstop(ms: int)`: `Engine.time_scale = 0.05` for `ms` real milliseconds (timer with `ignore_time_scale = true`), then 1.0. Never stack beyond 120 ms; a new call only extends.
   - `flash(node: CanvasItem)`: shader `flash` 1 → 0 over 0.1 s when the node's material has it, else modulate white.
   - Settings: `screen_shake` 0–100 %, `hitstop` on/off, `flashes` on/off (InputBindings settings + Interface settings UI).
2. **On `Combat.hit_landed`** from a player weapon: hitstop = the profile's `hitstop_ms` (crits × 1.4, cap 120; fast weapons below 25 ms are skipped entirely), trauma = profile `shake` × 0.5 on normal hits, × 1.0 on crits or kills, flash the target.
3. **On player hurt:** trauma 0.3, the existing i-frames, red edge via ScreenFX if available.
4. **Shots:** recoil (move the player back `recoil` px over 0.06 s through velocity, grounded only), trauma = `shake`.
5. **Landings:** hard landing trauma (`movement_feel.hard_land_shake`).
6. **Enemy knockback dust:** a 4-particle puff at the enemy's feet when knocked back on the ground.
7. **Probe** `tests/juice_probe.gd`: trauma decays to 0 within 0.7 s; shake 0 % → zero offset; hitstop restores time_scale 1.0 after the timer and never exceeds 120 ms; fast weapons (dagger) do not trigger hitstop.

## Done when
F5: a hammer smash freezes for a beat and shakes the screen, a dagger flurry stays fluid, a shotgun kicks. Settings at 0 % remove shake. Probe green, ALL GREEN, boot clean.
