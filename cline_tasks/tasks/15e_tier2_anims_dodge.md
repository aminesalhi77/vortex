# Task 15e — Tier-2 animations: run, dodge roll, hurt / die, thrust / aim / cast

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Needs 15c. Uses task 11A (Health) and 12 (weapon rig kinds) when they are in. Read **`15_character_creation.md` §6.3, §7.1 and §7.3** first.

## What the user wants (read this before anything else)
The hero moves like a person, not a sprite:
- **sprint plays the run cycle**; a fall of more than 3 tiles lands with a small crouch;
- a **dodge roll** on Ctrl (rebindable) or a double tap of left / right: 96 px in 0.32 s, invulnerable for the first 0.26 s, 0.8 s cooldown, low enough to roll under a 2-tile gap;
- **hurt** flinch when hit, **die** plays once and holds;
- weapons hold the right pose: swords swing, spears **thrust**, bows **aim** (up / forward / down by the mouse), staves and wands **cast** — chosen from the weapon's `rig.kind` in `weapons_catalog.json`.

## What is in the package
Copy `cline_tasks/files/step15e/` into the project root (it supersedes 15c's copies of the same two scripts).

| File | What |
|---|---|
| `scripts/entities/player_motion.gd` | 15c's `PlayerMotion` + the dodge: `can_dodge`, `start_dodge`, `update_dodge` (Ctrl / double tap / timers), `end_dodge`, `dodge_velocity`, `is_invulnerable` |
| `scripts/entities/player_body.gd` | 15c's `PlayerBody` + hurt / die hooks (`on_damaged`, `on_died`, `on_revived`, auto-wired to 11A's `Health.damaged` / `died`), `action_for_item(id)` (weapon `rig.kind` → swing / thrust / aim / cast), the action progress and aim angle, `force_action(pose, seconds)` (used by the armor pack's ability) |
| `tests/anim_probe.gd` | 36 checks |

`player_animation.gd` from 15c already contains the tier-2 logic; it switches on as soon as the player has the state below.

## What changes in existing files

### `scripts/entities/player.gd`
1. Under `var crawling: bool = false` add the state PlayerAnimation v2 reads:
   ```gdscript
   # Task 15e: dodge roll, hurt/die and action-pose state (read by PlayerAnimation v2).
   var dodging: bool = false
   var dodge_time: float = 0.0
   var iframes: float = 0.0
   var hurt_time: float = -1.0
   var dead: bool = false
   var action: String = ""
   var action_progress: float = 0.0
   var aim_angle: float = 0.0
   ```
   If task 11A already gives the player `dead` / `iframes` / `invulnerable`, don't duplicate them: keep 11A's and make `PlayerMotion.is_invulnerable(player)` part of 11A's "can be hit" test.
2. `_physics_process`: call `PlayerMotion.update_dodge(self, delta)` right before 15c's `PlayerMotion.update_crawl(self)`.
3. `_horizontal`: at the very top,
   ```gdscript
   	if dodging:
   		velocity.x = PlayerMotion.dodge_velocity(self, delta)
   		return
   ```
4. `_vertical`: the jump condition gains `and not dodging`.

### `scripts/core/input_bindings.gd`
In `DEFAULT_BINDINGS`, as the last entry: `"dodge": KEY_CTRL,           # task 15e (doc §7.3)` — the keybind menu lists it automatically.

### Task 11A, if it is in
- Damage on the player must be skipped while `PlayerMotion.is_invulnerable(player)` (dodge i-frames).
- Nothing else: `PlayerBody` connects itself to `player.health`'s `damaged` and `died` signals (any argument count) to start hurt / die. Without 11A, call `player.body.on_damaged()` / `on_died()` / `on_revived()` from wherever damage happens.

### `cline_tasks/tools/run_tests.sh`
Add `anim_probe:20:15e`.

## How it works (debug reference)
- **Dodge** (§7.3): `update_dodge` reads the `dodge` action and double taps (0.25 s window); `start_dodge` refuses while crawling, airborne or cooling down; the roll uses the crawl-height hitbox (14×28), moves 300 px/s with the last step trimmed so it covers exactly 96 px, then resets horizontal momentum (otherwise it carried on to ~117 px). i-frames 0.26 s; cooldown 0.8 s counted from the start. If the roll ends under a 2-tile ceiling the player comes up crawling.
- **Animation** (§7.1): run above 170 px/s (sprint 262); dodge frame by roll time (6 frames), hurt 0.2 s (2 frames), die once and hold (6 frames), land 0.1 s after a > 3-tile fall; thrust / cast frame by the action progress (3 frames), aim frame by the aim angle (> 30° up, forward, < −30° down). The rig quarter-turns the head on roll and die frames.
- **Weapon poses** (§6.3): `PlayerBody.action_for_item(id)` → `weapons_catalog.json` `rig.kind` → `character_rig.json` `action_from_rig_kind` (15 kinds → swing / thrust / aim / cast). Tools and blocks swing. Swing is driven by the player's own swing timer, so mining feels exactly as before.
- **Fallbacks**: any anim whose tier has no art resolves through its chain (run → walk, dodge → crawl, thrust → swing…), so the game works with tier-1 art only.

## Known limits
- Health, damage and death come from task 11A; without it hurt / die only play when something calls the hooks.
- Projectiles still leave from where your combat code puts them; only the pose changes.

## Tested
| Probe | Expected |
|---|---|
| `anim_probe` (new) | **PASS=36 FAIL=0**: `dodge` on Ctrl and rebindable; a roll starts on open ground, uses the 14×28 hitbox, covers 96 ± 2 px in 0.32 s, i-frames 0.26 s then none, stands up after, cooldown 0.8 s from the start; no roll while crawling or airborne; rolls under a 2-tile gap and comes up crawling; single tap ≠ roll, double tap within 0.25 s; **fuzz: 1,000 rolls in the seeded world, none ends inside a tile**; sprint → run; dodge / hurt / die / land frames and timings; thrust / cast by progress; aim up / forward / down; every weapon `rig.kind` (15) maps to an action and `action_for_item` follows the catalog; every fallback resolves (tier 1 / 1+2 / all); head turns with the roll; `on_damaged` / `on_died` play hurt / die |
| `player_rig_probe` | 31 (unchanged) |
| every other probe | unchanged |

## Steps
1. Copy `cline_tasks/files/step15e/` into the project root.
2. Edit `player.gd` and `input_bindings.gd` as above; wire i-frames into 11A's damage if it is in.
3. `run_tests.sh`: add `anim_probe:20:15e`.
4. Import, run `anim_probe`, then `run_tests.sh` → **ALL GREEN**.
5. F5: sprint, roll (Ctrl and double tap), roll into a low tunnel, hold a bow and move the mouse up and down.

## Visual failure list (F5)
- The roll slides much further than its length → momentum isn't reset at the end of the roll.
- Rolling into a wall leaves the player stuck inside it → the roll must use the crawl hitbox and the normal resolver (`dodge_velocity`, then `move_and_slide`).
- Double-tapping to walk fast triggers rolls all the time → the double tap window must be 0.25 s and need a release in between.
- The bow is held like a sword → the item has no `rig.kind` in `weapons_catalog.json`, or `action_from_rig_kind` is missing the kind.
- The hurt flinch never plays with 11A in → `player.health` isn't the 11A Health node, or it has no `damaged` signal; call `player.body.on_damaged()` from your damage code.
- The character is invisible while rolling → the dodge frames resolve to a missing tier; check `CharacterRig.available_tiers`.

## Commit message
```
Task 15e: tier-2 animations — run, dodge roll, hurt/die, thrust/aim/cast

Ctrl or a double tap rolls 96 px in 0.32 s with 0.26 s of i-frames and a
0.8 s cooldown (crawl-height hitbox, fuzzed 1,000 times). Sprint runs, long
falls land, hits flinch, death plays once. Weapons pose by their rig.kind:
swing, thrust, aim (follows the mouse) or cast.
```
