# Task 15c — The HD player in game: rig, 32×48 body, hitbox 14×44, crawl, tier-1 animations

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15b. Best after task 14e (they share `player.gd`). Read **`15_character_creation.md` §6.1–6.3, §7.1–7.3 and decisions D1, D3, D4** first.

## What the user wants (read this before anything else)
Press F5 and the hero is the new character: the 48×72 layered rig drawn at 2/3 scale (32×48 world px), walking with feet that don't slide, idling, jumping, falling, swinging a pickaxe with the tool in the hand, and **crawling** through two-tile gaps by itself. The hitbox grows to 14×44 (14×28 crawling) so the body you see is the body that collides. If no character art is installed, the old procedural sprite draws instead — never a hole.

**Do NOT change:** mining, placing, the camera, the inventory, the held-item swing logic. The old `sprite` stays as the fallback.

## What is in the package
Copy `cline_tasks/files/step15c/` into the project root.

| File | What |
|---|---|
| `scripts/entities/player_body.gd` | `PlayerBody` (child node `Body`): owns the `CharacterRig` at scale 2/3, drives it from `PlayerAnimation` every frame, hides `player.sprite` while active, moves the held-item pivot onto the hand anchor, draws the front arm over the held item |
| `scripts/entities/player_animation.gd` | **v2** (replaces the file; the v1 API `update / texture / flipped` is kept): `step(player, delta)` picks lower anim + frame (distance-driven walk / run / crawl / climb, time-driven idle / jump / fall / land), upper anim + frame (locomotion or the action pose), eyes (blink), mouth, hair sway; race posture |
| `scripts/entities/player_motion.gd` | `PlayerMotion` (static): stand 44 / crawl 28 heights, headroom, `fits`, auto-crawl, speed and jump multipliers, `inside_solid` |
| `tests/player_rig_probe.gd` | 31 checks |

## What changes in existing files

### `scripts/entities/player.gd`
1. `const BODY_H := 26.0` → `const BODY_H := 44.0          # task 15c: 14 x 44 (doc D3); crawl 14 x 28`
2. Under `var sprite: Sprite2D` add:
   ```gdscript
   # Task 15c: the HD player. body owns the CharacterRig; sprite stays as the fallback.
   var body: PlayerBody
   var character: Dictionary = {}
   var body_h: float = BODY_H
   var crawling: bool = false
   ```
3. `_physics_process`: call `PlayerMotion.update_crawl(self)` right before `_horizontal(delta)`.
4. `_horizontal`: walk speed becomes `WALK_SPEED * PlayerMotion.move_mult(self)`; sprint only when `not crawling`.
5. `_vertical`: the jump condition gains `and not crawling`; the jump speed becomes `JUMP_SPEED * PlayerMotion.jump_mult(self)`.
6. **Every place that uses `BODY_H` for the body's current height uses `body_h` instead** — the head level in `_resolve_axis_y` (`head_z`), the ceiling snap (`position.y = … + body_h + FOOT_EPS`). Keep `BODY_H` itself for the standing constant.
7. `_resolve_axis_x`: test **every** tile level the body occupies, feet to head. Replace the head-end calculation and its clamp with:
   ```gdscript
   	# Task 15c: test every level the body occupies, feet to head (3 standing,
   	# 2 crawling). The old range only ever tested the feet level, so the head
   	# could slide into an overhang (known issue #1, doc D3).
   	var z_hi: int = int(ceilf(-(position.y - body_h) / float(Constants.TILE_H)))
   	var x: int = int(floor((position.x + signf(velocity.x) * HALF_W) / float(Constants.TILE_W)))
   	for z in range(body_z, z_hi + 1):
   ```
   (the loop body is unchanged).
8. `_try_step_up`: the tiles the body would occupy after the step are `PlayerMotion.tiles_for(body_h)` levels tall (3 standing, 2 crawling) — check all of them, in the step column and in every column the body spans.
9. `_resolve_collision`: **while falling, land first.**
   ```gdscript
   	# Task 15c: while falling, land first. A falling body that sank a few px into
   	# the floor would otherwise see that floor as a wall (or a step) in the X sweep
   	# and be thrown sideways or up (worse with the 44 px body in jagged caves).
   	if velocity.y > 0.0:
   		_resolve_axis_y(was_falling)
   		_resolve_axis_x()
   	else:
   		_resolve_axis_x()
   		_resolve_axis_y(was_falling)
   ```
10. `_build()`: after the held-item sprite is added to `_held_pivot`:
    ```gdscript
    	# Task 15c: the layered HD body (hides `sprite` when character art is installed).
    	body = PlayerBody.new()
    	add_child(body)
    ```
    If task 14e (or any other task) also adds children here, keep them; `body` must be added before anything that reads `player.body`.

### `scripts/main.gd`
1. Where the player is set up (`player.world = world`), add `player.character = GameSession.character_or_default()`.
2. The "player overlaps a solid tile" check uses `player.body_h` instead of `VortexPlayer.BODY_H` (both the rect position and its size).
3. The spawn test needs **three** clear tiles for the 44 px body:
   ```gdscript
   	# Task 15c: the 44 px body needs three clear tiles.
   	for k in 3:
   		if Constants.is_solid(world.get_tile(x, 0, body_z + k)):
   			return false
   	return true
   ```

### Task 11A, if it is in: `PlayerCombat` hitbox
If `player_combat.gd` (or your hurtbox) has a fixed size for the old 14×26 body, make it follow the body: width `VortexPlayer.HALF_W * 2`, height `player.body_h`, bottom at the feet. Then crawling also shrinks the hurtbox to 14×28.

### `cline_tasks/tools/run_tests.sh`
Add `player_rig_probe:30:15c`.

### Armor pack v2 — only if tasks 36–40 are in (15b did the rest)
Copy `cline_tasks/files/step15c_armor/` (`tests/armor_rig_probe.gd`) and add `armor_rig_probe:20:15c` to `run_tests.sh`. From now on the armor is drawn on the body.

## How it works (debug reference)
- **Body.** `PlayerBody` (node `Body`) builds a `CharacterRig` scaled 2/3 under the player when `CharacterRig.has_art()`; otherwise it stays inactive and `player.sprite` draws. Every `_process`: `anim.step(player, delta)` → `rig.set_frames / set_facing / set_face`; the held pivot is placed at `hand_in_player()`; front layers (`ArmFront`, `SleeveFront`, `ArmorArmFront`, `Glow`) get z 1 so the hand closes over the grip.
- **Animation drivers** (§7.1): walk 1 frame per 15 world px (no foot slide), run per 19 px above 170 px/s (sprint 262), crawl per 8 px, climb per 10 px; idle 4 fps (race-specific), jump / fall by vertical speed, land after a fall of more than 3 tiles (48 px) for 0.1 s. Upper body: locomotion, or the action pose while a tool or weapon swings (§6.2: legs walk, arms swing). Blink every 2.5–6 s; hair sways `trail` while moving, `swing` for ~2 frames after stopping, then `rest`.
- **Crawl** (D4, §7.3): walking into a gap with ≥ 2 and < 3 tiles of headroom crawls automatically; holding down on the ground crawls; you stand up only on the floor and only with ≥ 3 tiles (an exact-edge `fits()`). Crawl speed 50 % (66 px/s), no jump, no sprint. `inside_solid` allows the resolver's 1 px side grace.
- **Collision fixes** that the 44 px body needed (found by the 200-gap fuzz): the X sweep over every body level, land-first while falling, step-up checks the whole body.

## Known limits
- Tier-2 animations (run, dodge, hurt, die, thrust, aim, cast) and their drivers: 15e.
- Swimming and climbing have frames and drivers, but your project has no water physics / ladders yet: they show when `player.swimming` / `player.climbing` exist and are true.
- The character is the default Human until 15d's creation screen sets `GameSession.character`.

## Tested
| Probe | Expected |
|---|---|
| `player_rig_probe` (new) | **PASS=31 FAIL=0**: the player has a PlayerBody, the rig draws, the old sprite hides, main passes the character, scale 2/3, hitbox 14×44; a built corridor + **200 natural 2-tile gaps**: crawls through, never inside a solid tile, never standing with < 3 tiles of headroom, never stuck while the way is open; hold-down crawl; no jump while crawling; crawl hitbox 14×28; held item on the hand anchor (both facings, every upper frame); front arm over the held item; walk frame by distance; run on sprint; idle settles; jump / fall; legs walk while arms swing; no art → the procedural sprite draws, art back → the rig draws |
| `armor_rig_probe` (armor pack only) | **PASS=25 FAIL=0**: task 37's rig retired, armor on the body rig per class style, helm hides hair / circlet keeps it, ramps keep the icon hue, palette slot 24 carries the ramp, armor pixels in all 16 animations, refit on a new body, `[G]` on the HUD, the ability fires (the cast pose shows from 15e on), glow, ArmorFx |
| `gameplay_probe` | 27 (unchanged) |
| `perf_walk` | within 10 % of before (6.90 ms on the snapshot) |

## Steps
1. Copy `cline_tasks/files/step15c/` into the project root.
2. Make the `player.gd` and `main.gd` edits (keep every line 07 / 11A–C / 12 / 14 added).
3. 11A in? Make the hurtbox follow `body_h`.
4. Armor pack in? Copy `step15c_armor/`, add its test line.
5. `run_tests.sh`: add `player_rig_probe:30:15c`.
6. Import, run `player_rig_probe`, then `run_tests.sh` → **ALL GREEN**.
7. F5: walk, jump, dig a 2-tile tunnel and walk into it, swing the pickaxe.

## Visual failure list (F5)
- The old small player still shows → `PlayerBody` inactive: no art found (`assets/sprites/character/manifest.json` missing) or `body` not added in `_build()`.
- Both the old sprite and the new body show → `PlayerBody._ready` didn't hide `sprite` (the player's `sprite` must exist before `body` is added).
- Feet slide while walking → the walk frame is time-driven; it must advance per 15 world px moved.
- The pickaxe floats away from the hand → the held pivot isn't moved to the hand anchor every frame (`PlayerBody._process` must run after the player's `_process`).
- The hand is drawn behind the tool → front layers lost their z 1.
- The player stands up inside a 2-tile tunnel / pops into the ceiling → stand-up must require the floor and `PlayerMotion.fits(player, 44)`.
- Jittering at a tunnel mouth (crawl ↔ stand every frame) → the stand-up check must look at the columns ahead, not only the current one.
- Thrown sideways or up when landing in a jagged cave → land-first order missing in `_resolve_collision`.
- Spawned inside the ground → spawn test still checks 2 tiles.

## Commit message
```
Task 15c: the HD player in game — rig, 14x44 hitbox, auto-crawl, tier-1 anims

PlayerBody draws the CharacterRig at 2/3 scale (32x48 world px) from
PlayerAnimation v2 (distance-driven walk, idle, jump, fall, land, swing),
holds the tool at the hand anchor and falls back to the old sprite without
art. The body is 14x44 (14x28 crawling); 2-tile gaps are crawled through
automatically. Collision: X sweep over every body level, land-first.
```
