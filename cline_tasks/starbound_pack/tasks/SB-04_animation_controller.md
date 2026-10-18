# SB-04 — Animation controller v3

**Goal:** every movement state shows the right animation at the right speed, with the small touches that make it feel alive (Starbound-level): speed-scaled cycles, jump phases from vertical speed, landing squash, turn snap, idle breathing, hurt / die.

## Read first
`scripts/entities/player_animation.gd` (v2, keep the class name), `data/character_art.json` (frames and fps per anim), `data/movement_feel.json`, `scripts/entities/character_sprite.gd`.

## State → animation (first match wins)
| State | Anim | Frame rule |
|---|---|---|
| dead | die | 8 fps once, hold the last frame |
| rolling (gear dodge) | roll | progress `dodge_time / time` × frames |
| hurt_time < 0.2 s (after `reaction_delay` of the race posture) | hurt | 0 then 1 |
| attacking (SB-06 sets `player.action_anim`) | that anim | SB-06 sets `player.action_frame` |
| crawling | crawl (moving) / crouch (still) | crawl fps × \|vx\| / anim_fps_reference.crawl |
| swimming | swim (moving) / swim_idle | 8 fps |
| climbing | climb | by distance climbed: 1 frame per 6 px |
| airborne, vy < -60 | jump | frame 1 while vy < -220, 2 while vy < -60 (frame 0 is the 0.06 s take-off crouch, shown before leaving the ground when the jump starts from the floor) |
| airborne, -60 ≤ vy < 80 | jump | frame 3 (apex) |
| airborne, vy ≥ 80 | fall | loop at fps |
| just landed from a fall > `land_anim_fall_px` | land | frame 0 for 0.06 s, frame 1 for 0.06 s |
| \|vx\| > `run_anim_speed` | run | fps × \|vx\| / anim_fps_reference.run |
| \|vx\| > 12 | walk | fps × \|vx\| / anim_fps_reference.walk |
| else | idle | race `idle_fps` (posture) |

- Cycles keep their phase between run and walk (switching at the same frame index), so speeding up never restarts the legs.
- A state change resets the frame clock except run ↔ walk.

## Touches (all in PlayerBody, visual only, never moving the collision box)
- **Landing squash:** on landing from a fall > 40 px, tween the look's `scale` to (1.12, 0.88) × base and back in 0.10 s (easeOutBack). Hard landing (> `hard_land_fall_px`): (1.2, 0.8), plus the dust burst and the shake from SB-07.
- **Jump stretch:** at take-off (0.9, 1.1) back to 1 in 0.12 s.
- **Turn:** when facing flips while |vx| > `dust.turn_skid_speed`, play 2 frames of `run` frame 0 (skid) and a small dust puff behind.
- **Run dust:** a 2–3 particle puff at the back foot every `dust.run_every_px` px on the ground (use `scripts/fx/particle_burst.gd` if it fits, or `Combat.spawn_burst` with a dirt colour from the tile under the feet).
- **Idle breathing** is in the art; additionally every 6–10 s of idle, play idle at 1.5× for one loop (fidget).
- **Alien drift / race posture:** keep the existing posture values; apply `lean` as 1 art px offsets on the look node.

## Steps
1. Rewrite `PlayerAnimation` as v3 with `step(player, delta) -> void` setting `anim: String`, `frame: int`; keep the v1 API used by the old fallback sprite.
2. `PlayerBody._apply_frame()` uses v3 when `look` is active.
3. Expose `player.jump_started` (bool, one frame) and `player.landed_fall_px` (float, set on the landing frame) from `player.gd` for the controller and the touches.
4. Probe `tests/anim_v3_probe.gd`: drive a fake player object through scripted states and check the chosen anim + frame (each table row), the run ↔ walk phase carry-over, land duration, hurt after the race reaction delay, roll only when `dodging`.

## Done when
F5: running, walking, jumping (take-off crouch, rise, apex, fall), landing squash, turning skid, crawling and idle all read clearly with the placeholder art. Probe green, ALL GREEN, boot clean.
