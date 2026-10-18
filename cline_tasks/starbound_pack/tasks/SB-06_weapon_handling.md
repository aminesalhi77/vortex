# SB-06 — Weapon handling per family

**Goal:** every weapon type is wielded its own way: broadswords combo, katanas dash-slash, greatswords and hammers wind up and smash, daggers and rapiers jab, spears lunge, guns aim and kick, bows draw, staffs cast, whips crack, chakrams and shuriken are thrown. The real weapon sits in the character's hand on every frame and the hit comes from where the blade actually is. **No weapon stat, sprite or effect changes.**

## Read first
`docs/skills/sandbox-combat-items.md`, `data/weapon_handling.json` (all 52 families + `by_rig`), `scripts/combat/player_attack.gd`, `scripts/combat/weapon_catalog.gd`, `scripts/combat/weapon_fx.gd`, `scripts/entities/character_sprite.gd` (`weapon_in_parent`), task SB-04's controller.

## Data
- Add `w["family"] = str(e.get("family", ""))` in `WeaponCatalog` where catalog entries are built (one line); basic weapons keep `family = ""` and use `by_rig[w.rig]`.
- `WeaponHandling` (new static helper, `scripts/combat/weapon_handling.gd`): `profile(w: Dictionary) -> Dictionary` = `families[w.family]` or `families[by_rig[w.rig]]`, cached.

## Timing model (fractions of the weapon's own `use_time`, so stats are untouched)
- **melee:** the combo step's anim plays over `use_time`: frames before `windup` = anticipation, `active` = [start, end] fraction where hits register, the rest = recovery. `reverse: true` plays the frames backwards (the return swing). Each click within `combo_reset` s after a step ends advances the combo; a click during the last 25 % of a step is buffered (`combo_buffer`). `dmg` multiplies the damage passed into `DamageInfo` for that step only (still ONE `Combat.hit()` path). `lunge` px: move the player forward over the active window (through `velocity.x`, never through walls).
- **ranged:** `aim: frames` → anim `aim`, frame 0 if the cursor angle < `aim_frames.up_deg`, 2 if > `down_deg`, else 1; the weapon then rotates the remaining angle around the grip. `aim: track` (bows, throws) → the anim plays (bow = draw), the projectile leaves at `release`. `recoil` px pushes the player back at the shot; `shake` is camera trauma (SB-07).
- **magic:** the anim plays; the spell spawns at `release`, from `spawn_at`: `tip` = grip + weapon direction × weapon length, `hand` = grip, `cursor`, `sky` (the existing from_sky logic). `channel: true` (tomes / beams): hold the release frame while the button is held.
- Projectiles that fired at `_start_attack` today fire at `release` instead (for `release: 0.0`, same frame as today). Bursts and counts unchanged.

## Steps
1. `PlayerAttack._start_attack` looks up the profile, stores `_step` (combo index), `_anim`, `_release_done`. Move the projectile / spell spawn out of `_start_attack` into `_update_attack` at `release` (keep the forced-attack test hook working).
2. Every physics tick while attacking, set on the player: `action_anim` and `action_frame` (frame = floor(progress × frames), reversed if the step says so) so the SB-04 controller shows it.
3. **Where the weapon is:** `var wp: Dictionary = body.look.weapon_in_parent()` (player space) → grip in world = `player.global_position + wp.grip`, angle = `wp.angle` (+ the aim correction for `aim` frames). Frames without a weapon anchor (a placeholder or an incomplete set): fall back to today's `hand()` + `swing_angle()`.
4. **Draw the real weapon** at that grip and angle with the existing `draw_weapon()` hold styles (`diag`, `gun`, `bow`, `book`), so every icon keeps its grip offset. The old code-drawn arcs stay only when WeaponFX has no sheet (unchanged rule).
5. **Melee hits follow the blade:** each tick query `Combat.query_arc(grip_world, reach × reach_mult + 6, prev_angle, angle, Team.PLAYER)` only inside the `active` window; thrusts use `query_segment(grip, grip + dir × reach × extension)`. Keep `_atk_hit` (one hit per enemy per step; a new combo step clears it).
6. **WeaponFX:** swing_fx / thrust_fx / slam_fx follow the grip (`follow_call` returns the grip), rotated to the step's angle; muzzle_fx and cast_fx at the tip.
7. **Tools (pickaxe, axe):** the mining swing plays `swing` (forward only, no combo) through the same `action_anim` path.
8. **Probe** `tests/weapon_handling_probe.gd`:
   - every one of the 208 catalog weapons and every basic weapon resolves a profile; every profile's anim resolves on the placeholder set (via the fallback chain);
   - broadsword: 3 clicks → steps 0, 1, 2 with the right anims / reverse flags / dmg multipliers; a pause > `combo_reset` restarts at 0;
   - a melee hit can only register inside the active window; one hit per enemy per step;
   - pistol aim: cursor up → frame 0, forward → 1, down → 2;
   - bow: the arrow spawns at `release × use_time` ± one tick, not at the click;
   - the hit arc origin equals the grip from `weapon_in_parent()` when the frame has an anchor;
   - total damage over a full broadsword combo = Σ(step dmg) × base ± rounding (single `Combat.hit` path).

## Done when
F5 with a sword, a spear, a hammer, a pistol, a bow, a staff and a whip: each moves differently, the weapon stays in the hand, hits land where the blade is. Probe green, ALL GREEN (combat probes unchanged), boot clean.
