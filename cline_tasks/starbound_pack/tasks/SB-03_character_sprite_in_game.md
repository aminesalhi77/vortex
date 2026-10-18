# SB-03 — CharacterSprite in the game

**Goal:** the player in the world is drawn by `CharacterSprite` (HD art) instead of the procedural `CharacterRig`, with armor colours, helmets, facing, hurt flash and the held item at the frame's hand.

## Read first
`docs/skills/character-art-hd.md`, `scripts/entities/character_sprite.gd` (already written; read it all), `scripts/entities/player_body.gd`, `scripts/entities/player.gd` (`_build`, `set_held`, `_update_held`), `scripts/main.gd` `_update_armor_visuals()` (≈ line 963), `scripts/entities/race_effects.gd` (what it reads from the rig).

## Steps
1. **PlayerBody chooses the renderer.** In `setup(c)`: if `CharacterSprite.has_art()` and not `force_fallback` → build a `CharacterSprite` child named `Sprite`, call `set_look(race, gender, appearance)` with `c["race"]`, `c["appearance"]["gender"]` and `c["appearance"]`; hide the old `sprite`; do not build `CharacterRig`. Otherwise keep today's `CharacterRig` path unchanged (fallback). Expose `var look: CharacterSprite` next to `rig`.
2. **Scale and origin:** `CharacterSprite` scales itself (`set_data.scale`), its (0, 0) is the feet point, so its position in PlayerBody is `(0, _step_offset)` like the rig today. Do not scale it again.
3. **Facing:** `look.set_facing(player.facing.x >= 0)` every `_process`.
4. **Frames:** for now drive it with the existing `PlayerAnimation.step()` output: `look.set_frame(anim.lower, anim.lower_frame)` (lower is the full-body state). SB-04 replaces this with the new controller; keep the call in one function `_apply_frame()` so SB-04 only edits that.
5. **Held item (tools, blocks):** when `look` is active and the current frame has a weapon anchor, put `player._held_pivot` at `look.weapon_in_parent().grip` and rotate it to its `angle`. Frames without an anchor (idle, walk, run, jump...): keep the held tool visible at a resting hand point, `look.head_in_parent() + Vector2(6.0 * facing_x, 18.0) * absf(look.scale.y)`, tune the two numbers by eye on the capture. Mining swings play the `swing` anim (SB-06 makes the controller do this for tools too). Combat weapons are drawn by PlayerAttack (SB-06).
6. **Armor visuals:** done in task SB-03b (armor looks). In this task only make sure `_update_armor_visuals()` does nothing harmful when `body.look` exists (skip the rig branch).
7. **Hurt flash / glow:** `CharacterSprite.material_main` is the same shader: on `Health.damaged` tween `material_main.set_shader_parameter("flash", 1.0 → 0.0)` over 0.12 s. Race glow (Elf glass sheen, Demon ember cracks): the art uses slot `glow`; add a second, unshaded copy only if `glow` pixels exist (`material_glow` with `glow_only = true`, child sprites mirroring Body / parts). Keep it simple: one extra Body sprite is enough.
8. **RaceEffects / PlayerVoice / PlayerSpeech** read anchors from the rig (speech bubble height, sparks): give PlayerBody a `head_world()` that returns `look.head_in_parent()` (or the rig's equivalent) and switch those callers to it.
9. **Probe** `tests/character_sprite_probe.gd` (register it):
   - player built with each of the 12 race × gender characters: `body.look` exists, `look.set_id` is an installed set (fallback ok), no texture is null on idle;
   - feet at the player's origin: the lowest opaque pixel of idle frame 0 maps to y ∈ [-1, +1] world px from the player's position;
   - body height 48 ± 2 world px;
   - facing left mirrors: `head_in_parent().x` changes sign;
   - armor: equipping a chest piece changes palette row 14; unequipping restores the native row.
   - `PlayerBody.force_fallback = true` still builds the old rig (no regression).

## Done when
In game the placeholder hero (or the installed real art) walks the world at 3 tiles tall, faces both ways, flashes when hit, and armor colours show. Probe green, ALL GREEN, boot clean, perf within 10 % of baseline (`perf_walk`).
