# Route B — 3D-to-pixel character art (the final art route)

`15_character_creation.md` §7.4 decision D10. Route C (charsmith's procedural paper doll) ships first so the game works from day one; **Route B replaces it file by file**. Both routes write the same index-map strips, so no code changes when the art changes. Re-run `rig_probe` and look at the contact sheet after every drop.

## Why Route B

| | Route A (draw every frame) | **Route B (3D → pixel)** | Route C (charsmith) |
|---|---|---|---|
| Work | 25,040 frames + 290 small images | ~26 meshes + 16 animations + this script + 290 small images | done (ships in 15b) |
| A new top / a 5th build | 1,100+ frames | one mesh / one shape key, then re-render | a code change |
| Look | best | Dead Cells-style: consistent light, readable silhouettes | plain |
| Consistency across 6 races × 2 genders × 4 builds | hard by hand | automatic (one skeleton, one camera, one light) | automatic |

## What you make

| Asset | Count | Notes |
|---|---|---|
| Body meshes | 12 `.blend` files (6 races × male/female) | shape keys `skinny`, `muscular`, `fat` (average = all 0). Race silhouettes from §1.5 / `docs/CHARACTER_CREATION.md`. AI 3D generators can start them; retopologise to ~3–5k tris. |
| Garment meshes | 14 `.blend` files (6 tops, 5 bottoms, 3 footwear) | same shape keys **plus `female`**, so one garment covers all 8 fits. |
| Skeleton | 1, shared | every body and garment is skinned to it. |
| Animations | 16 actions (§7.1) | Mixamo covers idle, walk, run, jump, fall, land, roll (dodge), hit (hurt), death (die), climb, swim, crawl; pose swing / thrust / aim / cast by hand. |
| Head-space images | 290 (hand-drawn) | faces, ears, hair, features, marks, accessories in Pixelorama → `charsmith.py import` (3D is poor at 6-px faces). |

## Scene conventions (the script checks them)

- **Axes and scale.** The character faces **+X**; feet on the ground at the world origin; **1 px = 1.8/67 m** (`--mpp`): a 1.8 m human is the 67 px canonical height. The camera is orthographic, on −Y looking +Y; pixel (24, 72) of every 48×72 frame is the world origin (the rig's `origin`).
- **Collections = layers.** Body blends: `lower` (hips, legs, feet), `upper` (torso and neck — **no head**), `arm_front`, `arm_back`. Garment blends: `top`, `sleeve_front`, `sleeve_back`, `bottom`, `footwear`. Only the rendered layer's collection is drawn; draw order between layers is the game's job (`CharacterRig.LAYERS`), so layers never hold each other out. Put a stand-in head in any other collection (`head_ref`) for posing.
- **Materials → palette slots.** Every material has the custom property `vortex_slot`: a slot id from `data/character_palettes.json` or its index:

  | Slot | id | used for |
  |---|---|---|
  | 1 | `skin` | bare skin |
  | 2–4 | `pattern_a/b/c` | painted only by charsmith over skin shades 2–4 — don't use in meshes |
  | 12 / 13 | `hand` / `wrist` | hands and wrists (so gloves / bracers recolour) |
  | 14 / 15 | `cloth_main` / `cloth_trim` | top main colour / hems, neckline, under-shirt |
  | 16 | `cloth_bottom` | trousers, skirts |
  | 17 | `leather` | belts, straps, boots |
  | 18 | `metal` | buckles, studs |
  | 20 | `feature` | race features on the body (Hollin ore studs, Vessari crystal) |
  | 21 | `glow` | emissive bits (drawn again by the Glow node) |
  | 22–29 | `armor_*` | armour meshes (helmet / chest / legs / boots × main / accent) |

  Optional: `vortex_dark = -1` (one shade darker: the back limbs, like Route C) and `vortex_shade = n` (a fixed shade: white details, deep creases).
- **Anchors.** Bones named `anchor_hip`, `anchor_neck`, `anchor_head`, `anchor_hand_front`, `anchor_hand_back`, `anchor_back`; their **heads** are the anchors (the Route C marker colours, as bones). Parent them to the right deform bones. `anchor_head` is where the hand-drawn head is placed; `anchor_hand_front` is where weapons go.
- **Actions.** One armature; one action per animation, named exactly `idle`, `walk`, `jump`, `fall`, `crawl`, `swing`, `run`, `land`, `dodge`, `hurt`, `die`, `thrust`, `aim`, `cast`, `climb`, `swim`. The action's frame range is the cycle (loops: frame `i` of `n` is at `start + len·i/n`) or the motion (one-shots: `start + len·i/(n−1)`). Frame counts and strip positions come from `data/character_rig.json`; an anim with no action is left empty and reported.
- **Posture per race.** Model it into each race's rest pose and actions (Hollin forward lean, Vessari upright, Murrow off-balance, Cindrel sharp, Hushed drifting — `docs/CHARACTER_CREATION.md` "Animation personality"). The game adds at most 1 px of runtime posture on top.
- **Height.** Don't render short/tall: the game stretches the thigh–shin band (rows 49–63) at runtime.

## How a pixel is made

`vortex_render.py` renders each frame twice with Cycles at 4× (192×288, 1 sample, box filter 0.01, transparent film): an **ID pass** (emission = slot, part, dark/fixed) and a **normal pass** (emission = world normal). Then, exactly like Route C's `cs_raster`:

1. light = 0.10 + 0.98 · clip((N·L + 0.30) / 1.30), L = (0.38, −0.72, 0.58) in screen space;
2. per output pixel: the majority slot of its 16 samples (kept when coverage ≥ 0.45), shade = light quantised into that slot's shade count;
3. a one-step shadow where a part meets a part behind it, then a 1 px outline (slot 0, shade 0 = `#1a1a2e`);
4. R = slot·8 + shade, A = 255, into 48×72 frames on the 50×74 stride (frame k at x = k·50 + 1, y = 1).

Because both routes share step 2–4, Route B frames sit next to Route C placeholders without a seam in style.

## Commands

```bash
# needs Blender 4.2+ (or: pip install bpy) — run from cline_tasks/art_tools/route_b
blender -b bodies/hollin_female.blend -P vortex_render.py -- --project ../../.. \
    --layer lower --fit female_muscular --race hollin --anchors
# every layer of every fit of one body
for fit in female_skinny female_average female_muscular female_fat; do
  for layer in lower upper arm_front arm_back; do
    blender -b bodies/hollin_female.blend -P vortex_render.py -- --project ../../.. \
        --layer $layer --fit $fit --race hollin --anchors
  done
done
# a garment (one blend, 8 fits)
blender -b garments/tunic.blend -P vortex_render.py -- --project ../../.. --layer top --item tunic --fit male_fat
# then, from cline_tasks/art_tools
python3 charsmith.py verify --project ../..      # sizes, gutters, anchors shared ±1 px per fit
python3 charsmith.py contact --project ../..     # the contact sheet
```

Fish shell: wrap loops as `bash -c '...'`.

`--anchors` writes the rendered fit's anchors into `data/character_rig_anchors.json` (body `lower` / `upper` renders only). All six races of one fit must agree within ±1 px (§6.2) — `charsmith.py verify` says which frame of which race is off; fix the anchor bone, not the PNG.

`python3 vortex_render.py --selftest` builds the test mannequin (`make_test_scene.py`: every convention above on capsules, with `idle` and `walk`), renders it into a temporary copy of the project data and checks strip sizes, clean gutters, valid slot/shade values, the outline and the anchors. Run it once after installing Blender.

## Order of work (§8 "15-ART")

1. Human male + female, Average build, Wanderer tunic + trousers + tall boots, tier-1 anims — **444 frames** — then look at it in game.
2. The other races' Average bodies (same outfit: the turnarounds in `turnaround_prompts.md` are the model sheets).
3. The other builds (shape keys), then the clothing types, then tier-2/3 anims.
4. The 290 head-space images by hand, any time (they don't depend on the meshes).

Each drop: render → `charsmith.py verify` → `run_tests.sh` → ALL GREEN → commit. Placeholders are replaced id by id; nothing else changes.
