# Task 37 — Player rig: layered, boned character with 13 animations

**This is an instruction to act, not a question. Do it now; do not wait for "go".**
Tasks 36 and 40 must already be applied. **Read `15_character_creation.md` (§2.3) first** — it is the authority for the rig. This task implements the parts of it the armor needs.

## What the user wants (read this before anything else)
Armor has to be visible on the player during every animation. Today the player is one `Sprite2D` with 8 baked frames. This task adds `CharacterRig`: the player as a stack of layers on a set of bones, so anything attached to a bone — body, hair, clothes, armor, held item, effects — follows every animation without drawing it 13 times.

**Do NOT change:** player physics, collision, mining, the camera, the held item, the existing player sprite. Until 15's body art is in, the old sprite keeps drawing the body and the rig draws only what is worn (it is hidden when nothing is worn).

## Geometry (from 15_character_creation.md)
- Frames 48x72 on a 50x74 stride; origin at the **feet, bottom-centre**; drawn facing right, mirrored for left (`set_facing`).
- Layers, back to front: **body -> hair -> clothing -> armor -> held -> effects**. Each layer is a z band of 10, so parts interleave inside a layer: back leg behind the torso, front leg in front.

## Bones
Positions are relative to the feet, facing right.

| Bone | Rest position | Drawn |
|---|---|---|
| `arm_back` | (-3, -46) | first (back) |
| `leg_back` | (-2, -31) | |
| `foot_back` | (-2, -10) | |
| `torso` | (0, -38) | |
| `leg_front` | (1, -30) | |
| `foot_front` | (2, -9) | |
| `head` | (0, -52) | |
| `arm_front` | (3, -46) | |
| `hand` | (7, -36) | last (front) |

`rig.part(layer, bone)` returns the `Sprite2D` for one layer on one bone (created once, nearest filtering, correct z). Back bones (`arm_back`, `leg_back`, `foot_back`) are shaded 0.72 by the armor layer.

If §2.3 of the doc names or places bones differently, change `BONES` / `BONE_ORDER` in `character_rig.gd` and `PARTS` offsets in `armor_layer.gd` (task 38) — nothing else depends on the numbers.

## Animations
`idle, walk, run, jump, fall, land, mine, attack, cast, hurt, die, dash, climb` — 13. `CharacterRig.pose(anim, t)` returns bone offsets/rotations; `pick_anim(on_floor, velocity, action, climbing, just_landed)` picks one from the player's state. Combat and mining set a short action through `PlayerArmor.play_action("attack", 0.3)` (and `cast`, `mine`, `hurt`, `die`, `dash`). The poses are procedural placeholders; when the doc's keyed poses exist, replace `pose()` — the animation names and the API stay.

## PlayerArmor
`PlayerArmor` (Node) is added as a child of the player and does all per-frame armor work, so `player.gd` gains one line here:
- builds the `CharacterRig` under the player, mirrors it with `player.facing`, picks and plays the animation every physics frame;
- task 38: dresses the armor layer whenever `player.equipment.changed` fires;
- task 39: ticks `ArmorEffects`, fires the timed events (`tick_0_5s`, `tick_1s`, `tick_20s`), shows the effects layer, handles **F** (`armor_ability`, added to the InputMap if your keybind system does not define it — make it rebindable in your settings menu), and draws the HUD line;
- `context()` builds the ArmorEffects context from the player (hp/mana ratios read from `player.hp`, `player.max_hp`, `player.mana`, `player.max_mana` when those exist; depth; still time; grounded).

38 and 39 are loaded by path, so after this task alone the rig runs and simply has nothing to dress.

## When the body sheet from 15 lands
Draw the body into the rig instead of the old sprite: set `rig.part("body", bone).texture` for each body part, make the rig always visible, and hide `player.sprite`. Hair and clothing go in their layers the same way.

## Files created
- `scripts/entities/character_rig.gd` — `CharacterRig`
- `scripts/entities/player_armor.gd` — `PlayerArmor`
- `tests/rig_probe.gd`

## Files edited
- `scripts/entities/player.gd` — in `_ready()`, after `_build()`: `add_child(PlayerArmor.new())`
- `cline_tasks/tools/run_tests.sh` — `rig_probe:38:37`

## Steps
1. `python3 cline_tasks/tools/apply_step36.py --step 37`
2. Import, then `godot --headless -s res://tests/rig_probe.gd`, then `run_tests.sh`.

## Done when
- `rig_probe` PASS >= 38 (51 after 38, 53 after 39): 48x72/50x74, layer order, 9 bones, 13 animations each posing the bones, facing, the animation picker, and — in the real game scene — the player owning a `PlayerArmor` and a `CharacterRig` that is hidden with nothing worn and shown and animating once armor is on.
- `perf_walk` still PASS; every other baseline unchanged; 0 SCRIPT ERROR on boot.

## Commit message
```
Task 37: CharacterRig — layered, boned player with 13 animations

The player gains a 48x72 feet-pivot rig (9 bones, body > hair > clothing >
armor > held > effects) driven by PlayerArmor, which also hosts the armor
overlays, set-bonus ticking, the F ability and the HUD line in later tasks.
```
