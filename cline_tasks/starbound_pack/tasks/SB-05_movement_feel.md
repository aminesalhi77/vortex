# SB-05 — Movement feel (Starbound-like)

**Goal:** you run by default, hold Walk to walk; acceleration and air control feel weighty but responsive; the jump height depends on how long you hold Jump; hard landings are felt. All numbers live in `data/movement_feel.json`.

## Read first
`scripts/entities/player.gd` (`_horizontal`, `_vertical`, ghost mode), `scripts/core/input_bindings.gd`, `scripts/ui/keybind_menu.gd`, `data/movement_feel.json`, `scripts/entities/player_motion.gd` (`move_mult`, `jump_mult`).

## Steps
1. **Load the numbers** once (static cache) from `data/movement_feel.json`; replace `WALK_SPEED`, `SPRINT_MULT`, `ACCEL`, `FRICTION`, `GRAVITY`, `JUMP_SPEED`, `MAX_FALL`, `COYOTE_TIME`, `JUMP_BUFFER` uses with them (keep the constants as fallbacks if the file is missing).
2. **Walk key replaces sprint.** In `InputBindings.DEFAULT_BINDINGS` rename `"sprint"` to `"walk"` (still Shift). Migration in `_load_bindings()`: a saved `"sprint"` binding moves to `"walk"`. Keybind menu label "Walk (hold)". Ghost mode sinks with `walk` instead of `sprint`.
3. **Horizontal:**
   - target = `input × (walk_speed if walk held else run_speed) × move_speed() × PlayerMotion.move_mult(self)` (race / gear / crawl multipliers unchanged; `move_speed()` keeps the Renown perk, now relative to `run_speed`).
   - on the ground: accelerate with `ground_accel`; if the input points against the current velocity use `turn_accel`; no input → `ground_decel`.
   - in the air: `air_accel` toward the target, `air_decel` with no input (keeps momentum).
   - status effects (rooted, input_sign, move_mult) exactly as today.
4. **Vertical (variable jump):**
   - jump start: `vy = -jump_speed × sqrt(jump_k) × PlayerMotion.jump_mult(self)`; start a hold timer.
   - while Jump is held and the timer < `jump_hold_time`: gravity × `jump_hold_gravity_mult`.
   - rising with Jump released: gravity × `jump_release_gravity_mult`.
   - falling (vy > 0): gravity × `fall_gravity_mult`, capped at `max_fall` (status effects' `fall_mult` still applies).
   - coyote and buffer from the file. Set `player.jump_started` on the frame the jump starts.
5. **Landing:** track the highest point of the airborne phase; on landing set `player.landed_fall_px`. Above `hard_land_fall_px`: 0.12 s at 40 % speed (`hard_land_slow`), camera shake (SB-07, or a direct call until SB-07 exists), dust.
6. **Camera:** look-ahead factor `camera.run_lookahead`, cap `camera.lookahead_max` (the follow code exists; only the two numbers change).
7. **Probe** `tests/movement_feel_probe.gd` (headless, flat test world like the gameplay probe):
   - top speed after 1 s of input: run 180 ± 2, walk 100 ± 2 (Human, no gear);
   - time to top speed from rest < 0.15 s; stop from run < 0.12 s;
   - held jump height in `checks.max_jump_height_px`, tapped jump in `checks.tap_jump_height_px`;
   - a 3-tile wall cannot be jumped, a 4-tile ledge can (with a held jump), a 1-tile step is walked up;
   - Dwarf (−12 % move, −10 % jump) is slower and jumps lower than Human by those percentages ± 1 %.
   - The 200-gap crawl fuzz from 15c still passes.

## Done when
F5: running feels quick and grounded, turning snaps, jumps are controllable (tap = hop, hold = high), long falls land hard. Probe green, ALL GREEN, gameplay probe unchanged except counts it legitimately adds, boot clean.
