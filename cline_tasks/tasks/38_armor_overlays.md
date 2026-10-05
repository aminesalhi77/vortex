# Task 38 — Armor overlays: the armor is visible on the player

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Task 37 must already be applied.

## What the user wants (read this before anything else)
What you wear shows on your character, in every animation, in its own colours — and a full warrior set reads broad and imposing, a mage set trailing and robed, a ranger set cloaked and lean, a summoner set layered and strange.

## How it works
**One shader, few textures.** An overlay PNG carries no colour; each pixel stores a shade index and a role:

| Channel | Meaning |
|---|---|
| R | shade index 0-5 (0, 51, 102, 153, 204, 255) |
| G | role: 0 base, 85 accent, 170 glow, 255 outline/void |
| A | coverage |

`assets/shaders/armor_palette.gdshader` rebuilds two 6-step ramps at runtime from the piece's `icon_color` and `icon_accent` — the same formula as the icon generator, so the worn armor matches its inventory icon. Uniforms: `base_color`, `accent_color`, `glow` (0-1 pulse for signature sets and visible effects), `shade` (0.72 on back limbs).

**Parts ride bones.** Each overlay is one of four parts, placed on the rig's bones (task 37), so it follows all 13 animations:

| Part | Size | Bone(s) | Top-left offset from the bone |
|---|---|---|---|
| head | 20x20 | head | (-11, -17) |
| body | 20x22 | torso | (-11, -13) |
| leg | 12x22 | leg_back, leg_front | (-6, 0) |
| foot | 16x13 | foot_back, foot_front | (-6, -3) |

**Which overlay.** 80 shared overlays — 4 classes x 5 designs x 4 parts (`<class>_<design>_<part>.png`), the same 5 designs as the icons — serve every T0-T4 set. The 24 signature sets (T5, NG+) have their own 96 (`<set_id>_<part>.png`), with glowing eyes and richer shapes. `armor_sets.json` stores each set's 4 paths; `ArmorSets.overlay_path(set_id, slot)` returns one. Base ore armor uses `warrior_0_*` in its own colour, so it shows too.

They are drawn in **profile** (the game is a side-scroller) by `tools/armor_art/overlays.py` with the project's pixr renderer.

`ArmorLayer.refresh(rig, equipment)` dresses all four slots; `PlayerArmor` calls it whenever the equipment changes. `ArmorLayer.set_glow(rig, v)` pulses everything worn.

## Files created
- `assets/armor/overlays/*.png` — 176 (80 shared + 96 custom)
- `assets/shaders/armor_palette.gdshader`
- `scripts/entities/armor_layer.gd` — `ArmorLayer`

## Files edited
- `cline_tasks/tools/run_tests.sh` — `rig_probe` minimum raised to 51

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 38`
2. Import, `rig_probe`, `run_tests.sh`.

## Done when
- `rig_probe` PASS >= 51: 80 shared + 96 custom overlays, every set's 4 paths resolve, part sizes, the shader loads, a full set dresses 6 parts (head, torso, 2 legs, 2 feet) with the palette material tinted by `icon_color`, the back leg is darker, signature sets wear their custom overlay and others their shared one, ore armor shows, empty slots hide.
- In game: wear any full set and the player wears it while walking, jumping and falling.

## Commit message
```
Task 38: armor overlays — worn armor drawn on the rig with a palette shader

176 profile overlays (80 shared per class and design, 96 for the signature
sets) ride the rig's bones; armor_palette.gdshader tints them from each
piece's icon_color and icon_accent, so the player matches the inventory icon.
```
